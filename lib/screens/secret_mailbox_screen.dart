import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../core/constants.dart';
import '../data/database.dart';
import '../widgets/cute_background.dart';
import '../widgets/static_character.dart';

class _Letter {
  final String id;
  final String content;
  final String mood;
  final DateTime createdAt;
  _Letter({
    required this.id,
    required this.content,
    required this.mood,
    required this.createdAt,
  });

  factory _Letter.fromRow(Map<String, dynamic> row) => _Letter(
        id: row['id'] as String,
        content: row['content'] as String,
        mood: (row['mood'] as String?) ?? '',
        createdAt: DateTime.fromMillisecondsSinceEpoch(row['created_at'] as int),
      );
}

/// 树洞信箱：写给没有收件人的信。写完封存，只留给自己看，纯本地。
class SecretMailboxScreen extends StatefulWidget {
  const SecretMailboxScreen({super.key});

  @override
  State<SecretMailboxScreen> createState() => _SecretMailboxScreenState();
}

class _SecretMailboxScreenState extends State<SecretMailboxScreen> {
  final _ctrl = TextEditingController();
  String _mood = '想说就说';
  List<_Letter> _letters = [];
  bool _loaded = false;
  static const _moods = ['想说就说', '有点难过', '有点开心', '有点累', '很平静'];
  static const _uuid = Uuid();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final db = context.read<AppDatabase>();
    final rows = await db.database.then((d) =>
        d.query('secret_letters', orderBy: 'created_at DESC'));
    if (!mounted) return;
    setState(() {
      _letters = rows.map(_Letter.fromRow).toList();
      _loaded = true;
    });
  }

  Future<void> _seal() async {
    final text = _ctrl.text.trim();
    if (text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('先写点什么吧，小鲸鱼听着呢～')),
      );
      return;
    }
    final db = context.read<AppDatabase>();
    final now = DateTime.now();
    await db.database.then((d) => d.insert('secret_letters', {
          'id': _uuid.v4(),
          'content': text,
          'mood': _mood,
          'created_at': now.millisecondsSinceEpoch,
        }));
    _ctrl.clear();
    FocusScope.of(context).unfocus();
    await _load();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('封好啦，这封信只属于你 🫧'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _delete(_Letter letter) async {
    final db = context.read<AppDatabase>();
    await db.database.then((d) =>
        d.delete('secret_letters', where: 'id = ?', whereArgs: [letter.id]));
    await _load();
  }

  String _timeLabel(DateTime t) {
    final now = DateTime.now();
    final sameDay = t.year == now.year && t.month == now.month && t.day == now.day;
    final hm = '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    if (sameDay) return '今天 $hm';
    return '${t.month}月${t.day}日 $hm';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('树洞信箱'),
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
              child: Column(
                children: [
                  const StaticCharacter(state: CharacterState.waiting, size: 84),
                  const SizedBox(height: 6),
                  const Text(
                    '写封不用寄出的信',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: AppColors.navy,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    '想说什么都行，小鲸鱼替你收着，绝不外传。',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _ctrl,
                    maxLines: 5,
                    minLines: 3,
                    decoration: InputDecoration(
                      hintText: '亲爱的树洞…',
                      alignLabelWithHint: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final m in _moods)
                        ChoiceChip(
                          label: Text(m, style: const TextStyle(fontSize: 12)),
                          selected: _mood == m,
                          selectedColor: AppColors.sky.withOpacity(0.4),
                          onSelected: (_) => setState(() => _mood = m),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: FilledButton.icon(
                      onPressed: _seal,
                      icon: const Icon(Icons.mail_outline, size: 18),
                      label: const Text('封存进树洞'),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.blue,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                const Icon(Icons.inbox_outlined, size: 18, color: AppColors.blue),
                const SizedBox(width: 6),
                Text(
                  '已封存 ${_letters.length} 封信',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: AppColors.navy,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (!_loaded)
              const Center(child: CircularProgressIndicator())
            else if (_letters.isEmpty)
              Container(
                padding: const EdgeInsets.all(28),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.75),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: const Text(
                  '树洞还空着，写第一封信吧～',
                  style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
                ),
              )
            else
              for (final letter in _letters)
                Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF8EE),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.divider),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(_timeLabel(letter.createdAt),
                              style: const TextStyle(
                                  fontSize: 12, color: AppColors.textSecondary)),
                          if (letter.mood.isNotEmpty) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppColors.sky.withOpacity(0.25),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(letter.mood,
                                  style: const TextStyle(fontSize: 11)),
                            ),
                          ],
                          const Spacer(),
                          IconButton(
                            icon: const Icon(Icons.delete_outline,
                                size: 18, color: Colors.pinkAccent),
                            onPressed: () => _delete(letter),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(letter.content,
                          style: const TextStyle(
                              fontSize: 14, color: AppColors.navy, height: 1.5)),
                    ],
                  ),
                ),
          ],
        ),
      ),
    );
  }
}
