import '../../data/models/item.dart';
import '../time/date_utils.dart';

/// The mock's `REP` table.
const Map<String, Repeat?> kRepeatPresets = <String, Repeat?>{
  'none': null,
  'daily': Repeat(unit: 'day', every: 1),
  'weekdays': Repeat(unit: 'week', every: 1, days: <int>[1, 2, 3, 4, 5]),
  'weekly': Repeat(unit: 'week', every: 1),
  'monthly': Repeat(unit: 'month', every: 1),
  'yearly': Repeat(unit: 'year', every: 1),
};

/// `repKey(r)` — reverse lookup of [kRepeatPresets].
String repKey(Repeat? r) {
  if (r == null) return 'none';
  for (final entry in kRepeatPresets.entries) {
    final p = entry.value;
    if (p == null) continue;
    if (p.unit == r.unit && p.every == r.every && p.days.length == r.days.length) {
      var same = true;
      for (var i = 0; i < p.days.length; i++) {
        if (p.days[i] != r.days[i]) {
          same = false;
          break;
        }
      }
      if (same) return entry.key;
    }
  }
  return 'none';
}

/// `repLabel(r)`
String repLabel(Repeat? r) {
  if (r == null) return '';
  const labels = <String, String>{
    'daily': 'Every day',
    'weekdays': 'Weekdays',
    'weekly': 'Every week',
    'monthly': 'Every month',
    'yearly': 'Every year',
  };
  return labels[repKey(r)] ?? 'Every ${r.every} ${r.unit}s';
}

/// `occursOn(it, key)` ported exactly, including the weekly-days interval rule
/// `floor(n/7) % every` measured from the start week and the monthly rule that
/// ignores short months (a 31st repeat only lands on months that have a 31st).
bool occursOn(Item it, String key) {
  final date = it.date;
  if (date == null) return false;
  if (date == key) return true;
  final r = it.repeat;
  if (r == null || key.compareTo(date) < 0) return false;
  final dDow = dayOfWeek(key);
  final dDom = dayOfMonth(key);
  final dMon = monthOf(key);
  final dYear = yearOf(key);
  final sDom = dayOfMonth(date);
  final sMon = monthOf(date);
  final sYear = yearOf(date);
  final n = diffD(date, key);
  switch (r.unit) {
    case 'day':
      return n % r.every == 0;
    case 'week':
      if (r.days.isNotEmpty) return r.days.contains(dDow) && (n ~/ 7) % r.every == 0;
      return n % (7 * r.every) == 0;
    case 'month':
      return dDom == sDom && ((dYear - sYear) * 12 + dMon - sMon) % r.every == 0;
    case 'year':
      return dDom == sDom && dMon == sMon;
  }
  return false;
}

/// `nextOcc(it)` — next date a repeating item occurs from today onward
/// (bounded to 400 days as in the mock). Tasks and non-repeating items return
/// their own date.
String? nextOcc(Item it, {required String today}) {
  if (it.type == ItemType.task || it.repeat == null) return it.date;
  for (var i = 0; i < 400; i++) {
    final k = addKey(today, i);
    if (occursOn(it, k)) return k;
  }
  return it.date;
}

/// Finds the next occurrence of a repeating [Item] strictly after [afterKey]
/// (used when completing a recurring task so its due date advances cleanly).
String? nextAfter(Item it, String afterKey) {
  if (it.date == null || it.repeat == null) return null;
  for (var i = 1; i <= 400; i++) {
    final k = addKey(afterKey, i);
    if (occursOn(it, k)) return k;
  }
  return null;
}
