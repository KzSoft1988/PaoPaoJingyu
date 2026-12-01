import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/constants.dart';

/// 卡通动漫风格的柔和渐变背景：天空蓝 → 薄荷 → 奶油色，
/// 叠加几颗半透明泡泡与光晕，全局页面可复用。
class CuteBackground extends StatelessWidget {
  final Widget child;
  final bool withBubbles;

  /// 可选：融入背景的卡通角色（半透明、左下角，不干扰内容）。
  final String? backgroundCharacter;
  final double characterOpacity;

  const CuteBackground({
    super.key,
    required this.child,
    this.withBubbles = true,
    this.backgroundCharacter,
    this.characterOpacity = 0.28,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: DecoratedBox(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFFEAF6FF),
                  Color(0xFFF0FBF7),
                  Color(0xFFFFF6E9),
                ],
                stops: [0.0, 0.55, 1.0],
              ),
            ),
          ),
        ),
        if (withBubbles)
          Positioned.fill(child: IgnorePointer(child: _Bubbles())),
        if (backgroundCharacter != null)
          Positioned.fill(
            child: IgnorePointer(
              child: Stack(
                children: [
                  // 左下角主角色水印
                  Align(
                    alignment: const Alignment(-0.85, 0.75),
                    child: Opacity(
                      opacity: characterOpacity,
                      child: Image.asset(
                        backgroundCharacter!,
                        width: 200,
                        height: 218,
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                  // 右上角小角色，和左下呼应，让背景不只集中在一角
                  Align(
                    alignment: const Alignment(0.9, -0.82),
                    child: Opacity(
                      opacity: characterOpacity * 0.5,
                      child: Image.asset(
                        backgroundCharacter!,
                        width: 120,
                        height: 130,
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        child,
      ],
    );
  }
}

class _Bubbles extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return CustomPaint(painter: _BubblePainter());
  }
}

class _BubblePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rand = math.Random(42);
    for (var i = 0; i < 9; i++) {
      final x = rand.nextDouble() * size.width;
      final y = rand.nextDouble() * size.height;
      final r = 10 + rand.nextDouble() * 38;
      final paint = Paint()
        ..color = Color(0x33FFFFFF)
        ..style = PaintingStyle.fill;
      canvas.drawCircle(Offset(x, y), r, paint);
      final ring = Paint()
        ..color = Color(0x4488C8F0)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2;
      canvas.drawCircle(Offset(x, y), r, ring);
      canvas.drawCircle(
        Offset(x - r * 0.32, y - r * 0.32),
        r * 0.16,
        Paint()..color = const Color(0x66FFFFFF),
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// 卡通风格的圆角卡片：白底 + 柔和描边 + 轻阴影。
class CuteCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;

  const CuteCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? Colors.white.withOpacity(0.92),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.divider, width: 1.2),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1A4E90D6),
            blurRadius: 14,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: child,
    );
  }
}
