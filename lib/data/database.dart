import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// 本地 SQLite 数据库（备忘录 / 歌单 / 键值设置）
class AppDatabase {
  static final AppDatabase _instance = AppDatabase._internal();
  factory AppDatabase() => _instance;
  AppDatabase._internal();

  Database? _db;

  /// 当前 schema 版本；覆盖安装时通过 onUpgrade 迁移，避免数据丢失。
  static const int schemaVersion = 5;

  Future<Database> get database async {
    if (_db != null) return _db!;
    final dir = await getDatabasesPath();
    final path = p.join(dir, 'bubble_whale.db');
    _db = await openDatabase(
      path,
      version: schemaVersion,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
    return _db!;
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE memos (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        content TEXT NOT NULL,
        category TEXT NOT NULL DEFAULT '随手记',
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        remind_at INTEGER,
        repeat_rule TEXT
      )
    ''');
    await db.execute('''
      CREATE TABLE playlist (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        artist TEXT,
        mood TEXT NOT NULL DEFAULT '随便听听',
        done INTEGER NOT NULL DEFAULT 0,
        local_path TEXT,
        created_at INTEGER NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE kv (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');
    await db.execute('CREATE INDEX idx_memos_remind ON memos(remind_at)');
    _createNovelTables(db);
    _createCompanionTables(db);
  }

  /// 陪伴相关表（v5 引入）：树洞信箱、语音小结、悄悄话记忆体
  Future<void> _createCompanionTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS secret_letters (
        id TEXT PRIMARY KEY,
        content TEXT NOT NULL,
        mood TEXT,
        created_at INTEGER NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS voice_notes (
        id TEXT PRIMARY KEY,
        path TEXT NOT NULL,
        duration_sec INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS companion_memories (
        id TEXT PRIMARY KEY,
        summary TEXT NOT NULL,
        place TEXT,
        event TEXT,
        emotion TEXT,
        created_at INTEGER NOT NULL
      )
    ''');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_companion_mem_time ON companion_memories(created_at)');
  }

  /// 小说书架 + 章节表（v4 引入，onCreate 与 onUpgrade 共用）。
  Future<void> _createNovelTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS novels (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        author TEXT,
        file_path TEXT NOT NULL,
        total_chars INTEGER NOT NULL DEFAULT 0,
        encoding TEXT,
        last_offset INTEGER NOT NULL DEFAULT 0,
        chapter_count INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS chapters (
        id TEXT PRIMARY KEY,
        novel_id TEXT NOT NULL,
        title TEXT NOT NULL,
        start_offset INTEGER NOT NULL DEFAULT 0,
        sort_order INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_chapters_novel ON chapters(novel_id, sort_order)');
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    // v1 -> v2: 增加 mood / done 字段（保留既有数据）
    if (oldVersion < 2) {
      final cols = await db.rawQuery('PRAGMA table_info(playlist)');
      final names = cols.map((c) => c['name'] as String).toSet();
      if (!names.contains('mood')) {
        await db.execute("ALTER TABLE playlist ADD COLUMN mood TEXT NOT NULL DEFAULT '随便听听'");
      }
      if (!names.contains('done')) {
        await db.execute('ALTER TABLE playlist ADD COLUMN done INTEGER NOT NULL DEFAULT 0');
      }
    }
    // v2 -> v3: 歌单条目关联本地音乐文件
    if (oldVersion < 3) {
      final cols = await db.rawQuery('PRAGMA table_info(playlist)');
      final names = cols.map((c) => c['name'] as String).toSet();
      if (!names.contains('local_path')) {
        await db.execute('ALTER TABLE playlist ADD COLUMN local_path TEXT');
      }
    }
    // v3 -> v4: 小说书架与章节表（保留既有数据）
    if (oldVersion < 4) {
      await _createNovelTables(db);
    }
    // v4 -> v5: 陪伴相关表（树洞信箱/语音小结/悄悄话记忆体）
    if (oldVersion < 5) {
      await _createCompanionTables(db);
    }
  }

  Future<String?> getSetting(String key) async {
    final db = await database;
    final rows = await db.query('kv', where: 'key = ?', whereArgs: [key], limit: 1);
    return rows.isEmpty ? null : rows.first['value'] as String;
  }

  Future<void> setSetting(String key, String value) async {
    final db = await database;
    await db.insert('kv', {'key': key, 'value': value},
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> deleteSetting(String key) async {
    final db = await database;
    await db.delete('kv', where: 'key = ?', whereArgs: [key]);
  }

  /// 危险操作：仅用于「忘记密码且无恢复码」时的清空数据。
  Future<void> wipeAll() async {
    final db = await database;
    await db.delete('memos');
    await db.delete('playlist');
    await db.delete('chapters');
    await db.delete('novels');
    await db.delete('secret_letters');
    await db.delete('voice_notes');
    await db.delete('companion_memories');
    await db.delete('kv');
  }

  Future<void> close() async {
    await _db?.close();
    _db = null;
  }
}
