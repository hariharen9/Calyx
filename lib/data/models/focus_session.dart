import 'package:flutter/foundation.dart';

enum FocusStatus { running, paused, completed, canceled }

/// A deep-focus session tied optionally to an [Item] (task/event).
@immutable
class FocusSession {
  const FocusSession({
    required this.id,
    this.itemId,
    required this.title,
    required this.plannedMinutes,
    this.actualSeconds = 0,
    required this.startedAt,
    this.endedAt,
    required this.date,
    this.startHm,
    this.endHm,
    this.status = FocusStatus.running,
    this.k = 1,
  });

  final String id;
  final String? itemId;
  final String title;
  final int plannedMinutes;
  final int actualSeconds;
  final int startedAt;
  final int? endedAt;
  final String date;
  final String? startHm;
  final String? endHm;
  final FocusStatus status;
  final int k;

  int get plannedSeconds => plannedMinutes * 60;

  FocusSession copyWith({
    String? id,
    String? itemId,
    String? title,
    int? plannedMinutes,
    int? actualSeconds,
    int? startedAt,
    int? endedAt,
    bool clearEndedAt = false,
    String? date,
    String? startHm,
    String? endHm,
    bool clearEndHm = false,
    FocusStatus? status,
    int? k,
  }) =>
      FocusSession(
        id: id ?? this.id,
        itemId: itemId ?? this.itemId,
        title: title ?? this.title,
        plannedMinutes: plannedMinutes ?? this.plannedMinutes,
        actualSeconds: actualSeconds ?? this.actualSeconds,
        startedAt: startedAt ?? this.startedAt,
        endedAt: clearEndedAt ? null : (endedAt ?? this.endedAt),
        date: date ?? this.date,
        startHm: startHm ?? this.startHm,
        endHm: clearEndHm ? null : (endHm ?? this.endHm),
        status: status ?? this.status,
        k: k ?? this.k,
      );

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'itemId': itemId,
        'title': title,
        'plannedMinutes': plannedMinutes,
        'actualSeconds': actualSeconds,
        'startedAt': startedAt,
        'endedAt': endedAt,
        'date': date,
        'startHm': startHm,
        'endHm': endHm,
        'status': status.name,
        'k': k,
      };

  static FocusSession fromJson(Map<String, Object?> j) => FocusSession(
        id: j['id'] as String,
        itemId: j['itemId'] as String?,
        title: (j['title'] as String?) ?? 'Focus',
        plannedMinutes: (j['plannedMinutes'] as num?)?.toInt() ?? 25,
        actualSeconds: (j['actualSeconds'] as num?)?.toInt() ?? 0,
        startedAt: (j['startedAt'] as num?)?.toInt() ?? 0,
        endedAt: (j['endedAt'] as num?)?.toInt(),
        date: (j['date'] as String?) ?? '',
        startHm: j['startHm'] as String?,
        endHm: j['endHm'] as String?,
        status: FocusStatus.values.firstWhere(
          (s) => s.name == j['status'],
          orElse: () => FocusStatus.completed,
        ),
        k: (j['k'] as num?)?.toInt() ?? 1,
      );
}
