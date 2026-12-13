import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:calyx/core/theme/themes.dart';
import 'package:calyx/core/theme/token_scope.dart';
import 'package:calyx/data/db/app_database.dart';
import 'package:calyx/data/models/prefs.dart';
import 'package:calyx/data/repos/repos.dart';
import 'package:calyx/data/voice/speech_service.dart';
import 'package:calyx/state/clock_providers.dart';
import 'package:calyx/state/providers.dart';
import 'package:calyx/state/voice_providers.dart';
import 'package:calyx/ui/sheets/voice_sheet.dart';

class _Prefs implements PrefsRepo {
  @override
  String get deviceId => 'test-device';

  _Prefs(this.p);
  Prefs p;
  @override
  Prefs get current => p;
  @override
  Stream<Prefs> watch() async* {
    yield p;
  }

  @override
  Future<void> update(Prefs Function(Prefs) f) async {
    p = f(p);
  }
}

/// A microphone that immediately "hears" a fixed sentence and then stops.
class _FakeSpeech implements VoiceSpeechEngine {
  _FakeSpeech(this.words);

  final String words;
  bool _listening = false;
  ValueChanged<bool>? _onListening;

  @override
  bool get listening => _listening;

  @override
  Future<VoiceStartResult> start({
    required bool onDevice,
    String? localeId,
    required ValueChanged<VoiceTranscript> onTranscript,
    required ValueChanged<double> onLevel,
    required ValueChanged<VoiceSpeechFailure> onFailure,
    required ValueChanged<bool> onListening,
  }) async {
    _onListening = onListening;
    _listening = true;
    onListening(true);
    Future<void>.microtask(() {
      onLevel(-1);
      onTranscript(VoiceTranscript(words: words, isFinal: true));
    });
    return VoiceStartResult.started;
  }

  @override
  Future<void> stop() async {
    _listening = false;
    _onListening?.call(false);
  }

  @override
  Future<void> cancel() async {
    _listening = false;
  }

  @override
  Future<String?> systemLocaleLabel() async => 'English (United States)';

  @override
  Future<void> dispose() async {}
}

void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase.memory());
  tearDown(() async => db.close());

  Future<void> show(WidgetTester tester, String words, Prefs prefs) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          clockProvider.overrideWithValue(Clock.fixed(DateTime(2026, 10, 14, 14, 30, 30))),
          databaseProvider.overrideWithValue(db),
          prefsRepoProvider.overrideWithValue(_Prefs(prefs)),
          voiceSpeechProvider.overrideWithValue(_FakeSpeech(words)),
        ],
        child: MediaQuery(
          data: const MediaQueryData(size: Size(392, 852)),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: TokenScope(
              tokens: calm,
              density: 'comfortable',
              child: const SingleChildScrollView(child: VoiceSheet()),
            ),
          ),
        ),
      ),
    );
    // First pump mounts the sheet, then its post-frame callback starts the mic.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 50));
  }

  testWidgets('voice review card and commit write a reminder', (tester) async {
    try {
      await show(tester, 'remind me to stretch in 20 minutes', const Prefs(voiceAutoAdd: false));

      expect(find.text('Here’s what I heard'), findsOneWidget);
      expect(find.text('Set reminder'), findsOneWidget);
      expect(find.text('Try saying'), findsNothing);

      await tester.ensureVisible(find.text('Set reminder'));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.text('Set reminder'));
      await tester.pump(const Duration(milliseconds: 250));

      final rows = await db.select(db.items).get();
      final item = rows.firstWhere((r) => r.title == 'Stretch');
      expect(item.type, 'reminder');
      expect(item.date, '2026-10-14');
      expect(item.start, '14:51');
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 10));
    }
  });

  testWidgets('confident captures auto-add without a tap', (tester) async {
    try {
      await show(tester, 'buy milk tomorrow', const Prefs(voiceAutoAdd: true));
      // Understanding -> one-second countdown -> write -> 680 ms close.
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(milliseconds: 100));

      final rows = await db.select(db.items).get();
      final item = rows.firstWhere((r) => r.title == 'Buy milk');
      expect(item.type, 'task');
      expect(item.date, '2026-10-15');
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 10));
    }
  });
}
