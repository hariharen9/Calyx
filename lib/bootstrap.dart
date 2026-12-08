import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'data/db/app_database.dart';
import 'data/repos/prefs_repo.dart';

import 'app.dart';
import 'state/clock_providers.dart';
import 'state/providers.dart';

/// Boot sequence (PLAN.md 6.1): edge-to-edge UI, preferences, the SQLite
/// database, then `runApp` with the ProviderScope. The first frame paints the
/// theme background while the streams open.
Future<void> bootstrap({DateTime? freezeClock}) async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  await SystemChrome.setPreferredOrientations(<DeviceOrientation>[
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);
  final prefs = await SharedPrefsRepo.open();
  final db = AppDatabase();
  runApp(
    ProviderScope(
      overrides: [
        prefsRepoProvider.overrideWithValue(prefs),
        databaseProvider.overrideWithValue(db),
        if (freezeClock != null) clockProvider.overrideWithValue(Clock.fixed(freezeClock)),
      ],
      child: const CalyxApp(),
    ),
  );
}
