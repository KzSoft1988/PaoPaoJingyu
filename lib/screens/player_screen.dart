import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import '../audio/local_audio_service.dart';
import '../core/constants.dart';
import '../data/models/playlist_item.dart';
import '../widgets/cute_background.dart';
import '../widgets/static_character.dart';
import '../widgets/lyrics_view.dart';

/// 独立全屏播放页：平滑跳舞角色 + 歌词 + 可拖动进度条 + 播放模式 + 上下曲。
class PlayerScreen extends StatefulWidget {
  final List<PlaylistItem> songs;
  final int initialIndex;
  final LocalAudioService audio;

  const PlayerScreen({
    super.key,
    required this.songs,
    required this.initialIndex,
    required this.audio,
  });

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  late int _index;
  bool _dragging = false;
  double _dragValue = 0;
  String? _lyrics;
  bool _loadingLyrics = true;

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex.clamp(0, widget.songs.length - 1);
    widget.audio.completionTick.addListener(_onCompleted);
    // 同步播放队列给系统媒体通知卡片（上一首/下一首据此切歌）。
    widget.audio.setQueue([
      for (final s in widget.songs)
        if (s.localPath != null)
          QueueItem(
            id: s.id,
            title: s.title,
            artist: s.artist,
            path: s.localPath!,
          ),
    ]);
    // 通知卡片切歌（或自动连播）后，播放页跟随当前曲目。
    widget.audio.currentId.addListener(_onCurrentIdChanged);
    // Android 13+ 需要通知权限才能显示媒体卡片。
    Permission.notification.request();
    _playCurrent();
    _loadLyrics();
  }

  @override
  void dispose() {
    widget.audio.completionTick.removeListener(_onCompleted);
    widget.audio.currentId.removeListener(_onCurrentIdChanged);
    super.dispose();
  }

  /// 当前曲目变化（含媒体通知切歌）→ 播放页跟随高亮与歌词。
  void _onCurrentIdChanged() {
    if (!mounted) return;
    final id = widget.audio.currentId.value;
    if (id == null) return;
    final i = widget.songs.indexWhere((e) => e.id == id);
    if (i < 0 || i == _index) return;
    setState(() => _index = i);
    _loadLyrics();
  }

  Future<void> _onCompleted() async {
    if (!mounted || widget.songs.isEmpty) return;
    if (widget.audio.mode.value == PlayMode.single) {
      final song = widget.songs[_index];
      if (song.localPath != null) {
        try {
          await widget.audio.replay(song.id, song.localPath!);
        } catch (e) {
          _showPlayError(e);
        }
      }
      return;
    }
    final next = widget.audio.nextIndex(_index, widget.songs.length);
    setState(() => _index = next);
    await _playCurrent();
    _loadLyrics();
  }

  void _showPlayError(Object error) {
    if (!mounted) return;
    final msg = error is AudioPlaybackException
        ? error.message
        : '播放失败，文件可能已被移动或格式不支持';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$msg，可删除后重新导入'), duration: const Duration(seconds: 4)),
    );
  }

  Future<void> _loadLyrics() async {
    if (!mounted) return;
    setState(() => _loadingLyrics = true);
    final song = widget.songs[_index];
    final raw = song.localPath == null
        ? null
        : await widget.audio.loadLyrics(song.id);
    if (!mounted) return;
    setState(() {
      _lyrics = raw;
      _loadingLyrics = false;
    });
  }

  Future<void> _importLyrics() async {
    final song = widget.songs[_index];
    if (song.localPath == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('请先给这首歌关联本地音乐文件')),
        );
      }
      return;
    }
    final raw = await widget.audio.pickAndSaveLyrics(song.id);
    if (raw == null) return;
    if (mounted) {
      setState(() => _lyrics = raw);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('歌词已导入')),
      );
    }
  }

  Future<void> _playCurrent() async {
    final song = widget.songs[_index];
    final path = song.localPath;
    if (path == null) return;
    // 点已播放的卡片进入本页时，play() 会把它当成「再点一次」而暂停。
    // 这里只在新曲目时才起播；同一首歌保持现有播放状态不动。
    if (widget.audio.currentItemId == song.id) return;
    try {
      await widget.audio.play(song.id, path);
    } catch (e) {
      _showPlayError(e);
    }
  }

  Future<void> _switchTo(int next) async {
    setState(() => _index = next);
    final song = widget.songs[_index];
    // 强制从头播放新曲目。
    widget.audio.currentItemId = null;
    await _playCurrent();
    await _loadLyrics();
  }

  String _fmt(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final song = widget.songs[_index];
    final hasLyrics = _lyrics != null && _lyrics!.trim().isNotEmpty;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text('正在播放'),
        actions: [
          ValueListenableBuilder<int>(
            valueListenable: widget.audio.mode,
            builder: (_, mode, __) => TextButton(
              onPressed: () => widget.audio.cycleMode(),
              child: Text(
                PlayMode.labels[mode],
                style: const TextStyle(fontSize: 12, color: AppColors.blue),
              ),
            ),
          ),
        ],
      ),
      body: CuteBackground(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            24,
            16,
            24,
            40 + MediaQuery.viewPaddingOf(context).bottom,
          ),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.75),
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(color: AppColors.divider),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x1A4E90D6),
                      blurRadius: 20,
                      offset: Offset(0, 8),
                    ),
                  ],
                ),
                // 静态高清立绘：播放页固定使用挥手姿势，不做逐帧动画。
                child: const StaticCharacter(
                  size: 190,
                  assetPath: 'assets/images/dance_0.png',
                ),
              ),
              const SizedBox(height: 18),
              Text(
                song.title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.bold,
                  color: AppColors.navy,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                song.artist ?? '未知歌手',
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 18),
              // 歌词区
              _loadingLyrics
                  ? const SizedBox(
                      height: 168,
                      child: Center(
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  : LyricsView(
                      raw: _lyrics ?? '',
                      position: widget.audio.position,
                      hasLyrics: hasLyrics,
                    ),
              const SizedBox(height: 6),
              TextButton.icon(
                onPressed: _importLyrics,
                icon: const Icon(Icons.add_reaction_outlined, size: 16),
                label: Text(
                  hasLyrics ? '更换歌词文件' : '导入 .lrc 歌词',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
              const SizedBox(height: 12),
              AnimatedBuilder(
                animation: Listenable.merge([
                  widget.audio.position,
                  widget.audio.duration,
                ]),
                builder: (context, _) {
                  final maxMs = widget.audio.duration.value.inMilliseconds.toDouble();
                  final safeMax = maxMs <= 0 ? 1.0 : maxMs;
                  final posMs = _dragging
                      ? _dragValue
                      : widget.audio.position.value.inMilliseconds.toDouble();
                  return Column(
                    children: [
                      Slider(
                        value: posMs.clamp(0.0, safeMax),
                        max: safeMax,
                        activeColor: AppColors.blue,
                        inactiveColor: AppColors.divider,
                        onChanged: (v) {
                          setState(() {
                            _dragging = true;
                            _dragValue = v;
                          });
                        },
                        onChangeEnd: (v) {
                          setState(() => _dragging = false);
                          widget.audio.seek(Duration(milliseconds: v.round()));
                        },
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              _fmt(Duration(milliseconds: posMs.round())),
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            Text(
                              _fmt(widget.audio.duration.value),
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  IconButton(
                    icon: const Icon(Icons.skip_previous, size: 34),
                    color: AppColors.blue,
                    onPressed: () => _switchTo(
                      widget.audio.previousIndex(_index, widget.songs.length),
                    ),
                  ),
                  ValueListenableBuilder<bool>(
                    valueListenable: widget.audio.isPlaying,
                    builder: (_, playing, __) => Container(
                      decoration: BoxDecoration(
                        color: AppColors.blue,
                        shape: BoxShape.circle,
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x554E90D6),
                            blurRadius: 12,
                            offset: Offset(0, 4),
                          ),
                        ],
                      ),
                      child: IconButton(
                        padding: const EdgeInsets.all(16),
                        icon: Icon(
                          playing ? Icons.pause : Icons.play_arrow,
                          color: Colors.white,
                          size: 30,
                        ),
                        onPressed: () async {
                          if (playing) {
                            await widget.audio.pause();
                          } else {
                            await _playCurrent();
                          }
                        },
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.skip_next, size: 34),
                    color: AppColors.blue,
                    onPressed: () => _switchTo(
                      widget.audio.nextIndex(_index, widget.songs.length),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                '${_index + 1} / ${widget.songs.length} · 拖动进度条可跳转',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
