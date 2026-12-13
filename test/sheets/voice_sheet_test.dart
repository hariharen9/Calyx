import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:calyx/core/theme/themes.dart';
import 'package:calyx/core/theme/token_scope.dart';
import 'package:calyx/data/db/app_database.dart';
import 'package:calyx/data/models/item.dart';
import 'package:calyx/data/models/prefs.dart';
import 'package:calyx/data/repos/drift_repos.dart';
import 'package:calyx/data/repos/repos.dart';
import 'package:calyx/data/voice/speech_service.dart';
import 'package:calyx/state/clock_providers.dart';
import 'package:calyx/state/providers.dart';
import 'package:calyx/state/voice_providers.dart';
import 'package:calyx/ui/sheets/voice_sheet.dart';
import 'package:calyx/ui/widgets/buttons.dart';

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

class _SheetHost extends StatefulWidget {
  const _SheetHost();
  @override
  State<_SheetHost> createState() => _SheetHostState();
}

class _SheetHostState extends State<_SheetHost> {
  @override
  Widget build(BuildContext context) => const VoiceSheet();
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
        child: const MediaQuery(
          data: MediaQueryData(size: Size(392, 852)),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: TokenScope(
              tokens: calm,
              density: 'comfortable',
              child: SingleChildScrollView(child: _SheetHost()),
            ),
          ),
        ),
      ),
    );
    // First pump mounts the sheet, then its post-frame callback starts the mic.
    await tester.pump();
    await tester.pump();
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
      // Understanding -> four-second countdown -> write -> 680 ms close.
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.textContaining('Adding automatically'), findsOneWidget);
      await tester.pump(const Duration(seconds: 4));
      await tester.pump(const Duration(milliseconds: 100));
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

  testWidgets('review first stops the countdown and keeps the card', (tester) async {
    try {
      await show(tester, 'buy milk tomorrow', const Prefs(voiceAutoAdd: true));
      await tester.pump(const Duration(milliseconds: 250));
      await tester.ensureVisible(find.text('Review first'));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.text('Review first'));
      await tester.pump(const Duration(seconds: 5));
      expect(find.textContaining('Adding automatically'), findsNothing);
      expect(await db.select(db.items).get(), isEmpty);
      expect(find.text('Add task'), findsOneWidget);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 10));
    }
  });

  testWidgets('a spoken timer starts a focus timer when committed', (tester) async {
    try {
      await show(tester, 'set a timer for 10 minutes', const Prefs(voiceAutoAdd: false));
      expect(find.textContaining('Timer'), findsWidgets);
      await tester.ensureVisible(find.text('Start timer'));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.text('Start timer'));
      await tester.pump(const Duration(milliseconds: 250));

      final sessions = await db.select(db.focusSessions).get();
      expect(sessions, hasLength(1));
      expect(sessions.first.plannedMinutes, 10);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 10));
    }
  });

  testWidgets('a spoken step is added to the matched task', (tester) async {
    try {
      await tester.runAsync(() async {
        await DriftItemsRepo(db).upsert(const Item(id: 't1', type: ItemType.task, title: 'Write report'));
      });
      // Pre-mount a container so the items stream has emitted before the sheet
      // reads it, then mount the real sheet under the same scope.
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            clockProvider.overrideWithValue(Clock.fixed(DateTime(2026, 10, 14, 14, 30, 30))),
            databaseProvider.overrideWithValue(db),
            prefsRepoProvider.overrideWithValue(_Prefs(const Prefs(voiceAutoAdd: false))),
            voiceSpeechProvider.overrideWithValue(_FakeSpeech('add a step buy milk to write report')),
          ],
          child: const SizedBox.shrink(),
        ),
      );
      final container = ProviderScope.containerOf(tester.element(find.byType(SizedBox)));
      container.listen(itemsProvider, (_, _) {});
      for (var i = 0; i < 25 && container.read(itemsProvider).value == null; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 20));
      }
      expect(container.read(itemsProvider).value, isNotNull);
      await show(tester, 'add a step buy milk to write report', const Prefs(voiceAutoAdd: false));
      await tester.pump(const Duration(milliseconds: 150));
      // One match is the field chip, the other the commit button.
      expect(find.text('Add step'), findsWidgets);
      final step = find.widgetWithText(CalyxButton, 'Add step').last;
      await tester.ensureVisible(step);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(step);
      await tester.pump(const Duration(milliseconds: 250));

      final rows = await db.select(db.items).get();
      final row = rows.firstWhere((r) => r.id == 't1');
      expect(row.subsJson, contains('Buy milk'));
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 10));
    }
  });
}
