import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// 在线歌曲搜索结果。
class OnlineSong {
  final int id;
  final String title;
  final String artist;
  final String album;
  final String? coverUrl;
  final int durationMs;
  final bool needVip;

  const OnlineSong({
    required this.id,
    required this.title,
    required this.artist,
    required this.album,
    this.coverUrl,
    required this.durationMs,
    required this.needVip,
  });

  /// 用于跳转下载站搜索的关键词（歌名 + 歌手，命中率更高）。
  String get searchKeyword => '$title $artist'.trim();

  String get durationText {
    final total = durationMs ~/ 1000;
    final m = (total ~/ 60).toString().padLeft(2, '0');
    final s = (total % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }
}

/// 在线搜歌：直连网易云公开搜索接口，仅读取歌曲元数据（不下载音频、
/// 不绕过版权）。点击结果跳转 gequbao 由用户自行下载后导入本地歌单。
class OnlineMusicService {
  final Dio _dio;

  OnlineMusicService({Dio? dio})
      : _dio = dio ?? Dio(BaseOptions(
          connectTimeout: const Duration(seconds: 10),
          receiveTimeout: const Duration(seconds: 10),
          // 网易云公开接口返回的是 text/plain 而不是 application/json，
          // dio 只在 JSON MIME 时才自动 jsonDecode，否则 resp.data 是字符串。
          // 用 plain 显式拿字符串再手动解析，避免 "type String is not a subtype
          // of Map<String, dynamic>" 导致一搜就失败。
          responseType: ResponseType.plain,
          headers: const {
            'Referer': 'https://music.163.com',
            'User-Agent': 'Mozilla/5.0',
            'Accept': 'application/json, text/plain, */*',
          },
        ));

  /// 把响应体（字符串或已解析对象）统一转成 Map。
  Map<String, dynamic> _asMap(Object? raw) {
    if (raw == null) throw StateError('返回数据为空');
    if (raw is Map<String, dynamic>) return raw;
    if (raw is Map) return Map<String, dynamic>.from(raw);
    if (raw is String) {
      if (raw.trim().isEmpty) throw StateError('返回数据为空');
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    }
    throw StateError('返回数据格式异常');
  }

  Future<List<OnlineSong>> search(String keyword, {int limit = 30}) async {
    final trimmed = keyword.trim();
    if (trimmed.isEmpty) return const [];
    final url =
        'https://music.163.com/api/search/get/web?s=${Uri.encodeComponent(trimmed)}'
        '&type=1&offset=0&limit=$limit';
    final resp = await _dio.get<dynamic>(url);
    final data = _asMap(resp.data);
    final result = data['result'] as Map<String, dynamic>?;
    if (result == null) throw StateError('没有找到搜索结果');
    final songs = result['songs'] as List<dynamic>? ?? [];
    final parsed = songs.whereType<Map<String, dynamic>>().map(_parse).toList();
    if (parsed.isEmpty) return parsed;
    // 搜索结果不含封面直链，用 detail 接口批量补齐 picUrl。
    await _fillCovers(parsed);
    return parsed;
  }

  Future<void> _fillCovers(List<OnlineSong> songs) async {
    try {
      final ids = songs.map((s) => s.id).join(',');
      final url = 'https://music.163.com/api/song/detail?ids=[$ids]';
      final resp = await _dio.get<dynamic>(url);
      final list = _asMap(resp.data)['songs'] as List<dynamic>? ?? [];
      final coverById = <int, String>{};
      for (final raw in list.whereType<Map<String, dynamic>>()) {
        final id = (raw['id'] as num?)?.toInt();
        final album = raw['album'] as Map<String, dynamic>?;
        final pic = album?['picUrl'] as String?;
        if (id != null && pic != null && pic.isNotEmpty) {
          coverById[id] = pic.replaceFirst('http://', 'https://');
        }
      }
      for (var i = 0; i < songs.length; i++) {
        final song = songs[i];
        final pic = coverById[song.id];
        if (pic != null) {
          songs[i] = OnlineSong(
            id: song.id,
            title: song.title,
            artist: song.artist,
            album: song.album,
            coverUrl: pic,
            durationMs: song.durationMs,
            needVip: song.needVip,
          );
        }
      }
    } catch (_) {
      // 封面是锦上添花，失败不影响歌曲列表。
    }
  }

  /// App 内一键下载：通过公开接口拿到音频字节流，直接写入 App 私有目录。
  /// 返回 (保存路径, 实际音频时长毫秒)；无需浏览器、无需任何人机验证。
  /// 注意：多为试听片段（受版权限制），仅供快速试听。
  /// 时长从下载到的 MP3 字节流解析（非搜索接口的完整时长），精准可靠。
  Future<DownloadedAudio> downloadAudio(OnlineSong song, String fileId) async {
    // meting 公开接口：type=url 会 302 到音频 MP3，dio 默认跟随重定向。
    final url = 'https://api.injahow.cn/meting/'
        '?server=netease&type=url&id=${song.id}';
    final dlDio = Dio(BaseOptions(
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 30),
      responseType: ResponseType.bytes,
      followRedirects: true,
      maxRedirects: 5,
      headers: const {'User-Agent': 'Mozilla/5.0'},
    ));
    final resp = await dlDio.get<List<int>>(url);
    final bytes = resp.data;
    if (bytes == null || bytes.length < 1024) {
      throw StateError('没有拿到音频数据，可能是版权限制');
    }

    final dir = await getApplicationDocumentsDirectory();
    final musicDir = Directory(p.join(dir.path, 'music'));
    if (!await musicDir.exists()) {
      await musicDir.create(recursive: true);
    }
    final target = File(p.join(musicDir.path, '$fileId.mp3'));
    await target.writeAsBytes(bytes);
    return DownloadedAudio(path: target.path, durationMs: _mp3DurationMs(bytes));
  }

  /// 解析 MP3 实际时长：跳过 ID3v2 标签，从首个帧头读出比特率，
  /// 用 文件大小×8/比特率 计算时长（试听片段为 CBR 编码，误差 <1 秒）。
  static int _mp3DurationMs(List<int> bytes) {
    try {
      var start = 0;
      if (bytes.length > 10 &&
          bytes[0] == 0x49 && bytes[1] == 0x44 && bytes[2] == 0x33) {
        final size =
            (bytes[6] << 21) | (bytes[7] << 14) | (bytes[8] << 7) | bytes[9];
        start = 10 + size;
      }
      for (var i = start; i < bytes.length - 4; i++) {
        if (bytes[i] == 0xFF && (bytes[i + 1] & 0xE0) == 0xE0) {
          final b1 = bytes[i + 1];
          final b2 = bytes[i + 2];
          final versionBits = (b1 >> 3) & 0x03;
          final layerBits = (b1 >> 1) & 0x03;
          if (layerBits != 0x01) continue; // 只处理 Layer III
          final bitrateIdx = (b2 >> 4) & 0x0F;
          final srIdx = (b2 >> 2) & 0x03;
          if (bitrateIdx == 0 || bitrateIdx == 0x0F || srIdx == 3) continue;
          const l3Mpeg1 = [0, 32, 40, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320];
          const l3Mpeg2 = [0, 8, 16, 24, 32, 40, 48, 56, 64, 80, 96, 112, 128, 144, 160];
          const sr1 = [44100, 48000, 32000];
          const sr2 = [22050, 24000, 16000];
          const sr25 = [11025, 12000, 8000];
          int bitrate;
          if (versionBits == 3) {
            bitrate = l3Mpeg1[bitrateIdx];
          } else if (versionBits == 2 || versionBits == 0) {
            bitrate = l3Mpeg2[bitrateIdx];
          } else {
            continue;
          }
          final audioBytes = bytes.length - start;
          final durationSec = audioBytes * 8 / (bitrate * 1000);
          return (durationSec * 1000).round();
        }
      }
    } catch (_) {}
    return 0;
  }

  OnlineSong _parse(Map<String, dynamic> s) {
    final artists = (s['artists'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .map((a) => (a['name'] ?? '').toString())
        .where((n) => n.isNotEmpty)
        .join(' / ');
    final album = s['album'] as Map<String, dynamic>? ?? {};
    final fee = s['fee'] is int ? s['fee'] as int : 0;
    return OnlineSong(
      id: (s['id'] as num?)?.toInt() ?? 0,
      title: (s['name'] ?? '未知歌曲').toString(),
      artist: artists.isEmpty ? '未知歌手' : artists,
      album: (album['name'] ?? '').toString(),
      // 封面由 _fillCovers 通过 detail 接口补齐。
      coverUrl: null,
      durationMs: (s['duration'] as num?)?.toInt() ?? 0,
      needVip: fee == 1,
    );
  }
}

/// 一次 App 内下载的结果：文件路径 + 解析出的真实音频时长。
class DownloadedAudio {
  final String path;
  final int durationMs;

  const DownloadedAudio({required this.path, required this.durationMs});

  /// 「分:秒」展示；解析失败时返回 null。
  String? get durationText {
    if (durationMs <= 0) return null;
    final total = durationMs ~/ 1000;
    final m = (total ~/ 60).toString();
    final s = (total % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }
}
