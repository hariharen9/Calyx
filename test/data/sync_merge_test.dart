import 'package:calyx/data/sync/sync_mapper.dart';
import 'package:flutter_test/flutter_test.dart';

SyncRecord rec({
  String id = 'r1',
  required int updatedAt,
  String device = 'deviceA',
  int? deletedAt,
  String collection = SyncCollection.items,
}) =>
    SyncRecord(
      collection: collection,
      id: id,
      updatedAt: updatedAt,
      deletedAt: deletedAt,
      deviceId: device,
      fields: const <String, Object?>{'title': 'Dentist'},
    );

void main() {
  const localDevice = 'deviceA';

  test('the newer remote wins', () {
    expect(
      mergeRecord(remote: rec(updatedAt: 200), local: rec(updatedAt: 100), localDeviceId: localDevice),
      MergeOutcome.takeRemote,
    );
  });

  test('the newer local is kept', () {
    expect(
      mergeRecord(remote: rec(updatedAt: 100), local: rec(updatedAt: 200), localDeviceId: localDevice),
      MergeOutcome.keepLocal,
    );
  });

  test('ties are broken by the greater device id', () {
    // remote device "deviceB" > local "deviceA": the remote record wins, but
    // when it is identical to the local row there is nothing to write.
    expect(
      mergeRecord(remote: rec(updatedAt: 100, device: 'deviceB'), local: rec(updatedAt: 100), localDeviceId: localDevice),
      MergeOutcome.noChange,
    );
    // A winning remote that differs (e.g. a tombstone) is applied.
    expect(
      mergeRecord(
        remote: rec(updatedAt: 100, device: 'deviceB', deletedAt: 100),
        local: rec(updatedAt: 100),
        localDeviceId: localDevice,
      ),
      MergeOutcome.takeRemote,
    );
    // remote device "device0" < local "deviceA"
    expect(
      mergeRecord(remote: rec(updatedAt: 100, device: 'device0'), local: rec(updatedAt: 100), localDeviceId: localDevice),
      MergeOutcome.keepLocal,
    );
  });

  test('identical rows with the same tombstone state are a no-op', () {
    expect(
      mergeRecord(remote: rec(updatedAt: 100), local: rec(updatedAt: 100), localDeviceId: localDevice),
      MergeOutcome.keepLocal,
    );
  });

  test('a newer tombstone wins', () {
    const remote = SyncRecord(collection: SyncCollection.items, id: 'r1', updatedAt: 300, deletedAt: 300, deviceId: 'deviceB', fields: <String, Object?>{});
    final local = rec(updatedAt: 100);
    expect(mergeRecord(remote: remote, local: local, localDeviceId: localDevice), MergeOutcome.takeRemote);
  });

  test('undo after delete wins when it is newer', () {
    final restored = rec(updatedAt: 400);
    final tombstone = SyncRecord(collection: SyncCollection.items, id: 'r1', updatedAt: 300, deletedAt: 300, deviceId: 'deviceB', fields: <String, Object?>{});
    expect(mergeRecord(remote: tombstone, local: restored, localDeviceId: localDevice), MergeOutcome.keepLocal);
  });

  test('a row missing locally is always taken', () {
    expect(mergeRecord(remote: rec(updatedAt: 5), local: null, localDeviceId: localDevice), MergeOutcome.takeRemote);
  });

  test('documents carry the sync fields and round trip', () {
    final doc = rec(updatedAt: 1234, deletedAt: null).toDocument();
    expect(doc['updatedAt'], 1234);
    expect(doc['deleted'], isFalse);
    final back = SyncRecord.fromDocument(SyncCollection.items, 'r1', doc, fallbackDevice: 'x');
    expect(back.updatedAt, 1234);
    expect(back.fields['title'], 'Dentist');
    expect(back.fields.containsKey('updatedAt'), isFalse);
  });

  test('tombstones older than 60 days are purgeable', () {
    final now = DateTime.utc(2026, 10, 14).millisecondsSinceEpoch;
    final old = now - const Duration(days: 61).inMilliseconds;
    final recent = now - const Duration(days: 10).inMilliseconds;
    expect(isPurgeableTombstone(rec(updatedAt: old, deletedAt: old), now), isTrue);
    expect(isPurgeableTombstone(rec(updatedAt: recent, deletedAt: recent), now), isFalse);
    expect(isPurgeableTombstone(rec(updatedAt: old), now), isFalse);
  });

  test('batch limits match the plan', () {
    expect(kPushBatchSize, 400);
    expect(kPullPageSize, 300);
  });
}
