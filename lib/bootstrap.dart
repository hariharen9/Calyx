import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'data/repos/prefs_repo.dart';

import 'app.dart';
import 'state/clock_providers.dart';
import 'state/providers.dart';

/// Boot sequence (PLAN.md 6.1 steps 1–3 and 6–8):
/// edge-to-edge UI, preferences, then `runApp` with the ProviderScope. The DB
/// open lands in Phase 3; Phase 1 reads the demo seed behind repositories.
Future<void> bootstrap({DateTime? freezeClock}) async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  await SystemChrome.setPreferredOrientations(<DeviceOrientation>[
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);
  final prefs = await SharedPrefsRepo.open();
  runApp(
    ProviderScope(
      overrides: [
        prefsRepoProvider.overrideWithValue(prefs),
        if (freezeClock != null) clockProvider.overrideWithValue(Clock.fixed(freezeClock)),
      ],
      child: const CalyxApp(),
    ),
  );
}
