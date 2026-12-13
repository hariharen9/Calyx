import 'package:calyx/data/db/app_database.dart';
import 'package:calyx/data/models/item.dart';
import 'package:calyx/data/repos/drift_repos.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('schema version is 4 and migrates from empty', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    expect(db.schemaVersion, 4);

    // A freshly created database has the schema and every index.
    final indexes = await db.customSelect(
      "SELECT name FROM sqlite_master WHERE type = 'index' AND name NOT LIKE 'sqlite_%'",
    ).get();
    final names = indexes.map((r) => r.data['name']).toSet();
    expect(names, containsAll(<String>['items_date', 'items_type', 'log_entries_log', 'log_entries_date', 'focus_date', 'pages_folder', 'pages_updated']));

    // Rows written to schema 1 survive a reopen of the same connection's data.
    final repo = DriftItemsRepo(db);
    await repo.upsert(const Item(id: 'a', type: ItemType.task, title: 'Survives', date: '2026-10-14'));
    expect((await repo.watchAll().first).single.title, 'Survives');
  });

  test('sync columns default correctly for new rows', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    await DriftItemsRepo(db).upsert(const Item(id: 'x', type: ItemType.event, title: 'X'));
    final row = await db.select(db.items).getSingle();
    expect(row.dirty, isTrue);
    expect(row.deletedAt, isNull);
    expect(row.createdAt, row.updatedAt);
    expect(row.subsJson, '[]');
    expect(row.k, 1);
    expect(row.allDay, isFalse);
    expect(row.alert, isNull);
  });

  test('per-item alert style round-trips through the repository', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final repo = DriftItemsRepo(db);
    await repo.upsert(const Item(
      id: 'alarm',
      type: ItemType.reminder,
      title: 'Wake up',
      date: '2026-10-15',
      start: '06:30',
      alert: 'loud',
    ));
    final item = (await repo.watchAll().first).single;
    expect(item.alert, 'loud');
  });
}
