import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/constants.dart';
import '../widgets/cute_background.dart';

/// 决策转盘：把纠结的选项放进去，转一转让小鲸鱼帮你决定。纯本地、无广告。
class DecisionSpinnerScreen extends StatefulWidget {
  const DecisionSpinnerScreen({super.key});

  @override
  State<DecisionSpinnerScreen> createState() => _DecisionSpinnerScreenState();
}

class _DecisionSpinnerScreenState extends State<DecisionSpinnerScreen>
    with SingleTickerProviderStateMixin {
  static const _key = 'decision_options_v1';
  static const _defaults = ['吃什么', '看电影', '出去走走', '宅家里'];

  final _inputCtrl = TextEditingController();
  final _rand = math.Random();
  late final AnimationController _ctrl;
  Animation<double>? _turn;

  List<String> _options = [];
  bool _loaded = false;
  int? _result;
  bool _spinning = false;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    );
    _load();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _inputCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_key);
    _options = (raw == null || raw.isEmpty) ? List<String>.from(_defaults) : raw;
    if (mounted) setState(() => _loaded = true);
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_key, _options);
  }

  void _add() {
    final text = _inputCtrl.text.trim();
    if (text.isEmpty) return;
    if (_options.length >= 12) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('最多 12 个选项哦，先删掉几个再加～')),
      );
      return;
    }
    setState(() {
      _options.add(text);
      _inputCtrl.clear();
      _result = null;
    });
    _save();
  }

  void _remove(int index) {
    setState(() {
      _options.removeAt(index);
      _result = null;
    });
    _save();
  }

  void _resetDefaults() {
    setState(() {
      _options = List<String>.from(_defaults);
      _result = null;
    });
    _save();
  }

  void _spin() {
    if (_options.isEmpty || _spinning) return;
    setState(() {
      _spinning = true;
      _result = null;
    });
    final picked = _rand.nextInt(_options.length);
    // 转 5~7 圈后停在 picked 扇区中心。
    const turns = 6.0;
    final perSlice = 1.0 / _options.length;
    final target = turns + (1.0 - (picked + 0.5) * perSlice);
    final start = _ctrl.value;
    _turn = Tween<double>(begin: start, end: target).animate(
      CurvedAnimation(parent: _ctrl, curve: Curves.easeOutQuart),
    );
    _ctrl.forward(from: 0).then((_) {
      if (!mounted) return;
      setState(() {
        _spinning = false;
        _result = picked;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('决策转盘'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.restore),
            tooltip: '恢复默认',
            onPressed: _resetDefaults,
          ),
        ],
      ),
      body: CuteBackground(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 30),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.9),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.divider),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.help_outline, size: 18, color: AppColors.blue),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '纠结的时候，把选项写进去，交给小鲸鱼转一转',
                        style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              if (!_loaded)
                const Center(
                  child: CircularProgressIndicator(color: AppColors.blue),
                )
              else
                _wheel(),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton.icon(
                  onPressed: _spinning ? null : _spin,
                  icon: const Icon(Icons.autorenew),
                  label: Text(_spinning ? '转动中…' : '转一转，帮我决定'),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.blue,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                ),
              ),
              if (_result != null && !_spinning) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                  decoration: BoxDecoration(
                    color: AppColors.mint.withOpacity(0.35),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.mint),
                  ),
                  child: Text(
                    '🐳 小鲸鱼说：就选「${_options[_result!]}」吧！',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: AppColors.navy,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 22),
              _optionsCard(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _wheel() {
    final n = _options.length;
    return SizedBox(
      width: 250,
      height: 250,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // 转盘
          AnimatedBuilder(
            animation: _ctrl,
            builder: (context, _) {
              final angle = _turn?.value ?? 0.0;
              return Transform.rotate(
                angle: angle * 2 * math.pi,
                child: CustomPaint(
                  size: const Size(240, 240),
                  painter: _WheelPainter(
                    colors: _paletteFor(n),
                    labels: _options,
                  ),
                ),
              );
            },
          ),
          // 中心按钮
          Container(
            width: 62,
            height: 62,
            decoration: BoxDecoration(
              color: AppColors.blue,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 3),
              boxShadow: const [
                BoxShadow(color: Color(0x554E90D6), blurRadius: 12, offset: Offset(0, 4)),
              ],
            ),
            child: IconButton(
              icon: const Icon(Icons.play_arrow, color: Colors.white, size: 30),
              onPressed: _spinning ? null : _spin,
            ),
          ),
          // 顶部指针
          const Positioned(
            top: 0,
            child: Icon(Icons.arrow_drop_down, size: 34, color: AppColors.navy),
          ),
        ],
      ),
    );
  }

  List<Color> _paletteFor(int n) {
    const base = <Color>[
      Color(0xFFFFD6E0),
      Color(0xFFD6ECFF),
      Color(0xFFD9F5E7),
      Color(0xFFFFF0C2),
      Color(0xFFEAD9FF),
      Color(0xFFFFDCC2),
      Color(0xFFD8F0FF),
      Color(0xFFF5E0FF),
      Color(0xFFE6F7CF),
      Color(0xFFFFE0E9),
      Color(0xFFDAE8FF),
      Color(0xFFFFF3D0),
    ];
    return List<Color>.generate(n, (i) => base[i % base.length]);
  }

  Widget _optionsCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.92),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '我的选项',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: AppColors.navy,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _inputCtrl,
                  onSubmitted: (_) => _add(),
                  decoration: InputDecoration(
                    hintText: '添加一个选项…',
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
              IconButton(
                icon: const Icon(Icons.add_circle, color: AppColors.blue, size: 30),
                onPressed: _add,
                tooltip: '添加选项',
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var i = 0; i < _options.length; i++)
                Chip(
                  label: Text(_options[i], style: const TextStyle(fontSize: 12)),
                  deleteIcon: const Icon(Icons.close, size: 15),
                  onDeleted: () => _remove(i),
                  backgroundColor: _paletteFor(_options.length)[i % 12],
                  side: BorderSide.none,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _WheelPainter extends CustomPainter {
  final List<Color> colors;
  final List<String> labels;

  _WheelPainter({required this.colors, required this.labels});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 4;
    final n = labels.length;
    if (n == 0) return;
    final slice = 2 * math.pi / n;

    for (var i = 0; i < n; i++) {
      final start = i * slice - math.pi / 2;
      final paint = Paint()
        ..color = colors[i % colors.length]
        ..style = PaintingStyle.fill;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        start,
        slice,
        true,
        paint,
      );
      // 分隔线
      canvas.drawLine(
        center,
        center + Offset(math.cos(start) * radius, math.sin(start) * radius),
        Paint()
          ..color = Colors.white.withOpacity(0.85)
          ..strokeWidth = 2,
      );
      // 文字（沿扇区中线，朝外）
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(start + slice / 2);
      final textPainter = TextPainter(
        text: TextSpan(
          text: labels[i].length > 5 ? '${labels[i].substring(0, 5)}…' : labels[i],
          style: const TextStyle(
            color: AppColors.navy,
            fontSize: 12,
            fontWeight: FontWeight.bold,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      canvas.translate(radius * 0.42 - textPainter.width / 2, -textPainter.height / 2);
      textPainter.paint(canvas, Offset.zero);
      canvas.restore();
    }

    // 外圈描边
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4,
    );
  }

  @override
  bool shouldRepaint(covariant _WheelPainter oldDelegate) =>
      oldDelegate.labels != labels || oldDelegate.colors != colors;
}
