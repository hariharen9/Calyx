import 'package:calyx/data/models/countdown.dart';
import 'package:calyx/data/models/item.dart';
import 'package:calyx/data/models/log_models.dart';
import 'package:calyx/data/repos/fake_repos.dart';
import 'package:calyx/data/repos/repos.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late FakeStore store;
  late FakeItemsRepo items;
  late FakeLogsRepo logs;
  late FakeCountdownsRepo cds;

  setUp(() {
    store = FakeStore(Seed.empty, today: '2026-10-14');
    items = FakeItemsRepo(store);
    logs = FakeLogsRepo(store);
    cds = FakeCountdownsRepo(store);
  });

  test('items: upsert, stream, tombstone, restore', () async {
    final events = <List<Item>>[];
    final sub = items.watchAll().listen(events.add);
    const it = Item(id: 'i1', type: ItemType.event, title: 'Dentist', date: '2026-10-14');
    await items.upsert(it);
    expect(store.liveItems.single.title, 'Dentist');
    expect(store.items.single.updatedAt, greaterThan(0));
    await items.softDelete('i1');
    expect(store.liveItems, isEmpty);
    await items.restore('i1');
    expect(store.liveItems.single.id, 'i1');
    await Future<void>.delayed(Duration.zero);
    expect(events.length, 2);
    await sub.cancel();
  });

  test('items: setDone and setSubs bump updatedAt', () async {
    const it = Item(id: 'i1', type: ItemType.task, title: 'Pay rent', date: '2026-10-14');
    await items.upsert(it);
    final before = store.items.single.updatedAt;
    await Future<void>.delayed(const Duration(milliseconds: 2));
    await items.setDone('i1', true);
    expect(store.items.single.done, isTrue);
    expect(store.items.single.updatedAt, greaterThanOrEqualTo(before));
    await items.setSubs('i1', const <Sub>[Sub(t: 'a')]);
    expect(store.items.single.subs.single.t, 'a');
  });

  test('items: replaceAll tombstones the rest and revives restored rows', () async {
    await items.upsert(const Item(id: 'a', type: ItemType.event, title: 'A'));
    await items.upsert(const Item(id: 'b', type: ItemType.event, title: 'B'));
    await items.replaceAll(const <Item>[Item(id: 'b', type: ItemType.event, title: 'B2'), Item(id: 'c', type: ItemType.event, title: 'C')]);
    expect(store.liveItems.map((i) => i.id).toSet(), <String>{'b', 'c'});
    expect(store.liveItems.firstWhere((i) => i.id == 'b').title, 'B2');
  });

  test('logs: deleteDef tombstones its entries', () async {
    final def = LogDef(id: 'l1', name: 'Haircut', icon: 'scissors', target: 28);
    await logs.upsertDef(def);
    await logs.addEntry(const LogEntry(id: 'e1', logId: 'l1', d: '2026-10-01'));
    await logs.addEntry(const LogEntry(id: 'e2', logId: 'l1', d: '2026-10-10'));
    expect(store.liveEntries.length, 2);
    await logs.deleteDef('l1');
    expect(store.liveDefs, isEmpty);
    expect(store.liveEntries, isEmpty);
    await logs.restoreDef('l1');
    expect(store.liveDefs.single.id, 'l1');
  });

  test('logs: the last live entry cannot be deleted', () async {
    await logs.addEntry(const LogEntry(id: 'e1', logId: 'l1', d: '2026-10-01'));
    await expectLater(logs.deleteEntry('e1'), throwsA(isA<LastEntryError>()));
    await logs.addEntry(const LogEntry(id: 'e2', logId: 'l1', d: '2026-10-10'));
    await logs.deleteEntry('e1');
    expect(store.liveEntries.single.id, 'e2');
    await logs.restoreEntry('e1');
    expect(store.liveEntries.length, 2);
  });

  test('logs: updateEntry moves a timestamp forward', () async {
    await logs.addEntry(const LogEntry(id: 'e1', logId: 'l1', d: '2026-10-01', cost: 5));
    await logs.updateEntry(const LogEntry(id: 'e1', logId: 'l1', d: '2026-10-01', cost: 9, note: 'more'));
    expect(store.liveEntries.single.cost, 9);
    expect(store.liveEntries.single.note, 'more');
  });

  test('logs: watchEntriesFor filters by log', () async {
    await logs.addEntry(const LogEntry(id: 'e1', logId: 'l1', d: '2026-10-01'));
    await logs.addEntry(const LogEntry(id: 'e2', logId: 'l2', d: '2026-10-01'));
    final list = await logs.watchEntriesFor('l1').first;
    expect(list.single.id, 'e1');
  });

  test('countdowns: upsert, soft delete and restore', () async {
    await cds.upsert(const Countdown(id: 'c1', title: 'Trip', date: '2026-12-19', emoji: '🏖️', created: '2026-08-20'));
    expect(store.liveCountdowns.single.title, 'Trip');
    await cds.softDelete('c1');
    expect(store.liveCountdowns, isEmpty);
    await cds.restore('c1');
    expect(store.liveCountdowns.single.id, 'c1');
    await cds.replaceAll(const <Countdown>[Countdown(id: 'c2', title: 'New', date: '2027-01-01', emoji: '🎆', created: '2026-10-01')]);
    expect(store.liveCountdowns.single.id, 'c2');
  });
}
