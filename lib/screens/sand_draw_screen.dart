import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/constants.dart';
import '../widgets/cute_background.dart';

/// 一粒沙：位置可推动，带下落物理（倒沙时从高处落下堆积）
class _Grain {
  double x;
  double y;
  double vy;
  final double targetY;
  final double r;
  final int ci;
  final bool big;
  bool settled;

  _Grain({
    required this.x,
    required this.y,
    required this.targetY,
    required this.r,
    required this.ci,
    required this.big,
  })  : vy = 0,
        settled = false;
}

/// 沙画：从沙罐倒沙到沙盘，堆成有明暗的沙丘；切换「推沙」后能推动已有的沙。
/// 支持换沙色、撤销、清空。不留痕、不保存。
class SandDrawScreen extends StatefulWidget {
  const SandDrawScreen({super.key});

  @override
  State<SandDrawScreen> createState() => _SandDrawScreenState();
}

class _SandDrawScreenState extends State<SandDrawScreen>
    with SingleTickerProviderStateMixin {
  static const _baseColors = <Color>[
    Color(0xFFE8C9A0), // 沙金
    Color(0xFFF2E3CC), // 暖白
    Color(0xFFF3C3D0), // 樱粉
    Color(0xFFBFE3D2), // 薄荷
    Color(0xFFBBD8F2), // 天蓝
    Color(0xFFDCCBF0), // 薰衣草
  ];
  static const _maxGrains = 7000;

  final _rand = math.Random();
  final List<_Grain> _grains = [];
  final List<_Grain> _falling = [];
  late final List<Color> _variants;
  late final AnimationController _physics;

  int _colorIndex = 0;
  int _mode = 0; // 0=倒沙 1=推沙
  Offset? _last;
  Size _size = Size.zero;

  @override
  void initState() {
    super.initState();
    _variants = <Color>[];
    for (final c in _baseColors) {
      _variants.add(Color.lerp(c, const Color(0xFF8A6A45), 0.34)!);
      _variants.add(c);
      _variants.add(Color.lerp(c, Colors.white, 0.42)!);
    }
    // 物理时钟：只在有沙粒下落时运转，落地后自动停止，不空转耗电
    _physics = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 600));
    _physics.addListener(_stepPhysics);
    _physics.addStatusListener((status) {
      if (status == AnimationStatus.completed && _falling.isNotEmpty) {
        _physics.forward(from: 0);
      }
    });
  }

  @override
  void dispose() {
    _physics.removeListener(_stepPhysics);
    _physics.dispose();
    super.dispose();
  }

  void _stepPhysics() {
    for (final g in _falling) {
      g.vy += 0.9;
      g.y += g.vy;
      if (g.y >= g.targetY) {
        g.y = g.targetY;
        g.vy = 0;
        g.settled = true;
      }
    }
    _falling.removeWhere((g) => g.settled);
    setState(() {});
    // 全部落地后停时钟，避免空转
    if (_falling.isEmpty && _physics.isAnimating) _physics.stop();
  }

  /// 在 (x, y) 处倒下一把沙：从上方落下，堆成小丘（中间高、边缘低）
  void _pour(double x, double y, int count) {
    HapticFeedback.lightImpact();
    final base = _colorIndex * 3;
    for (var i = 0; i < count; i++) {
      // 落点在中心附近收拢，堆成丘
      final spread =
          (_rand.nextDouble() + _rand.nextDouble() + _rand.nextDouble() - 1.5) * 34;
      final lx = (x + spread).clamp(4.0, (_size.width - 4).clamp(4.0, double.infinity));
      final layerY = y - spread.abs() * 0.35; // 中间堆高
      final ty = layerY.clamp(4.0, (_size.height - 4).clamp(4.0, double.infinity));
      final startY = ty - 40 - _rand.nextDouble() * 46;
      final bright = _rand.nextDouble();
      final g = _Grain(
        x: lx,
        y: startY,
        targetY: ty,
        r: 1.1 + _rand.nextDouble() * 1.7,
        ci: base + (bright > 0.4 ? 2 : bright > 0.2 ? 1 : 0),
        big: _rand.nextDouble() > 0.75,
      );
      _grains.add(g);
      _falling.add(g);
    }
    // 上限保护：移除最早落地的
    while (_grains.length > _maxGrains) {
      final idx = _grains.indexWhere((g) => g.settled && !_falling.contains(g));
      if (idx < 0) break;
      _grains.removeAt(idx);
    }
    // 启动/续接物理时钟
    if (_physics.isCompleted || !_physics.isAnimating) {
      _physics.forward(from: 0);
    }
    setState(() {});
  }

  /// 推沙：把手指周围的沙粒沿移动方向推开
  void _push(Offset pos, Offset delta) {
    const radius = 30.0;
    for (final g in _grains) {
      if (!g.settled) continue;
      final d = math.sqrt((g.x - pos.dx) * (g.x - pos.dx) +
          (g.y - pos.dy) * (g.y - pos.dy));
      if (d < radius) {
        final force = (1 - d / radius) * 0.9;
        g.x = (g.x + delta.dx * force).clamp(2.0, _size.width - 2);
        g.y = (g.y + delta.dy * force).clamp(2.0, _size.height - 2);
      }
    }
  }

  void _undo() {
    if (_grains.isEmpty) return;
    HapticFeedback.lightImpact();
    setState(() {
      final n = math.min(24, _grains.length);
      final removed = _grains.skip(_grains.length - n).toList();
      _grains.removeRange(_grains.length - n, _grains.length);
      _falling.removeWhere((g) => removed.contains(g));
    });
  }

  void _clear() {
    HapticFeedback.lightImpact();
    setState(() {
      _grains.clear();
      _falling.clear();
      _last = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('沙画解压'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_sweep_outlined),
            tooltip: '清空沙盘',
            onPressed: _clear,
          ),
        ],
      ),
      body: CuteBackground(
        withBubbles: false,
        child: Column(
          children: [
            // 引导
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 2),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.92),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.divider),
                ),
                child: const Row(
                  children: [
                    Text('🏖️', style: TextStyle(fontSize: 20)),
                    SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        '点沙罐倒沙，切到「推沙」就能抹平、推动沙子',
                        style: TextStyle(fontSize: 12, color: AppColors.navy),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // 模式 + 沙色
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: Row(
                children: [
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.9),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.divider),
                    ),
                    child: Row(
                      children: [
                        _modeBtn(0, Icons.download, '倒沙'),
                        _modeBtn(1, Icons.back_hand_outlined, '推沙'),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SizedBox(
                      height: 34,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _baseColors.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 6),
                        itemBuilder: (context, i) => GestureDetector(
                          onTap: () => setState(() => _colorIndex = i),
                          child: Container(
                            width: 30,
                            height: 30,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: _baseColors[i],
                              border: Border.all(
                                color: i == _colorIndex
                                    ? AppColors.blue
                                    : Colors.white,
                                width: i == _colorIndex ? 2.5 : 1.5,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // 沙盘
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  _size = Size(constraints.maxWidth, constraints.maxHeight);
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onPanStart: (d) {
                        if (_mode == 0) {
                          _pour(d.localPosition.dx, d.localPosition.dy, 16);
                        } else {
                          _last = d.localPosition;
                        }
                      },
                      onPanUpdate: (d) {
                        if (_mode == 0) {
                          _pour(d.localPosition.dx, d.localPosition.dy, 8);
                        } else {
                          final pos = d.localPosition;
                          final prev = _last ?? pos;
                          _push(pos, pos - prev);
                          _last = pos;
                          setState(() {});
                        }
                      },
                      onPanEnd: (_) => _last = null,
                      child: Container(
                        decoration: BoxDecoration(
                          color: const Color(0xFFF7EAD6),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                              color: const Color(0xFFEAD3B3), width: 2),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Stack(
                          children: [
                            RepaintBoundary(
                              child: CustomPaint(
                                painter: _SandPainter(_grains, _variants),
                                size: Size.infinite,
                              ),
                            ),
                            // 沙罐：点击倒一大股沙
                            Positioned(
                              top: 10,
                              left: 0,
                              right: 0,
                              child: Center(
                                child: GestureDetector(
                                  onTap: () => _pour(_size.width / 2, 120, 60),
                                  child: _SandJar(color: _baseColors[_colorIndex]),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            // 底部工具条：单独安全区，避开手机手势条 / 虚拟按键
            SafeArea(
              top: false,
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.72),
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(18)),
                  border: Border(
                    top: BorderSide(color: AppColors.divider.withOpacity(0.7)),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    TextButton.icon(
                      onPressed: _undo,
                      icon: const Icon(Icons.undo_rounded, size: 16),
                      label: const Text('撤销一把'),
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.blue,
                        minimumSize: const Size(0, 38),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    ),
                    const SizedBox(width: 20),
                    TextButton.icon(
                      onPressed: _clear,
                      icon: const Icon(Icons.autorenew, size: 16),
                      label: const Text('晃一晃，重新来'),
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.blue,
                        minimumSize: const Size(0, 38),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _modeBtn(int mode, IconData icon, String label) {
    final active = _mode == mode;
    return GestureDetector(
      onTap: () {
        setState(() => _mode = mode);
        HapticFeedback.selectionClick();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: active ? AppColors.blue : Colors.transparent,
          borderRadius: BorderRadius.circular(11),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon,
                size: 15,
                color: active ? Colors.white : AppColors.textSecondary),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: active ? FontWeight.bold : FontWeight.normal,
                color: active ? Colors.white : AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 沙罐 UI：一个装满沙的小罐子，点击就倒沙
class _SandJar extends StatelessWidget {
  final Color color;
  const _SandJar({required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.92),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.divider),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 8,
              offset: const Offset(0, 3)),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 32,
            height: 28,
            decoration: BoxDecoration(
              color: color,
              borderRadius:
                  const BorderRadius.vertical(bottom: Radius.circular(8)),
              border: Border.all(color: const Color(0xFFC9A97E), width: 1.5),
            ),
            alignment: Alignment.center,
            child: const Text('🪣', style: TextStyle(fontSize: 16)),
          ),
          const SizedBox(width: 7),
          const Text('点我倒沙',
              style: TextStyle(
                  fontSize: 12,
                  color: AppColors.navy,
                  fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}

class _SandPainter extends CustomPainter {
  final List<_Grain> grains;
  final List<Color> variants;
  _SandPainter(this.grains, this.variants);

  @override
  void paint(Canvas canvas, Size size) {
    // 按 颜色×粒径 分桶，批量绘制
    final buckets = List<List<Offset>>.generate(
      variants.length * 2,
      (_) => <Offset>[],
    );
    for (final g in grains) {
      if (g.x < -4 || g.x > size.width + 4 || g.y < -4 || g.y > size.height + 4) {
        continue;
      }
      buckets[g.ci * 2 + (g.big ? 1 : 0)].add(Offset(g.x, g.y));
    }

    final shadowPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..color = const Color(0x3A7A5C3B);
    final mainPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    for (var i = 0; i < buckets.length; i++) {
      final pts = buckets[i];
      if (pts.isEmpty) continue;
      final big = i.isOdd;
      final width = big ? 3.6 : 2.1;
      shadowPaint.strokeWidth = width + 0.6;
      canvas.drawPoints(
        ui.PointMode.points,
        pts.map((p) => p + const Offset(0.8, 1.3)).toList(),
        shadowPaint,
      );
      mainPaint.strokeWidth = width;
      mainPaint.color = variants[i ~/ 2];
      canvas.drawPoints(ui.PointMode.points, pts, mainPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _SandPainter old) => true;
}
