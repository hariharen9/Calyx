import 'dart:convert';

enum ItemType { event, task, reminder, birthday }

const Map<ItemType, String> kTypeLabels = <ItemType, String>{
  ItemType.event: 'Event',
  ItemType.task: 'Task',
  ItemType.reminder: 'Reminder',
  ItemType.birthday: 'Birthday',
};

const Map<ItemType, String> kTypeIcons = <ItemType, String>{
  ItemType.event: 'cal',
  ItemType.task: 'tasks',
  ItemType.reminder: 'bell',
  ItemType.birthday: 'gift',
};

ItemType itemTypeFrom(String s) =>
    ItemType.values.firstWhere((t) => t.name == s, orElse: () => ItemType.event);

/// `{"unit":"day|week|month|year","every":1,"days":[0..6]}` — `days` only
/// applies to weekly repeats.
class Repeat {
  const Repeat({required this.unit, required this.every, this.days = const <int>[]});

  final String unit;
  final int every;
  final List<int> days;

  Repeat copyWith({String? unit, int? every, List<int>? days}) => Repeat(
        unit: unit ?? this.unit,
        every: every ?? this.every,
        days: days ?? this.days,
      );

  Map<String, Object?> toJson() => <String, Object?>{
        'unit': unit,
        'every': every,
        if (days.isNotEmpty) 'days': days,
      };

  factory Repeat.fromJson(Map<String, Object?> j) => Repeat(
        unit: (j['unit'] as String?) ?? 'week',
        every: (j['every'] as num?)?.toInt() ?? 1,
        days: ((j['days'] as List<Object?>?) ?? const <Object?>[])
            .map((e) => (e as num).toInt())
            .toList(),
      );

  String encode() => jsonEncode(toJson());

  @override
  bool operator ==(Object other) {
    if (other is! Repeat || other.unit != unit || other.every != every) return false;
    if (other.days.length != days.length) return false;
    for (var i = 0; i < days.length; i++) {
      if (days[i] != other.days[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(unit, every, Object.hashAll(days));
}

class Sub {
  const Sub({required this.t, this.d = false});

  final String t;
  final bool d;

  Sub copyWith({String? t, bool? d}) => Sub(t: t ?? this.t, d: d ?? this.d);

  Map<String, Object?> toJson() => <String, Object?>{'t': t, 'd': d};

  factory Sub.fromJson(Map<String, Object?> j) =>
      Sub(t: (j['t'] as String?) ?? '', d: (j['d'] as bool?) ?? false);

  @override
  bool operator ==(Object other) => other is Sub && other.t == t && other.d == d;

  @override
  int get hashCode => Object.hash(t, d);
}

class Item {
  const Item({
    required this.id,
    required this.type,
    required this.title,
    this.date,
    this.start,
    this.end,
    this.allDay = false,
    this.k = 1,
    this.loc,
    this.notes,
    this.repeat,
    this.pri,
    this.alert,
    this.done = false,
    this.subs = const <Sub>[],
    this.createdAt = 0,
    this.updatedAt = 0,
  });

  final String id;
  final ItemType type;
  final String title;
  final String? date;
  final String? start;
  final String? end;
  final bool allDay;
  final int k;
  final String? loc;
  final String? notes;
  final Repeat? repeat;
  final String? pri;

  /// Per-item alert override: `standard` or `loud`. Null inherits the global
  /// Settings preference. Voice capture uses `loud` for spoken alarms.
  final String? alert;
  final bool done;
  final List<Sub> subs;
  final int createdAt;
  final int updatedAt;

  Item copyWith({
    String? id,
    ItemType? type,
    String? title,
    Object? date = _unset,
    Object? start = _unset,
    Object? end = _unset,
    bool? allDay,
    int? k,
    Object? loc = _unset,
    Object? notes = _unset,
    Object? repeat = _unset,
    Object? pri = _unset,
    Object? alert = _unset,
    bool? done,
    List<Sub>? subs,
    int? createdAt,
    int? updatedAt,
  }) {
    return Item(
      id: id ?? this.id,
      type: type ?? this.type,
      title: title ?? this.title,
      date: identical(date, _unset) ? this.date : date as String?,
      start: identical(start, _unset) ? this.start : start as String?,
      end: identical(end, _unset) ? this.end : end as String?,
      allDay: allDay ?? this.allDay,
      k: k ?? this.k,
      loc: identical(loc, _unset) ? this.loc : loc as String?,
      notes: identical(notes, _unset) ? this.notes : notes as String?,
      repeat: identical(repeat, _unset) ? this.repeat : repeat as Repeat?,
      pri: identical(pri, _unset) ? this.pri : pri as String?,
      alert: identical(alert, _unset) ? this.alert : alert as String?,
      done: done ?? this.done,
      subs: subs ?? this.subs,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'type': type.name,
        'title': title,
        'date': date,
        'start': start,
        'end': end,
        'allDay': allDay,
        'k': k,
        'loc': loc,
        'notes': notes,
        'repeat': repeat?.toJson(),
        'pri': pri,
        'alert': alert,
        'done': done,
        'subs': subs.map((s) => s.toJson()).toList(),
      };

  factory Item.fromJson(Map<String, Object?> j) => Item(
        id: (j['id'] as String?) ?? '',
        type: itemTypeFrom((j['type'] as String?) ?? 'event'),
        title: (j['title'] as String?) ?? '',
        date: j['date'] as String?,
        start: j['start'] as String?,
        end: j['end'] as String?,
        allDay: (j['allDay'] as bool?) ?? false,
        k: (j['k'] as num?)?.toInt() ?? 1,
        loc: j['loc'] as String?,
        notes: j['notes'] as String?,
        repeat: j['repeat'] is Map
            ? Repeat.fromJson(Map<String, Object?>.from(j['repeat']! as Map))
            : null,
        pri: j['pri'] as String?,
        alert: j['alert'] as String?,
        done: (j['done'] as bool?) ?? false,
        subs: ((j['subs'] as List<Object?>?) ?? const <Object?>[])
            .map((e) => Sub.fromJson(Map<String, Object?>.from(e! as Map)))
            .toList(),
      );
}

const Object _unset = Object();
