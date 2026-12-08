import 'package:calyx/data/db/app_database.dart';
import 'package:calyx/data/models/countdown.dart';
import 'package:calyx/data/models/item.dart';
import 'package:calyx/data/models/log_models.dart';
import 'package:calyx/data/repos/drift_repos.dart';
import 'package:calyx/data/repos/repos.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late DriftItemsRepo items;
  late DriftLogsRepo logs;
  late DriftCountdownsRepo cds;

  setUp(() {
    db = AppDatabase.memory();
    items = DriftItemsRepo(db);
    logs = DriftLogsRepo(db);
    cds = DriftCountdownsRepo(db);
  });

  tearDown(() async {
    await db.close();
  });

  test('schema 1 creates every table', () async {
    final tables = await db.customSelect(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%'",
    ).get();
    final names = tables.map((r) => r.data['name']).toSet();
    expect(names, containsAll(<String>['items', 'log_defs', 'log_entries', 'countdowns', 'sync_meta']));
  });

  test('items: CRUD, tombstone, restore, dirty bookkeeping', () async {
    const item = Item(id: 'i1', type: ItemType.event, title: 'Dentist', date: '2026-10-14', start: '13:00', k: 2);
    await items.upsert(item);
    var all = await items.watchAll().first;
    expect(all.single.title, 'Dentist');
    expect(all.single.k, 2);

    final row = await db.select(db.items).getSingle();
    expect(row.dirty, isTrue);
    expect(row.createdAt, greaterThan(0));
    final firstUpdated = row.updatedAt;

    await items.softDelete('i1');
    expect(await items.watchAll().first, isEmpty);
    final tomb = await db.select(db.items).getSingle();
    expect(tomb.deletedAt, isNotNull);

    await items.restore('i1');
    all = await items.watchAll().first;
    expect(all.single.id, 'i1');
    final revived = await db.select(db.items).getSingle();
    expect(revived.deletedAt, isNull);
    expect(revived.updatedAt, greaterThanOrEqualTo(firstUpdated));
    expect(revived.dirty, isTrue);
  });

  test('items: done and subs persist', () async {
    await items.upsert(const Item(id: 't1', type: ItemType.task, title: 'Pay rent', date: '2026-10-14'));
    await items.setDone('t1', true);
    await items.setSubs('t1', const <Sub>[Sub(t: 'Read', d: true), Sub(t: 'Merge')]);
    final it = (await items.watchAll().first).single;
    expect(it.done, isTrue);
    expect(it.subs.length, 2);
    expect(it.subs.first.d, isTrue);
  });

  test('items: repeating rules survive a round trip', () async {
    await items.upsert(const Item(
      id: 'r1',
      type: ItemType.event,
      title: 'Standup',
      date: '2026-10-05',
      repeat: Repeat(unit: 'week', every: 1, days: <int>[1, 3]),
    ));
    final it = (await items.watchAll().first).single;
    expect(it.repeat, const Repeat(unit: 'week', every: 1, days: <int>[1, 3]));
  });

  test('items: replaceAll tombstones the rest and revives restored rows', () async {
    await items.upsert(const Item(id: 'a', type: ItemType.event, title: 'A'));
    await items.upsert(const Item(id: 'b', type: ItemType.event, title: 'B'));
    await items.replaceAll(const <Item>[
      Item(id: 'b', type: ItemType.event, title: 'B2'),
      Item(id: 'c', type: ItemType.event, title: 'C'),
    ]);
    final live = await items.watchAll().first;
    expect(live.map((i) => i.id).toSet(), <String>{'b', 'c'});
    expect(live.firstWhere((i) => i.id == 'b').title, 'B2');
    final rows = await db.select(db.items).get();
    expect(rows.where((r) => r.id == 'a').single.deletedAt, isNotNull);
  });

  test('items: markClean only clears unchanged rows', () async {
    await items.upsert(const Item(id: 'x', type: ItemType.task, title: 'X'));
    final row = await db.select(db.items).getSingle();
    await items.setDone('x', true); // changes updatedAt after the snapshot
    await items.markClean(<String, int>{'x': row.updatedAt});
    final after = await db.select(db.items).getSingle();
    expect(after.dirty, isTrue, reason: 'row changed after the batch was read');

    await items.markClean(<String, int>{'x': after.updatedAt});
    expect((await db.select(db.items).getSingle()).dirty, isFalse);
  });

  test('logs: the last live entry cannot be deleted', () async {
    await logs.upsertDef(const LogDef(id: 'l1', name: 'Haircut', icon: 'scissors', target: 28, k: 4));
    await logs.addEntry(const LogEntry(id: 'e1', logId: 'l1', d: '2026-10-01', cost: 35));
    await expectLater(logs.deleteEntry('e1'), throwsA(isA<LastEntryError>()));
    await logs.addEntry(const LogEntry(id: 'e2', logId: 'l1', d: '2026-10-10'));
    await logs.deleteEntry('e1');
    expect((await logs.watchEntries().first).single.id, 'e2');
    await logs.restoreEntry('e1');
    expect((await logs.watchEntries().first).length, 2);
  });

  test('logs: deleting a log tombstones its entries', () async {
    await logs.upsertDef(const LogDef(id: 'l1', name: 'Petrol', icon: 'fuel', target: 9));
    await logs.addEntry(const LogEntry(id: 'e1', logId: 'l1', d: '2026-10-06'));
    await logs.deleteDef('l1');
    expect(await logs.watchDefs().first, isEmpty);
    expect(await logs.watchEntries().first, isEmpty);
    await logs.restoreDef('l1');
    expect((await logs.watchDefs().first).single.id, 'l1');
  });

  test('countdowns: upsert, soft delete, restore, replaceAll', () async {
    await cds.upsert(const Countdown(id: 'c1', title: 'Trip', date: '2026-12-19', emoji: '🏖️', created: '2026-08-20'));
    expect((await cds.watchAll().first).single.title, 'Trip');
    await cds.softDelete('c1');
    expect(await cds.watchAll().first, isEmpty);
    await cds.restore('c1');
    expect((await cds.watchAll().first).single.id, 'c1');
    await cds.replaceAll(const <Countdown>[Countdown(id: 'c2', title: 'NY', date: '2027-01-01', emoji: '🎆', created: '2026-10-01')]);
    expect((await cds.watchAll().first).single.id, 'c2');
  });

  test('wipe clears every table', () async {
    await items.upsert(const Item(id: 'a', type: ItemType.event, title: 'A'));
    await cds.upsert(const Countdown(id: 'c', title: 'T', date: '2026-12-19', emoji: 'x', created: '2026-10-01'));
    await db.wipe();
    expect(await items.watchAll().first, isEmpty);
    expect(await cds.watchAll().first, isEmpty);
  });
}
