import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/routine.dart';
import '../screens/screen_exports.dart';

/// Morning Briefing sheet: today's snapshot, upcoming birthdays/countdowns,
/// overdue Days-Since logs, and 1-tap starter routine drop-in.
class BriefingSheet extends ConsumerWidget {
  const BriefingSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.t;
    final actions = ref.read(appActionsProvider);
    final today = ref.watch(todayProvider);
    final items = itemsOrEmpty(ref.watch(itemsProvider));
    final calItems = ref.watch(calendarItemsProvider);
    final todayEvents = itemsOn(calItems, today).where((i) => i.type == ItemType.event).toList();
    final dueTasks = items
        .where((i) => i.type == ItemType.task && !i.done && i.date != null && i.date!.compareTo(today) <= 0)
        .toList();
    final soonCds = ref
        .watch(allCountdownsProvider)
        .where((c) => diffD(today, c.date) >= 0 && diffD(today, c.date) <= 3)
        .toList();
    final overdueLogs = ref.watch(logsWithStatsProvider).where((l) => l.stats.ratio >= 1.0).toList();
    final routines = <Routine>[...routinesOrEmpty(ref.watch(routinesProvider)), ...kStarterRoutines];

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
                Text('Morning briefing', style: context.tx.shead.copyWith(color: t.text)),
                const SizedBox(height: 4),
                Text(longDate(today), style: context.tx.sheadSmall),
                const SizedBox(height: 14),
                SurfaceCard(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: _StatCol(
                          value: '${todayEvents.length}',
                          label: 'Events',
                          color: t.accent,
                        ),
                      ),
                      Expanded(
                        child: _StatCol(
                          value: '${dueTasks.length}',
                          label: 'Tasks due',
                          color: dueTasks.isNotEmpty ? t.hi : t.text,
                        ),
                      ),
                      Expanded(
                        child: _StatCol(
                          value: '${soonCds.length}',
                          label: 'Soon',
                          color: t.text,
                        ),
                      ),
                    ],
                  ),
                ),
                if (soonCds.isNotEmpty) ...<Widget>[
                  const SectionHead('Birthdays & countdowns', margin: EdgeInsets.fromLTRB(4, 16, 4, 8)),
                  SurfaceCard(
                    child: Column(
                      children: <Widget>[
                        for (var i = 0; i < soonCds.length; i++)
                          Container(
                            decoration: BoxDecoration(
                              border: i > 0 ? Border(top: BorderSide(color: t.hair)) : null,
                            ),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            child: Row(
                              children: <Widget>[
                                Text(soonCds[i].emoji, style: const TextStyle(fontSize: 20)),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    soonCds[i].title,
                                    style: context.tx.body(14, weight: FontWeight.w600, color: t.text),
                                  ),
                                ),
                                Text(
                                  diffD(today, soonCds[i].date) == 0 ? 'Today!' : 'in ${diffD(today, soonCds[i].date)}d',
                                  style: context.tx.body(12.5, weight: FontWeight.w700, color: t.accent),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
                if (overdueLogs.isNotEmpty) ...<Widget>[
                  const SectionHead('Due trackers', margin: EdgeInsets.fromLTRB(4, 16, 4, 8)),
                  SurfaceCard(
                    child: Column(
                      children: <Widget>[
                        for (var i = 0; i < overdueLogs.length; i++)
                          Container(
                            decoration: BoxDecoration(
                              border: i > 0 ? Border(top: BorderSide(color: t.hair)) : null,
                            ),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            child: Row(
                              children: <Widget>[
                                CalyxIcon(overdueLogs[i].def.icon, size: 18, color: t.ck(overdueLogs[i].def.k)),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    overdueLogs[i].def.name,
                                    style: context.tx.body(14, weight: FontWeight.w600, color: t.text),
                                  ),
                                ),
                                AddButton(
                                  label: 'Log',
                                  icon: 'plus',
                                  onTap: () => actions.logNow(overdueLogs[i].def.id),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
                const SectionHead('Start with a routine', margin: EdgeInsets.fromLTRB(4, 16, 4, 8)),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    for (final r in routines.take(3))
                      CalyxChip(
                        label: '+ ${r.title}',
                        selected: false,
                        onTap: () => actions.applyRoutine(r, date: today),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                CalyxButton(
                  label: 'Done for this morning',
                  icon: 'check',
                  onTap: () {
                    actions.setPrefer((p) => p.copyWith(briefingDismissedDate: today));
                    ref.read(navProvider.notifier).closeSheet();
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatCol extends StatelessWidget {
  const _StatCol({required this.value, required this.label, required this.color});
  final String value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(value, style: context.tx.num(24, weight: FontWeight.w800, color: color)),
        const SizedBox(height: 2),
        Text(label, style: context.tx.body(11.5, color: context.t.muted)),
      ],
    );
  }
}
