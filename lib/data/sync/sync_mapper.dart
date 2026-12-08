import '../models/countdown.dart';
import '../models/item.dart';
import '../models/log_models.dart';

/// Collections under `users/{uid}/` (PLAN.md 5.6).
class SyncCollection {
  const SyncCollection._();
  static const String items = 'items';
  static const String logs = 'logs';
  static const String logEntries = 'logEntries';
  static const String countdowns = 'countdowns';
}

/// A row flattened into the shape Firestore stores, so the merge logic is
/// pure and testable without a network.
class SyncRecord {
  const SyncRecord({
    required this.collection,
    required this.id,
    required this.updatedAt,
    required this.deletedAt,
    required this.deviceId,
    required this.fields,
  });

  final String collection;
  final String id;
  final int updatedAt;
  final int? deletedAt;
  final String deviceId;

  /// The model-specific columns (title, date, …), already JSON-safe.
  final Map<String, Object?> fields;

  bool get deleted => deletedAt != null;

  /// The full document written to Firestore.
  Map<String, Object?> toDocument({DateTime? createdAt}) => <String, Object?>{
        ...fields,
        'createdAt': createdAt?.millisecondsSinceEpoch ?? updatedAt,
        'updatedAt': updatedAt,
        'deleted': deleted,
        'deletedAt': deletedAt,
        'deviceId': deviceId,
      };

  factory SyncRecord.fromDocument(String collection, String id, Map<String, Object?> doc, {required String fallbackDevice}) {
    final fields = Map<String, Object?>.of(doc)
      ..remove('createdAt')
      ..remove('updatedAt')
      ..remove('deleted')
      ..remove('deletedAt')
      ..remove('deviceId')
      ..remove('serverUpdatedAt');
    return SyncRecord(
      collection: collection,
      id: id,
      updatedAt: (doc['updatedAt'] as num?)?.toInt() ?? 0,
      deletedAt: (doc['deletedAt'] as num?)?.toInt(),
      deviceId: (doc['deviceId'] as String?) ?? fallbackDevice,
      fields: fields,
    );
  }
}

/// Row ↔ document mapping for every synced model.
class SyncMapper {
  const SyncMapper();

  SyncRecord item(Item i, {required int updatedAt, required String deviceId, int? deletedAt}) => SyncRecord(
        collection: SyncCollection.items,
        id: i.id,
        updatedAt: updatedAt,
        deletedAt: deletedAt,
        deviceId: deviceId,
        fields: <String, Object?>{
          ...i.toJson(),
          'repeat': i.repeat?.toJson(),
        }..remove('id'),
      );

  SyncRecord log(LogDef d, {required int updatedAt, required String deviceId, int? deletedAt}) => SyncRecord(
        collection: SyncCollection.logs,
        id: d.id,
        updatedAt: updatedAt,
        deletedAt: deletedAt,
        deviceId: deviceId,
        fields: d.toJson()..remove('id'),
      );

  SyncRecord entry(LogEntry e, {required int updatedAt, required String deviceId, int? deletedAt}) => SyncRecord(
        collection: SyncCollection.logEntries,
        id: e.id,
        updatedAt: updatedAt,
        deletedAt: deletedAt,
        deviceId: deviceId,
        fields: <String, Object?>{...e.toJson(), 'logId': e.logId}..remove('id'),
      );

  SyncRecord countdown(Countdown c, {required int updatedAt, required String deviceId, int? deletedAt}) => SyncRecord(
        collection: SyncCollection.countdowns,
        id: c.id,
        updatedAt: updatedAt,
        deletedAt: deletedAt,
        deviceId: deviceId,
        fields: c.toJson()..remove('id'),
      );

  Item itemFrom(SyncRecord r) => Item.fromJson(<String, Object?>{'id': r.id, ...r.fields});

  LogDef logFrom(SyncRecord r) => LogDef.fromJson(<String, Object?>{'id': r.id, ...r.fields});

  LogEntry entryFrom(SyncRecord r) => LogEntry.fromJson(<String, Object?>{'id': r.id, ...r.fields}, logId: (r.fields['logId'] as String?) ?? '');

  Countdown countdownFrom(SyncRecord r) => Countdown.fromJson(<String, Object?>{'id': r.id, ...r.fields});
}

/// Result of merging one remote record into the local row.
enum MergeOutcome { takeRemote, keepLocal, noChange }

/// Last-write-wins merge on `updatedAt`; ties broken by the greater
/// `deviceId` string (PLAN.md 6.8.4).
///
/// - A newer remote (including tombstones) wins.
/// - A newer local (including an Undo after a delete) wins.
/// - Identical timestamps from the same device are a no-op.
MergeOutcome mergeRecord({
  required SyncRecord remote,
  required SyncRecord? local,
  required String localDeviceId,
}) {
  if (local == null) return MergeOutcome.takeRemote;
  if (remote.updatedAt > local.updatedAt) return MergeOutcome.takeRemote;
  if (remote.updatedAt < local.updatedAt) return MergeOutcome.keepLocal;
  // Same timestamp: the greater device id wins so both sides agree.
  final remoteWins = remote.deviceId.compareTo(localDeviceId) > 0;
  if (!remoteWins) return MergeOutcome.keepLocal;
  // The winning remote is identical to a local row we already hold.
  if (remote.deletedAt == local.deletedAt) return MergeOutcome.noChange;
  return MergeOutcome.takeRemote;
}

/// Tombstones older than this are purged locally and remotely.
const int kTombstonePurgeMs = 60 * 24 * 60 * 60 * 1000;

bool isPurgeableTombstone(SyncRecord r, int nowMs) =>
    r.deletedAt != null && nowMs - r.deletedAt! > kTombstonePurgeMs;

/// Firestore batch limit is 500; Calyx writes at most [kPushBatchSize].
const int kPushBatchSize = 400;

/// Pull pages (PLAN.md 6.8.4).
const int kPullPageSize = 300;
