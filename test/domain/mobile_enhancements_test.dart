import 'package:calyx/core/theme/themes.dart';
import 'package:calyx/core/theme/token_scope.dart';
import 'package:calyx/data/calendar/device_calendar_service.dart';
import 'package:calyx/data/models/item.dart';
import 'package:calyx/data/models/prefs.dart';
import 'package:calyx/data/notifications/alarm_service.dart';
import 'package:calyx/data/notifications/schedule_planner.dart';
import 'package:calyx/domain/task_groups.dart';
import 'package:calyx/ui/widgets/swipe_task_row.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Prefs JSON roundtrips calendar mirroring and task order fields', () {
    const p = Prefs(
      morningBriefingEnabled: true,
      morningBriefingTime: '07:45',
      eveningRolloverEnabled: true,
      eveningRolloverTime: '21:15',
      mirrorDeviceCalendar: true,
      mirroredCalendarIds: <String>['1', '4'],
      taskOrder: <String>['t3', 't1', 't2'],
    );
    final decoded = Prefs.decode(p.encode());
    expect(decoded.morningBriefingEnabled, isTrue);
    expect(decoded.morningBriefingTime, '07:45');
    expect(decoded.eveningRolloverEnabled, isTrue);
    expect(decoded.eveningRolloverTime, '21:15');
    expect(decoded.mirrorDeviceCalendar, isTrue);
    expect(decoded.mirroredCalendarIds, <String>['1', '4']);
    expect(decoded.taskOrder, <String>['t3', 't1', 't2']);
  });

  test('planAlerts schedules Morning Briefing & Evening Rollover and skips dismissed day', () {
    final now = DateTime(2026, 12, 10, 6, 30);
    const prefs = Prefs(
      morningBriefingEnabled: true,
      morningBriefingTime: '08:00',
      eveningRolloverEnabled: true,
      eveningRolloverTime: '20:30',
      briefingDismissedDate: '2026-12-10',
    );
    final items = <Item>[
      const Item(id: 't1', type: ItemType.task, title: 'Ship v2', date: '2026-12-10'),
      const Item(id: 'e1', type: ItemType.event, title: 'Standup', date: '2026-12-10', start: '09:30'),
    ];
    final alerts = planAlerts(items, prefs, now, horizonDays: 2);
    final briefings = alerts.where((a) => a.kind == 'briefing').toList();
    final rollovers = alerts.where((a) => a.kind == 'rollover').toList();

    // Today's briefing was dismissed, so Dec 10 is skipped while Dec 11/12 remain.
    expect(briefings.any((a) => a.date == '2026-12-10'), isFalse);
    expect(briefings.any((a) => a.date == '2026-12-11'), isTrue);
    expect(rollovers.any((a) => a.date == '2026-12-10'), isTrue);
    expect(AlertPayload.decode(rollovers.first.payload)?.kind, 'rollover');
  });

  test('taskGroups honors custom drag-reordered taskOrder within same date', () {
    final items = <Item>[
      const Item(id: 't1', type: ItemType.task, title: 'First high', date: '2026-12-10', pri: 'high'),
      const Item(id: 't2', type: ItemType.task, title: 'Second low', date: '2026-12-10', pri: 'low'),
    ];
    final g = taskGroups(items, '2026-12-10', customOrder: const <String>['t2', 't1']);
    expect(g.today.map((e) => e.id).toList(), <String>['t2', 't1']);
  });

  testWidgets('DeviceCalendarService maps Android CalendarContract results safely', (tester) async {
    const channel = MethodChannel('calyx.calendar');
    final allDayUtc = DateTime.utc(2026, 12, 15).millisecondsSinceEpoch;
    final timedStart = DateTime(2026, 12, 10, 14, 0).millisecondsSinceEpoch;
    final timedEnd = DateTime(2026, 12, 10, 15, 30).millisecondsSinceEpoch;

    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'hasPermission':
          return true;
        case 'listCalendars':
          return <Map<String, Object?>>[
            <String, Object?>{
              'id': '7',
              'name': 'Work',
              'account': 'user@example.com',
              'color': 0xFF1976D2,
              'visible': true,
              'primary': true,
            },
          ];
        case 'queryEvents':
          return <Map<String, Object?>>[
            <String, Object?>{
              'id': '7:100:$allDayUtc',
              'eventId': '100',
              'calendarId': '7',
              'title': 'Offsite day',
              'startMs': allDayUtc,
              'endMs': allDayUtc + 86400000,
              'allDay': true,
              'color': 0xFF1976D2,
            },
            <String, Object?>{
              'id': '7:101:$timedStart',
              'eventId': '101',
              'calendarId': '7',
              'title': 'Product Sync',
              'loc': 'Room 4',
              'startMs': timedStart,
              'endMs': timedEnd,
              'allDay': false,
              'color': 0xFF2E7D32,
            },
          ];
      }
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));

    const svc = DeviceCalendarService();
    final cals = await svc.listCalendars();
    expect(cals.single.name, 'Work');

    final events = await svc.queryEvents(
      from: DateTime(2026, 12, 10),
      to: DateTime(2026, 12, 20),
    );
    expect(events.length, 2);
    expect(isMirroredItem(events[0]), isTrue);
    expect(events[0].allDay, isTrue);
    expect(events[0].date, '2026-12-15');
    expect(events[1].title, 'Product Sync');
    expect(events[1].start, '14:00');
    expect(events[1].end, '15:30');
    expect(events[1].loc, 'Room 4');
  });

  testWidgets('SwipeTaskRow completes on right swipe and reveals Tomorrow / Focus on left swipe', (tester) async {
    var completed = false;
    var tomorrow = false;
    var focused = false;

    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: TokenScope(
          tokens: calm,
          density: 'comfortable',
          child: MediaQuery(
            data: const MediaQueryData(size: Size(400, 800)),
            child: Center(
              child: SizedBox(
                width: 360,
                child: SwipeTaskRow(
                  done: false,
                  onComplete: () => completed = true,
                  onTomorrow: () => tomorrow = true,
                  onFocus: () => focused = true,
                  child: const SizedBox(height: 64, child: Text('Pay electric bill')),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    // Swipe right -> completes.
    await tester.drag(find.text('Pay electric bill'), const Offset(110, 0));
    await tester.pumpAndSettle();
    expect(completed, isTrue);

    // Swipe left -> reveals Tmrw & Focus pills.
    await tester.drag(find.text('Pay electric bill'), const Offset(-100, 0));
    await tester.pumpAndSettle();
    expect(find.text('Tmrw'), findsOneWidget);
    expect(find.text('Focus'), findsOneWidget);

    await tester.tap(find.text('Tmrw'));
    await tester.pumpAndSettle();
    expect(tomorrow, isTrue);

    // Swipe left again -> tap Focus.
    await tester.drag(find.text('Pay electric bill'), const Offset(-100, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Focus'));
    await tester.pumpAndSettle();
    expect(focused, isTrue);
  });

  test('DeviceCalendarService pickDefaultCalendarIds and deduplicate prevent noise and duplicates', () {
    const cals = <DeviceCalendarInfo>[
      DeviceCalendarInfo(
        id: 'h1',
        name: 'Holidays in India',
        account: 'en.indian#holiday@group.v.calendar.google.com',
        colorValue: 0xFF000000,
        visible: true,
        primary: false,
      ),
      DeviceCalendarInfo(
        id: 'p1',
        name: 'Personal',
        account: 'user@gmail.com',
        colorValue: 0xFF2D6A4F,
        visible: true,
        primary: true,
      ),
      DeviceCalendarInfo(
        id: 'b1',
        name: 'Birthdays',
        account: 'addressbook#contacts@group.v.calendar.google.com',
        colorValue: 0xFF000000,
        visible: true,
        primary: false,
      ),
    ];
    expect(DeviceCalendarService.pickDefaultCalendarIds(cals), <String>['p1']);

    const local = Item(
      id: 'local-1',
      type: ItemType.event,
      title: 'Product Sync',
      date: '2026-12-15',
      start: '14:00',
    );
    const mirrored = <Item>[
      Item(
        id: 'devcal:1:10:1',
        type: ItemType.event,
        title: 'product   sync ',
        date: '2026-12-15',
        start: '14:00',
      ),
      Item(
        id: 'devcal:1:11:1',
        type: ItemType.event,
        title: 'Dentist',
        date: '2026-12-16',
        start: '10:00',
      ),
      Item(
        id: 'devcal:2:11:1',
        type: ItemType.event,
        title: 'Dentist',
        date: '2026-12-16',
        start: '10:00',
      ),
    ];

    final deduped = DeviceCalendarService.deduplicate(mirrored, existing: <Item>[local]);
    expect(deduped.map((e) => e.id).toList(), <String>['devcal:1:11:1']);
  });

  test('Prefs round-trips device calendar filter preferences', () {
    const prefs = Prefs(
      mirrorDeviceCalendar: true,
      mirroredCalendarIds: <String>['p1'],
      mirrorSelectionConfigured: true,
      mirrorIncludeAllDay: false,
      mirrorHideDeclined: false,
      mirrorDeduplicate: false,
      mirrorDaysAhead: 60,
    );
    final decoded = Prefs.decode(prefs.encode());
    expect(decoded.mirrorSelectionConfigured, isTrue);
    expect(decoded.mirrorIncludeAllDay, isFalse);
    expect(decoded.mirrorHideDeclined, isFalse);
    expect(decoded.mirrorDeduplicate, isFalse);
    expect(decoded.mirrorDaysAhead, 60);
  });
}
