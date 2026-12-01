import 'package:flutter/material.dart';
import '../audio/local_audio_service.dart';
import '../core/constants.dart';
import '../widgets/cute_background.dart';
import '../widgets/mini_player_bar.dart';
import '../notifications/notification_service.dart';
import 'memo_screen.dart';
import 'playlist_screen.dart';
import 'novel_shelf_screen.dart';
import 'focus_screen.dart';
import 'tarot_screen.dart';
import 'settings_screen.dart';
import 'relax_hub_screen.dart';

class HomeScreen extends StatefulWidget {
  final VoidCallback onLock;
  const HomeScreen({super.key, required this.onLock});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _index = 0;
  final _pages = const [
    MemoScreen(),
    PlaylistScreen(),
    FocusScreen(),
    TarotScreen(),
    NovelShelfScreen(),
    SettingsScreen(),
  ];

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  @override
  void dispose() {
    super.dispose();
  }

  Future<void> _bootstrap() async {
    await NotificationService().initialize();
  }

  Widget _navItem(int index, IconData icon, IconData selectedIcon, String label) {
    final selected = _index == index;
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _index = index),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              width: 48,
              height: 32,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selected ? const Color(0xFFE6F3FF) : Colors.transparent,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(
                selected ? selectedIcon : icon,
                size: 22,
                color: selected ? AppColors.blue : const Color(0xFF9AAEC0),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                color: selected ? AppColors.navy : const Color(0xFF9AAEC0),
              ),
            ),
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              margin: const EdgeInsets.only(top: 3),
              width: selected ? 5 : 0,
              height: selected ? 5 : 0,
              decoration: const BoxDecoration(
                color: AppColors.sky,
                shape: BoxShape.circle,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('泡泡鲸鱼',
            style: TextStyle(fontSize: 18)),
        actions: [
          IconButton(
            icon: const Icon(Icons.self_improvement),
            tooltip: '放松小屋',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => const RelaxHubScreen(),
              ),
            ),
          ),
        ],
      ),
      body: CuteBackground(
        withBubbles: false,
        child: ValueListenableBuilder<String?>(
          valueListenable: LocalAudioService.shared.currentId,
          builder: (context, currentId, _) {
            final hasMiniBar = currentId != null;
            return Stack(
              children: [
                // 顶部迷你播放条出现时，把页面内容整体下移，留出足够间距不遮挡。
                AnimatedPadding(
                  duration: const Duration(milliseconds: 260),
                  curve: Curves.easeOutCubic,
                  padding: EdgeInsets.only(top: hasMiniBar ? 78 : 0),
                  child: IndexedStack(index: _index, children: _pages),
                ),
                // 汽水音乐式顶部迷你播放条：只要在放歌就悬浮显示，可控制上一首/暂停/下一首。
                Positioned(
                  top: 10,
                  left: 16,
                  right: 16,
                  child: const MiniPlayerBar(),
                ),
              ],
            );
          },
        ),
      ),
      // 用底部内边距避开系统手势条 / 三键导航栏，避免重叠误触。
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.97),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          boxShadow: const [
            BoxShadow(color: Color(0x144E90D6), blurRadius: 14, offset: Offset(0, -3)),
          ],
        ),
        padding: EdgeInsets.only(
          top: 8,
          bottom: 10 + MediaQuery.viewPaddingOf(context).bottom,
        ),
        child: Row(
          children: [
            _navItem(0, Icons.notes_outlined, Icons.notes, '备忘'),
            _navItem(1, Icons.music_note_outlined, Icons.music_note, '歌单'),
            _navItem(2, Icons.timer_outlined, Icons.timer, '专注'),
            _navItem(3, Icons.auto_awesome_outlined, Icons.auto_awesome, '塔罗'),
            _navItem(4, Icons.auto_stories_outlined, Icons.auto_stories, '小说'),
            _navItem(5, Icons.settings_outlined, Icons.settings, '设置'),
          ],
        ),
      ),
      floatingActionButton: _index == 5
          ? FloatingActionButton(
              backgroundColor: AppColors.blue,
              onPressed: widget.onLock,
              tooltip: '立即锁定',
              child: const Icon(Icons.lock_outline),
            )
          : null,
    );
  }
}
