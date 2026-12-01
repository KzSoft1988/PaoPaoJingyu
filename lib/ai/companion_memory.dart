import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../data/database.dart';

class CompanionMemory {
  final String id;
  final String summary;
  final String place;
  final String event;
  final String emotion;
  final DateTime createdAt;

  CompanionMemory({
    required this.id,
    required this.summary,
    required this.place,
    required this.event,
    required this.emotion,
    required this.createdAt,
  });

  factory CompanionMemory.fromRow(Map<String, dynamic> row) => CompanionMemory(
        id: row['id'] as String,
        summary: row['summary'] as String,
        place: (row['place'] as String?) ?? '',
        event: (row['event'] as String?) ?? '',
        emotion: (row['emotion'] as String?) ?? '',
        createdAt: DateTime.fromMillisecondsSinceEpoch(row['created_at'] as int),
      );

  /// 用于注入 AI 上下文的一行摘要：时间·地点·事件·情感
  String get asContext {
    final time = '${createdAt.month}/${createdAt.day}';
    final buf = StringBuffer('$time $place $event');
    if (emotion.isNotEmpty) buf.write('（$emotion）');
    return buf.toString();
  }
}

/// 本地轻量记忆体：基于 SQLite，只存压缩后的短记忆，不联网、不上传。
class CompanionMemoryStore {
  final AppDatabase _db;
  static const _uuid = Uuid();
  /// 最多注入多少条记忆给 AI（防止上下文过长）
  static const maxContextMemories = 12;

  CompanionMemoryStore(this._db);

  static CompanionMemoryStore of(dynamic context) =>
      CompanionMemoryStore(Provider.of<AppDatabase>(context, listen: false));

  Future<void> add({
    required String summary,
    required String place,
    required String event,
    required String emotion,
  }) async {
    final db = await _db.database;
    await db.insert('companion_memories', {
      'id': _uuid.v4(),
      'summary': summary,
      'place': place,
      'event': event,
      'emotion': emotion,
      'created_at': DateTime.now().millisecondsSinceEpoch,
    });
  }

  Future<List<CompanionMemory>> recent({int limit = 50}) async {
    final db = await _db.database;
    final rows = await db.query(
      'companion_memories',
      orderBy: 'created_at DESC',
      limit: limit,
    );
    return rows.map(CompanionMemory.fromRow).toList();
  }

  /// 取最近 N 条作为 AI 上下文（倒序 -> 正序，读起来自然）
  Future<List<String>> contextLines() async {
    final items = await recent(limit: maxContextMemories);
    return items.reversed.map((m) => m.asContext).toList();
  }

  Future<void> clear() async {
    final db = await _db.database;
    await db.delete('companion_memories');
  }
}
