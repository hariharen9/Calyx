import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'item.dart';

enum RoutineKind { checklist, daypack }

/// One item or block inside a [Routine].
@immutable
class RoutineStep {
  const RoutineStep({
    required this.title,
    this.type = ItemType.task,
    this.start,
    this.durationMin = 30,
    this.pri = 'med',
    this.subs = const <String>[],
  });

  final String title;
  final ItemType type;
  final String? start; // HH:mm for daypack events
  final int durationMin;
  final String pri;
  final List<String> subs;

  Map<String, Object?> toJson() => <String, Object?>{
        'title': title,
        'type': type.name,
        if (start != null) 'start': start,
        'durationMin': durationMin,
        'pri': pri,
        if (subs.isNotEmpty) 'subs': subs,
      };

  static RoutineStep fromJson(Map<String, Object?> j) => RoutineStep(
        title: (j['title'] as String?) ?? '',
        type: ItemType.values.firstWhere(
          (t) => t.name == j['type'],
          orElse: () => ItemType.task,
        ),
        start: j['start'] as String?,
        durationMin: (j['durationMin'] as num?)?.toInt() ?? 30,
        pri: (j['pri'] as String?) ?? 'med',
        subs: (j['subs'] as List<Object?>?)?.map((e) => '$e').toList() ?? const <String>[],
      );
}

/// Reusable checklist pack or day-block routine template.
@immutable
class Routine {
  const Routine({
    required this.id,
    required this.title,
    this.kind = RoutineKind.checklist,
    this.icon = 'tasks',
    this.k = 1,
    this.steps = const <RoutineStep>[],
    this.usageCount = 0,
    this.lastUsedAt,
  });

  final String id;
  final String title;
  final RoutineKind kind;
  final String icon;
  final int k;
  final List<RoutineStep> steps;
  final int usageCount;
  final int? lastUsedAt;

  Routine copyWith({
    String? id,
    String? title,
    RoutineKind? kind,
    String? icon,
    int? k,
    List<RoutineStep>? steps,
    int? usageCount,
    int? lastUsedAt,
  }) =>
      Routine(
        id: id ?? this.id,
        title: title ?? this.title,
        kind: kind ?? this.kind,
        icon: icon ?? this.icon,
        k: k ?? this.k,
        steps: steps ?? this.steps,
        usageCount: usageCount ?? this.usageCount,
        lastUsedAt: lastUsedAt ?? this.lastUsedAt,
      );

  String encodeSteps() => jsonEncode(steps.map((s) => s.toJson()).toList());

  static List<RoutineStep> decodeSteps(String raw) {
    try {
      final list = jsonDecode(raw) as List<Object?>;
      return list.whereType<Map<String, Object?>>().map(RoutineStep.fromJson).toList();
    } on Object {
      return const <RoutineStep>[];
    }
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'title': title,
        'kind': kind.name,
        'icon': icon,
        'k': k,
        'steps': steps.map((s) => s.toJson()).toList(),
        'usageCount': usageCount,
        'lastUsedAt': lastUsedAt,
      };

  static Routine fromJson(Map<String, Object?> j) => Routine(
        id: j['id'] as String,
        title: (j['title'] as String?) ?? 'Routine',
        kind: RoutineKind.values.firstWhere(
          (k) => k.name == j['kind'],
          orElse: () => RoutineKind.checklist,
        ),
        icon: (j['icon'] as String?) ?? 'tasks',
        k: (j['k'] as num?)?.toInt() ?? 1,
        steps: (j['steps'] as List<Object?>?)
                ?.whereType<Map<String, Object?>>()
                .map(RoutineStep.fromJson)
                .toList() ??
            const <RoutineStep>[],
        usageCount: (j['usageCount'] as num?)?.toInt() ?? 0,
        lastUsedAt: (j['lastUsedAt'] as num?)?.toInt(),
      );
}

/// Optional starter packs shown in the Templates / Routines browser.
const List<Routine> kStarterRoutines = <Routine>[
  Routine(
    id: 'starter-morning-reset',
    title: 'Morning Focus Routine',
    kind: RoutineKind.daypack,
    icon: 'spark',
    k: 2,
    steps: <RoutineStep>[
      RoutineStep(title: 'Plan top 3 priorities', type: ItemType.event, start: '08:30', durationMin: 15),
      RoutineStep(title: 'Deep work block', type: ItemType.event, start: '09:00', durationMin: 90),
      RoutineStep(title: 'Inbox & messages sweep', type: ItemType.event, start: '11:00', durationMin: 30),
    ],
  ),
  Routine(
    id: 'starter-sunday-reset',
    title: 'Sunday Weekly Reset',
    kind: RoutineKind.daypack,
    icon: 'cal',
    k: 1,
    steps: <RoutineStep>[
      RoutineStep(title: 'Tidy workspace', type: ItemType.event, start: '10:00', durationMin: 30),
      RoutineStep(title: 'Weekly calendar & task review', type: ItemType.event, start: '10:30', durationMin: 45),
      RoutineStep(title: 'Groceries & meal prep', type: ItemType.event, start: '17:00', durationMin: 60),
    ],
  ),
  Routine(
    id: 'starter-travel-packing',
    title: 'Travel Packing List',
    kind: RoutineKind.checklist,
    icon: 'tasks',
    k: 4,
    steps: <RoutineStep>[
      RoutineStep(title: 'Passport & IDs'),
      RoutineStep(title: 'Phone & laptop chargers'),
      RoutineStep(title: 'Medications & toiletries'),
      RoutineStep(title: 'Weather-appropriate layers'),
      RoutineStep(title: 'Headphones & power bank'),
    ],
  ),
];
