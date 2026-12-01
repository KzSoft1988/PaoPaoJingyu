/// 小说实体（本地导入的一本书 + 阅读进度）
class Novel {
  final String id;
  final String title;
  final String? author;
  final String filePath;
  final int totalChars;
  final String? encoding;
  final int lastOffset;
  final int chapterCount;
  final DateTime createdAt;
  final DateTime updatedAt;

  const Novel({
    required this.id,
    required this.title,
    this.author,
    required this.filePath,
    this.totalChars = 0,
    this.encoding,
    this.lastOffset = 0,
    this.chapterCount = 0,
    required this.createdAt,
    required this.updatedAt,
  });

  /// 阅读百分比 0~100。
  int get progressPercent {
    if (totalChars <= 0) return 0;
    final v = (lastOffset / totalChars * 100).round();
    return v.clamp(0, 100);
  }

  Novel copyWith({
    String? title,
    String? author,
    String? filePath,
    int? totalChars,
    String? encoding,
    int? lastOffset,
    int? chapterCount,
  }) {
    return Novel(
      id: id,
      title: title ?? this.title,
      author: author ?? this.author,
      filePath: filePath ?? this.filePath,
      totalChars: totalChars ?? this.totalChars,
      encoding: encoding ?? this.encoding,
      lastOffset: lastOffset ?? this.lastOffset,
      chapterCount: chapterCount ?? this.chapterCount,
      createdAt: createdAt,
      updatedAt: DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'title': title,
        'author': author,
        'file_path': filePath,
        'total_chars': totalChars,
        'encoding': encoding,
        'last_offset': lastOffset,
        'chapter_count': chapterCount,
        'created_at': createdAt.millisecondsSinceEpoch,
        'updated_at': updatedAt.millisecondsSinceEpoch,
      };

  factory Novel.fromMap(Map<String, dynamic> map) => Novel(
        id: map['id'] as String,
        title: map['title'] as String,
        author: map['author'] as String?,
        filePath: map['file_path'] as String,
        totalChars: (map['total_chars'] as int?) ?? 0,
        encoding: map['encoding'] as String?,
        lastOffset: (map['last_offset'] as int?) ?? 0,
        chapterCount: (map['chapter_count'] as int?) ?? 0,
        createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int),
        updatedAt: DateTime.fromMillisecondsSinceEpoch(map['updated_at'] as int),
      );
}

/// 章节实体：仅记录标题与在全文中的起始字符偏移，内容仍从原文按偏移截取，
/// 不重复存储正文，避免导入大书时数据库膨胀。
class Chapter {
  final String id;
  final String novelId;
  final String title;
  final int startOffset;
  final int sortOrder;

  const Chapter({
    required this.id,
    required this.novelId,
    required this.title,
    required this.startOffset,
    required this.sortOrder,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'novel_id': novelId,
        'title': title,
        'start_offset': startOffset,
        'sort_order': sortOrder,
      };

  factory Chapter.fromMap(Map<String, dynamic> map) => Chapter(
        id: map['id'] as String,
        novelId: map['novel_id'] as String,
        title: map['title'] as String,
        startOffset: (map['start_offset'] as int?) ?? 0,
        sortOrder: (map['sort_order'] as int?) ?? 0,
      );
}
