/// 一条备忘录。字段与 notes 表一一对应。
class Note {
  const Note({
    required this.id,
    required this.title,
    required this.body,
    required this.pinned,
    required this.updatedAt,
  });

  final int id;
  final String title;
  final String body;
  final bool pinned;
  final DateTime updatedAt;

  /// 数据库行 -> 模型。pinned 在表里是 INT，这里转成 bool。
  factory Note.fromMap(Map<String, Object?> map) {
    return Note(
      id: map['id'] as int,
      title: map['title'] as String? ?? '',
      body: map['body'] as String? ?? '',
      pinned: (map['pinned'] as int? ?? 0) == 1,
      updatedAt:
          DateTime.tryParse(map['updatedAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }

  Note copyWith({bool? pinned}) {
    return Note(
      id: id,
      title: title,
      body: body,
      pinned: pinned ?? this.pinned,
      updatedAt: updatedAt,
    );
  }
}
