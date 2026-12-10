import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';

import '../../core/theme/tokens.dart';
import '../../core/time/date_utils.dart';
import '../../core/time/formatters.dart';
import '../../data/models/countdown.dart';
import '../../data/models/item.dart';
import '../../domain/queries.dart';

/// Builds the compact JSON snapshot consumed by the 6 Android home-screen
/// AppWidgetProviders (`Todo`, `Calendar`, `Countdown`, `Agenda`, `QuickAdd`, `Glance`).
Map<String, Object?> buildWidgetSnapshot({
  required CalyxTokens tokens,
  required String today,
  required String hour,
  required int weekStart,
  required List<Item> items,
  required List<Countdown> countdowns,
  DateTime? now,
}) {
  final tDate = pd(today);
  final firstOfMonth = DateTime(tDate.year, tDate.month, 1);
  final off = (firstOfMonth.weekday % 7 - weekStart + 7) % 7;
  final gridStart = addD(firstOfMonth, -off);

  // 1. Open tasks due today or overdue (sorted overdue first, then priority).
  int priRank(String? p) => switch (p) {
        'high' => 0,
        'med' => 1,
        _ => 2,
      };
  final openDueTasks = items
      .where((i) => i.type == ItemType.task && !i.done && i.date != null && i.date!.compareTo(today) <= 0)
      .toList()
    ..sort((a, b) {
      final dc = a.date!.compareTo(b.date!);
      if (dc != 0) return dc;
      return priRank(a.pri).compareTo(priRank(b.pri));
    });

  // 2. Upcoming countdowns & birthdays.
  final upcomingCds = countdowns.where((c) => c.date.compareTo(today) >= 0).toList()
    ..sort((a, b) => a.date.compareTo(b.date));

  // 3. Upcoming agenda items over the next 14 days.
  final agendaItems = <Map<String, Object?>>[];
  for (var i = 0; i < 14 && agendaItems.length < 6; i++) {
    final k = addKey(today, i);
    for (final it in itemsOn(items, k)) {
      if (agendaItems.length >= 6) break;
      final c = colOf(it, tokens.ck, tokens.hi, tokens.md, tokens.lo);
      agendaItems.add(<String, Object?>{
        'id': it.id,
        'title': it.title,
        'date': k,
        'dayLabel': dayLabel(k, today: today, short: true),
        'time': it.allDay || it.type == ItemType.birthday
            ? 'All day'
            : (it.start != null ? fmtT(it.start, hour: hour) : 'Anytime'),
        'type': it.type.name,
        'color': c.toARGB32(),
      });
    }
  }

  // 4. 42-cell month grid for the Calendar widget.
  final cells = <Map<String, Object?>>[];
  for (var i = 0; i < 42; i++) {
    final d = addD(gridStart, i);
    final k = ymd(d);
    cells.add(<String, Object?>{
      'day': d.day,
      'inMonth': d.month == tDate.month,
      'isToday': k == today,
      'hasItems': itemsOn(items, k).isNotEmpty,
    });
  }

  // 5. Today at a glance (events, tasks done, free time, and 07:00-23:00 timeline blocks).
  final nowDt = now ?? DateTime.now();
  final todayItems = itemsOn(items, today);
  final todayEvents = todayItems.where((i) => i.type == ItemType.event).toList();
  final todayTasks = items.where((i) => i.type == ItemType.task && i.date == today).toList();
  final todayTasksDone = todayTasks.where((i) => i.done).length;
  final freeMins = freeLeft(items, nowDt).round();
  final freeLabel = freeMins <= 0
      ? '0m'
      : (freeMins >= 60 ? '${freeMins ~/ 60}h ${freeMins % 60}m' : '${freeMins}m');

  final glanceBlocks = <Map<String, Object?>>[];
  for (final it in todayItems) {
    if (it.start == null) continue;
    if (it.type != ItemType.event && it.type != ItemType.reminder) continue;
    final startMin = minOf(it.start!);
    final endMin = it.type == ItemType.event ? minOf(endOf(it)) : startMin + 12;
    final c = colOf(it, tokens.ck, tokens.hi, tokens.md, tokens.lo);
    glanceBlocks.add(<String, Object?>{
      'id': it.id,
      'title': it.title,
      'loc': it.loc ?? '',
      'time': it.type == ItemType.event
          ? '${fmtT(it.start, hour: hour)} – ${fmtT(endOf(it), hour: hour)}'
          : fmtT(it.start, hour: hour),
      'startMin': startMin,
      'endMin': endMin,
      'isReminder': it.type == ItemType.reminder,
      'color': c.toARGB32(),
    });
  }

  return <String, Object?>{
    'today': today,
    'hour': hour,
    'theme': <String, Object?>{
      'bg': tokens.bg.toARGB32(),
      'surface': tokens.surface.toARGB32(),
      'surface2': tokens.surface2.toARGB32(),
      'text': tokens.text.toARGB32(),
      'muted': tokens.muted.toARGB32(),
      'accent': tokens.accent.toARGB32(),
      'onAccent': tokens.onAccent.toARGB32(),
      'accentSoft': tokens.accentSoft.toARGB32(),
      'hi': tokens.hi.toARGB32(),
      'hair': tokens.hair.toARGB32(),
    },
    'tasks': <Map<String, Object?>>[
      for (final task in openDueTasks.take(5))
        <String, Object?>{
          'id': task.id,
          'title': task.title,
          'pri': task.pri ?? 'med',
          'due': dayLabel(task.date!, today: today, short: true),
          'overdue': task.date!.compareTo(today) < 0,
          'subsDone': task.subs.where((s) => s.d).length,
          'subsTotal': task.subs.length,
        },
    ],
    'tasksOpenCount': openDueTasks.length,
    'countdowns': <Map<String, Object?>>[
      for (final c in upcomingCds.take(3))
        <String, Object?>{
          'id': c.id,
          'title': c.title,
          'date': longDate(c.date),
          'rawDate': c.date,
          'emoji': c.emoji,
          'days': diffD(today, c.date),
        },
    ],
    'agenda': agendaItems,
    'calendar': <String, Object?>{
      'monthLabel': '${kMonths[tDate.month - 1]} ${tDate.year}',
      'weekStart': weekStart,
      'todayCount': itemsOn(items, today).length,
      'cells': cells,
    },
    'glance': <String, Object?>{
      'eventsCount': todayEvents.length,
      'tasksDone': todayTasksDone,
      'tasksTotal': todayTasks.length,
      'freeLabel': freeLabel,
      'nowMin': nowMin(nowDt),
      'blocks': glanceBlocks,
    },
  };
}

/// MethodChannel bridge to Android home-screen widgets (`calyx.widgets`).
class HomeWidgetBridge {
  static const MethodChannel channel = MethodChannel('calyx.widgets');

  static Future<void> syncSnapshot(Map<String, Object?> snapshot) async {
    if (kIsWeb) return;
    try {
      await channel.invokeMethod<void>('syncSnapshot', jsonEncode(snapshot));
    } on Object {
      // No-op in tests or non-Android platforms.
    }
  }

  static Future<List<String>> consumePendingToggles() async {
    if (kIsWeb) return const <String>[];
    try {
      final list = await channel.invokeListMethod<String>('consumePendingToggles');
      return list ?? const <String>[];
    } on Object {
      return const <String>[];
    }
  }

  static Future<Map<String, String>?> consumeLaunchAction() async {
    if (kIsWeb) return null;
    try {
      final res = await channel.invokeMapMethod<String, String>('consumeLaunchAction');
      return res;
    } on Object {
      return null;
    }
  }
}
