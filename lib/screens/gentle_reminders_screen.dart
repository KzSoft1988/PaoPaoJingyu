import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/constants.dart';
import '../notifications/notification_service.dart';
import '../widgets/cute_background.dart';
import '../widgets/static_character.dart';

class _ReminderKind {
  final String key;
  final String label;
  final String emoji;
  final int minutes;
  final List<String> messages;
  final Color color;
  const _ReminderKind({
    required this.key,
    required this.label,
    required this.emoji,
    required this.minutes,
    required this.messages,
    required this.color,
  });
}

/// 温柔提醒：喝水/起身/休息的循环小闹钟，文案软软的，用本地通知实现。
class GentleRemindersScreen extends StatefulWidget {
  const GentleRemindersScreen({super.key});

  @override
  State<GentleRemindersScreen> createState() => _GentleRemindersScreenState();
}

class _GentleRemindersScreenState extends State<GentleRemindersScreen> {
  static const _kinds = <_ReminderKind>[
    _ReminderKind(
      key: 'water',
      label: '喝水',
      emoji: '💧',
      minutes: 60,
      color: Color(0xFFD6ECFF),
      messages: ['喝口水吧，别让小鲸鱼干着～', '咕噜一口水，身体会谢谢你 💧'],
    ),
    _ReminderKind(
      key: 'stand',
      label: '起身活动',
      emoji: '🌿',
      minutes: 90,
      color: Color(0xFFE3F7E9),
      messages: ['坐太久啦，站起来伸个懒腰～', '动一动，肩颈会舒服一点 🌿'],
    ),
    _ReminderKind(
      key: 'rest',
      label: '休息眼睛',
      emoji: '👀',
      minutes: 45,
      color: Color(0xFFFFF0C2),
      messages: ['看看远处吧，让眼睛歇一会儿～', '眨眨眼，远处有风景等你 👀'],
    ),
  ];

  // 通知 id 固定区间，避免和备忘提醒冲突
  static const _idBase = {'water': 6001, 'stand': 6002, 'rest': 6003};
  final Map<String, bool> _enabled = {'water': false, 'stand': false, 'rest': false};
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    for (final k in _kinds) {
      _enabled[k.key] = prefs.getBool('gentle_reminder_${k.key}') ?? false;
    }
    if (mounted) setState(() => _loaded = true);
  }

  Future<void> _toggle(_ReminderKind kind, bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('gentle_reminder_${kind.key}', value);
    final notifier = NotificationService();
    if (value) {
      // 从现在起，每 interval 分钟重复一次（用每日固定点近似 + 短周期循环）
      // 这里用 scheduleDaily 的整点近似：从当前时刻起每 N 分钟，通过多个每日提醒覆盖。
      final now = TimeOfDay.now();
      for (var i = 0; i < 24 * 60 ~/ kind.minutes; i++) {
        final totalMin = now.hour * 60 + now.minute + i * kind.minutes;
        final h = (totalMin ~/ 60) % 24;
        final m = totalMin % 60;
        await notifier.scheduleDaily(
          id: _idBase[kind.key]! + i,
          title: '${kind.emoji} ${kind.label}时间到',
          body: kind.messages[i % kind.messages.length],
          time: TimeOfDay(hour: h, minute: m),
        );
      }
    } else {
      for (var i = 0; i < 24 * 60 ~/ kind.minutes; i++) {
        await notifier.cancel(_idBase[kind.key]! + i);
      }
    }
    if (mounted) setState(() => _enabled[kind.key] = value);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('温柔提醒'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: CuteBackground(
        withBubbles: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 30),
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.92),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: AppColors.divider),
              ),
              child: Row(
                children: [
                  const StaticCharacter(state: CharacterState.happy, size: 70),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('小鲸鱼轻声提醒你',
                            style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: AppColors.navy)),
                        SizedBox(height: 4),
                        Text('不吵不闹，到点悄悄冒个泡泡～',
                            style: TextStyle(
                                fontSize: 12, color: AppColors.textSecondary)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            if (!_loaded)
              const Center(child: CircularProgressIndicator())
            else
              for (final kind in _kinds)
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.92),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.divider),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: kind.color,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(kind.emoji, style: const TextStyle(fontSize: 24)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(kind.label,
                                style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.navy)),
                            const SizedBox(height: 3),
                            Text('每 ${kind.minutes} 分钟一次',
                                style: const TextStyle(
                                    fontSize: 12, color: AppColors.textSecondary)),
                          ],
                        ),
                      ),
                      Switch(
                        value: _enabled[kind.key] ?? false,
                        activeColor: AppColors.blue,
                        onChanged: (v) => _toggle(kind, v),
                      ),
                    ],
                  ),
                ),
            const SizedBox(height: 8),
            const Text(
              '提示：首次开启若没收到提醒，请到「设置 → 权限与保活引导」里允许通知。',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}
