import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/constants.dart';
import '../widgets/cute_background.dart';

/// 一个泡泡：位置、大小、颜色随机，可带一句自定义文字。
class _Bubble {
  final double x;
  final double y;
  final double size;
  final Color color;
  final String? label;

  _Bubble({
    required this.x,
    required this.y,
    required this.size,
    required this.color,
    this.label,
  });
}

/// 一颗飞溅的小水珠。
class _Shard {
  final double angle;
  final double distance;
  final double radius;
  final Color color;

  _Shard({
    required this.angle,
    required this.distance,
    required this.radius,
    required this.color,
  });
}

/// 一次「啵」的破碎过程：泡泡本体 + 涟漪 + 碎片 + 飘字。
class _Burst {
  final double x;
  final double y;
  final double size;
  final Color color;
  final String? label;
  final List<_Shard> shards;
  final AnimationController controller;
  late final Animation<double> progress;

  _Burst({
    required this.x,
    required this.y,
    required this.size,
    required this.color,
    required this.label,
    required this.shards,
    required this.controller,
  }) {
    progress = CurvedAnimation(parent: controller, curve: Curves.linear);
  }
}

/// 捏泡泡解压：满屏泡泡，点一下就「啵」地炸开成水花，然后重新冒出来。
/// 可以录入一句话变成专属泡泡，也能一键生成随机泡泡。无目标、无广告。
class BubblePopScreen extends StatefulWidget {
  const BubblePopScreen({super.key});

  @override
  State<BubblePopScreen> createState() => _BubblePopScreenState();
}

class _BubblePopScreenState extends State<BubblePopScreen>
    with TickerProviderStateMixin {
  static const _palette = <Color>[
    Color(0xFFFFD6E0),
    Color(0xFFD6ECFF),
    Color(0xFFD9F5E7),
    Color(0xFFFFF0C2),
    Color(0xFFEAD9FF),
  ];

  /// 随机泡泡上可能出现的短语（点破时温柔地飘一句）。
  static const _randomWords = <String>[
    '深呼吸～', '慢慢来', '你很棒', '笑一个', '抱抱你',
    '喝口水', '休息下', '会好的', '小鲸鱼在', '放轻松',
    '今天也不错', '伸个懒腰', '别着急', '爱你哟', '晒晒太阳',
  ];

  final _rand = math.Random();
  final List<_Bubble> _bubbles = [];
  final List<_Burst> _bursts = [];
  final _inputCtrl = TextEditingController();
  final _playKey = GlobalKey();
  Size? _size;
  int _popCount = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _initBubbles());
  }

  @override
  void dispose() {
    for (final burst in _bursts) {
      burst.controller.dispose();
    }
    _inputCtrl.dispose();
    super.dispose();
  }

  void _initBubbles() {
    final ctx = _playKey.currentContext;
    if (ctx == null) return;
    final renderBox = ctx.findRenderObject() as RenderBox?;
    final size = renderBox?.size ?? Size(MediaQuery.sizeOf(context).width, 400);
    _size = size;
    _bubbles.clear();
    for (var i = 0; i < 18; i++) {
      _bubbles.add(_makeBubble(size));
    }
    if (mounted) setState(() {});
  }

  _Bubble _makeBubble(Size size, {String? label}) {
    final bubbleSize = 46 + _rand.nextDouble() * 58;
    return _Bubble(
      x: bubbleSize / 2 + _rand.nextDouble() * (size.width - bubbleSize),
      y: bubbleSize / 2 + _rand.nextDouble() * (size.height - bubbleSize),
      size: bubbleSize,
      color: _palette[_rand.nextInt(_palette.length)],
      label: label,
    );
  }

  void _pop(_Bubble bubble) {
    HapticFeedback.mediumImpact();

    // 生成飞溅水珠：大小、方向、远近都随机，围绕点击点一圈。
    final shardColors = <Color>[
      Colors.white,
      bubble.color,
      bubble.color.withOpacity(0.75),
      const Color(0xFFFFFFFF),
    ];
    final shards = <_Shard>[];
    final count = 9 + _rand.nextInt(5);
    for (var i = 0; i < count; i++) {
      shards.add(
        _Shard(
          angle: (i / count) * math.pi * 2 + (_rand.nextDouble() - 0.5) * 0.5,
          distance: bubble.size * (0.65 + _rand.nextDouble() * 0.85),
          radius: 2.5 + _rand.nextDouble() * 4.5,
          color: shardColors[_rand.nextInt(shardColors.length)],
        ),
      );
    }

    final controller = AnimationController(
      duration: const Duration(milliseconds: 620),
      vsync: this,
    );
    final burst = _Burst(
      x: bubble.x,
      y: bubble.y,
      size: bubble.size,
      color: bubble.color,
      label: bubble.label,
      shards: shards,
      controller: controller,
    );

    setState(() {
      _bubbles.remove(bubble);
      _bursts.add(burst);
      _popCount++;
    });

    controller.forward().then((_) {
      if (!mounted) return;
      setState(() {
        _bursts.remove(burst);
        // 破掉一个，就在新位置冒出一个，保持满屏。
        _bubbles.add(_makeBubble(_size ?? MediaQuery.sizeOf(context)));
      });
      controller.dispose();
    });
  }

  /// 录入一句话，变成一个专属泡泡。
  void _addCustomBubble() {
    final text = _inputCtrl.text.trim();
    if (text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('先写一句话，再放成泡泡～')),
      );
      return;
    }
    final size = _size ?? MediaQuery.sizeOf(context);
    setState(() {
      _bubbles.add(_makeBubble(size, label: text));
      _inputCtrl.clear();
      FocusScope.of(context).unfocus();
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('放好啦，点破它看看～'),
        duration: Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  /// 一键生成 6 个随机短语泡泡。
  void _generateRandom() {
    final size = _size ?? MediaQuery.sizeOf(context);
    final shuffled = List<String>.from(_randomWords)..shuffle(_rand);
    setState(() {
      for (var i = 0; i < 6 && i < shuffled.length; i++) {
        _bubbles.add(_makeBubble(size, label: shuffled[i]));
      }
    });
    HapticFeedback.mediumImpact();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('冒出 6 个随机泡泡，挨个点破吧～'),
        duration: Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('捏泡泡'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: CuteBackground(
        withBubbles: false,
        child: Column(
          children: [
            // 顶部引导 + 录入区（固定高度，不参与泡泡区）
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: _guideCard(),
            ),
            // 泡泡专属区域：Positioned 是这里 Stack 的直接子节点，避免布局异常
            Expanded(
              child: Container(
                key: _playKey,
                child: Stack(
                  children: [
                    if (_bubbles.isEmpty && _bursts.isEmpty)
                      const Center(
                        child: CircularProgressIndicator(color: AppColors.blue),
                      ),
                    for (final bubble in _bubbles) _bubbleWidget(bubble),
                    // 破碎层盖在泡泡上方，碎片能飞到别的泡泡上面
                    for (final burst in _bursts) _burstWidget(burst),
                  ],
                ),
              ),
            ),
            // 底部计数提示
            Padding(
              padding: const EdgeInsets.only(bottom: 18),
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.85),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.divider),
                  ),
                  child: Text(
                    '轻轻点破 $_popCount 个泡泡啦',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _guideCard() {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.92),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.divider),
        boxShadow: const [
          BoxShadow(color: Color(0x144E90D6), blurRadius: 12, offset: Offset(0, 4)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.touch_app, size: 17, color: AppColors.sky),
              const SizedBox(width: 6),
              const Text(
                '点一下泡泡就「啵」地破掉～',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: AppColors.navy,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _inputCtrl,
                  onSubmitted: (_) => _addCustomBubble(),
                  decoration: InputDecoration(
                    hintText: '写句话，放成专属泡泡…',
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    filled: true,
                    fillColor: const Color(0xFFF5FAFF),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: AppColors.divider),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: AppColors.divider),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                height: 40,
                child: ElevatedButton(
                  onPressed: _addCustomBubble,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.blue,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  child: const Text('放泡泡', style: TextStyle(fontSize: 13)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            height: 38,
            child: OutlinedButton.icon(
              onPressed: _generateRandom,
              icon: const Icon(Icons.shuffle, size: 16),
              label: const Text('🎲 生成随机泡泡', style: TextStyle(fontSize: 13)),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.blue,
                side: const BorderSide(color: AppColors.sky),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _bubbleWidget(_Bubble bubble) {
    return Positioned(
      key: ValueKey(bubble),
      left: bubble.x - bubble.size / 2,
      top: bubble.y - bubble.size / 2,
      // 新泡泡从无到有轻轻弹出来（对象替换时 key 变化，动画自动重播）
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0.0, end: 1.0),
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutBack,
        builder: (context, t, child) => Transform.scale(
          scale: t < 0 ? 0 : t,
          child: child,
        ),
        child: GestureDetector(
          onTap: () => _pop(bubble),
          child: Container(
            width: bubble.size,
            height: bubble.size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                center: const Alignment(-0.35, -0.35),
                colors: [
                  Colors.white.withOpacity(0.9),
                  bubble.color,
                  bubble.color.withOpacity(0.75),
                ],
                stops: const [0.0, 0.55, 1.0],
              ),
              border: Border.all(color: Colors.white.withOpacity(0.85), width: 2),
              boxShadow: [
                BoxShadow(
                  color: bubble.color.withOpacity(0.6),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Center(
              child: bubble.label != null && bubble.label!.isNotEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(6),
                      child: Text(
                        bubble.label!,
                        textAlign: TextAlign.center,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 10,
                          color: AppColors.navy,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    )
                  : CustomPaint(painter: _ShinePainter()),
            ),
          ),
        ),
      ),
    );
  }

  Widget _burstWidget(_Burst burst) {
    // IgnorePointer 让破碎层不拦截点击——动画期间仍能接着戳别的泡泡
    return Positioned.fill(
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: burst.progress,
          builder: (context, _) => CustomPaint(
            painter: _BurstPainter(burst),
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
  }
}

/// 泡泡上的高光小月牙
class _ShinePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withOpacity(0.75)
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.06
      ..strokeCap = StrokeCap.round;
    final r = size.width * 0.34;
    canvas.drawArc(
      Rect.fromCircle(center: Offset(size.width / 2, size.height / 2), radius: r),
      math.pi * 1.05,
      math.pi * 0.5,
      false,
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// 破碎动画：膜先鼓一下再收缩消失，同时荡开两圈涟漪、甩出水珠、文字上浮。
class _BurstPainter extends CustomPainter {
  final _Burst burst;

  _BurstPainter(this.burst) : super(repaint: burst.progress);

  @override
  void paint(Canvas canvas, Size size) {
    final t = burst.progress.value.clamp(0.0, 1.0);
    final center = Offset(burst.x, burst.y);
    final r0 = burst.size / 2;

    // 1) 两圈扩散的涟漪：一圈白、一圈泡泡本色，错开一点更有层次
    final ringP = ((t - 0.08) / 0.62).clamp(0.0, 1.0);
    if (ringP > 0) {
      _drawRing(
        canvas,
        center,
        r0 * (0.55 + 1.35 * ringP),
        Colors.white.withOpacity(0.85 * (1 - ringP)),
        5.5 * (1 - ringP) + 0.6,
      );
      final ringP2 = ((t - 0.18) / 0.6).clamp(0.0, 1.0);
      if (ringP2 > 0) {
        _drawRing(
          canvas,
          center,
          r0 * (0.4 + 1.05 * ringP2),
          burst.color.withOpacity(0.7 * (1 - ringP2)),
          3.5 * (1 - ringP2) + 0.5,
        );
      }
    }

    // 2) 肥皂膜：0~14% 鼓胀，14%~50% 快速收缩消失
    double shellScale;
    double shellAlpha;
    if (t < 0.14) {
      shellScale = 1 + 0.24 * (t / 0.14);
      shellAlpha = 1;
    } else {
      final p = ((t - 0.14) / 0.36).clamp(0.0, 1.0);
      shellScale = 1.24 * (1 - Curves.easeInCubic.transform(p));
      shellAlpha = 1 - Curves.easeIn.transform(p);
    }
    if (shellAlpha > 0.01 && shellScale > 0.01) {
      final r = r0 * shellScale;
      final grad = RadialGradient(
        center: const Alignment(-0.35, -0.35),
        colors: [
          Colors.white.withOpacity(0.92 * shellAlpha),
          burst.color.withOpacity(shellAlpha),
          burst.color.withOpacity(0.78 * shellAlpha),
        ],
        stops: const [0.0, 0.55, 1.0],
      );
      canvas.drawCircle(
        center,
        r,
        Paint()..shader = grad.createShader(Rect.fromCircle(center: center, radius: r)),
      );
      canvas.drawCircle(
        center,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..color = Colors.white.withOpacity(0.9 * shellAlpha),
      );
      // 高光月牙随膜一起收缩
      final shine = Paint()
        ..color = Colors.white.withOpacity(0.8 * shellAlpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * 0.13
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: r * 0.68),
        math.pi * 1.05,
        math.pi * 0.5,
        false,
        shine,
      );
    }

    // 3) 飞溅水珠：向外飞 + 微微下坠 + 逐渐变小变淡
    final sp = ((t - 0.12) / 0.76).clamp(0.0, 1.0);
    if (sp > 0 && sp < 1) {
      final ease = Curves.easeOutCubic.transform(sp);
      for (final shard in burst.shards) {
        final dx = math.cos(shard.angle) * shard.distance * ease;
        final dy = math.sin(shard.angle) * shard.distance * ease + 26 * sp * sp;
        final p = Offset(center.dx + dx, center.dy + dy);
        final rr = shard.radius * (1 - 0.7 * sp);
        canvas.drawCircle(
          p,
          rr,
          Paint()..color = shard.color.withOpacity((1 - sp) * 0.95),
        );
        if (rr > 2) {
          canvas.drawCircle(
            p + const Offset(-1, -1),
            rr * 0.3,
            Paint()..color = Colors.white.withOpacity((1 - sp) * 0.9),
          );
        }
      }
    }

    // 4) 专属泡泡的文字轻轻上浮后淡出
    final label = burst.label;
    if (label != null && label.isNotEmpty) {
      final lp = (t / 0.9).clamp(0.0, 1.0);
      final textPainter = TextPainter(
        text: TextSpan(
          text: label,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.bold,
            color: AppColors.navy.withOpacity((1 - lp) * 0.95),
          ),
        ),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
        maxLines: 2,
        ellipsis: '…',
      )..layout(maxWidth: burst.size * 2.6);
      textPainter.paint(
        canvas,
        Offset(
          center.dx - textPainter.width / 2,
          center.dy - burst.size * 0.35 - 40 * lp,
        ),
      );
    }
  }

  void _drawRing(Canvas canvas, Offset center, double radius, Color color, double width) {
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(covariant _BurstPainter oldDelegate) =>
      oldDelegate.burst != burst;
}
