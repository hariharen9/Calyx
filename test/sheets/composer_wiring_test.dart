import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:calyx/app.dart';
import 'package:calyx/data/models/item.dart';
import 'package:calyx/data/models/prefs.dart';
import 'package:calyx/data/notifications/notification_service.dart';
import 'package:calyx/data/notifications/schedule_planner.dart';
import 'package:calyx/data/repos/demo_seeder.dart';
import 'package:calyx/state/clock_providers.dart';
import 'package:calyx/state/nav_state.dart';
import 'package:calyx/state/providers.dart';
import 'package:calyx/state/scheduler_providers.dart';
import 'package:calyx/ui/sheets/composer_sheet.dart';
import 'package:calyx/ui/widgets/pickers.dart';

import '../helpers/fake_repos.dart';

class _NoopScheduler extends SchedulerController {
  @override
  NotificationScheduler build() => NotificationScheduler(clock: Clock.fixed(DateTime(2026, 10, 14, 14, 30, 30)));
  @override
  void rebuild() {}
  @override
  Future<void> applyNow(List<PlannedAlert> alerts) async {}
  @override
  Future<void> rebuildNow() async {}
}

void main() {
  testWidgets('ComposerSheet date/time pickers work inside CalyxApp and save all-day, duration, and subtasks',
      (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final store = FakeStore(Seed(items: const [], logs: const [], entries: const [], countdowns: const []), today: '2026-10-14');
    addTearDown(store.dispose);
    final prefs = InMemoryPrefsRepo(const Prefs(seen: true));
    addTearDown(prefs.dispose);
    final fixedClock = Clock.fixed(DateTime(2026, 10, 14, 14, 30, 30));

    late ProviderContainer container;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          clockProvider.overrideWithValue(fixedClock),
          itemsRepoProvider.overrideWithValue(FakeItemsRepo(store)),
          logsRepoProvider.overrideWithValue(FakeLogsRepo(store)),
          countdownsRepoProvider.overrideWithValue(FakeCountdownsRepo(store)),
          prefsRepoProvider.overrideWithValue(prefs),
          schedulerProvider.overrideWith(_NoopScheduler.new),
        ],
        child: Builder(
          builder: (context) {
            container = ProviderScope.containerOf(context, listen: false);
            return const CalyxApp();
          },
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));

    // Open Create something via + FAB.
    await tester.tap(find.bySemanticsLabel('Create something'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    // Verify tapping DateField opens Material date picker without MaterialLocalizations crash.
    await tester.ensureVisible(find.byType(DateField));
    await tester.pump();
    await tester.tap(find.byType(DateField));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('OK'), findsOneWidget);
    await tester.tap(find.text('OK'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);

    // Fill title, tap "14:00" and "2h" duration chip, and save event.
    final titleField = find.descendant(of: find.byType(ComposerSheet), matching: find.byType(EditableText)).first;
    await tester.ensureVisible(titleField);
    await tester.pump();
    await tester.enterText(titleField, 'Workshop');
    await tester.pump();
    await tester.ensureVisible(find.text('14:00'));
    await tester.pump();
    await tester.tap(find.text('14:00'));
    await tester.pump();
    await tester.ensureVisible(find.text('2h'));
    await tester.pump();
    await tester.tap(find.text('2h'));
    await tester.pump();
    await tester.ensureVisible(find.text('Add event'));
    await tester.pump();
    await tester.tap(find.text('Add event'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(store.liveItems.length, 1);
    var items = store.liveItems;
    expect(items.first.title, 'Workshop');
    expect(items.first.type, ItemType.event);
    expect(items.first.start, '14:00');
    expect(items.first.end, '16:00');

    // Open again, switch to Task, add a subtask, pick Anytime, and save.
    await tester.tap(find.bySemanticsLabel('Create something'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Task'));
    await tester.pump();
    await tester.enterText(titleField, 'Pack bag');
    await tester.ensureVisible(find.text('Anytime'));
    await tester.pump();
    await tester.tap(find.text('Anytime'));
    await tester.pump();
    final subField = find.descendant(of: find.byType(ComposerSheet), matching: find.byType(EditableText)).at(1);
    await tester.ensureVisible(subField);
    await tester.pump();
    await tester.enterText(subField, 'Charger');
    final addSubBtn = find.descendant(of: find.byType(ComposerSheet), matching: find.text('Add'));
    await tester.ensureVisible(addSubBtn);
    await tester.pump();
    await tester.tap(addSubBtn);
    await tester.pump();
    await tester.ensureVisible(find.text('Add task'));
    await tester.pump();
    await tester.tap(find.text('Add task'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    items = store.liveItems;
    final task = items.firstWhere((i) => i.title == 'Pack bag');
    expect(task.type, ItemType.task);
    expect(task.date, isNull);
    expect(task.subs.length, 1);
    expect(task.subs.first.t, 'Charger');

    // Open again, switch to Countdown tab, and save a countdown.
    await tester.tap(find.bySemanticsLabel('Create something'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Countdown'));
    await tester.pump();
    await tester.enterText(titleField, 'Trip');
    await tester.pump();
    await tester.ensureVisible(find.text('Start countdown'));
    await tester.pump();
    await tester.tap(find.text('Start countdown'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(store.liveCountdowns.length, 1);
    expect(store.liveCountdowns.first.title, 'Trip');
    expect(container.read(navProvider).trackTab, TrackTab.until);

    // Open again, switch to Log tab, and save a log.
    await tester.tap(find.bySemanticsLabel('Create something'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Log'));
    await tester.pump();
    await tester.enterText(titleField, 'Haircut');
    await tester.pump();
    await tester.ensureVisible(find.text('Start tracking'));
    await tester.pump();
    await tester.tap(find.text('Start tracking'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(store.liveDefs.length, 1);
    expect(store.liveDefs.first.name, 'Haircut');
    expect(container.read(navProvider).trackTab, TrackTab.since);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 500));
  });
}
