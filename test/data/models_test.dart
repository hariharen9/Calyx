import 'package:calyx/data/models/countdown.dart';
import 'package:calyx/data/models/item.dart';
import 'package:calyx/data/models/log_models.dart';
import 'package:calyx/data/models/prefs.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Item round trips through JSON', () {
    final item = Item(
      id: 'a',
      type: ItemType.event,
      title: 'Dentist',
      date: '2026-10-14',
      start: '13:00',
      end: '14:00',
      k: 2,
      loc: 'Clinic',
      notes: 'Bring card',
      repeat: const Repeat(unit: 'week', every: 1, days: <int>[1, 3]),
      subs: const <Sub>[Sub(t: 'Read the diff', d: true)],
    );
    final back = Item.fromJson(item.toJson());
    expect(back.id, 'a');
    expect(back.type, ItemType.event);
    expect(back.repeat, item.repeat);
    expect(back.subs.single.d, isTrue);
    expect(back.loc, 'Clinic');
  });

  test('logs and countdowns round trip', () {
    final def = LogDef(id: 'l', name: 'Haircut', icon: 'scissors', target: 28, k: 4);
    expect(LogDef.fromJson(def.toJson()).target, 28);
    final entry = LogEntry(id: 'e', logId: 'l', d: '2026-09-17', cost: 35, note: 'Salon');
    expect(LogEntry.fromJson(entry.toJson(), logId: 'l').cost, 35);
    final c = Countdown(id: 'c', title: 'Trip', date: '2026-12-19', emoji: '🏖️', created: '2026-08-20');
    expect(Countdown.fromJson(c.toJson()).emoji, '🏖️');
  });

  test('prefs decode is tolerant', () {
    expect(Prefs.decode(null).theme, 'calm');
    expect(Prefs.decode('not json').hour, '24h');
    final p = Prefs.decode('{"theme":"focus","hour":"12h","week":0,"snooze":15,"density":"compact","alarm":"loud"}');
    expect(p.theme, 'focus');
    expect(p.week, 0);
    expect(p.snooze, 15);
    expect(p.density, 'compact');
    expect(p.alarm, 'loud');
    expect(Prefs.decode('{"theme":5,"week":"x"}').theme, 'calm');
  });

  test('copyWith can clear nullable fields', () {
    const item = Item(id: 'a', type: ItemType.task, title: 'T', date: '2026-10-14', pri: 'high');
    final cleared = item.copyWith(date: null, pri: null);
    expect(cleared.date, isNull);
    expect(cleared.pri, isNull);
    expect(cleared.title, 'T');
  });
}
