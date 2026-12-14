import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../state/scheduler_providers.dart';
import '../screen_exports.dart';

/// "Reminders and alarms": default style, snooze duration, scheduled ritual
/// push reminders, focus alarm and Notification health (PLAN.md 3.J).

class RemindersSection extends ConsumerWidget {
  const RemindersSection({super.key, required this.prefs});

  final Prefs prefs;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final actions = ref.read(appActionsProvider);
    final t = context.t;
    return SurfaceCard(
      child: Column(
        children: <Widget>[
          SrowCol(
            title: 'Default reminder style',
            sub: 'Loud alarm rings until you dismiss it',
            child: RowSeg(
              options: const <SegOption>[
                SegOption('standard', 'Standard'),
                SegOption('loud', 'Loud alarm'),
              ],
              value: prefs.alarm,
              onChanged: (v) {
                actions.setPrefer((p) => p.copyWith(alarm: v));
                actions.rebuildNotifications();
              },
            ),
          ),
          SrowCol(
            title: 'Snooze duration',
            child: RowSeg(
              options: const <SegOption>[
                SegOption('5', '5 min'),
                SegOption('10', '10 min'),
                SegOption('15', '15 min'),
                SegOption('30', '30 min'),
              ],
              value: '${prefs.snooze}',
              onChanged: (v) {
                actions.setPrefer((p) => p.copyWith(snooze: int.parse(v)));
                actions.rebuildNotifications();
              },
            ),
          ),
          Srow(
            title: 'Focus completion alarm',
            sub: 'Ring and vibrate when a timer finishes in background',
            trailing: ToggleSwitch(
              value: prefs.focusRingAlarm,
              onChanged: (v) => actions.setPrefer((p) => p.copyWith(focusRingAlarm: v)),
            ),
            onTap: () => actions.setPrefer((p) => p.copyWith(focusRingAlarm: !prefs.focusRingAlarm)),
          ),
          Srow(
            title: 'Morning briefing',
            sub: prefs.morningBriefingEnabled
                ? 'Daily snapshot at ${fmtT(prefs.morningBriefingTime, hour: prefs.hour)} · Tap time to change'
                : 'Daily notification that opens your day briefing',
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (prefs.morningBriefingEnabled) ...<Widget>[
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () async {
                      final picked = await Pickers.time(context, initial: prefs.morningBriefingTime);
                      if (picked != null) {
                        await actions.setPrefer((p) => p.copyWith(morningBriefingTime: picked));
                        actions.rebuildNotifications();
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: t.accentSoft,
                        borderRadius: BorderRadius.circular(t.rPill),
                      ),
                      child: Text(
                        fmtT(prefs.morningBriefingTime, hour: prefs.hour),
                        style: context.tx.body(12.5, weight: FontWeight.w700, color: t.accent),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                ToggleSwitch(
                  value: prefs.morningBriefingEnabled,
                  onChanged: (v) async {
                    await actions.setPrefer((p) => p.copyWith(morningBriefingEnabled: v));
                    actions.rebuildNotifications();
                  },
                ),
              ],
            ),
            onTap: () async {
              final next = !prefs.morningBriefingEnabled;
              await actions.setPrefer((p) => p.copyWith(morningBriefingEnabled: next));
              actions.rebuildNotifications();
            },
          ),
          Srow(
            title: 'Evening rollover',
            sub: prefs.eveningRolloverEnabled
                ? 'Daily closeout at ${fmtT(prefs.eveningRolloverTime, hour: prefs.hour)} · Tap time to change'
                : 'Daily reminder to carry forward open tasks',
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (prefs.eveningRolloverEnabled) ...<Widget>[
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () async {
                      final picked = await Pickers.time(context, initial: prefs.eveningRolloverTime);
                      if (picked != null) {
                        await actions.setPrefer((p) => p.copyWith(eveningRolloverTime: picked));
                        actions.rebuildNotifications();
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: t.accentSoft,
                        borderRadius: BorderRadius.circular(t.rPill),
                      ),
                      child: Text(
                        fmtT(prefs.eveningRolloverTime, hour: prefs.hour),
                        style: context.tx.body(12.5, weight: FontWeight.w700, color: t.accent),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                ToggleSwitch(
                  value: prefs.eveningRolloverEnabled,
                  onChanged: (v) async {
                    await actions.setPrefer((p) => p.copyWith(eveningRolloverEnabled: v));
                    actions.rebuildNotifications();
                  },
                ),
              ],
            ),
            onTap: () async {
              final next = !prefs.eveningRolloverEnabled;
              await actions.setPrefer((p) => p.copyWith(eveningRolloverEnabled: next));
              actions.rebuildNotifications();
            },
          ),
          if (!kIsWeb)
            Srow(
              title: 'Floating reminder popup',
              sub: 'Show a bottom action card over other apps to mark done or snooze',
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  if (prefs.floatingReminders) ...<Widget>[
                    GestureDetector(
                      onTap: () async {
                        actions.buzz(Haptics.tapSmall);
                        final overlay = ref.read(floatingOverlayProvider);
                        final ok = await overlay.showOverlay(
                          title: 'Submit weekly report',
                          subtitle: 'Work · Due today',
                          notes: 'Get the team updates ready for Monday.',
                        );
                        if (!ok) {
                          actions.toast('Enable "Display over other apps" in Android settings');
                          await overlay.requestPermission();
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: t.surface2,
                          borderRadius: BorderRadius.circular(t.rPill),
                        ),
                        child: Text(
                          'Preview',
                          style: context.tx.body(12.5, weight: FontWeight.w600, color: t.accent),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  ToggleSwitch(
                    value: prefs.floatingReminders,
                    onChanged: (v) async {
                      final overlay = ref.read(floatingOverlayProvider);
                      if (v && !await overlay.hasPermission()) {
                        actions.toast('Allow "Display over other apps" for Calyx, then toggle on');
                        await overlay.requestPermission();
                        return;
                      }
                      await actions.setPrefer((p) => p.copyWith(floatingReminders: v));
                      actions.rebuildNotifications();
                    },
                  ),
                ],
              ),
              onTap: () async {
                final next = !prefs.floatingReminders;
                final overlay = ref.read(floatingOverlayProvider);
                if (next && !await overlay.hasPermission()) {
                  actions.toast('Allow "Display over other apps" for Calyx, then toggle on');
                  await overlay.requestPermission();
                  return;
                }
                await actions.setPrefer((p) => p.copyWith(floatingReminders: next));
                actions.rebuildNotifications();
              },
            ),
          Srow(
            title: 'Notification health',
            sub: 'Check exact alarms, battery and permissions',
            trailing: const SrowChevron(),
            onTap: actions.openHealth,
          ),
        ],
      ),
    );
  }
}
