import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/focus_session.dart';
import '../screens/screen_exports.dart';

/// Evening Rollover sheet: celebrates today's completed tasks + focus minutes,
/// and lets the user resolve unfinished tasks in one tap.
class RolloverSheet extends ConsumerWidget {
  const RolloverSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.t;
    final actions = ref.read(appActionsProvider);
    final today = ref.watch(todayProvider);
    final items = itemsOrEmpty(ref.watch(itemsProvider));
    final focusToday = focusOrEmpty(ref.watch(focusSessionsProvider))
        .where((f) => f.date == today && f.status == FocusStatus.completed)
        .toList();
    final focusMin = focusToday.fold<int>(
      0,
      (s, f) => s + (f.actualSeconds > 0 ? (f.actualSeconds / 60).round() : f.plannedMinutes),
    );
    final doneToday = items.where((i) => i.type == ItemType.task && i.done && i.date == today).length;
    final remaining = items
        .where((i) => i.type == ItemType.task && !i.done && i.date != null && i.date!.compareTo(today) <= 0)
        .toList();
    final tmrw = addKey(today, 1);
    final nextWk = addKey(today, 7);

    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const GrabHandle(),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text('Evening rollover', style: context.tx.shead.copyWith(color: t.text)),
                const SizedBox(height: 4),
                Text(
                  '$doneToday tasks done · ${focusMin}m focused today',
                  style: context.tx.sheadSmall,
                ),
                const SizedBox(height: 14),
                if (remaining.isEmpty)
                  const SurfaceCard(
                    child: EmptyBox(icon: 'check', message: 'Every task for today is wrapped up. Rest well!'),
                  )
                else ...<Widget>[
                  for (final task in remaining)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: SurfaceCard(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(task.title, style: context.tx.body(14.5, weight: FontWeight.w700, color: t.text)),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: <Widget>[
                                CalyxChip(
                                  label: 'Done',
                                  selected: false,
                                  onTap: () => actions.setItemDone(task.id, true),
                                ),
                                CalyxChip(
                                  label: 'Tomorrow',
                                  selected: false,
                                  onTap: () => actions.rolloverTask(task.id, nextDate: tmrw),
                                ),
                                CalyxChip(
                                  label: '+1 week',
                                  selected: false,
                                  onTap: () => actions.rolloverTask(task.id, nextDate: nextWk),
                                ),
                                CalyxChip(
                                  label: 'Anytime',
                                  selected: false,
                                  onTap: () => actions.rolloverTask(task.id, nextDate: null),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  const SizedBox(height: 6),
                  CalyxButton(
                    label: 'Move all ${remaining.length} to tomorrow',
                    icon: 'chevR',
                    onTap: () async {
                      await actions.rolloverAllRemaining(remaining, tmrw);
                      actions.setPrefer((p) => p.copyWith(rolloverDismissedDate: today));
                      if (context.mounted) ref.read(navProvider.notifier).closeSheet();
                    },
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
