/// 备忘录实体
class Memo {
  final String id;
  final String title;
  final String content;
  final String category;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? remindAt;
  final String? repeatRule; // once / daily / weekly

  const Memo({
    required this.id,
    required this.title,
    required this.content,
    required this.category,
    required this.createdAt,
    required this.updatedAt,
    this.remindAt,
    this.repeatRule,
  });

  Memo copyWith({
    String? title,
    String? content,
    String? category,
    DateTime? remindAt,
    String? repeatRule,
    bool clearReminder = false,
  }) {
    return Memo(
      id: id,
      title: title ?? this.title,
      content: content ?? this.content,
      category: category ?? this.category,
      createdAt: createdAt,
      updatedAt: DateTime.now(),
      remindAt: clearReminder ? null : (remindAt ?? this.remindAt),
      repeatRule: clearReminder ? null : (repeatRule ?? this.repeatRule),
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'title': title,
        'content': content,
        'category': category,
        'created_at': createdAt.millisecondsSinceEpoch,
        'updated_at': updatedAt.millisecondsSinceEpoch,
        'remind_at': remindAt?.millisecondsSinceEpoch,
        'repeat_rule': repeatRule,
      };

  factory Memo.fromMap(Map<String, dynamic> map) => Memo(
        id: map['id'] as String,
        title: map['title'] as String,
        content: map['content'] as String,
        category: map['category'] as String? ?? '随手记',
        createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int),
        updatedAt: DateTime.fromMillisecondsSinceEpoch(map['updated_at'] as int),
        remindAt: map['remind_at'] != null
            ? DateTime.fromMillisecondsSinceEpoch(map['remind_at'] as int)
            : null,
        repeatRule: map['repeat_rule'] as String?,
      );
}
