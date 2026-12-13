import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/time/date_utils.dart';
import '../data/calendar/device_calendar_service.dart';
import '../data/models/item.dart';
import 'clock_providers.dart';
import 'providers.dart';

final deviceCalendarServiceProvider = Provider<DeviceCalendarService>((ref) => const DeviceCalendarService());

final deviceCalendarRefreshProvider = NotifierProvider<IntNotifier, int>(() => IntNotifier(0));

class IntNotifier extends Notifier<int> {
  IntNotifier(this._initial);
  final int _initial;

  @override
  int build() => _initial;

  void bump() => state = state + 1;
}

final deviceCalendarsProvider = FutureProvider<List<DeviceCalendarInfo>>((ref) async {
  ref.watch(deviceCalendarRefreshProvider);
  final svc = ref.read(deviceCalendarServiceProvider);
  if (!await svc.hasPermission()) return const <DeviceCalendarInfo>[];
  return svc.listCalendars();
});

final mirroredEventsProvider = FutureProvider<List<Item>>((ref) async {
  ref.watch(deviceCalendarRefreshProvider);
  final prefs = ref.watch(prefsProvider).value;
  if (prefs == null || !prefs.mirrorDeviceCalendar) return const <Item>[];
  if (prefs.mirrorSelectionConfigured && prefs.mirroredCalendarIds.isEmpty) {
    return const <Item>[];
  }
  final today = ref.watch(todayProvider);
  final anchor = pd(today);
  final svc = ref.read(deviceCalendarServiceProvider);
  if (!await svc.hasPermission()) return const <Item>[];
  final events = await svc.queryEvents(
    from: anchor.subtract(const Duration(days: 7)),
    to: anchor.add(Duration(days: prefs.mirrorDaysAhead)),
    calendarIds: prefs.mirroredCalendarIds,
    includeAllDay: prefs.mirrorIncludeAllDay,
    hideDeclined: prefs.mirrorHideDeclined,
  );
  return prefs.mirrorDeduplicate ? DeviceCalendarService.deduplicate(events) : events;
});

/// Merges Calyx's database items with mirrored device calendar events (read-only)
/// for Today at a glance, Calendar views, and Morning Briefing.
final calendarItemsProvider = Provider<List<Item>>((ref) {
  final local = itemsOrEmpty(ref.watch(itemsProvider));
  final mirrored = ref.watch(mirroredEventsProvider).value ?? const <Item>[];
  if (mirrored.isEmpty) return local;
  final dedupe = ref.watch(prefsProvider).value?.mirrorDeduplicate ?? true;
  final filtered = dedupe ? DeviceCalendarService.deduplicate(mirrored, existing: local) : mirrored;
  if (filtered.isEmpty) return local;
  return <Item>[...local, ...filtered];
});

final mirroredEventByIdProvider = Provider.family<Item?, String>((ref, id) {
  if (!id.startsWith(mirroredItemPrefix)) return null;
  final mirrored = ref.watch(mirroredEventsProvider).value ?? const <Item>[];
  for (final m in mirrored) {
    if (m.id == id) return m;
  }
  return null;
});
