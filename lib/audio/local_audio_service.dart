import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'package:audio_metadata_reader/audio_metadata_reader.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';
import '../data/playlist_parser.dart';

/// 从本地文件导入的一首歌：元数据已尽力补齐。
class ImportedSong {
  final String id;
  final String title;
  final String? artist;
  final String localPath;
  final String? lyrics;

  const ImportedSong({
    required this.id,
    required this.title,
    this.artist,
    required this.localPath,
    this.lyrics,
  });
}

/// 批量导入结果：可播放的歌曲 + 被跳过的原因（文件名）。
class ImportResult {
  final List<ImportedSong> songs;
  final List<String> failed;

  const ImportResult({
    required this.songs,
    required this.failed,
  });

  bool get isEmpty => songs.isEmpty;
  bool get hasFailures => failed.isNotEmpty;
}

/// 文件存在但播放器无法解析（格式不支持 / 内容损坏）。
class UnsupportedAudioException implements Exception {
  final String fileName;
  const UnsupportedAudioException([this.fileName = '']);

  @override
  String toString() => fileName.isEmpty
      ? '无法解析这个音频文件，请换一个格式试试'
      : '「$fileName」无法解析，请换一个格式试试';
}

/// 播放阶段失败，带可直接展示给用户的原因。
class AudioPlaybackException implements Exception {
  final String message;
  const AudioPlaybackException(this.message);

  @override
  String toString() => message;
}

/// 在后台 isolate 读取 ID3 / MP4 / Vorbis 等标签，避免大文件阻塞界面。
({String? title, String? artist, String? lyrics}) _readAudioMetaSync(String path) {
  try {
    final meta = readMetadata(File(path), getImage: false);
    return (
      title: meta.title?.trim(),
      artist: meta.artist?.trim(),
      lyrics: meta.lyrics?.trim(),
    );
  } catch (_) {
    return (title: null, artist: null, lyrics: null);
  }
}

/// 播放模式：列表循环 / 单曲循环 / 随机播放
class PlayMode {
  static const int loop = 0;
  static const int single = 1;
  static const int shuffle = 2;
  static const labels = ['列表循环', '单曲循环', '随机播放'];
}

/// 系统媒体通知卡片（通知栏/下拉快捷区）使用的队列条目。
class QueueItem {
  final String id;
  final String title;
  final String? artist;
  final String path;

  const QueueItem({
    required this.id,
    required this.title,
    this.artist,
    required this.path,
  });
}

/// 歌单里的本地音乐：挑选文件 → 复制到 App 私有目录（避免 content:// 权限过期）→ 播放。
class LocalAudioService {
  /// 全局共享实例：顶部迷你播放条、播放页等都要控制同一个播放器。
  /// 应用生命周期内只创建一次，不随页面销毁。
  static LocalAudioService? _shared;
  static LocalAudioService get shared => _shared ??= LocalAudioService();

  final AudioPlayer _player = AudioPlayer();
  final ValueNotifier<bool> isPlaying = ValueNotifier<bool>(false);
  final ValueNotifier<Duration> position = ValueNotifier<Duration>(Duration.zero);
  final ValueNotifier<Duration> duration = ValueNotifier<Duration>(Duration.zero);
  final ValueNotifier<int> mode = ValueNotifier<int>(PlayMode.loop);

  /// 系统媒体通知（MediaStyle 卡片）通道与队列。
  static const MethodChannel _mediaChannel =
      MethodChannel('com.bubblewhale.app/media');
  List<QueueItem> _queue = const [];

  /// 每次播放结束 +1，播放页据此切下一首 / 单曲重播。
  final ValueNotifier<int> completionTick = ValueNotifier<int>(0);

  /// 当前播放条目 id；setter 同步通知可监听版本。
  String? get currentItemId => currentId.value;
  set currentItemId(String? value) => currentId.value = value;

  final ValueNotifier<String?> currentId = ValueNotifier<String?>(null);

  final _random = math.Random();

  /// 每秒把播放进度/总时长同步给系统媒体卡片（解决卡片一直 00:00）。
  Timer? _progressTimer;

  LocalAudioService() {
    _player.onPlayerStateChanged.listen((state) {
      isPlaying.value = state == PlayerState.playing;
      _syncMediaNotification();
    });
    _player.onDurationChanged.listen((d) => duration.value = d);
    _player.onPositionChanged.listen((d) => position.value = d);
    _player.onPlayerComplete.listen((_) {
      position.value = Duration.zero;
      isPlaying.value = false;
      completionTick.value++;
    });
    // 媒体通知卡片按钮：上一首 / 播放暂停 / 下一首。
    try {
      _mediaChannel.setMethodCallHandler((call) async {
        if (call.method == 'onAction') {
          final args = call.arguments;
          final type =
              args is Map ? (args['type']?.toString() ?? '') : '';
          await handleRemoteAction(type);
        }
      });
    } catch (_) {}

    // 媒体卡片进度同步：每秒推送当前位置与总时长（原生端写进 MediaSession）。
    _progressTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (currentItemId == null) return;
      _mediaChannel.invokeMethod('progress', {
        'positionMs': position.value.inMilliseconds,
        'durationMs': duration.value.inMilliseconds,
      }).catchError((_) {});
    });
  }

  /// 播放页打开时同步播放队列，媒体通知的上一首/下一首据此切歌。
  void setQueue(List<QueueItem> items) => _queue = items;

  /// 当前播放队列（迷你播放条据此打开播放页）。
  List<QueueItem> get queue => List.unmodifiable(_queue);

  /// 用一个临时播放器探测文件能否被系统解码：能读出有效时长才算可播放。
  /// 只 setSource 不 play，不会发出声音；探测结束立即释放。
  Future<bool> _isPlayable(String path) async {
    final probe = AudioPlayer();
    StreamSubscription<dynamic>? sub;
    try {
      // 吞掉错误事件，避免坏文件导致未捕获异常。
      sub = probe.eventStream.listen((_) {}, onError: (_) {});
      await probe
          .setSource(DeviceFileSource(path))
          .timeout(const Duration(seconds: 6));
      final d = await probe.getDuration().timeout(const Duration(seconds: 3));
      return d != null && d > Duration.zero;
    } catch (_) {
      return false;
    } finally {
      try {
        await probe.stop();
      } catch (_) {}
      await sub?.cancel();
      try {
        await probe.dispose();
      } catch (_) {}
    }
  }

  Future<void> _removeQuietly(File file) async {
    try {
      if (await file.exists()) await file.delete();
    } catch (_) {}
  }

  /// 处理通知卡片按钮（在 App 被切到后台时也能控制播放）。
  Future<void> handleRemoteAction(String type) async {
    switch (type) {
      case 'toggle':
        if (isPlaying.value) {
          await pause();
        } else if (currentItemId != null) {
          await _player.resume();
        } else if (_queue.isNotEmpty) {
          final item = _queue.first;
          await play(item.id, item.path);
        }
        break;
      case 'next':
        await _skip(1);
        break;
      case 'prev':
        await _skip(-1);
        break;
    }
  }

  /// 通知卡片切歌：从当前曲目按方向找下一首可播的（跳过损坏/缺失文件）。
  Future<void> _skip(int dir) async {
    if (_queue.isEmpty) return;
    var idx = _queue.indexWhere((q) => q.id == currentItemId);
    if (idx < 0) idx = dir > 0 ? -1 : 0;
    for (var step = 0; step < _queue.length; step++) {
      idx = mode.value == PlayMode.shuffle
          ? nextIndex(idx < 0 ? 0 : idx, _queue.length)
          : (idx + dir + _queue.length) % _queue.length;
      final item = _queue[idx];
      try {
        await play(item.id, item.path);
        return;
      } catch (_) {
        // 文件缺失/损坏，继续尝试下一首。
      }
    }
  }

  /// 同步系统媒体通知：播放新曲显示卡片，停止时隐藏。
  Future<void> _syncMediaNotification() async {
    final id = currentItemId;
    try {
      if (id == null) {
        await _mediaChannel.invokeMethod('hide');
        return;
      }
      QueueItem? item;
      for (final q in _queue) {
        if (q.id == id) {
          item = q;
          break;
        }
      }
      if (item == null) return;
      await _mediaChannel.invokeMethod('show', {
        'title': item.title,
        'artist': item.artist ?? '泡泡鲸鱼',
        'playing': isPlaying.value,
      });
    } catch (_) {
      // 原生侧不可用时静默失败，不影响播放。
    }
  }

  /// 返回持久化后的文件路径；用户取消返回 null。
  /// 文件无法解析时删除副本并抛出 UnsupportedAudioException。
  Future<String?> pickAndStore(String itemId) async {
    final pickedList = await FilePicker.pickFiles(type: FileType.audio);
    if (pickedList.isEmpty) return null;
    final picked = pickedList.first;

    final dir = await getApplicationDocumentsDirectory();
    final musicDir = Directory(p.join(dir.path, 'music'));
    if (!await musicDir.exists()) {
      await musicDir.create(recursive: true);
    }
    final safeExt = (picked.extension ?? 'audio').replaceAll(RegExp(r'[^a-zA-Z0-9]'), '');
    final target = File(p.join(musicDir.path, '$itemId.${safeExt.isEmpty ? 'audio' : safeExt}'));

    try {
      // file_picker 13 在 Android 上返回 content:// URI，直接读流复制进私有目录。
      final sink = target.openWrite();
      await for (final chunk in picked.readAsByteStream()) {
        sink.add(chunk);
      }
      await sink.flush();
      await sink.close();

      if (!await _isPlayable(target.path)) {
        await _removeQuietly(target);
        throw UnsupportedAudioException(picked.name);
      }
      return target.path;
    } catch (e) {
      await _removeQuietly(target);
      rethrow;
    }
  }

  static const _uuid = Uuid();

  /// 批量从本地导入歌曲：复制进私有目录 → 探测能否播放 → 读取元数据补齐歌名/歌手。
  /// 无法解析的文件不会进入 result.songs，文件名会放进 result.failed 供 UI 提示。
  Future<ImportResult> pickAndImport() async {
    final pickedFiles = await FilePicker.pickFiles(type: FileType.audio);
    if (pickedFiles.isEmpty) return const ImportResult(songs: [], failed: []);

    final dir = await getApplicationDocumentsDirectory();
    final musicDir = Directory(p.join(dir.path, 'music'));
    if (!await musicDir.exists()) {
      await musicDir.create(recursive: true);
    }

    final result = <ImportedSong>[];
    final failed = <String>[];
    for (final picked in pickedFiles) {
      // 文件与歌词侧车文件共用同一个 id，便于播放页按条目 id 找到歌词。
      final id = _uuid.v4();
      final safeExt =
          (picked.extension ?? 'audio').replaceAll(RegExp(r'[^a-zA-Z0-9]'), '');
      final ext = safeExt.isEmpty ? 'audio' : safeExt;
      final target = File(p.join(musicDir.path, '$id.$ext'));

      try {
        final sink = target.openWrite();
        await for (final chunk in picked.readAsByteStream()) {
          sink.add(chunk);
        }
        await sink.flush();
        await sink.close();

        // 先确认系统播放器真的能解析，再写进歌单。
        if (!await _isPlayable(target.path)) {
          failed.add(picked.name);
          await _removeQuietly(target);
          continue;
        }

        // 标签读取放到后台 isolate，避免大文件卡住界面。
        final meta = await compute(_readAudioMetaSync, target.path);
        var title = meta.title;
        var artist = meta.artist;
        var lyrics = meta.lyrics;

        // 元数据缺失时用文件名兜底，例如「周杰伦 - 晴天.mp3」。
        final baseName = p.basenameWithoutExtension(picked.name);
        if (title == null || title.isEmpty) {
          final parsed = PlaylistParser.parse(baseName);
          if (parsed.isNotEmpty) {
            title = parsed.first.title;
            artist ??= parsed.first.artist;
          } else {
            title = baseName;
          }
        }
        if (artist != null && artist.isEmpty) artist = null;

        // 内嵌歌词落盘成侧车文件，播放页直接按 id 读取。
        if (lyrics != null && lyrics.isNotEmpty) {
          await saveLyrics(id, lyrics);
        }

        result.add(ImportedSong(
          id: id,
          title: title!.trim(),
          artist: artist?.trim(),
          localPath: target.path,
          lyrics: lyrics,
        ));
      } catch (_) {
        // 单个文件失败就删掉临时副本，不影响其它文件。
        failed.add(picked.name);
        await _removeQuietly(target);
      }
    }
    return ImportResult(songs: result, failed: failed);
  }

  static const MethodChannel _channel = MethodChannel('com.bubblewhale.app/downloads');

  /// 扫描系统「下载 / 音乐」目录的音频文件（原生 MediaStore 查询）。
  /// 返回 {path, name} 列表，dart 侧再决定是否导入。
  Future<List<Map<String, dynamic>>> scanDownloadAudio() async {
    try {
      final raw = await _channel.invokeListMethod<dynamic>('scanAudio');
      if (raw == null) return const [];
      return raw
          .whereType<Map<dynamic, dynamic>>()
          .map((m) => {
                'path': (m['path'] ?? '').toString(),
                'name': (m['name'] ?? '').toString(),
              })
          .where((m) => (m['path'] as String).isNotEmpty)
          .toList();
    } on MissingPluginException {
      return const [];
    } catch (_) {
      return const [];
    }
  }

  /// 按路径批量导入（用于「扫描下载」自动导入）：复制进私有目录 → 探测能否播放 → 解析元数据。
  /// [paths] 为系统下载目录里的音频绝对路径。
  Future<ImportResult> importFromPaths(List<String> paths) async {
    final dir = await getApplicationDocumentsDirectory();
    final musicDir = Directory(p.join(dir.path, 'music'));
    if (!await musicDir.exists()) {
      await musicDir.create(recursive: true);
    }

    final result = <ImportedSong>[];
    final failed = <String>[];
    for (final path in paths) {
      final source = File(path);
      final name = p.basename(path);
      if (!await source.exists()) {
        failed.add(name);
        continue;
      }
      final id = _uuid.v4();
      final ext = p.extension(path).replaceAll(RegExp(r'[^a-zA-Z0-9]'), '');
      final safeExt = ext.isEmpty ? 'mp3' : ext;
      final target = File(p.join(musicDir.path, '$id.$safeExt'));

      try {
        await source.copy(target.path);
        if (!await _isPlayable(target.path)) {
          failed.add(name);
          await _removeQuietly(target);
          continue;
        }
        final meta = await compute(_readAudioMetaSync, target.path);
        var title = meta.title;
        var artist = meta.artist;
        var lyrics = meta.lyrics;

        final baseName = p.basenameWithoutExtension(path);
        if (title == null || title.isEmpty) {
          final parsed = PlaylistParser.parse(baseName);
          if (parsed.isNotEmpty) {
            title = parsed.first.title;
            artist ??= parsed.first.artist;
          } else {
            title = baseName;
          }
        }
        if (artist != null && artist.isEmpty) artist = null;
        if (lyrics != null && lyrics.isNotEmpty) {
          await saveLyrics(id, lyrics);
        }

        result.add(ImportedSong(
          id: id,
          title: title!.trim(),
          artist: artist?.trim(),
          localPath: target.path,
          lyrics: lyrics,
        ));
      } catch (_) {
        failed.add(name);
        await _removeQuietly(target);
      }
    }
    return ImportResult(songs: result, failed: failed);
  }

  Future<Directory> get _musicDir async {
    final dir = await getApplicationDocumentsDirectory();
    final musicDir = Directory(p.join(dir.path, 'music'));
    if (!await musicDir.exists()) await musicDir.create(recursive: true);
    return musicDir;
  }

  /// 写入歌词侧车文件（LRC 或纯文本）。
  Future<void> saveLyrics(String itemId, String text) async {
    final file = File(p.join((await _musicDir).path, '$itemId.lrc'));
    await file.writeAsString(text);
  }

  /// 读取歌词侧车文件；不存在返回 null。
  Future<String?> loadLyrics(String itemId) async {
    final file = File(p.join((await _musicDir).path, '$itemId.lrc'));
    if (!await file.exists()) return null;
    try {
      return await file.readAsString();
    } catch (_) {
      return null;
    }
  }

  /// 从本地选择 .lrc / .txt 歌词文件并保存为当前歌曲的侧车文件。
  Future<String?> pickAndSaveLyrics(String itemId) async {
    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['lrc', 'txt'],
    );
    if (picked.isEmpty) return null;
    String text;
    try {
      text = utf8.decode(await picked.first.readAsBytes(), allowMalformed: true);
    } catch (_) {
      return null;
    }
    await saveLyrics(itemId, text);
    return text;
  }

  /// 先加载并读出真实时长，再起播；读不出时长就视为无法解析。
  Future<void> _prepareAndPlay(String path) async {
    try {
      await _player
          .setSource(DeviceFileSource(path))
          .timeout(const Duration(seconds: 6));
      final d = await _player.getDuration().timeout(const Duration(seconds: 3));
      if (d == null || d <= Duration.zero) {
        throw const AudioPlaybackException('这首歌无法播放：格式不支持或文件已损坏');
      }
      duration.value = d;
      await _player.resume();
    } on AudioPlaybackException {
      rethrow;
    } catch (_) {
      throw const AudioPlaybackException('这首歌无法播放：格式不支持或文件已损坏');
    }
  }

  Future<void> play(String itemId, String path) async {
    if (currentItemId == itemId && isPlaying.value) {
      await _player.pause();
      return;
    }
    if (currentItemId == itemId) {
      await _player.resume();
      return;
    }
    await _player.stop();
    currentItemId = itemId;
    position.value = Duration.zero;
    duration.value = Duration.zero;
    isPlaying.value = false;
    try {
      await _prepareAndPlay(path);
      isPlaying.value = true;
      await _syncMediaNotification();
    } catch (_) {
      currentItemId = null;
      isPlaying.value = false;
      duration.value = Duration.zero;
      rethrow;
    }
  }

  /// 单曲循环：从 0 秒重新开始。
  Future<void> replay(String itemId, String path) async {
    await _player.stop();
    currentItemId = itemId;
    position.value = Duration.zero;
    duration.value = Duration.zero;
    isPlaying.value = false;
    try {
      await _prepareAndPlay(path);
      isPlaying.value = true;
      await _syncMediaNotification();
    } catch (_) {
      currentItemId = null;
      isPlaying.value = false;
      duration.value = Duration.zero;
      rethrow;
    }
  }

  Future<void> pause() async {
    await _player.pause();
  }

  Future<void> seek(Duration target) async {
    await _player.seek(target);
    position.value = target;
  }

  void setMode(int value) => mode.value = value;

  void cycleMode() => mode.value = (mode.value + 1) % PlayMode.labels.length;

  int nextIndex(int current, int length) {
    if (length <= 1) return current;
    if (mode.value == PlayMode.shuffle) {
      var next = current;
      while (next == current) {
        next = _random.nextInt(length);
      }
      return next;
    }
    return (current + 1) % length;
  }

  int previousIndex(int current, int length) {
    if (length <= 1) return current;
    if (mode.value == PlayMode.shuffle) return nextIndex(current, length);
    return (current - 1 + length) % length;
  }

  Future<void> stop() async {
    await _player.stop();
    currentItemId = null;
    position.value = Duration.zero;
    duration.value = Duration.zero;
    isPlaying.value = false;
  }

  void dispose() {
    _progressTimer?.cancel();
    _progressTimer = null;
    _player.dispose();
    isPlaying.dispose();
    position.dispose();
    duration.dispose();
    mode.dispose();
    completionTick.dispose();
    currentId.dispose();
  }
}
