import 'package:drift/drift.dart';

/// Sync bookkeeping shared by every row (PLAN.md 5.1).
mixin SyncCols on Table {
  /// Epoch milliseconds, UTC.
  IntColumn get createdAt => integer()();

  /// Epoch milliseconds, UTC, refreshed on every write.
  IntColumn get updatedAt => integer()();

  /// Tombstone timestamp; repositories hide rows where this is not null.
  IntColumn get deletedAt => integer().nullable()();

  BoolColumn get dirty => boolean().withDefault(const Constant(true))();
}

@DataClassName('ItemRow')
@TableIndex(name: 'items_date', columns: {#date})
@TableIndex(name: 'items_type', columns: {#type})
class Items extends Table with SyncCols {
  TextColumn get id => text()();
  TextColumn get type => text()(); // event|task|reminder|birthday
  TextColumn get title => text()();
  TextColumn get date => text().nullable()(); // yyyy-MM-dd (null for undated task)
  TextColumn get start => text().nullable()(); // HH:mm
  TextColumn get end => text().nullable()(); // HH:mm
  BoolColumn get allDay => boolean().withDefault(const Constant(false))();
  IntColumn get k => integer().withDefault(const Constant(1))(); // color 1..5
  TextColumn get loc => text().nullable()();
  TextColumn get notes => text().nullable()();
  TextColumn get repeatJson => text().nullable()(); // {"unit":"week","every":1,"days":[1,3]}
  TextColumn get pri => text().nullable()(); // high|med|low

  /// Per-item alert override (`standard` | `loud`); null inherits prefs.alarm.
  TextColumn get alert => text().nullable()();
  BoolColumn get done => boolean().withDefault(const Constant(false))();
  TextColumn get subsJson => text().withDefault(const Constant('[]'))(); // [{"t":"..","d":false}]

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

@DataClassName('LogDefRow')
class LogDefs extends Table with SyncCols {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get icon => text()(); // one of the mock's log icon keys
  IntColumn get target => integer()(); // target gap in days, >= 1
  IntColumn get k => integer().withDefault(const Constant(1))();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

@DataClassName('LogEntryRow')
@TableIndex(name: 'log_entries_log', columns: {#logId})
@TableIndex(name: 'log_entries_date', columns: {#d})
class LogEntries extends Table with SyncCols {
  TextColumn get id => text()();
  TextColumn get logId => text()();
  TextColumn get d => text()(); // yyyy-MM-dd
  RealColumn get cost => real().withDefault(const Constant(0))();
  TextColumn get note => text().withDefault(const Constant(''))();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

@DataClassName('CountdownRow')
class Countdowns extends Table with SyncCols {
  TextColumn get id => text()();
  TextColumn get title => text()();
  TextColumn get date => text()(); // yyyy-MM-dd
  TextColumn get emoji => text()();
  TextColumn get created => text()(); // yyyy-MM-dd

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

@DataClassName('FocusSessionRow')
@TableIndex(name: 'focus_date', columns: {#date})
class FocusSessions extends Table with SyncCols {
  TextColumn get id => text()();
  TextColumn get itemId => text().nullable()();
  TextColumn get title => text()();
  IntColumn get plannedMinutes => integer()();
  IntColumn get actualSeconds => integer().withDefault(const Constant(0))();
  IntColumn get startedAt => integer()();
  IntColumn get endedAt => integer().nullable()();
  TextColumn get date => text()(); // yyyy-MM-dd
  TextColumn get startHm => text().nullable()();
  TextColumn get endHm => text().nullable()();
  TextColumn get status => text()(); // running|paused|completed|canceled
  IntColumn get k => integer().withDefault(const Constant(1))();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

@DataClassName('RoutineRow')
class Routines extends Table with SyncCols {
  TextColumn get id => text()();
  TextColumn get title => text()();
  TextColumn get kind => text()(); // checklist|daypack
  TextColumn get icon => text()();
  IntColumn get k => integer().withDefault(const Constant(1))();
  TextColumn get stepsJson => text().withDefault(const Constant('[]'))();
  IntColumn get usageCount => integer().withDefault(const Constant(0))();
  IntColumn get lastUsedAt => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

@DataClassName('PageFolderRow')
class PageFolders extends Table with SyncCols {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get emoji => text().withDefault(const Constant('📁'))();
  IntColumn get k => integer().withDefault(const Constant(1))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

@DataClassName('NotePageRow')
@TableIndex(name: 'pages_folder', columns: {#folderId})
@TableIndex(name: 'pages_updated', columns: {#updatedAt})
class NotePages extends Table with SyncCols {
  TextColumn get id => text()();
  TextColumn get title => text()();
  TextColumn get emoji => text().withDefault(const Constant('📝'))();
  TextColumn get folderId => text().nullable()();
  TextColumn get style => text().withDefault(const Constant('clean'))();
  TextColumn get cover => text().withDefault(const Constant('none'))();
  IntColumn get k => integer().withDefault(const Constant(1))();
  BoolColumn get pinned => boolean().withDefault(const Constant(false))();
  TextColumn get tagsJson => text().withDefault(const Constant('[]'))();
  TextColumn get blocksJson => text().withDefault(const Constant('[]'))();
  TextColumn get linkedItemId => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

/// Key/value sync metadata ("pull.items", "uid", ...).
class SyncMeta extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{key};
}
