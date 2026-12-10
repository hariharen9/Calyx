import 'dart:convert';

import 'package:drift/drift.dart';

import '../../core/time/date_utils.dart';
import '../models/countdown.dart';
import '../models/focus_session.dart';
import '../models/item.dart';
import '../models/log_models.dart';
import '../models/routine.dart';
import '../db/app_database.dart';
import 'repos.dart';

/// Shared tombstone-aware write helpers.
int _ms(int? value) => value ?? 0;

ItemsCompanion _itemRow(Item i, {required int now, required bool dirty, int? deletedAt}) {
  return ItemsCompanion.insert(
    id: i.id,
    type: i.type.name,
    title: i.title,
    date: Value<String?>(i.date),
    start: Value<String?>(i.start),
    end: Value<String?>(i.end),
    allDay: Value<bool>(i.allDay),
    k: Value<int>(i.k),
    loc: Value<String?>(i.loc),
    notes: Value<String?>(i.notes),
    repeatJson: Value<String?>(i.repeat?.encode()),
    pri: Value<String?>(i.pri),
    done: Value<bool>(i.done),
    subsJson: Value<String>(jsonEncode(i.subs.map((s) => s.toJson()).toList())),
    createdAt: i.createdAt == 0 ? now : i.createdAt,
    updatedAt: now,
    deletedAt: Value<int?>(deletedAt),
    dirty: Value<bool>(dirty),
  );
}

Item _toItem(ItemRow r) {
  List<Sub> subs;
  try {
    subs = (jsonDecode(r.subsJson) as List<Object?>)
        .map((e) => Sub.fromJson(Map<String, Object?>.from(e! as Map)))
        .toList();
  } on FormatException {
    subs = const <Sub>[];
  }
  Repeat? repeat;
  if (r.repeatJson != null && r.repeatJson!.isNotEmpty) {
    try {
      repeat = Repeat.fromJson(Map<String, Object?>.from(jsonDecode(r.repeatJson!) as Map));
    } on FormatException {
      repeat = null;
    }
  }
  return Item(
    id: r.id,
    type: itemTypeFrom(r.type),
    title: r.title,
    date: r.date,
    start: r.start,
    end: r.end,
    allDay: r.allDay,
    k: r.k,
    loc: r.loc,
    notes: r.notes,
    repeat: repeat,
    pri: r.pri,
    done: r.done,
    subs: subs,
    createdAt: r.createdAt,
    updatedAt: r.updatedAt,
  );
}

class DriftItemsRepo implements ItemsRepo {
  DriftItemsRepo(this.db);
  final AppDatabase db;

  int get _now => DateTime.now().millisecondsSinceEpoch;

  SimpleSelectStatement<$ItemsTable, ItemRow> get _live => db.select(db.items)..where((t) => t.deletedAt.isNull());

  @override
  Stream<List<Item>> watchAll() => _live.watch().map((rows) => rows.map(_toItem).toList());

  @override
  Future<void> upsert(Item item) async {
    await db.into(db.items).insertOnConflictUpdate(_itemRow(item, now: _now, dirty: true));
  }

  @override
  Future<void> softDelete(String id) async {
    await (db.update(db.items)..where((t) => t.id.equals(id))).write(ItemsCompanion(
      deletedAt: Value<int>(_now),
      updatedAt: Value<int>(_now),
      dirty: const Value<bool>(true),
    ));
  }

  @override
  Future<void> restore(String id) async {
    await (db.update(db.items)..where((t) => t.id.equals(id))).write(ItemsCompanion(
      deletedAt: const Value<int?>(null),
      updatedAt: Value<int>(_now),
      dirty: const Value<bool>(true),
    ));
  }

  @override
  Future<void> setDone(String id, bool done) async {
    await (db.update(db.items)..where((t) => t.id.equals(id))).write(ItemsCompanion(
      done: Value<bool>(done),
      updatedAt: Value<int>(_now),
      dirty: const Value<bool>(true),
    ));
  }

  @override
  Future<void> setSubs(String id, List<Sub> subs) async {
    await (db.update(db.items)..where((t) => t.id.equals(id))).write(ItemsCompanion(
      subsJson: Value<String>(jsonEncode(subs.map((s) => s.toJson()).toList())),
      updatedAt: Value<int>(_now),
      dirty: const Value<bool>(true),
    ));
  }

  /// Replaces the whole table in one transaction: rows in [items] are upserted
  /// (revived from tombstones) and everything else is tombstoned so the sync
  /// layer still learns about the removal.
  @override
  Future<void> replaceAll(List<Item> items) async {
    final now = _now;
    await db.transaction(() async {
      final keep = items.map((i) => i.id).toSet();
      final existing = await db.select(db.items).get();
      for (final row in existing) {
        if (!keep.contains(row.id) && row.deletedAt == null) {
          await (db.update(db.items)..where((t) => t.id.equals(row.id))).write(ItemsCompanion(
            deletedAt: Value<int>(now),
            updatedAt: Value<int>(now),
            dirty: const Value<bool>(true),
          ));
        }
      }
      for (final item in items) {
        await db.into(db.items).insertOnConflictUpdate(_itemRow(item, now: now, dirty: true));
      }
    });
  }

  /// Rows still awaiting a push (including tombstones), for the sync layer.
  Future<List<ItemRow>> pendingPush() => (db.select(db.items)..where((t) => t.dirty.equals(true))).get();

  /// Clears `dirty` only for rows whose `updatedAt` has not changed since the
  /// batch was read.
  Future<void> markClean(Map<String, int> updatedAtById) async {
    await db.transaction(() async {
      for (final entry in updatedAtById.entries) {
        await (db.update(db.items)..where((t) => t.id.equals(entry.key) & t.updatedAt.equals(entry.value)))
            .write(const ItemsCompanion(dirty: Value<bool>(false)));
      }
    });
  }
}

class DriftLogsRepo implements LogsRepo {
  DriftLogsRepo(this.db);
  final AppDatabase db;

  int get _now => DateTime.now().millisecondsSinceEpoch;

  @override
  Stream<List<LogDef>> watchDefs() =>
      (db.select(db.logDefs)..where((t) => t.deletedAt.isNull())).watch().map((rows) => rows.map(_toDef).toList());

  @override
  Stream<List<LogEntry>> watchEntries() =>
      (db.select(db.logEntries)..where((t) => t.deletedAt.isNull())).watch().map((rows) => rows.map(_toEntry).toList());

  @override
  Stream<List<LogEntry>> watchEntriesFor(String logId) => watchEntries().map((all) => all.where((e) => e.logId == logId).toList());

  @override
  Future<void> upsertDef(LogDef d) async {
    final now = _now;
    await db.into(db.logDefs).insertOnConflictUpdate(LogDefsCompanion.insert(
      id: d.id,
      name: d.name,
      icon: d.icon,
      target: d.target < 1 ? 1 : d.target,
      k: Value<int>(d.k),
      createdAt: d.createdAt == 0 ? now : d.createdAt,
      updatedAt: now,
      dirty: const Value<bool>(true),
    ));
  }

  @override
  Future<void> renameDef(String id, String name) async {
    await (db.update(db.logDefs)..where((t) => t.id.equals(id)))
        .write(LogDefsCompanion(name: Value<String>(name), updatedAt: Value<int>(_now), dirty: const Value<bool>(true)));
  }

  @override
  Future<void> deleteDef(String id) async {
    final now = _now;
    await db.transaction(() async {
      await (db.update(db.logEntries)..where((t) => t.logId.equals(id) & t.deletedAt.isNull())).write(LogEntriesCompanion(
        deletedAt: Value<int>(now),
        updatedAt: Value<int>(now),
        dirty: const Value<bool>(true),
      ));
      await (db.update(db.logDefs)..where((t) => t.id.equals(id)))
          .write(LogDefsCompanion(deletedAt: Value<int>(now), updatedAt: Value<int>(now), dirty: const Value<bool>(true)));
    });
  }

  @override
  Future<void> resetLog(String id) async {
    final now = _now;
    await (db.update(db.logEntries)..where((t) => t.logId.equals(id) & t.deletedAt.isNull())).write(LogEntriesCompanion(
      deletedAt: Value<int>(now),
      updatedAt: Value<int>(now),
      dirty: const Value<bool>(true),
    ));
  }

  @override
  Future<void> addEntry(LogEntry e) async {
    final now = _now;
    await db.into(db.logEntries).insertOnConflictUpdate(LogEntriesCompanion.insert(
      id: e.id,
      logId: e.logId,
      d: e.d,
      cost: Value<double>(e.cost),
      note: Value<String>(e.note),
      createdAt: e.createdAt == 0 ? now : e.createdAt,
      updatedAt: now,
      dirty: const Value<bool>(true),
    ));
  }

  @override
  Future<void> updateEntry(LogEntry e) async {
    await (db.update(db.logEntries)..where((t) => t.id.equals(e.id))).write(LogEntriesCompanion(
      d: Value<String>(e.d),
      cost: Value<double>(e.cost),
      note: Value<String>(e.note),
      updatedAt: Value<int>(_now),
      dirty: const Value<bool>(true),
    ));
  }

  /// Throws [LastEntryError] when this is the only live entry of its log.
  @override
  Future<void> deleteEntry(String id) async {
    final row = await (db.select(db.logEntries)..where((t) => t.id.equals(id))).getSingleOrNull();
    if (row == null) return;
    final live = await (db.select(db.logEntries)..where((t) => t.logId.equals(row.logId) & t.deletedAt.isNull())).get();
    if (live.length < 2) throw const LastEntryError();
    await (db.update(db.logEntries)..where((t) => t.id.equals(id)))
        .write(LogEntriesCompanion(deletedAt: Value<int>(_now), updatedAt: Value<int>(_now), dirty: const Value<bool>(true)));
  }

  /// Removes an entry regardless of how many remain (Undo of a fresh add).
  @override
  Future<void> deleteEntryForced(String id) async {
    await (db.update(db.logEntries)..where((t) => t.id.equals(id)))
        .write(LogEntriesCompanion(deletedAt: Value<int>(_now), updatedAt: Value<int>(_now), dirty: const Value<bool>(true)));
  }

  @override
  Future<void> restoreDef(String id) async {
    await (db.update(db.logDefs)..where((t) => t.id.equals(id)))
        .write(LogDefsCompanion(deletedAt: const Value<int?>(null), updatedAt: Value<int>(_now), dirty: const Value<bool>(true)));
  }

  @override
  Future<void> restoreEntry(String id) async {
    await (db.update(db.logEntries)..where((t) => t.id.equals(id)))
        .write(LogEntriesCompanion(deletedAt: const Value<int?>(null), updatedAt: Value<int>(_now), dirty: const Value<bool>(true)));
  }

  @override
  Future<void> replaceAll(List<LogDef> defs, List<LogEntry> entries) async {
    final now = _now;
    await db.transaction(() async {
      final keepDefs = defs.map((d) => d.id).toSet();
      final keepEntries = entries.map((e) => e.id).toSet();
      for (final row in await db.select(db.logDefs).get()) {
        if (!keepDefs.contains(row.id) && row.deletedAt == null) {
          await (db.update(db.logDefs)..where((t) => t.id.equals(row.id)))
              .write(LogDefsCompanion(deletedAt: Value<int>(now), updatedAt: Value<int>(now), dirty: const Value<bool>(true)));
        }
      }
      for (final row in await db.select(db.logEntries).get()) {
        if (!keepEntries.contains(row.id) && row.deletedAt == null) {
          await (db.update(db.logEntries)..where((t) => t.id.equals(row.id)))
              .write(LogEntriesCompanion(deletedAt: Value<int>(now), updatedAt: Value<int>(now), dirty: const Value<bool>(true)));
        }
      }
      for (final d in defs) {
        await upsertDef(d);
      }
      for (final e in entries) {
        await addEntry(e);
      }
    });
  }

  LogDef _toDef(LogDefRow r) => LogDef(
        id: r.id,
        name: r.name,
        icon: r.icon,
        target: r.target,
        k: r.k,
        createdAt: r.createdAt,
        updatedAt: r.updatedAt,
      );

  LogEntry _toEntry(LogEntryRow r) => LogEntry(
        id: r.id,
        logId: r.logId,
        d: r.d,
        cost: r.cost,
        note: r.note,
        createdAt: r.createdAt,
        updatedAt: r.updatedAt,
      );
}

class DriftCountdownsRepo implements CountdownsRepo {
  DriftCountdownsRepo(this.db);
  final AppDatabase db;

  int get _now => DateTime.now().millisecondsSinceEpoch;

  @override
  Stream<List<Countdown>> watchAll() =>
      (db.select(db.countdowns)..where((t) => t.deletedAt.isNull())).watch().map((rows) => rows.map(_toCd).toList());

  Countdown _toCd(CountdownRow r) =>
      Countdown(id: r.id, title: r.title, date: r.date, emoji: r.emoji, created: r.created, updatedAt: r.updatedAt);

  @override
  Future<void> upsert(Countdown c) async {
    final now = _now;
    await db.into(db.countdowns).insertOnConflictUpdate(CountdownsCompanion.insert(
      id: c.id,
      title: c.title,
      date: c.date,
      emoji: c.emoji,
      created: c.created,
      createdAt: now,
      updatedAt: now,
      dirty: const Value<bool>(true),
    ));
  }

  @override
  Future<void> softDelete(String id) async {
    await (db.update(db.countdowns)..where((t) => t.id.equals(id)))
        .write(CountdownsCompanion(deletedAt: Value<int>(_now), updatedAt: Value<int>(_now), dirty: const Value<bool>(true)));
  }

  @override
  Future<void> restore(String id) async {
    await (db.update(db.countdowns)..where((t) => t.id.equals(id))).write(
        CountdownsCompanion(deletedAt: const Value<int?>(null), updatedAt: Value<int>(_now), dirty: const Value<bool>(true)));
  }

  @override
  Future<void> replaceAll(List<Countdown> items) async {
    final now = _now;
    await db.transaction(() async {
      final keep = items.map((c) => c.id).toSet();
      for (final row in await db.select(db.countdowns).get()) {
        if (!keep.contains(row.id) && row.deletedAt == null) {
          await (db.update(db.countdowns)..where((t) => t.id.equals(row.id)))
              .write(CountdownsCompanion(deletedAt: Value<int>(now), updatedAt: Value<int>(now), dirty: const Value<bool>(true)));
        }
      }
      for (final c in items) {
        await upsert(c);
      }
    });
  }
}

/// Small helper for tests and the backup service: a log's entries.
String ymdOf(int epochMs) => ymd(DateTime.fromMillisecondsSinceEpoch(_ms(epochMs)));

class DriftFocusRepo implements FocusRepo {
  DriftFocusRepo(this.db);
  final AppDatabase db;

  int get _now => DateTime.now().millisecondsSinceEpoch;

  @override
  Stream<List<FocusSession>> watchAll() =>
      (db.select(db.focusSessions)..where((t) => t.deletedAt.isNull())).watch().map((rows) => rows.map(_toFocus).toList());

  FocusSession _toFocus(FocusSessionRow r) => FocusSession(
        id: r.id,
        itemId: r.itemId,
        title: r.title,
        plannedMinutes: r.plannedMinutes,
        actualSeconds: r.actualSeconds,
        startedAt: r.startedAt,
        endedAt: r.endedAt,
        date: r.date,
        startHm: r.startHm,
        endHm: r.endHm,
        status: FocusStatus.values.firstWhere((s) => s.name == r.status, orElse: () => FocusStatus.completed),
        k: r.k,
      );

  @override
  Future<void> upsert(FocusSession s) async {
    final now = _now;
    await db.into(db.focusSessions).insertOnConflictUpdate(FocusSessionsCompanion.insert(
          id: s.id,
          itemId: Value<String?>(s.itemId),
          title: s.title,
          plannedMinutes: s.plannedMinutes,
          actualSeconds: Value<int>(s.actualSeconds),
          startedAt: s.startedAt,
          endedAt: Value<int?>(s.endedAt),
          date: s.date,
          startHm: Value<String?>(s.startHm),
          endHm: Value<String?>(s.endHm),
          status: s.status.name,
          k: Value<int>(s.k),
          createdAt: now,
          updatedAt: now,
          dirty: const Value<bool>(true),
        ));
  }

  @override
  Future<void> softDelete(String id) async {
    await (db.update(db.focusSessions)..where((t) => t.id.equals(id)))
        .write(FocusSessionsCompanion(deletedAt: Value<int>(_now), updatedAt: Value<int>(_now), dirty: const Value<bool>(true)));
  }

  @override
  Future<void> replaceAll(List<FocusSession> sessions) async {
    final now = _now;
    await db.transaction(() async {
      final keep = sessions.map((s) => s.id).toSet();
      for (final row in await db.select(db.focusSessions).get()) {
        if (!keep.contains(row.id) && row.deletedAt == null) {
          await (db.update(db.focusSessions)..where((t) => t.id.equals(row.id)))
              .write(FocusSessionsCompanion(deletedAt: Value<int>(now), updatedAt: Value<int>(now), dirty: const Value<bool>(true)));
        }
      }
      for (final s in sessions) {
        await upsert(s);
      }
    });
  }
}

class DriftRoutinesRepo implements RoutinesRepo {
  DriftRoutinesRepo(this.db);
  final AppDatabase db;

  int get _now => DateTime.now().millisecondsSinceEpoch;

  @override
  Stream<List<Routine>> watchAll() =>
      (db.select(db.routines)..where((t) => t.deletedAt.isNull())).watch().map((rows) => rows.map(_toRoutine).toList());

  Routine _toRoutine(RoutineRow r) => Routine(
        id: r.id,
        title: r.title,
        kind: RoutineKind.values.firstWhere((k) => k.name == r.kind, orElse: () => RoutineKind.checklist),
        icon: r.icon,
        k: r.k,
        steps: Routine.decodeSteps(r.stepsJson),
        usageCount: r.usageCount,
        lastUsedAt: r.lastUsedAt,
      );

  @override
  Future<void> upsert(Routine r) async {
    final now = _now;
    await db.into(db.routines).insertOnConflictUpdate(RoutinesCompanion.insert(
          id: r.id,
          title: r.title,
          kind: r.kind.name,
          icon: r.icon,
          k: Value<int>(r.k),
          stepsJson: Value<String>(r.encodeSteps()),
          usageCount: Value<int>(r.usageCount),
          lastUsedAt: Value<int?>(r.lastUsedAt),
          createdAt: now,
          updatedAt: now,
          dirty: const Value<bool>(true),
        ));
  }

  @override
  Future<void> softDelete(String id) async {
    await (db.update(db.routines)..where((t) => t.id.equals(id)))
        .write(RoutinesCompanion(deletedAt: Value<int>(_now), updatedAt: Value<int>(_now), dirty: const Value<bool>(true)));
  }

  @override
  Future<void> bumpUsage(String id, int nowMs) async {
    final row = await (db.select(db.routines)..where((t) => t.id.equals(id))).getSingleOrNull();
    if (row == null) return;
    await (db.update(db.routines)..where((t) => t.id.equals(id))).write(RoutinesCompanion(
          usageCount: Value<int>(row.usageCount + 1),
          lastUsedAt: Value<int>(nowMs),
          updatedAt: Value<int>(nowMs),
          dirty: const Value<bool>(true),
        ));
  }

  @override
  Future<void> replaceAll(List<Routine> routines) async {
    final now = _now;
    await db.transaction(() async {
      final keep = routines.map((r) => r.id).toSet();
      for (final row in await db.select(db.routines).get()) {
        if (!keep.contains(row.id) && row.deletedAt == null) {
          await (db.update(db.routines)..where((t) => t.id.equals(row.id)))
              .write(RoutinesCompanion(deletedAt: Value<int>(now), updatedAt: Value<int>(now), dirty: const Value<bool>(true)));
        }
      }
      for (final r in routines) {
        await upsert(r);
      }
    });
  }
}
