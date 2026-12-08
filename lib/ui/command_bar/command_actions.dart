import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/ids.dart';
import '../../core/nlp/parse_nl.dart';
import '../../core/recurrence/recurrence.dart';
import '../../core/time/date_utils.dart';
import '../../core/time/formatters.dart';
import '../../data/models/countdown.dart';
import '../../data/models/item.dart';
import '../../state/app_actions.dart';
import '../../state/nav_state.dart';
import '../../state/providers.dart';

/// `createFromParse(p)` — commits a parsed command through the same
/// repository path as the composer, with Undo.
Future<void> commandCommit(WidgetRef ref, ParsedNL p, String today) async {
  final actions = ref.read(appActionsProvider);
  final nav = ref.read(navProvider.notifier);
  final type = p.type ?? ItemType.task;
  nav.setCommand(false);
  actions.buzz(16);
  final id = newId();
  final suffix = p.date != null ? ' · ${dayLabel(p.date!, today: today, short: true)}' : '';
  switch (type) {
    case ItemType.event:
      await actions.addItem(
        Item(
          id: id,
          type: ItemType.event,
          title: p.title,
          date: p.date ?? today,
          start: p.start ?? '09:00',
          end: p.end ?? hm(minOf(p.start ?? '09:00') + 60),
          k: itemsOrEmpty(ref.read(itemsProvider)).length % 5 + 1,
          repeat: p.repeat,
        ),
        message: 'Event added$suffix',
      );
    case ItemType.reminder:
      await actions.addItem(
        Item(
          id: id,
          type: ItemType.reminder,
          title: p.title,
          date: p.date ?? today,
          start: p.start ?? '09:00',
          k: 4,
          repeat: p.repeat,
        ),
        message: 'Reminder added$suffix',
      );
    case ItemType.birthday:
      await actions.addItem(
        Item(
          id: id,
          type: ItemType.birthday,
          title: p.title,
          date: p.date ?? today,
          allDay: true,
          k: 4,
          repeat: p.repeat ?? kRepeatPresets['yearly'],
        ),
        message: 'Birthday added$suffix',
      );
    case ItemType.task:
      await actions.addItem(
        Item(id: id, type: ItemType.task, title: p.title, date: p.date, pri: p.pri ?? 'med'),
        message: 'Task added$suffix',
      );
  }
  if (p.date != null && type != ItemType.task) {
    nav.setSelected(p.date!);
    final d = pd(p.date!);
    nav.setCal(d.year, d.month);
  }
}

/// Commit for the "countdown to ..." parse branch.
Future<void> commandCountdown(WidgetRef ref, String title, String date, String today) async {
  final actions = ref.read(appActionsProvider);
  await actions.saveCountdown(
    Countdown(id: newId(), title: title, date: date, emoji: '🎯', created: today),
    isNew: true,
  );
}
/// Unused-import guard for `date_utils` helpers consumed by tests.
String commandTodayHint(String today) => addKey(today, 0);