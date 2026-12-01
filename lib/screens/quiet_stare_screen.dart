import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/constants.dart';
import '../widgets/cute_background.dart';
import '../widgets/static_character.dart';

/// 一起发呆：60 秒，只有鲸鱼和水波。不记录、不打卡、不要求做任何事。
class QuietStareScreen extends StatefulWidget {
  const QuietStareScreen({super.key});

  @override
  State<QuietStareScreen> createState() => _QuietStareScreenState();
}

class _QuietStareScreenState extends State<QuietStareScreen>
    with SingleTickerProviderStateMixin {
  static const _duration = Duration(seconds: 60);

  late final AnimationController _controller;
  bool _running = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: _duration);
    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        setState(() => _running = false);
        _controller.reset();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('刚刚那 60 秒，是你留给自己的'),
              duration: Duration(seconds: 4),
            ),
          );
        }
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _toggle() {
    HapticFeedback.selectionClick();
    if (_running) {
      _controller.stop();
      _controller.reset();
      setState(() => _running = false);
      return;
    }
    setState(() => _running = true);
    _controller.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final remaining = _running
        ? (_duration.inSeconds - (_controller.value * _duration.inSeconds).round())
            .clamp(0, _duration.inSeconds)
        : _duration.inSeconds;

    return Scaffold(
      appBar: AppBar(
        title: const Text('一起发呆'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: CuteBackground(
        withBubbles: false,
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.86),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.divider),
                  ),
                  child: const Text(
                    '什么都不用做，和鲸鱼一起待 60 秒就好。',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ),
              Expanded(
                child: AnimatedBuilder(
                  animation: _controller,
                  builder: (context, _) {
                    return Center(
                      child: SizedBox(
                        width: 290,
                        height: 290,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            // 静态水波纹：只用透明度缓慢变化，不移动鲸鱼。
                            Opacity(
                              opacity: _running ? 0.28 : 0.15,
                              child: Container(
                                width: 270,
                                height: 270,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: AppColors.sky.withOpacity(0.55),
                                    width: 1.5,
                                  ),
                                ),
                              ),
                            ),
                            Opacity(
                              opacity: _running ? 0.18 : 0.10,
                              child: Container(
                                width: 218,
                                height: 218,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: AppColors.mint.withOpacity(0.28),
                                ),
                              ),
                            ),
                            CircularProgressIndicator(
                              value: _running ? _controller.value : 1,
                              strokeWidth: 4,
                              backgroundColor: AppColors.divider,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                AppColors.blue.withOpacity(_running ? 0.75 : 0.25),
                              ),
                            ),
                            const StaticCharacter(
                              state: CharacterState.idle,
                              size: 158,
                            ),
                            Positioned(
                              bottom: 6,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 5),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.88),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Text(
                                  _running ? '$remaining 秒' : '准备好了吗',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  24,
                  6,
                  24,
                  18 + MediaQuery.viewPaddingOf(context).bottom,
                ),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _toggle,
                    icon: Icon(_running ? Icons.stop_rounded : Icons.play_arrow_rounded),
                    label: Text(_running ? '提前结束' : '开始发呆'),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.blue,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
