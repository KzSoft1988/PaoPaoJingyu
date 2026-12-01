import 'package:uuid/uuid.dart';
import '../database.dart';
import '../models/playlist_item.dart';

class PlaylistRepository {
  final AppDatabase _db;
  final _uuid = const Uuid();
  PlaylistRepository(this._db);

  Future<List<PlaylistItem>> list(
      {String? mood, String? keyword, bool onlyPending = false}) async {
    final db = await _db.database;
    final where = <String>[];
    final args = <dynamic>[];
    if (onlyPending) where.add('done = 0');
    if (mood != null && mood != '全部') {
      where.add('mood = ?');
      args.add(mood);
    }
    if (keyword != null && keyword.trim().isNotEmpty) {
      where.add('(title LIKE ? OR artist LIKE ?)');
      final kw = '%${keyword.trim()}%';
      args.addAll([kw, kw]);
    }
    final rows = await db.query(
      'playlist',
      where: where.isEmpty ? null : where.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'created_at DESC',
    );
    return rows.map(PlaylistItem.fromMap).toList();
  }

  Future<PlaylistItem> create(String title,
      {String? artist, String mood = '随便听听', String? localPath}) async {
    final item = PlaylistItem(
      id: _uuid.v4(),
      title: title,
      artist: artist,
      mood: mood,
      localPath: localPath,
      createdAt: DateTime.now(),
    );
    final db = await _db.database;
    await db.insert('playlist', item.toMap());
    return item;
  }

  Future<void> addAll(List<PlaylistItem> items) async {
    final db = await _db.database;
    final batch = db.batch();
    for (final item in items) {
      batch.insert('playlist', item.toMap());
    }
    await batch.commit(noResult: true);
  }

  Future<void> update(PlaylistItem item) async {
    final db = await _db.database;
    await db.update('playlist', item.toMap(), where: 'id = ?', whereArgs: [item.id]);
  }

  Future<void> delete(String id) async {
    final db = await _db.database;
    await db.delete('playlist', where: 'id = ?', whereArgs: [id]);
  }

  /// 清空全部歌曲。
  Future<int> clearAll() async {
    final db = await _db.database;
    return db.delete('playlist');
  }

  /// 按当前过滤条件（心情 + 关键词）清除，返回删除条数。
  Future<int> clearFiltered({String? mood, String? keyword}) async {
    final db = await _db.database;
    final where = <String>[];
    final args = <dynamic>[];
    if (mood != null && mood != '全部') {
      where.add('mood = ?');
      args.add(mood);
    }
    if (keyword != null && keyword.trim().isNotEmpty) {
      where.add('(title LIKE ? OR artist LIKE ?)');
      final kw = '%${keyword.trim()}%';
      args.addAll([kw, kw]);
    }
    return db.delete(
      'playlist',
      where: where.isEmpty ? null : where.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
    );
  }
}
