import 'dart:async';

import 'package:clock/clock.dart';
import 'package:uuid/uuid.dart';

import '../../core/time/date_utils.dart';
import '../models/countdown.dart';
import '../models/item.dart';
import '../models/log_models.dart';
import '../models/prefs.dart';
import 'repos.dart';

/// In-memory repositories used by Phase 1 (UI parity on the demo data) and by
/// tests. Mutation semantics mirror the Drift repositories of Phase 2:
/// tombstones, restore, `updatedAt`/`dirty` bookkeeping and optimistic writes.
class FakeStore {
  FakeStore(this.seed, {String? today})
      : items = List<Item>.of(seed.items),
        defs = List<LogDef>.of(seed.logs),
        entries = List<LogEntry>.of(seed.entries),
        countdowns = List<Countdown>.of(seed.countdowns),
        _today = today ?? ymd(clock.now());

  final Seed seed;
  final String _today;

  List<Item> items;
  List<LogDef> defs;
  List<LogEntry> entries;
  List<Countdown> countdowns;

  final Set<String> deletedItems = <String>{};
  final Set<String> deletedDefs = <String>{};
  final Set<String> deletedEntries = <String>{};
  final Set<String> deletedCountdowns = <String>{};

  final StreamController<List<Item>> _itemsCtl = StreamController<List<Item>>.broadcast();
  final StreamController<List<LogDef>> _defsCtl = StreamController<List<LogDef>>.broadcast();
  final StreamController<List<LogEntry>> _entriesCtl = StreamController<List<LogEntry>>.broadcast();
  final StreamController<List<Countdown>> _cdsCtl = StreamController<List<Countdown>>.broadcast();

  int _stamp() => clock.now().millisecondsSinceEpoch;

  void _emitItems() => _itemsCtl.add(List<Item>.unmodifiable(items.where((i) => !deletedItems.contains(i.id))));
  void _emitDefs() => _defsCtl.add(List<LogDef>.unmodifiable(defs.where((d) => !deletedDefs.contains(d.id))));
  void _emitEntries() => _entriesCtl.add(List<LogEntry>.unmodifiable(entries.where((e) => !deletedEntries.contains(e.id))));
  void _emitCds() => _cdsCtl.add(List<Countdown>.unmodifiable(countdowns.where((c) => !deletedCountdowns.contains(c.id))));

  List<Item> get liveItems => items.where((i) => !deletedItems.contains(i.id)).toList();
  List<LogDef> get liveDefs => defs.where((d) => !deletedDefs.contains(d.id)).toList();
  List<LogEntry> get liveEntries => entries.where((e) => !deletedEntries.contains(e.id)).toList();
  List<Countdown> get liveCountdowns => countdowns.where((c) => !deletedCountdowns.contains(c.id)).toList();

  void dispose() {
    _itemsCtl.close();
    _defsCtl.close();
    _entriesCtl.close();
    _cdsCtl.close();
  }

  String get today => _today;
}

class Seed {
  Seed({required this.items, required this.logs, required this.entries, required this.countdowns});
  final List<Item> items;
  final List<LogDef> logs;
  final List<LogEntry> entries;
  final List<Countdown> countdowns;
  static final Seed empty = Seed(items: <Item>[], logs: <LogDef>[], entries: <LogEntry>[], countdowns: <Countdown>[]);
}

class FakeItemsRepo implements ItemsRepo {
  FakeItemsRepo(this.store);
  final FakeStore store;

  @override
  Stream<List<Item>> watchAll() async* {
    yield List<Item>.unmodifiable(store.liveItems);
    yield* store._itemsCtl.stream;
  }

  @override
  Future<void> upsert(Item item) async {
    final now = store._stamp();
    final idx = store.items.indexWhere((i) => i.id == item.id);
    final stamped = item.createdAt == 0
        ? item.copyWith(createdAt: now, updatedAt: now)
        : item.copyWith(updatedAt: now);
    if (idx < 0) {
      store.items.add(stamped);
    } else {
      store.items[idx] = stamped;
    }
    store.deletedItems.remove(item.id);
    store._emitItems();
  }

  @override
  Future<void> softDelete(String id) async {
    store.deletedItems.add(id);
    store._emitItems();
  }

  @override
  Future<void> restore(String id) async {
    store.deletedItems.remove(id);
    store._emitItems();
  }

  @override
  Future<void> setDone(String id, bool done) async {
    final idx = store.items.indexWhere((i) => i.id == id);
    if (idx < 0) return;
    store.items[idx] = store.items[idx].copyWith(done: done, updatedAt: store._stamp());
    store._emitItems();
  }

  @override
  Future<void> setSubs(String id, List<Sub> subs) async {
    final idx = store.items.indexWhere((i) => i.id == id);
    if (idx < 0) return;
    store.items[idx] = store.items[idx].copyWith(subs: subs, updatedAt: store._stamp());
    store._emitItems();
  }

  @override
  Future<void> replaceAll(List<Item> items) async {
    store.deletedItems
      ..clear()
      ..addAll(store.items.map((i) => i.id));
    final now = store._stamp();
    for (final i in items) {
      final idx = store.items.indexWhere((x) => x.id == i.id);
      final stamped = i.copyWith(createdAt: i.createdAt == 0 ? now : i.createdAt, updatedAt: now);
      if (idx < 0) {
        store.items.add(stamped);
      } else {
        store.items[idx] = stamped;
      }
      store.deletedItems.remove(i.id);
    }
    store._emitItems();
  }
}

class FakeLogsRepo implements LogsRepo {
  FakeLogsRepo(this.store);
  final FakeStore store;

  @override
  Stream<List<LogDef>> watchDefs() async* {
    yield List<LogDef>.unmodifiable(store.liveDefs);
    yield* store._defsCtl.stream;
  }

  @override
  Stream<List<LogEntry>> watchEntries() async* {
    yield List<LogEntry>.unmodifiable(store.liveEntries);
    yield* store._entriesCtl.stream;
  }

  @override
  Stream<List<LogEntry>> watchEntriesFor(String logId) =>
      watchEntries().map((all) => all.where((e) => e.logId == logId).toList());

  @override
  Future<void> upsertDef(LogDef d) async {
    final now = store._stamp();
    final idx = store.defs.indexWhere((x) => x.id == d.id);
    final stamped = d.createdAt == 0 ? d.copyWith(createdAt: now, updatedAt: now) : d.copyWith(updatedAt: now);
    if (idx < 0) {
      store.defs.add(stamped);
    } else {
      store.defs[idx] = stamped;
    }
    store.deletedDefs.remove(d.id);
    store._emitDefs();
  }

  @override
  Future<void> renameDef(String id, String name) async {
    final idx = store.defs.indexWhere((x) => x.id == id);
    if (idx < 0) return;
    store.defs[idx] = store.defs[idx].copyWith(name: name, updatedAt: store._stamp());
    store._emitDefs();
  }

  @override
  Future<void> deleteDef(String id) async {
    for (final e in store.entries) {
      if (e.logId == id) store.deletedEntries.add(e.id);
    }
    store.deletedDefs.add(id);
    store._emitDefs();
    store._emitEntries();
  }

  @override
  Future<void> resetLog(String id) async {
    for (final e in store.entries) {
      if (e.logId == id) store.deletedEntries.add(e.id);
    }
    store._emitEntries();
  }

  @override
  Future<void> addEntry(LogEntry e) async {
    final now = store._stamp();
    final stamped = e.createdAt == 0 ? e.copyWith(createdAt: now, updatedAt: now) : e.copyWith(updatedAt: now);
    if (!store.entries.any((x) => x.id == e.id)) store.entries.add(stamped);
    store.deletedEntries.remove(e.id);
    store._emitEntries();
  }

  @override
  Future<void> updateEntry(LogEntry e) async {
    final idx = store.entries.indexWhere((x) => x.id == e.id);
    if (idx < 0) return;
    store.entries[idx] = e.copyWith(updatedAt: store._stamp());
    store._emitEntries();
  }

  @override
  Future<void> deleteEntry(String id) async {
    final live = store.liveEntries.where((e) => e.logId == _logIdOf(id)).toList();
    if (live.length < 2) throw const LastEntryError();
    store.deletedEntries.add(id);
    store._emitEntries();
  }

  @override
  Future<void> deleteEntryForced(String id) async {
    store.deletedEntries.add(id);
    store._emitEntries();
  }

  String? _logIdOf(String entryId) {
    for (final e in store.entries) {
      if (e.id == entryId) return e.logId;
    }
    return null;
  }

  @override
  Future<void> restoreDef(String id) async {
    store.deletedDefs.remove(id);
    store._emitDefs();
  }

  @override
  Future<void> restoreEntry(String id) async {
    store.deletedEntries.remove(id);
    store._emitEntries();
  }

  @override
  Future<void> replaceAll(List<LogDef> defs, List<LogEntry> entries) async {
    store.deletedDefs
      ..clear()
      ..addAll(store.defs.map((d) => d.id));
    store.deletedEntries
      ..clear()
      ..addAll(store.entries.map((e) => e.id));
    final now = store._stamp();
    for (final d in defs) {
      final idx = store.defs.indexWhere((x) => x.id == d.id);
      final stamped = d.copyWith(createdAt: d.createdAt == 0 ? now : d.createdAt, updatedAt: now);
      if (idx < 0) {
        store.defs.add(stamped);
      } else {
        store.defs[idx] = stamped;
      }
      store.deletedDefs.remove(d.id);
    }
    for (final e in entries) {
      final idx = store.entries.indexWhere((x) => x.id == e.id);
      final stamped = e.copyWith(createdAt: e.createdAt == 0 ? now : e.createdAt, updatedAt: now);
      if (idx < 0) {
        store.entries.add(stamped);
      } else {
        store.entries[idx] = stamped;
      }
      store.deletedEntries.remove(e.id);
    }
    store._emitDefs();
    store._emitEntries();
  }
}

class FakeCountdownsRepo implements CountdownsRepo {
  FakeCountdownsRepo(this.store);
  final FakeStore store;

  @override
  Stream<List<Countdown>> watchAll() async* {
    yield List<Countdown>.unmodifiable(store.liveCountdowns);
    yield* store._cdsCtl.stream;
  }

  @override
  Future<void> upsert(Countdown c) async {
    final idx = store.countdowns.indexWhere((x) => x.id == c.id);
    final stamped = c.copyWith(updatedAt: store._stamp());
    if (idx < 0) {
      store.countdowns.add(stamped);
    } else {
      store.countdowns[idx] = stamped;
    }
    store.deletedCountdowns.remove(c.id);
    store._emitCds();
  }

  @override
  Future<void> softDelete(String id) async {
    store.deletedCountdowns.add(id);
    store._emitCds();
  }

  @override
  Future<void> restore(String id) async {
    store.deletedCountdowns.remove(id);
    store._emitCds();
  }

  @override
  Future<void> replaceAll(List<Countdown> items) async {
    store.deletedCountdowns
      ..clear()
      ..addAll(store.countdowns.map((c) => c.id));
    for (final c in items) {
      final idx = store.countdowns.indexWhere((x) => x.id == c.id);
      final stamped = c.copyWith(updatedAt: store._stamp());
      if (idx < 0) {
        store.countdowns.add(stamped);
      } else {
        store.countdowns[idx] = stamped;
      }
      store.deletedCountdowns.remove(c.id);
    }
    store._emitCds();
  }
}

/// Non-persistent preferences used by tests and previews. The app uses
/// [SharedPrefsRepo] from `prefs_repo.dart`.
class InMemoryPrefsRepo implements PrefsRepo {
  InMemoryPrefsRepo([Prefs initial = const Prefs()]) : _current = initial;

  Prefs _current;
  final StreamController<Prefs> _ctl = StreamController<Prefs>.broadcast();

  @override
  Prefs get current => _current;

  @override
  Stream<Prefs> watch() async* {
    yield _current;
    yield* _ctl.stream;
  }

  @override
  Future<void> update(Prefs Function(Prefs) f) async {
    _current = f(_current);
    _ctl.add(_current);
  }

  void dispose() => _ctl.close();
}

/// Deterministic ids for demo data so goldens are stable.
String demoId(String prefix) => const Uuid().v5(Namespace.url.value, 'calyx:$prefix');
