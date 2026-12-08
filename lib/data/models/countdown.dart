class Countdown {
  const Countdown({
    required this.id,
    required this.title,
    required this.date,
    required this.emoji,
    required this.created,
    this.updatedAt = 0,
  });

  final String id;
  final String title;
  final String date;
  final String emoji;
  final String created;
  final int updatedAt;

  Countdown copyWith({
    String? id,
    String? title,
    String? date,
    String? emoji,
    String? created,
    int? updatedAt,
  }) =>
      Countdown(
        id: id ?? this.id,
        title: title ?? this.title,
        date: date ?? this.date,
        emoji: emoji ?? this.emoji,
        created: created ?? this.created,
        updatedAt: updatedAt ?? this.updatedAt,
      );

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'title': title,
        'date': date,
        'emoji': emoji,
        'created': created,
      };

  factory Countdown.fromJson(Map<String, Object?> j) => Countdown(
        id: (j['id'] as String?) ?? '',
        title: (j['title'] as String?) ?? '',
        date: (j['date'] as String?) ?? '',
        emoji: (j['emoji'] as String?) ?? '🎯',
        created: (j['created'] as String?) ?? '',
      );
}
