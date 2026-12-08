import '../core/time/date_utils.dart';
import '../data/models/countdown.dart';

/// `cdParts(c)` — live days/hours/minutes/seconds until the target midnight.
class CdParts {
  const CdParts({required this.ms, required this.d, required this.h, required this.m, required this.s});
  final int ms;
  final int d;
  final int h;
  final int m;
  final int s;

  String get clock => '${d}d ${pad2(h)}:${pad2(m)}:${pad2(s)}';
}

CdParts cdParts(Countdown c, DateTime now) {
  final target = pd(c.date);
  final diff = target.difference(now).inMilliseconds;
  final a = diff < 0 ? 0 : diff;
  const day = 86400000;
  const hour = 3600000;
  const minute = 60000;
  return CdParts(
    ms: diff,
    d: a ~/ day,
    h: (a % day) ~/ hour,
    m: (a % hour) ~/ minute,
    s: (a % minute) ~/ 1000,
  );
}
