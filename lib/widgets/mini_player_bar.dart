import 'package:flutter/material.dart';
import '../audio/local_audio_service.dart';
import '../core/constants.dart';
import '../data/models/playlist_item.dart';
import '../screens/player_screen.dart';

/// 汽水音乐式顶部迷你播放条：
/// 只要在放歌就悬浮在页面顶部，歌名 + 上一首 / 播放暂停 / 下一首，
/// 点卡片进全屏播放页。不依赖系统通知权限，App 内任何页面都能看到。
class MiniPlayerBar extends StatelessWidget {
  const MiniPlayerBar({super.key});

  @override
  Widget build(BuildContext context) {
    final audio = LocalAudioService.shared;
    return ValueListenableBuilder<String?>(
      valueListenable: audio.currentId,
      builder: (context, currentId, _) {
        final visible = currentId != null;
        return AnimatedSlide(
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
          offset: visible ? Offset.zero : const Offset(0, -1.6),
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 260),
            opacity: visible ? 1 : 0,
            child: IgnorePointer(
              ignoring: !visible,
              child: ValueListenableBuilder<String?>(
                valueListenable: audio.currentId,
                builder: (context, id, __) {
                  // 从队列里找当前曲目信息。
                  QueueItem? item;
                  for (final q in audio.queue) {
                    if (q.id == id) {
                      item = q;
                      break;
                    }
                  }
                  final title = item?.title ?? '正在播放';
                  final artist = item?.artist;
                  return Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(22),
                      onTap: () => _openPlayer(context),
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.94),
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(color: AppColors.divider),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x2E4E90D6),
                              blurRadius: 14,
                              offset: Offset(0, 5),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            // 小鲸鱼装饰圆标。
                            Container(
                              width: 34,
                              height: 34,
                              decoration: const BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [Color(0xFF9CD4FF), Color(0xFF4E90D6)],
                                ),
                                shape: BoxShape.circle,
                              ),
                              alignment: Alignment.center,
                              child: const Text('🐳', style: TextStyle(fontSize: 18)),
                            ),
                            const SizedBox(width: 10),
                            // 歌名 + 歌手（溢出省略）。
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.navy,
                                    ),
                                  ),
                                  if (artist != null && artist.isNotEmpty)
                                    Text(
                                      artist,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 6),
                            _ctrl(
                              icon: Icons.skip_previous_rounded,
                              onTap: () => audio.handleRemoteAction('prev'),
                            ),
                            ValueListenableBuilder<bool>(
                              valueListenable: audio.isPlaying,
                              builder: (_, playing, __) => _ctrl(
                                icon: playing
                                    ? Icons.pause_rounded
                                    : Icons.play_arrow_rounded,
                                big: true,
                                onTap: () => audio.handleRemoteAction('toggle'),
                              ),
                            ),
                            _ctrl(
                              icon: Icons.skip_next_rounded,
                              onTap: () => audio.handleRemoteAction('next'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _ctrl({
    required IconData icon,
    required VoidCallback onTap,
    bool big = false,
  }) {
    final size = big ? 40.0 : 34.0;
    return InkWell(
      customBorder: const CircleBorder(),
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: big ? AppColors.blue : Colors.transparent,
          shape: BoxShape.circle,
        ),
        alignment: Alignment.center,
        child: Icon(
          icon,
          size: big ? 24 : 22,
          color: big ? Colors.white : AppColors.blue,
        ),
      ),
    );
  }

  /// 点卡片打开全屏播放页：用当前队列构造曲目列表，定位到正在播的那首。
  void _openPlayer(BuildContext context) {
    final audio = LocalAudioService.shared;
    final queue = audio.queue;
    if (queue.isEmpty || !context.mounted) return;
    var index = queue.indexWhere((q) => q.id == audio.currentItemId);
    if (index < 0) index = 0;
    final songs = [
      for (final q in queue)
        PlaylistItem(
          id: q.id,
          title: q.title,
          artist: q.artist,
          mood: '随便听听',
          localPath: q.path,
          createdAt: DateTime.now(),
        ),
    ];
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PlayerScreen(
          songs: songs,
          initialIndex: index,
          audio: audio,
        ),
      ),
    );
  }
}
