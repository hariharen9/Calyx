import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drift/drift.dart' hide JsonKey, Query;
import 'package:flutter/foundation.dart' show debugPrint;

import '../../core/time/date_utils.dart';
import '../db/app_database.dart';
import '../models/countdown.dart';
import '../models/item.dart';
import '../models/log_models.dart';
import 'firebase_bootstrap.dart';
import 'sync_mapper.dart';

/// Sync state shown in Settings.
class SyncStatus {
  const SyncStatus({this.busy = false, this.lastSynced, this.error});

  final bool busy;
  final DateTime? lastSynced;
  final String? error;

  String get label {
    if (busy) return 'Syncing…';
    if (error != null) return 'Sync paused. Tap Sync now to retry';
    final at = lastSynced;
    if (at == null) return 'Never synced';
    final mins = DateTime.now().difference(at).inMinutes;
    if (mins < 1) return 'Synced just now';
    if (mins < 60) return 'Synced $mins min ago';
    final hours = mins ~/ 60;
    if (hours < 24) return 'Synced ${hours}h ago';
    return 'Synced ${at.day} ${kMonthShort[at.month - 1]}';
  }
}

/// Sync engine: push dirty rows, pull remote changes by cursor, merge with
/// last-write-wins, and purge old tombstones (PLAN.md 6.8).
class SyncService {
  SyncService({
    required this.db,
    required this.deviceId,
    FirebaseFirestore? firestore,
  }) : _db = firestore;

  final AppDatabase db;
  final String deviceId;
  final FirebaseFirestore? _db;

  static const SyncMapper mapper = SyncMapper();

  final StreamController<SyncStatus> _status = StreamController<SyncStatus>.broadcast();
  SyncStatus _current = const SyncStatus();
  Timer? _pushDebounce;
  Timer? _resumeDebounce;

  Stream<SyncStatus> get status => _status.stream;
  SyncStatus get current => _current;

  bool get available => _db != null && FirebaseBootstrap.available;

  void _emit(SyncStatus s) {
    _current = s;
    if (!_status.isClosed) _status.add(s);
  }

  CollectionReference<Map<String, dynamic>> _col(String uid, String collection) =>
      _db!.collection('users').doc(uid).collection(collection);

  /// Debounced push after a local write (3 s). No-op when not signed in.
  void requestPush(String? uid) {
    if (uid == null || !available) return;
    _pushDebounce?.cancel();
    _pushDebounce = Timer(const Duration(seconds: 3), () {
      unawaited(syncNow(uid));
    });
  }

  /// Debounced sync on resume (30 s).
  void requestResumeSync(String? uid) {
    if (uid == null || !available) return;
    _resumeDebounce?.cancel();
    _resumeDebounce = Timer(const Duration(seconds: 30), () {
      unawaited(syncNow(uid));
    });
  }

  /// Pull then push. Returns false when offline or unavailable.
  Future<bool> syncNow(String uid) async {
    if (!available) return false;
    if (_current.busy) return false;
    _emit(SyncStatus(busy: true, lastSynced: _current.lastSynced));
    try {
      await pull(uid);
      await push(uid);
      await purgeTombstones(uid);
      _emit(SyncStatus(lastSynced: DateTime.now()));
      return true;
    } on Object catch (e) {
      debugPrint('Sync failed: $e');
      _emit(SyncStatus(lastSynced: _current.lastSynced, error: e.toString()));
      return false;
    }
  }

  // -- push ----------------------------------------------------------------

  /// Writes every dirty row (including tombstones) in batches of
  /// [kPushBatchSize], then clears `dirty` only for rows that did not change
  /// since the batch was read.
  Future<void> push(String uid) async {
    final cols = <String, List<SyncRecord>>{
      SyncCollection.items: await _dirtyItems(),
      SyncCollection.logs: await _dirtyLogs(),
      SyncCollection.logEntries: await _dirtyEntries(),
      SyncCollection.countdowns: await _dirtyCountdowns(),
    };
    for (final entry in cols.entries) {
      final records = entry.value;
      for (var start = 0; start < records.length; start += kPushBatchSize) {
        final batch = records.sublist(start, math.min(start + kPushBatchSize, records.length));
        final write = _db!.batch();
        for (final r in batch) {
          write.set(_col(uid, entry.key).doc(r.id), <String, Object?>{
            ...r.toDocument(),
            'serverUpdatedAt': FieldValue.serverTimestamp(),
          });
        }
        await write.commit();
        await _markClean(entry.key, batch);
      }
    }
  }

  Future<void> _markClean(String collection, List<SyncRecord> pushed) async {
    final snapshots = <String, int>{for (final r in pushed) r.id: r.updatedAt};
    await db.transaction(() async {
      if (collection == SyncCollection.items) {
        for (final e in snapshots.entries) {
          await (db.update(db.items)..where((t) => t.id.equals(e.key) & t.updatedAt.equals(e.value)))
              .write(const ItemsCompanion(dirty: Value(false)));
        }
      } else if (collection == SyncCollection.logs) {
        for (final e in snapshots.entries) {
          await (db.update(db.logDefs)..where((t) => t.id.equals(e.key) & t.updatedAt.equals(e.value)))
              .write(const LogDefsCompanion(dirty: Value(false)));
        }
      } else if (collection == SyncCollection.logEntries) {
        for (final e in snapshots.entries) {
          await (db.update(db.logEntries)..where((t) => t.id.equals(e.key) & t.updatedAt.equals(e.value)))
              .write(const LogEntriesCompanion(dirty: Value(false)));
        }
      } else {
        for (final e in snapshots.entries) {
          await (db.update(db.countdowns)..where((t) => t.id.equals(e.key) & t.updatedAt.equals(e.value)))
              .write(const CountdownsCompanion(dirty: Value(false)));
        }
      }
    });
  }

  Future<List<SyncRecord>> _dirtyItems() async {
    final rows = await (db.select(db.items)..where((t) => t.dirty.equals(true))).get();
    return rows.map((r) {
      Repeat? repeat;
      if (r.repeatJson != null && r.repeatJson!.isNotEmpty) {
        try {
          repeat = Repeat.fromJson(Map<String, Object?>.from(jsonDecode(r.repeatJson!) as Map));
        } on FormatException {
          repeat = null;
        }
      }
      List<Sub> subs;
      try {
        subs = (jsonDecode(r.subsJson) as List<Object?>)
            .map((e) => Sub.fromJson(Map<String, Object?>.from(e! as Map)))
            .toList();
      } on FormatException {
        subs = const <Sub>[];
      }
      return mapper.item(
        Item(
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
          alert: r.alert,
          done: r.done,
          subs: subs,
        ),
        updatedAt: r.updatedAt,
        deletedAt: r.deletedAt,
        deviceId: deviceId,
      );
    }).toList();
  }

  Future<List<SyncRecord>> _dirtyLogs() async {
    final rows = await (db.select(db.logDefs)..where((t) => t.dirty.equals(true))).get();
    return rows
        .map((r) => mapper.log(
              LogDef(id: r.id, name: r.name, icon: r.icon, target: r.target, k: r.k),
              updatedAt: r.updatedAt,
              deletedAt: r.deletedAt,
              deviceId: deviceId,
            ))
        .toList();
  }

  Future<List<SyncRecord>> _dirtyEntries() async {
    final rows = await (db.select(db.logEntries)..where((t) => t.dirty.equals(true))).get();
    return rows
        .map((r) => mapper.entry(
              LogEntry(id: r.id, logId: r.logId, d: r.d, cost: r.cost, note: r.note),
              updatedAt: r.updatedAt,
              deletedAt: r.deletedAt,
              deviceId: deviceId,
            ))
        .toList();
  }

  Future<List<SyncRecord>> _dirtyCountdowns() async {
    final rows = await (db.select(db.countdowns)..where((t) => t.dirty.equals(true))).get();
    return rows
        .map((r) => mapper.countdown(
              Countdown(id: r.id, title: r.title, date: r.date, emoji: r.emoji, created: r.created),
              updatedAt: r.updatedAt,
              deletedAt: r.deletedAt,
              deviceId: deviceId,
            ))
        .toList();
  }

  // -- pull ----------------------------------------------------------------

  /// Pulls every collection after its stored cursor, in pages, merging each
  /// page in a transaction and storing the new cursor only afterwards.
  Future<void> pull(String uid) async {
    for (final collection in <String>[
      SyncCollection.items,
      SyncCollection.logs,
      SyncCollection.logEntries,
      SyncCollection.countdowns,
    ]) {
      await _pullCollection(uid, collection);
    }
  }

  Future<void> _pullCollection(String uid, String collection) async {
    var cursor = await _readMeta('pull.$collection');
    while (true) {
      Query<Map<String, dynamic>> query = _col(uid, collection).orderBy('serverUpdatedAt').limit(kPullPageSize);
      final stamp = cursor == null ? null : DateTime.tryParse(cursor);
      if (stamp != null) query = query.startAfter(<Object?>[Timestamp.fromDate(stamp)]);
      final QuerySnapshot<Map<String, dynamic>> page = await query.get();
      if (page.docs.isEmpty) return;
      final records = page.docs
          .map((d) => SyncRecord.fromDocument(collection, d.id, d.data(), fallbackDevice: 'unknown'))
          .toList();
      for (final r in records) {
        await _applyRemote(collection, r);
      }
      final last = page.docs.last.data()['serverUpdatedAt'];
      if (last is Timestamp) cursor = last.toDate().toUtc().toIso8601String();
      await _writeMeta('pull.$collection', cursor ?? DateTime.now().toUtc().toIso8601String());
      if (page.docs.length < kPullPageSize) return;
    }
  }

  Future<void> _applyRemote(String collection, SyncRecord remote) async {
    final local = await _localRecord(collection, remote.id);
    final outcome = mergeRecord(remote: remote, local: local, localDeviceId: deviceId);
    if (outcome != MergeOutcome.takeRemote) return;
    await db.transaction(() async {
      await _writeRemote(collection, remote);
    });
  }

  Future<SyncRecord?> _localRecord(String collection, String id) async {
    if (collection == SyncCollection.items) {
      final r = await (db.select(db.items)..where((t) => t.id.equals(id))).getSingleOrNull();
      if (r == null) return null;
      return mapper.item(
        Item(id: r.id, type: itemTypeFrom(r.type), title: r.title),
        updatedAt: r.updatedAt,
        deletedAt: r.deletedAt,
        deviceId: deviceId,
      );
    }
    if (collection == SyncCollection.logs) {
      final r = await (db.select(db.logDefs)..where((t) => t.id.equals(id))).getSingleOrNull();
      if (r == null) return null;
      return mapper.log(LogDef(id: r.id, name: r.name, icon: r.icon, target: r.target), updatedAt: r.updatedAt, deletedAt: r.deletedAt, deviceId: deviceId);
    }
    if (collection == SyncCollection.logEntries) {
      final r = await (db.select(db.logEntries)..where((t) => t.id.equals(id))).getSingleOrNull();
      if (r == null) return null;
      return mapper.entry(LogEntry(id: r.id, logId: r.logId, d: r.d), updatedAt: r.updatedAt, deletedAt: r.deletedAt, deviceId: deviceId);
    }
    final r = await (db.select(db.countdowns)..where((t) => t.id.equals(id))).getSingleOrNull();
    if (r == null) return null;
    return mapper.countdown(Countdown(id: r.id, title: r.title, date: r.date, emoji: r.emoji, created: r.created), updatedAt: r.updatedAt, deletedAt: r.deletedAt, deviceId: deviceId);
  }

  Future<void> _writeRemote(String collection, SyncRecord remote) async {
    final deletedAt = remote.deletedAt;
    if (collection == SyncCollection.items) {
      final item = mapper.itemFrom(remote);
      await db.into(db.items).insertOnConflictUpdate(ItemsCompanion.insert(
        id: item.id,
        type: item.type.name,
        title: item.title,
        date: Value<String?>(item.date),
        start: Value<String?>(item.start),
        end: Value<String?>(item.end),
        allDay: Value<bool>(item.allDay),
        k: Value<int>(item.k),
        loc: Value<String?>(item.loc),
        notes: Value<String?>(item.notes),
        repeatJson: Value<String?>(item.repeat?.encode()),
        pri: Value<String?>(item.pri),
        alert: Value<String?>(item.alert),
        done: Value<bool>(item.done),
        subsJson: Value<String>(jsonEncode(item.subs.map((s) => s.toJson()).toList())),
        createdAt: remote.updatedAt,
        updatedAt: remote.updatedAt,
        deletedAt: Value<int?>(deletedAt),
        dirty: const Value<bool>(false),
      ));
    } else if (collection == SyncCollection.logs) {
      final d = mapper.logFrom(remote);
      await db.into(db.logDefs).insertOnConflictUpdate(LogDefsCompanion.insert(
        id: d.id,
        name: d.name,
        icon: d.icon,
        target: d.target,
        k: Value<int>(d.k),
        createdAt: remote.updatedAt,
        updatedAt: remote.updatedAt,
        deletedAt: Value<int?>(deletedAt),
        dirty: const Value<bool>(false),
      ));
    } else if (collection == SyncCollection.logEntries) {
      final e = mapper.entryFrom(remote);
      await db.into(db.logEntries).insertOnConflictUpdate(LogEntriesCompanion.insert(
        id: e.id,
        logId: e.logId,
        d: e.d,
        cost: Value<double>(e.cost),
        note: Value<String>(e.note),
        createdAt: remote.updatedAt,
        updatedAt: remote.updatedAt,
        deletedAt: Value<int?>(deletedAt),
        dirty: const Value<bool>(false),
      ));
    } else {
      final c = mapper.countdownFrom(remote);
      await db.into(db.countdowns).insertOnConflictUpdate(CountdownsCompanion.insert(
        id: c.id,
        title: c.title,
        date: c.date,
        emoji: c.emoji,
        created: c.created,
        createdAt: remote.updatedAt,
        updatedAt: remote.updatedAt,
        deletedAt: Value<int?>(deletedAt),
        dirty: const Value<bool>(false),
      ));
    }
  }

  // -- tombstones and cursor ------------------------------------------------

  static const int tombstoneAgeMs = 60 * 24 * 60 * 60 * 1000;

  /// Deletes tombstones older than 60 days locally and remotely.
  Future<void> purgeTombstones(String uid) async {
    final cutoff = DateTime.now().millisecondsSinceEpoch - tombstoneAgeMs;
    final collections = <String, Future<List<String>> Function()>{
      SyncCollection.items: () async => (await db.select(db.items).get())
          .where((r) => r.deletedAt != null && r.deletedAt! < cutoff)
          .map((r) => r.id)
          .toList(),
      SyncCollection.logs: () async => (await db.select(db.logDefs).get())
          .where((r) => r.deletedAt != null && r.deletedAt! < cutoff)
          .map((r) => r.id)
          .toList(),
      SyncCollection.logEntries: () async => (await db.select(db.logEntries).get())
          .where((r) => r.deletedAt != null && r.deletedAt! < cutoff)
          .map((r) => r.id)
          .toList(),
      SyncCollection.countdowns: () async => (await db.select(db.countdowns).get())
          .where((r) => r.deletedAt != null && r.deletedAt! < cutoff)
          .map((r) => r.id)
          .toList(),
    };
    for (final entry in collections.entries) {
      final ids = await entry.value();
      if (ids.isEmpty) continue;
      final write = _db!.batch();
      for (final id in ids) {
        write.delete(_col(uid, entry.key).doc(id));
      }
      await write.commit();
      if (entry.key == SyncCollection.items) {
        await (db.delete(db.items)..where((t) => t.id.isIn(ids))).go();
      } else if (entry.key == SyncCollection.logs) {
        await (db.delete(db.logDefs)..where((t) => t.id.isIn(ids))).go();
      } else if (entry.key == SyncCollection.logEntries) {
        await (db.delete(db.logEntries)..where((t) => t.id.isIn(ids))).go();
      } else {
        await (db.delete(db.countdowns)..where((t) => t.id.isIn(ids))).go();
      }
    }
  }

  /// Deletes every document under `users/{uid}` in batches. Local data and the
  /// device stay untouched.
  Future<void> deleteCloudData(String uid) async {
    for (final collection in <String>[
      SyncCollection.items,
      SyncCollection.logs,
      SyncCollection.logEntries,
      SyncCollection.countdowns,
    ]) {
      while (true) {
        final page = await _col(uid, collection).limit(300).get();
        if (page.docs.isEmpty) break;
        final write = _db!.batch();
        for (final d in page.docs) {
          write.delete(d.reference);
        }
        await write.commit();
      }
    }
    await clearCursors();
    await _db!.collection('users').doc(uid).delete();
  }

  /// Sign-out / delete-cloud keeps local data but forgets cursors.
  Future<void> clearCursors() async {
    for (final collection in <String>[
      SyncCollection.items,
      SyncCollection.logs,
      SyncCollection.logEntries,
      SyncCollection.countdowns,
    ]) {
      await (db.delete(db.syncMeta)..where((t) => t.key.equals('pull.$collection'))).go();
    }
  }

  Future<String?> _readMeta(String key) async {
    final row = await (db.select(db.syncMeta)..where((t) => t.key.equals(key))).getSingleOrNull();
    return row?.value;
  }

  Future<void> _writeMeta(String key, String value) async {
    await db.into(db.syncMeta).insertOnConflictUpdate(SyncMetaCompanion.insert(key: key, value: value));
  }

  void dispose() {
    _pushDebounce?.cancel();
    _resumeDebounce?.cancel();
    _status.close();
  }
}
