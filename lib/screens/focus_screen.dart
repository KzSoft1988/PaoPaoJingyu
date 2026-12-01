import 'dart:async';

import 'package:flutter/material.dart';

import '../audio/white_noise_service.dart';
import '../core/constants.dart';
import '../widgets/cute_background.dart';
import '../widgets/static_character.dart';

/// 专注番茄钟：25 分钟专注 / 5 分钟短休息 / 15 分钟长休息，
/// 内置 7 种本地合成白噪音（雨声、小雨、雷雨天、暴雨、海浪、森林、咖啡馆），可边计时边播放。
class FocusScreen extends StatefulWidget {
  const FocusScreen({super.key});

  @override
  State<FocusScreen> createState() => _FocusScreenState();
}

class _FocusScreenState extends State<FocusScreen> {
  static const _durations = [25 * 60, 5 * 60, 15 * 60];
  static const _labels = ['专注', '短休息', '长休息'];

  final WhiteNoiseService _noise = WhiteNoiseService();
  Timer? _timer;
  int _mode = 0;
  int _remaining = _durations[0];
  bool _running = false;
  int _completed = 0;
  double _volume = 0.65;

  int get _total => _durations[_mode];

  @override
  void dispose() {
    _timer?.cancel();
    _noise.dispose();
    super.dispose();
  }

  void _switchMode(int mode) {
    _timer?.cancel();
    _noise.stop(); // 停止时白噪音一起停
    setState(() {
      _mode = mode;
      _remaining = _durations[mode];
      _running = false;
    });
  }

  void _toggleTimer() {
    if (_running) {
      _timer?.cancel();
      _noise.stop(); // 暂停番茄钟时同步停止白噪音
      setState(() => _running = false);
      return;
    }
    setState(() => _running = true);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_remaining <= 1) {
        _timer?.cancel();
        _noise.stop(); // 一轮结束同步停止白噪音
        final finishedFocus = _mode == 0;
        setState(() {
          _running = false;
          _remaining = 0;
          if (finishedFocus) _completed++;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(finishedFocus
                ? '完成一个番茄钟啦！小鲸鱼给你鼓掌～ 休息一下吧'
                : '休息结束，准备好下一个番茄钟了吗？'),
            duration: const Duration(seconds: 4),
          ),
        );
        // 专注结束自动切到短休息；休息结束切回专注。
        Future.delayed(const Duration(milliseconds: 600), () {
          if (mounted) _switchMode(finishedFocus ? 1 : 0);
        });
        return;
      }
      setState(() => _remaining--);
    });
  }

  void _reset() {
    _timer?.cancel();
    _noise.stop(); // 重置时同步停止白噪音
    setState(() {
      _running = false;
      _remaining = _total;
    });
  }

  Future<void> _toggleNoise(NoiseKind kind) async {
    try {
      await _noise.play(kind);
      if (mounted) setState(() {});
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('白噪音启动失败，请稍后重试')),
        );
      }
    }
  }

  String _fmt(int s) {
    final m = (s ~/ 60).toString().padLeft(2, '0');
    final sec = (s % 60).toString().padLeft(2, '0');
    return '$m:$sec';
  }

  @override
  Widget build(BuildContext context) {
    final progress = _total == 0 ? 0.0 : 1 - _remaining / _total;
    return CuteBackground(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 30),
        child: Column(
          children: [
            const Text(
              '和鲸鱼一起专注',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: AppColors.navy,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              '一次只做一件事，时间会给你答案',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 16),
            // 模式切换。
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.9),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.divider),
              ),
              child: Row(
                children: [
                  for (var i = 0; i < _labels.length; i++)
                    Expanded(
                      child: GestureDetector(
                        onTap: () => _switchMode(i),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            color: _mode == i ? AppColors.blue : Colors.transparent,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Text(
                            _labels[i],
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: _mode == i ? Colors.white : AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            // 倒计时圆盘。
            SizedBox(
              width: 228,
              height: 228,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  CircularProgressIndicator(
                    value: progress,
                    strokeWidth: 12,
                    backgroundColor: AppColors.divider,
                    valueColor: const AlwaysStoppedAnimation(AppColors.blue),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const StaticCharacter(
                        state: CharacterState.waiting,
                        size: 52,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _fmt(_remaining),
                        style: const TextStyle(
                          fontSize: 40,
                          fontWeight: FontWeight.bold,
                          color: AppColors.navy,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                      Text(
                        _running ? '专注中…' : (_remaining == _total ? '准备好就开始' : '已暂停'),
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  icon: const Icon(Icons.restart_alt, size: 28),
                  color: AppColors.textSecondary,
                  tooltip: '重置',
                  onPressed: _reset,
                ),
                const SizedBox(width: 22),
                Container(
                  decoration: BoxDecoration(
                    color: AppColors.blue,
                    shape: BoxShape.circle,
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x554E90D6),
                        blurRadius: 14,
                        offset: Offset(0, 5),
                      ),
                    ],
                  ),
                  child: IconButton(
                    padding: const EdgeInsets.all(18),
                    icon: Icon(
                      _running ? Icons.pause : Icons.play_arrow,
                      color: Colors.white,
                      size: 34,
                    ),
                    onPressed: _toggleTimer,
                  ),
                ),
                const SizedBox(width: 22),
                SizedBox(
                  width: 48,
                  child: Column(
                    children: [
                      const Icon(Icons.check_circle_outline,
                          size: 22, color: AppColors.mint),
                      Text('$_completed',
                          style: const TextStyle(
                              fontSize: 15, fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 28),
            // 白噪音区。
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.85),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: AppColors.divider),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.graphic_eq, size: 18, color: AppColors.blue),
                      SizedBox(width: 6),
                      Text(
                        '白噪音',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: AppColors.navy,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  GridView.count(
                    crossAxisCount: 3,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    childAspectRatio: 2.35,
                    children: [
                      for (final kind in NoiseKind.values)
                        _noiseChip(kind),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      const Icon(Icons.volume_down,
                          size: 18, color: AppColors.textSecondary),
                      Expanded(
                        child: Slider(
                          value: _volume,
                          min: 0.1,
                          max: 1,
                          onChanged: (v) async {
                            setState(() => _volume = v);
                            await _noise.setVolume(v);
                          },
                          activeColor: AppColors.blue,
                          inactiveColor: AppColors.divider,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              '完成一个番茄钟后会自动进入休息，再点开始即可继续',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }

  Widget _noiseChip(NoiseKind kind) {
    final active = _noise.isPlaying(kind);
    return GestureDetector(
      onTap: () => _toggleNoise(kind),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
        decoration: BoxDecoration(
          color: active ? AppColors.blue : Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: active ? AppColors.blue : AppColors.divider,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(kind.emoji, style: const TextStyle(fontSize: 14)),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                kind.label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  color: active ? Colors.white : AppColors.navy,
                  fontWeight: active ? FontWeight.bold : FontWeight.normal,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
