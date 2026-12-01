import 'package:uuid/uuid.dart';
import '../database.dart';
import '../models/novel.dart';

/// 小说书架 / 章节 / 阅读进度的本地持久化。
class NovelRepository {
  final AppDatabase _db;
  final _uuid = const Uuid();
  NovelRepository(this._db);

  Future<List<Novel>> list({String? keyword}) async {
    final db = await _db.database;
    final where = <String>[];
    final args = <dynamic>[];
    if (keyword != null && keyword.trim().isNotEmpty) {
      where.add('(title LIKE ? OR author LIKE ?)');
      final kw = '%${keyword.trim()}%';
      args.addAll([kw, kw]);
    }
    final rows = await db.query(
      'novels',
      where: where.isEmpty ? null : where.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'updated_at DESC',
    );
    return rows.map(Novel.fromMap).toList();
  }

  Future<Novel?> get(String id) async {
    final db = await _db.database;
    final rows = await db.query('novels', where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isEmpty ? null : Novel.fromMap(rows.first);
  }

  Future<Novel> insert({
    required String title,
    String? author,
    required String filePath,
    required int totalChars,
    String? encoding,
    required List<Chapter> chapters,
  }) async {
    final db = await _db.database;
    final now = DateTime.now();
    final novel = Novel(
      id: _uuid.v4(),
      title: title,
      author: author,
      filePath: filePath,
      totalChars: totalChars,
      encoding: encoding,
      chapterCount: chapters.length,
      createdAt: now,
      updatedAt: now,
    );
    await db.transaction((txn) async {
      await txn.insert('novels', novel.toMap());
      for (final c in chapters) {
        await txn.insert('chapters', c.toMap());
      }
    });
    return novel;
  }

  /// 保存阅读进度（字符偏移），并刷新 updated_at 用于"最近阅读"排序。
  Future<void> saveProgress(String id, int offset) async {
    final db = await _db.database;
    await db.update(
      'novels',
      {'last_offset': offset, 'updated_at': DateTime.now().millisecondsSinceEpoch},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> updateNovel(Novel novel) async {
    final db = await _db.database;
    await db.update('novels', novel.toMap(), where: 'id = ?', whereArgs: [novel.id]);
  }

  Future<void> delete(String id) async {
    final db = await _db.database;
    await db.transaction((txn) async {
      await txn.delete('chapters', where: 'novel_id = ?', whereArgs: [id]);
      await txn.delete('novels', where: 'id = ?', whereArgs: [id]);
    });
  }

  Future<List<Chapter>> chapters(String novelId) async {
    final db = await _db.database;
    final rows = await db.query(
      'chapters',
      where: 'novel_id = ?',
      whereArgs: [novelId],
      orderBy: 'sort_order ASC',
    );
    return rows.map(Chapter.fromMap).toList();
  }

  /// 整本重建章节（重新识别 / 手动重排后调用）。
  Future<void> replaceChapters(String novelId, List<Chapter> chapters) async {
    final db = await _db.database;
    await db.transaction((txn) async {
      await txn.delete('chapters', where: 'novel_id = ?', whereArgs: [novelId]);
      for (final c in chapters) {
        await txn.insert('chapters', c.toMap());
      }
      await txn.update(
        'novels',
        {
          'chapter_count': chapters.length,
          'updated_at': DateTime.now().millisecondsSinceEpoch,
        },
        where: 'id = ?',
        whereArgs: [novelId],
      );
    });
  }

  Future<Chapter> addChapter(String novelId, String title, int startOffset) async {
    final db = await _db.database;
    final existing = await chapters(novelId);
    final chapter = Chapter(
      id: _uuid.v4(),
      novelId: novelId,
      title: title.trim().isEmpty ? '新章节 ${existing.length + 1}' : title.trim(),
      startOffset: startOffset,
      sortOrder: existing.length,
    );
    await db.transaction((txn) async {
      await txn.insert('chapters', chapter.toMap());
      await txn.update(
        'novels',
        {'chapter_count': existing.length + 1},
        where: 'id = ?',
        whereArgs: [novelId],
      );
    });
    return chapter;
  }

  Future<void> deleteChapter(String novelId, String chapterId) async {
    final db = await _db.database;
    await db.transaction((txn) async {
      await txn.delete('chapters', where: 'id = ?', whereArgs: [chapterId]);
      final remaining = await txn.query('chapters',
          where: 'novel_id = ?', whereArgs: [novelId], orderBy: 'sort_order ASC');
      // 重排序号，保持连续
      for (var i = 0; i < remaining.length; i++) {
        await txn.update('chapters', {'sort_order': i},
            where: 'id = ?', whereArgs: [remaining[i]['id'] as String]);
      }
      await txn.update(
        'novels',
        {'chapter_count': remaining.length},
        where: 'id = ?',
        whereArgs: [novelId],
      );
    });
  }

  Future<void> renameChapter(String chapterId, String title) async {
    final db = await _db.database;
    await db.update('chapters', {'title': title},
        where: 'id = ?', whereArgs: [chapterId]);
  }
}
