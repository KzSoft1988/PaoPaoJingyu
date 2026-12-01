import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/constants.dart';
import '../widgets/cute_background.dart';

/// 一颗琉璃珠：心事文字 + 由文字哈希决定的颜色/纹理/光泽
class _Bead {
  final String id;
  final String text;
  final String mood;
  final int createdAt;
  final int seed; // text.hashCode，决定颜色、纹理

  _Bead({
    required this.id,
    required this.text,
    required this.mood,
    required this.createdAt,
  }) : seed = text.hashCode;

  Map<String, dynamic> toJson() => {
        'id': id,
        'text': text,
        'mood': mood,
        'createdAt': createdAt,
      };
  factory _Bead.fromJson(Map<String, dynamic> j) => _Bead(
        id: j['id'] as String,
        text: j['text'] as String,
        mood: j['mood'] as String,
        createdAt: j['createdAt'] as int,
      );
}

/// 情绪琉璃厂：把心事烧制成一颗琉璃珠，颜色与纹理由文字决定，可串成手链。
class GlassBeadsScreen extends StatefulWidget {
  const GlassBeadsScreen({super.key});

  @override
  State<GlassBeadsScreen> createState() => _GlassBeadsScreenState();
}

class _GlassBeadsScreenState extends State<GlassBeadsScreen> {
  static const _kKey = 'glass_beads';
  static const _moods = <String, Color>{
    '开心': Color(0xFFFFD98E),
    '平静': Color(0xFFBFE3D2),
    '想念': Color(0xFFC9C8F5),
    '难过': Color(0xFFAEC8E8),
    '生气': Color(0xFFF5B6B6),
  };

  final _textCtrl = TextEditingController();
  final List<_Bead> _beads = [];
  String _mood = '平静';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _textCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_kKey) ?? [];
    setState(() {
      _beads.clear();
      _beads.addAll(
          raw.map((s) => _Bead.fromJson(jsonDecode(s) as Map<String, dynamic>)));
      _beads.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    });
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
        _kKey, _beads.map((b) => jsonEncode(b.toJson())).toList());
  }

  void _makeBead() {
    final text = _textCtrl.text.trim();
    if (text.isEmpty) {
      _toast('先写一句心事，再烧成珠子～');
      return;
    }
    HapticFeedback.mediumImpact();
    setState(() {
      _beads.insert(
          0,
          _Bead(
            id: DateTime.now().microsecondsSinceEpoch.toString(),
            text: text,
            mood: _mood,
            createdAt: DateTime.now().millisecondsSinceEpoch,
          ));
      _textCtrl.clear();
    });
    _save();
    _toast('烧好了一颗琉璃珠 ✨');
  }

  void _delete(_Bead b) {
    setState(() => _beads.remove(b));
    _save();
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('情绪琉璃厂'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          if (_beads.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Center(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.blue.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text('${_beads.length} 颗',
                      style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.blue,
                          fontWeight: FontWeight.bold)),
                ),
              ),
            ),
        ],
      ),
      body: CuteBackground(
        withBubbles: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.94),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.divider),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Text('🔮', style: TextStyle(fontSize: 20)),
                        SizedBox(width: 8),
                        Text('把心事烧成一颗琉璃珠',
                            style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: AppColors.navy)),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _textCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        hintText: '今天心里在想什么？写下来，让它凝成珠子…',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        const Text('心情',
                            style: TextStyle(
                                fontSize: 12, color: AppColors.textSecondary)),
                        const SizedBox(width: 8),
                        for (final m in _moods.keys)
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: GestureDetector(
                              onTap: () => setState(() => _mood = m),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 9, vertical: 5),
                                decoration: BoxDecoration(
                                  color: _mood == m
                                      ? _moods[m]
                                      : Colors.white,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: _mood == m
                                        ? _moods[m]!
                                        : AppColors.divider,
                                  ),
                                ),
                                child: Text(
                                  m,
                                  style: TextStyle(
                                      fontSize: 11,
                                      color: _mood == m
                                          ? Colors.white
                                          : AppColors.textSecondary),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: _makeBead,
                        icon: const Icon(Icons.auto_awesome, size: 16),
                        label: const Text('烧制琉璃珠'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.blue,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 6),
            // 手链：把珠子穿成一串
            if (_beads.isNotEmpty)
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 16),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.7),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.divider),
                ),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      const Icon(Icons.circle_outlined,
                          size: 10, color: AppColors.textSecondary),
                      for (final b in _beads.take(20))
                        Row(
                          children: [
                            const SizedBox(width: 4),
                            _BeadWidget(bead: b, size: 34, onDelete: null),
                            const SizedBox(width: 4),
                            const Icon(Icons.circle_outlined,
                                size: 10, color: AppColors.textSecondary),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            Expanded(
              child: _beads.isEmpty
                  ? Center(
                      child: Text('还没有珠子，写下第一句心事吧～',
                          style: TextStyle(
                              fontSize: 13, color: AppColors.textSecondary)),
                    )
                  : GridView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        crossAxisSpacing: 10,
                        mainAxisSpacing: 10,
                        childAspectRatio: 0.85,
                      ),
                      itemCount: _beads.length,
                      itemBuilder: (context, i) =>
                          _BeadWidget(bead: _beads[i], onDelete: _delete),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 一颗琉璃珠的可视化：渐变玻璃球 + 内部纹理 + 高光
class _BeadWidget extends StatelessWidget {
  final _Bead bead;
  final double? size;
  final void Function(_Bead)? onDelete;

  const _BeadWidget({required this.bead, this.size, this.onDelete});

  @override
  Widget build(BuildContext context) {
    final rnd = math.Random(bead.seed);
    final baseHue = (bead.seed.abs() % 360).toDouble();
    final color = HSLColor.fromAHSL(1, baseHue, 0.66, 0.72).toColor();
    final deep = HSLColor.fromAHSL(1, baseHue, 0.78, 0.44).toColor();
    final light = HSLColor.fromAHSL(1, baseHue, 0.92, 0.96).toColor();
    final spin = rnd.nextDouble() * 2 * math.pi;

    // 球面始终按比例占满可用空间，避免网格里被 Center 缩成 0 大小
    Widget ball = AspectRatio(
      aspectRatio: 1,
      child: Container(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            center: const Alignment(-0.38, -0.42),
            radius: 0.82,
            colors: [light, color, deep],
            stops: const [0.0, 0.55, 1.0],
          ),
          border: Border.all(color: Colors.white.withOpacity(0.55), width: 1.2),
          boxShadow: [
            BoxShadow(
              color: deep.withOpacity(0.32),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
            BoxShadow(
              color: color.withOpacity(0.35),
              blurRadius: 8,
              offset: const Offset(0, 0),
            ),
          ],
        ),
        child: ClipOval(
          child: CustomPaint(
            painter: _BeadTexture(
              spin: spin,
              color: deep,
              light: light,
              seed: bead.seed,
            ),
          ),
        ),
      ),
    );

    if (size != null) {
      return SizedBox(width: size, height: size, child: ball);
    }

    return GestureDetector(
      onTap: () => _showDetail(context),
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.9),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.divider),
        ),
        child: Column(
          children: [
            Expanded(child: ball),
            const SizedBox(height: 4),
            Text(
              bead.text.length > 10
                  ? '${bead.text.substring(0, 10)}…'
                  : bead.text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 10, color: AppColors.textSecondary),
            ),
            if (onDelete != null)
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(bead.mood,
                      style: const TextStyle(
                          fontSize: 9, color: AppColors.textSecondary)),
                  SizedBox(
                    width: 22,
                    child: IconButton(
                      padding: EdgeInsets.zero,
                      icon: const Icon(Icons.close, size: 14),
                      color: AppColors.textSecondary,
                      onPressed: () => onDelete!(bead),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  void _showDetail(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            const Text('一颗琉璃珠'),
            const Spacer(),
            IconButton(
              icon: const Icon(Icons.delete_outline, size: 18),
              onPressed: () {
                onDelete?.call(bead);
                Navigator.pop(context);
              },
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 90,
              height: 90,
              child: _BeadWidget(bead: bead, size: 90, onDelete: null),
            ),
            const SizedBox(height: 14),
            Text(bead.text,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 14, color: AppColors.navy)),
          ],
        ),
      ),
    );
  }
}

/// 琉璃珠内部的流纹、气泡与多层玻璃高光
class _BeadTexture extends CustomPainter {
  final double spin;
  final Color color;
  final Color light;
  final int seed;

  _BeadTexture({
    required this.spin,
    required this.color,
    required this.light,
    required this.seed,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.shortestSide / 2;
    if (r <= 0) return;

    canvas.save();
    canvas.clipPath(Path()..addOval(Rect.fromCircle(center: c, radius: r)));

    // 边缘暗环：让珠子有厚度，而不是一张平涂的圆
    final edge = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.15, -0.15),
        radius: 0.96,
        colors: [
          Colors.transparent,
          color.withOpacity(0.1),
          color.withOpacity(0.46),
        ],
        stops: const [0.5, 0.8, 1.0],
      ).createShader(Rect.fromCircle(center: c, radius: r));
    canvas.drawCircle(c, r, edge);

    // 内部流纹：浅色丝带 + 深色暗纹
    final vein = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = r * 0.045
      ..color = Colors.white.withOpacity(0.3);
    for (var i = 0; i < 4; i++) {
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: r * (0.28 + i * 0.17)),
        spin + i * 0.9,
        math.pi * 0.62,
        false,
        vein,
      );
    }
    final deepVein = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = r * 0.035
      ..color = color.withOpacity(0.3);
    for (var i = 0; i < 3; i++) {
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: r * (0.4 + i * 0.2)),
        spin + 1.3 + i * 1.1,
        math.pi * 0.5,
        false,
        deepVein,
      );
    }

    // 封存的小气泡
    final rnd = math.Random(seed);
    for (var i = 0; i < 6; i++) {
      final p = c + Offset(
            (rnd.nextDouble() * 1.5 - 0.75) * r,
            (rnd.nextDouble() * 1.4 - 0.7) * r,
          );
      final br = r * (0.025 + rnd.nextDouble() * 0.055);
      canvas.drawCircle(
        p,
        br,
        Paint()..color = Colors.white.withOpacity(0.22),
      );
      canvas.drawCircle(
        p + Offset(-br * 0.25, -br * 0.25),
        br * 0.45,
        Paint()..color = Colors.white.withOpacity(0.62),
      );
    }

    // 左上大高光：玻璃感主要来源
    final glossRect = Rect.fromCenter(
      center: c + Offset(-r * 0.32, -r * 0.38),
      width: r * 1.0,
      height: r * 0.68,
    );
    final gloss = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.25, -0.3),
        radius: 0.78,
        colors: [
          Colors.white.withOpacity(0.92),
          Colors.white.withOpacity(0.42),
          Colors.white.withOpacity(0),
        ],
        stops: const [0.0, 0.45, 1.0],
      ).createShader(glossRect);
    canvas.drawOval(glossRect, gloss);

    // 左缘月牙反光 + 右上细高光
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r * 0.92),
      math.pi * 0.82,
      math.pi * 0.62,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = r * 0.055
        ..color = Colors.white.withOpacity(0.5),
    );
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r * 0.78),
      -math.pi * 0.62,
      math.pi * 0.3,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = r * 0.025
        ..color = Colors.white.withOpacity(0.65),
    );

    // 最亮的小点
    canvas.drawCircle(
      c + Offset(-r * 0.38, -r * 0.44),
      r * 0.09,
      Paint()..color = Colors.white.withOpacity(0.96),
    );

    // 底部柔和内反光，避免下半部死板
    final bottomRect = Rect.fromCenter(
      center: c + Offset(r * 0.12, r * 0.4),
      width: r * 0.95,
      height: r * 0.34,
    );
    canvas.drawOval(
      bottomRect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0.1, 0.6),
          colors: [
            light.withOpacity(0),
            light.withOpacity(0.28),
          ],
          stops: const [0.2, 1.0],
        ).createShader(bottomRect),
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _BeadTexture old) =>
      old.spin != spin || old.color != color || old.light != light || old.seed != seed;
}
