import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../screen_exports.dart';

/// "Reminders and alarms": default style, snooze duration and the
/// Notification health row (PLAN.md 3.J).

class RemindersSection extends ConsumerWidget {
  const RemindersSection({super.key, required this.prefs});

  final Prefs prefs;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final actions = ref.read(appActionsProvider);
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
