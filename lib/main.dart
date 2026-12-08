import 'bootstrap.dart';

/// Calyx entry point. The real clock and the real database are always used;
/// `main(args)` accepts `--frozen-clock=2026-10-14T14:30:30` only so the
/// parity tool can reproduce the mock's screenshots, never for production.
Future<void> main(List<String> args) async {
  DateTime? frozen;
  for (final a in args) {
    const flag = '--frozen-clock=';
    if (a.startsWith(flag)) frozen = DateTime.tryParse(a.substring(flag.length));
  }
  await bootstrap(freezeClock: frozen);
}
