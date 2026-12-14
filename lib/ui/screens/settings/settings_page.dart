import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app.dart';
import '../screen_exports.dart';
import 'account_sync_section.dart';
import 'appearance_section.dart';
import 'data_section.dart';
import 'reminders_section.dart';
import 'voice_section.dart';

/// Settings page (`.page`): Look and feel, Calendar, Reminders and alarms,
/// Account and sync, Your data and About.
class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  bool _welcome = false;

  Future<void> _pickTheme(String id, Offset globalPoint) async {
    final actions = ref.read(appActionsProvider);
    final prefs = ref.read(prefsProvider).value ?? const Prefs();
    if (id == prefs.theme) return;
    actions.buzz(Haptics.tapSmall);
    final reduce = prefs.reduce || (MediaQuery.maybeDisableAnimationsOf(context) ?? false);
    if (reduce) {
      await actions.setTheme(id);
      return;
    }
    await revealToTheme(ref, id, globalPoint);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final actions = ref.read(appActionsProvider);
    final prefs = ref.watch(prefsProvider).value ?? const Prefs();
    final nav = ref.read(navProvider.notifier);
    return Stack(
      children: <Widget>[
        Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Row(
                children: <Widget>[
                  IconBtn(icon: 'chevL', label: 'Back', onTap: nav.closePage),
                  const SizedBox(width: 12),
                  Expanded(child: Text('Settings', style: context.tx.phead.copyWith(color: t.text))),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    const Ssec('Look and feel'),
                    AppearanceSection(onPickTheme: _pickTheme),
                    const Ssec('Calendar'),
                    SurfaceCard(
                      child: Column(
                        children: <Widget>[
                          SrowCol(
                            title: 'Week starts on',
                            child: RowSeg(
                              options: const <SegOption>[
                                SegOption('1', 'Monday'),
                                SegOption('0', 'Sunday'),
                                SegOption('6', 'Saturday'),
                              ],
                              value: '${prefs.week}',
                              onChanged: (v) => actions.setPrefer((p) => p.copyWith(week: int.parse(v))),
                            ),
                          ),
                          SrowCol(
                            title: 'Time format',
                            child: RowSeg(
                              options: const <SegOption>[
                                SegOption('12h', '12-hour'),
                                SegOption('24h', '24-hour'),
                              ],
                              value: prefs.hour,
                              onChanged: (v) => actions.setPrefer((p) => p.copyWith(hour: v)),
                            ),
                          ),
                          if (!kIsWeb) _DeviceCalendarMirrorRows(prefs: prefs),
                        ],
                      ),
                    ),
                    const Ssec('Reminders and alarms'),
                    RemindersSection(prefs: prefs),
                    const Ssec('Voice'),
                    const VoiceSection(),
                    const Ssec('Account and sync'),
                    const AccountSyncSection(),
                    const Ssec('Your data'),
                    const DataSection(),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(10, 22, 10, 10),
                      child: Column(
                        children: <Widget>[
                          ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: Image.asset(
                              'assets/images/main-icon-leaf.webp',
                              width: 52,
                              height: 52,
                              fit: BoxFit.cover,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text('Calyx 1.0.0', style: context.tx.aboutTitle.copyWith(color: t.text)),
                          const SizedBox(height: 2),
                          Text(
                            'Local-first. Sync is optional and off by default.\nZero telemetry.',
                            textAlign: TextAlign.center,
                            style: context.tx.about,
                          ),
                          const SizedBox(height: 12),
                          AddButton(label: 'Replay welcome', onTap: () => setState(() => _welcome = true)),
                          const SizedBox(height: 18),
                          Container(height: 1, width: 120, color: t.hair),
                          const SizedBox(height: 14),
                          Text(
                            'Crafted by Hariharen',
                            style: context.tx.body(12.5, weight: FontWeight.w600, color: t.muted),
                          ),
                          const SizedBox(height: 6),
                          GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () async {
                              actions.buzz(Haptics.tapSmall);
                              try {
                                await const MethodChannel('calyx.permissions').invokeMethod<void>(
                                  'openUrl',
                                  <String, String>{'url': 'https://hariharen.space'},
                                );
                              } on Object {
                                actions.toast('https://hariharen.space');
                              }
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: t.accentSoft,
                                borderRadius: BorderRadius.circular(t.rPill),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  Text(
                                    'hariharen.space',
                                    style: context.tx.body(12.5, weight: FontWeight.w700, color: t.accent),
                                  ),
                                  const SizedBox(width: 4),
                                  CalyxIcon('chevR', size: 12, color: t.accent),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        if (_welcome)
          Positioned.fill(
            child: WelcomeScreen(
              themeId: prefs.theme,
              onPick: (id) => revealToTheme(ref, id, Offset.zero),
              onStart: () => setState(() => _welcome = false),
            ),
          ),
      ],
    );
  }
}

class _DeviceCalendarMirrorRows extends ConsumerWidget {
  const _DeviceCalendarMirrorRows({required this.prefs});
  final Prefs prefs;

  Future<void> _toggleMirror(WidgetRef ref, bool enable) async {
    final actions = ref.read(appActionsProvider);
    if (!enable) {
      await actions.setPrefer((p) => p.copyWith(mirrorDeviceCalendar: false));
      return;
    }
    final svc = ref.read(deviceCalendarServiceProvider);
    final ok = await svc.hasPermission() || await svc.requestPermission();
    if (!ok) {
      actions.toast('Calendar permission is needed to mirror device events');
      return;
    }
    if (!prefs.mirrorSelectionConfigured && prefs.mirroredCalendarIds.isEmpty) {
      final cals = await svc.listCalendars();
      final picked = DeviceCalendarService.pickDefaultCalendarIds(cals);
      await actions.setPrefer(
        (p) => p.copyWith(
          mirrorDeviceCalendar: true,
          mirroredCalendarIds: picked,
          mirrorSelectionConfigured: true,
        ),
      );
      ref.read(deviceCalendarRefreshProvider.notifier).bump();
      actions.toast(
        picked.isEmpty
            ? 'Device calendars mirrored'
            : 'Mirrored ${picked.length} primary calendar${picked.length == 1 ? '' : 's'}',
      );
      return;
    }
    await actions.setPrefer((p) => p.copyWith(mirrorDeviceCalendar: true));
    ref.read(deviceCalendarRefreshProvider.notifier).bump();
    actions.toast('Device calendars mirrored');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.t;
    final actions = ref.read(appActionsProvider);
    final calsAsync = prefs.mirrorDeviceCalendar ? ref.watch(deviceCalendarsProvider) : null;
    final mirroredAsync = prefs.mirrorDeviceCalendar ? ref.watch(mirroredEventsProvider) : null;
    final mirroredCount = mirroredAsync?.value?.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Srow(
          title: 'Mirror device calendars',
          sub: 'Read-only Google & phone events in Home, Calendar and Briefing',
          trailing: ToggleSwitch(
            value: prefs.mirrorDeviceCalendar,
            onChanged: (v) => _toggleMirror(ref, v),
          ),
          onTap: () => _toggleMirror(ref, !prefs.mirrorDeviceCalendar),
        ),
        if (prefs.mirrorDeviceCalendar)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
            child: calsAsync!.when(
              loading: () => Text('Loading calendars...', style: context.tx.srowSmall),
              error: (_, _) => Text('Could not read calendars', style: context.tx.srowSmall),
              data: (cals) {
                if (cals.isEmpty) {
                  return Row(
                    children: <Widget>[
                      Expanded(child: Text('No device calendars found', style: context.tx.srowSmall)),
                      CalyxChip(
                        label: 'Refresh',
                        selected: false,
                        onTap: () => ref.read(deviceCalendarRefreshProvider.notifier).bump(),
                      ),
                    ],
                  );
                }
                final sortedCals = List<DeviceCalendarInfo>.of(cals)
                  ..sort((a, b) {
                    if (a.primary != b.primary) return a.primary ? -1 : 1;
                    if (a.visible != b.visible) return a.visible ? -1 : 1;
                    final byAcc = a.account.compareTo(b.account);
                    return byAcc != 0 ? byAcc : a.name.compareTo(b.name);
                  });

                final isAllImplicit = !prefs.mirrorSelectionConfigured && prefs.mirroredCalendarIds.isEmpty;
                final activeIds = isAllImplicit
                    ? cals.where((c) => c.visible).map((c) => c.id).toSet()
                    : prefs.mirroredCalendarIds.toSet();
                final primaryIds = DeviceCalendarService.pickDefaultCalendarIds(cals);
                final allIds = cals.map((c) => c.id).toList(growable: false);

                final summaryParts = <String>[
                  '${activeIds.length} of ${cals.length} calendars',
                  if (mirroredCount != null) '$mirroredCount event${mirroredCount == 1 ? '' : 's'}',
                ];

                void setSelection(List<String> ids) {
                  actions.buzz(Haptics.tapSmall);
                  actions.setPrefer(
                    (p) => p.copyWith(
                      mirroredCalendarIds: ids,
                      mirrorSelectionConfigured: true,
                    ),
                  );
                }

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(summaryParts.join(' · '), style: context.tx.srowSmall),
                        ),
                        GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () {
                            actions.buzz(Haptics.tapSmall);
                            ref.read(deviceCalendarRefreshProvider.notifier).bump();
                            actions.toast('Calendars refreshed');
                          },
                          child: Text(
                            'Refresh',
                            style: context.tx.body(12.5, weight: FontWeight.w700, color: t.accent),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: <Widget>[
                        CalyxChip(
                          label: 'Primary',
                          selected: primaryIds.isNotEmpty &&
                              activeIds.length == primaryIds.length &&
                              primaryIds.every(activeIds.contains),
                          onTap: () => setSelection(primaryIds),
                        ),
                        CalyxChip(
                          label: 'All',
                          selected: activeIds.length == allIds.length,
                          onTap: () => setSelection(allIds),
                        ),
                        CalyxChip(
                          label: 'None',
                          selected: activeIds.isEmpty,
                          onTap: () => setSelection(const <String>[]),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Container(
                      decoration: BoxDecoration(
                        color: t.surface2,
                        borderRadius: BorderRadius.circular(t.rMd),
                      ),
                      child: Column(
                        children: <Widget>[
                          for (var i = 0; i < sortedCals.length; i++) ...[
                            if (i > 0) Container(height: 1, color: t.line),
                            _CalendarPickRow(
                              cal: sortedCals[i],
                              selected: activeIds.contains(sortedCals[i].id),
                              onToggle: () {
                                final next = Set<String>.of(activeIds);
                                if (!next.add(sortedCals[i].id)) {
                                  next.remove(sortedCals[i].id);
                                }
                                setSelection(next.toList(growable: false));
                              },
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    _MirrorFilterToggle(
                      title: 'Hide duplicate events',
                      sub: 'Skip events matching Calyx or another calendar',
                      value: prefs.mirrorDeduplicate,
                      onChanged: (v) {
                        actions.buzz(Haptics.toggle);
                        actions.setPrefer((p) => p.copyWith(mirrorDeduplicate: v));
                      },
                    ),
                    _MirrorFilterToggle(
                      title: 'Include all-day events',
                      sub: 'Show holidays, birthdays and full-day blocks',
                      value: prefs.mirrorIncludeAllDay,
                      onChanged: (v) {
                        actions.buzz(Haptics.toggle);
                        actions.setPrefer((p) => p.copyWith(mirrorIncludeAllDay: v));
                      },
                    ),
                    _MirrorFilterToggle(
                      title: 'Hide declined invites',
                      sub: 'Skip meetings you declined',
                      value: prefs.mirrorHideDeclined,
                      onChanged: (v) {
                        actions.buzz(Haptics.toggle);
                        actions.setPrefer((p) => p.copyWith(mirrorHideDeclined: v));
                      },
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            'Mirror window',
                            style: context.tx.body(13, weight: FontWeight.w600, color: t.text),
                          ),
                        ),
                        for (final days in const <int>[14, 30, 60]) ...[
                          if (days != 14) const SizedBox(width: 6),
                          CalyxChip(
                            label: '${days}d',
                            selected: prefs.mirrorDaysAhead == days,
                            onTap: () {
                              actions.buzz(Haptics.tapSmall);
                              actions.setPrefer((p) => p.copyWith(mirrorDaysAhead: days));
                            },
                          ),
                        ],
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
      ],
    );
  }
}

class _CalendarPickRow extends StatelessWidget {
  const _CalendarPickRow({
    required this.cal,
    required this.selected,
    required this.onToggle,
  });

  final DeviceCalendarInfo cal;
  final bool selected;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final subParts = <String>[
      if (cal.account.isNotEmpty) cal.account,
      if (cal.primary) 'Primary',
      if (!cal.visible) 'Hidden on phone',
    ];
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onToggle,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        child: Row(
          children: <Widget>[
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: Color(cal.colorValue),
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    cal.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.tx.body(13.5, weight: FontWeight.w600, color: t.text),
                  ),
                  if (subParts.isNotEmpty)
                    Text(
                      subParts.join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.tx.body(11.5, color: t.muted),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            ToggleSwitch(value: selected, onChanged: (_) => onToggle()),
          ],
        ),
      ),
    );
  }
}

class _MirrorFilterToggle extends StatelessWidget {
  const _MirrorFilterToggle({
    required this.title,
    required this.sub,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String sub;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onChanged(!value),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(title, style: context.tx.body(13, weight: FontWeight.w600, color: t.text)),
                  Text(sub, style: context.tx.body(11.5, color: t.muted)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            ToggleSwitch(value: value, onChanged: onChanged),
          ],
        ),
      ),
    );
  }
}
