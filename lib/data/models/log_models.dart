class LogDef {
  const LogDef({
    required this.id,
    required this.name,
    required this.icon,
    required this.target,
    this.k = 1,
    this.createdAt = 0,
    this.updatedAt = 0,
  });

  final String id;
  final String name;
  final String icon;
  final int target;
  final int k;
  final int createdAt;
  final int updatedAt;

  LogDef copyWith({
    String? id,
    String? name,
    String? icon,
    int? target,
    int? k,
    int? createdAt,
    int? updatedAt,
  }) =>
      LogDef(
        id: id ?? this.id,
        name: name ?? this.name,
        icon: icon ?? this.icon,
        target: target ?? this.target,
        k: k ?? this.k,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'name': name,
        'icon': icon,
        'target': target,
        'k': k,
      };

  factory LogDef.fromJson(Map<String, Object?> j) => LogDef(
        id: (j['id'] as String?) ?? '',
        name: (j['name'] as String?) ?? '',
        icon: (j['icon'] as String?) ?? 'scissors',
        target: (j['target'] as num?)?.toInt() ?? 1,
        k: (j['k'] as num?)?.toInt() ?? 1,
      );
}

class LogEntry {
  const LogEntry({
    required this.id,
    required this.logId,
    required this.d,
    this.cost = 0,
    this.note = '',
    this.createdAt = 0,
    this.updatedAt = 0,
  });

  final String id;
  final String logId;
  final String d;
  final double cost;
  final String note;
  final int createdAt;
  final int updatedAt;

  LogEntry copyWith({
    String? id,
    String? logId,
    String? d,
    double? cost,
    String? note,
    int? createdAt,
    int? updatedAt,
  }) =>
      LogEntry(
        id: id ?? this.id,
        logId: logId ?? this.logId,
        d: d ?? this.d,
        cost: cost ?? this.cost,
        note: note ?? this.note,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'd': d,
        'cost': cost,
        'note': note,
      };

  factory LogEntry.fromJson(Map<String, Object?> j, {required String logId}) => LogEntry(
        id: (j['id'] as String?) ?? '',
        logId: logId,
        d: (j['d'] as String?) ?? '',
        cost: (j['cost'] as num?)?.toDouble() ?? 0,
        note: (j['note'] as String?) ?? '',
      );
}
