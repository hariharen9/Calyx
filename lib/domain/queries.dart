import 'package:flutter/painting.dart';

import '../core/recurrence/recurrence.dart';
import '../core/time/date_utils.dart';
import '../data/models/item.dart';

/// `sortKey(i)`
String sortKey(Item i) => i.allDay ? '00:00' : (i.start ?? '99:99');

/// `itemsOn(key)` — items occurring on a date key, sorted by time of day.
/// By default recurring tasks show only on their next active `date` so Month/Agenda
/// views don't flood with dots; pass `expandTaskRepeats: true` to preview all dates.
List<Item> itemsOn(List<Item> items, String key, {bool expandTaskRepeats = false}) {
  final out = items
      .where(
        (i) => i.type == ItemType.task
            ? (expandTaskRepeats && !i.done ? occursOn(i, key) : i.date == key)
            : occursOn(i, key),
      )
      .toList();
  out.sort((a, b) => sortKey(a).compareTo(sortKey(b)));
  return out;
}

/// `endOf(e)` — explicit end or start + 60 minutes.
String endOf(Item e) => e.end ?? hm(minOf(e.start ?? '00:00') + 60);

class CurNext {
  const CurNext({this.cur, this.next});
  final Item? cur;
  final Item? next;
}

/// `curNext()` — the event happening now and the next one starting later.
CurNext curNext(List<Item> items, DateTime now) {
  final k = ymd(now);
  final nm = nowMin(now);
  Item? cur;
  Item? next;
  for (final e in itemsOn(items, k)) {
    if (e.type != ItemType.event || e.start == null) continue;
    final s = minOf(e.start!);
    final en = minOf(endOf(e));
    if (s <= nm && nm < en) {
      cur ??= e;
    } else if (s > nm) {
      next ??= e;
    }
  }
  return CurNext(cur: cur, next: next);
}

double _max(num a, num b) => a > b ? a.toDouble() : b.toDouble();
double _min(num a, num b) => a < b ? a.toDouble() : b.toDouble();

/// `freeLeft()` — free minutes from now until 23:00, minus merged busy blocks.
double freeLeft(List<Item> items, DateTime now) {
  final nm = nowMin(now);
  const end = 23 * 60;
  if (nm >= end) return 0;
  final blocks = <List<double>>[];
  for (final e in itemsOn(items, ymd(now))) {
    if (e.type != ItemType.event || e.start == null) continue;
    final s = _max(minOf(e.start!), nm);
    final en = _min(minOf(endOf(e)), end);
    if (en > s) blocks.add(<double>[s, en]);
  }
  blocks.sort((x, y) => x[0].compareTo(y[0]));
  var busy = 0.0;
  double? cs;
  double? ce;
  for (final b in blocks) {
    if (cs == null) {
      cs = b[0];
      ce = b[1];
    } else if (b[0] <= ce!) {
      ce = _max(ce, b[1]);
    } else {
      busy += ce - cs;
      cs = b[0];
      ce = b[1];
    }
  }
  if (cs != null) busy += ce! - cs;
  final free = end - nm - busy;
  return free < 0 ? 0 : free;
}

/// `col(it)` resolved against the active theme.
Color colOf(Item it, Color Function(int k) ck, Color hi, Color md, Color lo) {
  if (it.type == ItemType.task) {
    switch (it.pri) {
      case 'high':
        return hi;
      case 'low':
        return lo;
      default:
        return md;
    }
  }
  return ck(it.k == 0 ? 1 : it.k);
}

/// `dotsFor(k)` — up to three distinct colors plus a `+N` marker.
class Dots {
  const Dots(this.colors, this.extra);

  /// Resolved swatches; tasks contribute their priority color, reminders none.
  final List<Color> colors;
  final int extra;
  bool get isEmpty => colors.isEmpty && extra == 0;
}

Dots dotsFor(
  List<Item> items,
  String key,
  Color Function(int k) ck,
  Color hi,
  Color md,
  Color lo, {
  bool expandTaskRepeats = false,
}) {
  final its = itemsOn(items, key, expandTaskRepeats: expandTaskRepeats).where((i) => i.type != ItemType.reminder);
  final cols = <Color>[];
  var count = 0;
  for (final i in its) {
    count++;
    final c = colOf(i, ck, hi, md, lo);
    if (!cols.contains(c)) cols.add(c);
  }
  return Dots(cols.take(3).toList(), count > 3 ? count - 3 : 0);
}
