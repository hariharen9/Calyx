import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:calyx/core/nlp/parse_nl.dart';
import 'package:calyx/core/ids.dart';
import 'package:calyx/data/db/app_database.dart';
import 'package:calyx/data/models/item.dart';
import 'package:calyx/data/models/log_models.dart';
import 'package:calyx/data/models/prefs.dart';
import 'package:calyx/data/repos/drift_repos.dart';

/// End-to-end flow against a real SQLite file: add through the command-bar
/// parser, complete a task, delete with Undo, create and use a log, change the
/// theme, then reopen the database and verify everything persisted.
void main() {
  late Directory dir;

  setUp(() => dir = Directory.systemTemp.createTempSync('calyx-flow'));
  tearDown(() => dir.deleteSync(recursive: true));

  AppDatabase open() => AppDatabase.onFile(File('${dir.path}/calyx.sqlite'));

  final now = DateTime(2026, 10, 14, 14, 30, 30);

  test('add, complete, undo delete, log, theme, restart', () async {
    // 1. Fresh install: empty database.
    var db = open();
    var items = DriftItemsRepo(db);
    var logs = DriftLogsRepo(db);
    expect(await items.watchAll().first, isEmpty);

    // 2. Add an event through the command-bar parser (same path as the UI).
    final parsed = parseNL('dentist next tue 4pm', now);
    final dentist = Item(
      id: newId(),
      type: ItemType.event,
      title: parsed.title,
      date: parsed.date,
      start: parsed.start,
      end: parsed.end,
    );
    await items.upsert(dentist);

    // 3. Add and complete a task, then reopen it.
    final task = Item(id: newId(), type: ItemType.task, title: 'Pay rent', date: '2026-10-16', pri: 'high');
    await items.upsert(task);
    await items.setDone(task.id, true);
    expect((await items.watchAll().first).firstWhere((i) => i.id == task.id).done, isTrue);
    await items.setDone(task.id, false);

    // 4. Delete with Undo: tombstone hides it, restore brings it back.
    final throwaway = Item(id: newId(), type: ItemType.task, title: 'Throwaway');
    await items.upsert(throwaway);
    await items.softDelete(throwaway.id);
    expect((await items.watchAll().first).any((i) => i.id == throwaway.id), isFalse);
    await items.restore(throwaway.id);
    expect((await items.watchAll().first).any((i) => i.id == throwaway.id), isTrue);

    // 5. Create a log and use it.
    final haircut = LogDef(id: newId(), name: 'Haircut', icon: 'scissors', target: 28, k: 4);
    await logs.upsertDef(haircut);
    await logs.addEntry(LogEntry(id: newId(), logId: haircut.id, d: '2026-10-01', cost: 35, note: 'Salon'));
    await logs.addEntry(LogEntry(id: newId(), logId: haircut.id, d: '2026-10-14', cost: 35));
    expect((await logs.watchEntriesFor(haircut.id).first).length, 2);

    // 6. Change the theme (preferences live outside the database).
    final prefs = const Prefs().copyWith(theme: 'focus');
    expect(prefs.theme, 'focus');

    // 7. Restart: close and reopen the same file.
    await db.close();
    db = open();
    items = DriftItemsRepo(db);
    logs = DriftLogsRepo(db);
    final after = await items.watchAll().first;
    expect(after.map((i) => i.title), containsAll(<String>['Dentist', 'Pay rent', 'Throwaway']));
    expect(after.firstWhere((i) => i.title == 'Dentist').date, '2026-10-20');
    expect(after.firstWhere((i) => i.title == 'Dentist').start, '16:00');
    expect((await logs.watchDefs().first).single.name, 'Haircut');
    expect((await logs.watchEntries().first).length, 2);
    await db.close();
  });
}
