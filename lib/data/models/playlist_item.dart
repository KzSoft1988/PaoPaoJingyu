/// 心情歌单条目
class PlaylistItem {
  final String id;
  final String title; // 歌名（必填）
  final String? artist; // 歌手（可空）
  final String mood; // 关联心情标签
  final bool done; // 是否已满足她
  final String? localPath; // 关联的本地音乐文件路径
  final DateTime createdAt;

  const PlaylistItem({
    required this.id,
    required this.title,
    this.artist,
    this.mood = '随便听听',
    this.done = false,
    this.localPath,
    required this.createdAt,
  });

  PlaylistItem copyWith({
    String? title,
    String? artist,
    String? mood,
    bool? done,
    String? localPath,
    bool clearLocalPath = false,
  }) {
    return PlaylistItem(
      id: id,
      title: title ?? this.title,
      artist: artist ?? this.artist,
      mood: mood ?? this.mood,
      done: done ?? this.done,
      localPath: clearLocalPath ? null : (localPath ?? this.localPath),
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'title': title,
        'artist': artist,
        'mood': mood,
        'done': done ? 1 : 0,
        'local_path': localPath,
        'created_at': createdAt.millisecondsSinceEpoch,
      };

  factory PlaylistItem.fromMap(Map<String, dynamic> map) => PlaylistItem(
        id: map['id'] as String,
        title: map['title'] as String,
        artist: map['artist'] as String?,
        mood: map['mood'] as String? ?? '随便听听',
        done: (map['done'] as int?) == 1,
        localPath: map['local_path'] as String?,
        createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int),
      );
}
