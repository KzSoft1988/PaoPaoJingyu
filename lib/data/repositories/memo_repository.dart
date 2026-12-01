import 'package:uuid/uuid.dart';
import '../database.dart';
import '../models/memo.dart';

class MemoRepository {
  final AppDatabase _db;
  final _uuid = const Uuid();
  MemoRepository(this._db);

  Future<List<Memo>> list({String? keyword, String? category}) async {
    final db = await _db.database;
    final where = <String>[];
    final args = <dynamic>[];
    if (keyword != null && keyword.trim().isNotEmpty) {
      where.add('(title LIKE ? OR content LIKE ?)');
      args.addAll(['%${keyword.trim()}%', '%${keyword.trim()}%']);
    }
    if (category != null && category != '全部') {
      where.add('category = ?');
      args.add(category);
    }
    final rows = await db.query(
      'memos',
      where: where.isEmpty ? null : where.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'updated_at DESC',
    );
    return rows.map(Memo.fromMap).toList();
  }

  Future<List<String>> categories() async {
    final db = await _db.database;
    final rows = await db.rawQuery('SELECT DISTINCT category FROM memos');
    return rows.map((r) => r['category'] as String).toList()..sort();
  }

  Future<Memo> create({
    required String title,
    required String content,
    String category = '随手记',
    DateTime? remindAt,
    String? repeatRule,
  }) async {
    final now = DateTime.now();
    final memo = Memo(
      id: _uuid.v4(),
      title: title,
      content: content,
      category: category,
      createdAt: now,
      updatedAt: now,
      remindAt: remindAt,
      repeatRule: repeatRule,
    );
    final db = await _db.database;
    await db.insert('memos', memo.toMap());
    return memo;
  }

  Future<void> update(Memo memo) async {
    final db = await _db.database;
    await db.update('memos', memo.toMap(), where: 'id = ?', whereArgs: [memo.id]);
  }

  Future<void> delete(String id) async {
    final db = await _db.database;
    await db.delete('memos', where: 'id = ?', whereArgs: [id]);
  }

  /// 清空全部备忘。
  Future<int> clearAll() async {
    final db = await _db.database;
    return db.delete('memos');
  }

  /// 按当前过滤条件（分类 + 关键词）清除，返回删除条数。
  Future<int> clearFiltered({String? keyword, String? category}) async {
    final db = await _db.database;
    final where = <String>[];
    final args = <dynamic>[];
    if (keyword != null && keyword.trim().isNotEmpty) {
      where.add('(title LIKE ? OR content LIKE ?)');
      final kw = '%${keyword.trim()}%';
      args.addAll([kw, kw]);
    }
    if (category != null && category != '全部') {
      where.add('category = ?');
      args.add(category);
    }
    return db.delete(
      'memos',
      where: where.isEmpty ? null : where.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
    );
  }

  /// 删除自定义分类：把该分类下的备忘迁回默认分类，标签随之消失。
  Future<int> deleteCategory(String category,
      {String toCategory = '随手记'}) async {
    if (category == toCategory) return 0;
    final db = await _db.database;
    return db.update(
      'memos',
      {
        'category': toCategory,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'category = ?',
      whereArgs: [category],
    );
  }

  /// 取未来最近一条带提醒的备忘（用于挂件状态同步）
  Future<Memo?> nextReminder() async {
    final db = await _db.database;
    final rows = await db.query(
      'memos',
      where: 'remind_at IS NOT NULL AND remind_at > ?',
      whereArgs: [DateTime.now().millisecondsSinceEpoch],
      orderBy: 'remind_at ASC',
      limit: 1,
    );
    return rows.isEmpty ? null : Memo.fromMap(rows.first);
  }
}
