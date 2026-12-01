import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/constants.dart';
import '../widgets/cute_background.dart';

/// 一个照顾小任务
class _Task {
  final String id;
  final String icon;
  final String title;
  final String hint;
  final bool done;
  const _Task({
    required this.id,
    required this.icon,
    required this.title,
    required this.hint,
    this.done = false,
  });

  _Task copyWith({bool? done}) =>
      _Task(id: id, icon: icon, title: title, hint: hint, done: done ?? this.done);
  Map<String, dynamic> toJson() =>
      {'id': id, 'done': done};
}

/// 小鲸鱼修理铺：心情低落时小鲸鱼「受伤了」，完成几件照顾小事给它包扎，
/// 其实是在提醒你照顾自己。每天可重新照顾一次。
class WhaleRepairScreen extends StatefulWidget {
  const WhaleRepairScreen({super.key});

  @override
  State<WhaleRepairScreen> createState() => _WhaleRepairScreenState();
}

class _WhaleRepairScreenState extends State<WhaleRepairScreen> {
  static const _kKey = 'whale_repair';
  static const _templates = <_Task>[
    _Task(id: 'drink', icon: '💧', title: '喝一杯温水', hint: '慢慢喝，润润嗓子'),
    _Task(id: 'wash', icon: '🧼', title: '洗把脸', hint: '凉凉的水，醒一醒'),
    _Task(id: 'stretch', icon: '🤸', title: '伸个大懒腰', hint: '把肩膀松开'),
    _Task(id: 'breathe', icon: '🌬️', title: '深呼吸三次', hint: '吸气…呼气…'),
    _Task(id: 'sit', icon: '🪑', title: '坐下来歇一会', hint: '什么都不用做'),
    _Task(id: 'word', icon: '💬', title: '对自己说句话', hint: '「辛苦啦，慢慢来」'),
  ];

  late List<_Task> _tasks;
  final _noteCtrl = TextEditingController();
  String _note = '';
  bool _celebrating = false;

  @override
  void initState() {
    super.initState();
    _tasks = _templates.map((t) => t.copyWith()).toList();
    _noteCtrl.addListener(() {
      _note = _noteCtrl.text;
    });
    _load();
  }

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kKey);
    if (raw == null) return;
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final doneIds = (map['done'] as List?)?.cast<String>().toSet() ?? <String>{};
      final savedDate = map['date'] as String? ?? '';
      final today = _todayKey();
      // 跨天自动重置，每天都有一份新鲜的照顾
      if (savedDate == today) {
        setState(() {
          for (final t in _tasks) {
            final idx = _tasks.indexOf(t);
            _tasks[idx] = t.copyWith(done: doneIds.contains(t.id));
          }
          _note = map['note'] as String? ?? '';
          _noteCtrl.text = _note;
        });
      }
    } catch (_) {}
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _kKey,
        jsonEncode({
          'date': _todayKey(),
          'done': _tasks.where((t) => t.done).map((t) => t.id).toList(),
          'note': _note,
        }));
  }

  String _todayKey() {
    final n = DateTime.now();
    return '${n.year}-${n.month}-${n.day}';
  }

  int get _doneCount => _tasks.where((t) => t.done).length;
  bool get _allDone => _doneCount == _tasks.length;
  double get _health => _doneCount / _tasks.length;

  void _toggle(_Task t) {
    final idx = _tasks.indexOf(t);
    setState(() {
      _tasks[idx] = t.copyWith(done: !t.done);
    });
    HapticFeedback.lightImpact();
    _save();
    if (!_allDone && idx + 1 == _tasks.length) {
      // 最后一项刚好完成时小庆祝一下
      if (_doneCount == _tasks.length) _celebrate();
    }
    if (_allDone) _celebrate();
  }

  void _celebrate() {
    if (_celebrating) return;
    setState(() => _celebrating = true);
    HapticFeedback.mediumImpact();
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted) setState(() => _celebrating = false);
    });
  }

  void _reset() {
    setState(() {
      _tasks = _templates.map((t) => t.copyWith()).toList();
      _note = '';
      _noteCtrl.clear();
      _celebrating = false;
    });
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
        title: const Text('小鲸鱼修理铺'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: '重新照顾',
            onPressed: _reset,
          ),
        ],
      ),
      body: CuteBackground(
        withBubbles: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 30),
          child: Column(
            children: [
              // 小鲸鱼状态卡：绷带随完成度减少
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.94),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: AppColors.divider),
                ),
                child: Column(
                  children: [
                    SizedBox(
                      height: 150,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          AnimatedOpacity(
                            opacity: _celebrating ? 1 : 0,
                            duration: const Duration(milliseconds: 400),
                            child: const Text('✨', style: TextStyle(fontSize: 70)),
                          ),
                          _WhaleFigure(health: _health, celebrating: _celebrating),
                        ],
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _allDone
                          ? '小鲸鱼好起来啦，谢谢你～'
                          : _health > 0
                              ? '小鲸鱼正在慢慢好起来…'
                              : '小鲸鱼有点没精神，陪陪它吧',
                      style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: AppColors.navy),
                    ),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: _health,
                        minHeight: 10,
                        backgroundColor: AppColors.divider,
                        valueColor:
                            const AlwaysStoppedAnimation(AppColors.mint),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text('已照顾 $_doneCount / ${_tasks.length} 件小事',
                        style: const TextStyle(
                            fontSize: 12, color: AppColors.textSecondary)),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  '做一件，小鲸鱼就好一点（其实是在照顾你自己）',
                  style: TextStyle(
                      fontSize: 12, color: AppColors.textSecondary),
                ),
              ),
              const SizedBox(height: 8),
              for (final t in _tasks) _taskCard(t),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.9),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.divider),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('想对自己说的话（可不填）',
                        style: TextStyle(
                            fontSize: 12, color: AppColors.textSecondary)),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _noteCtrl,
                      onChanged: (v) {
                        _note = v;
                        _save();
                      },
                      maxLines: 2,
                      decoration: const InputDecoration(
                        hintText: '「今天已经很努力了」',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _taskCard(_Task t) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => _toggle(t),
          child: Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.9),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: t.done ? AppColors.mint : AppColors.divider,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: t.done
                        ? AppColors.mint.withOpacity(0.3)
                        : const Color(0xFFF5FAFF),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(t.icon, style: const TextStyle(fontSize: 19)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        t.title,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: t.done
                              ? AppColors.textSecondary
                              : AppColors.navy,
                          decoration: t.done
                              ? TextDecoration.lineThrough
                              : TextDecoration.none,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(t.hint,
                          style: const TextStyle(
                              fontSize: 11, color: AppColors.textSecondary)),
                    ],
                  ),
                ),
                Icon(
                  t.done
                      ? Icons.check_circle
                      : Icons.radio_button_unchecked,
                  color: t.done ? AppColors.mint : AppColors.textSecondary,
                  size: 22,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 小鲸鱼形象：health 越低绷带越多、表情越蔫；痊愈时带笑
class _WhaleFigure extends StatelessWidget {
  final double health;
  final bool celebrating;
  const _WhaleFigure({required this.health, required this.celebrating});

  @override
  Widget build(BuildContext context) {
    final sad = health < 0.5;
    final happy = health >= 1 || celebrating;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 500),
          transform: Matrix4.translationValues(0, happy ? -6 : 0, 0),
          child: Text(
            happy ? '🐳' : '🐋',
            style: const TextStyle(fontSize: 96),
          ),
        ),
        const SizedBox(height: 2),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (sad) ...[
              const Text('🩹', style: TextStyle(fontSize: 22)),
              if (health < 0.25) const Text('🩹', style: TextStyle(fontSize: 22)),
            ],
            Text(
              happy ? '(๑>ᴗ<๑)' : sad ? '(´･･̥̥̥｀)' : '(｡•ᴗ-)_',
              style: TextStyle(
                  fontSize: 13,
                  color: happy ? AppColors.blue : AppColors.textSecondary),
            ),
          ],
        ),
      ],
    );
  }
}
