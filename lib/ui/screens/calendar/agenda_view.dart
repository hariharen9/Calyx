import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../screen_exports.dart';

/// `.chips` filters + day groups + "Show earlier" / "Show more days".

class AgendaView extends ConsumerWidget {
  const AgendaView({super.key, required this.navSeq});

  final int navSeq;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.t;
    final nav = ref.watch(navProvider);
    final actions = ref.read(appActionsProvider);
    final items = ref.watch(calendarItemsProvider);
    final hour = ref.watch(prefsProvider).value?.hour ?? '24h';
    final today = ref.watch(todayProvider);
    final compact = context.compactDensity;
    final start = nav.agendaStart ?? today;
    final days = nav.agendaDays;
    final filter = nav.filter;

    bool matchesFilter(Item x, AgendaFilter f) =>
        f == AgendaFilter.all ||
        (f == AgendaFilter.events && (x.type == ItemType.event || x.type == ItemType.birthday)) ||
        (f == AgendaFilter.tasks && x.type == ItemType.task) ||
        (f == AgendaFilter.reminders && x.type == ItemType.reminder);

    final counts = <AgendaFilter, int>{for (final f in AgendaFilter.values) f: 0};
    final groups = <Widget>[];
    String? lastMonthKey;

    for (var i = 0; i < days; i++) {
      final k = addKey(start, i);
      final dayAll = itemsOn(items, k, expandTaskRepeats: nav.showTaskRepeats);
      for (final x in dayAll) {
        counts[AgendaFilter.all] = (counts[AgendaFilter.all] ?? 0) + 1;
        if (x.type == ItemType.event || x.type == ItemType.birthday) {
          counts[AgendaFilter.events] = (counts[AgendaFilter.events] ?? 0) + 1;
        } else if (x.type == ItemType.task) {
          counts[AgendaFilter.tasks] = (counts[AgendaFilter.tasks] ?? 0) + 1;
        } else if (x.type == ItemType.reminder) {
          counts[AgendaFilter.reminders] = (counts[AgendaFilter.reminders] ?? 0) + 1;
        }
      }

      final its = dayAll.where((x) => matchesFilter(x, filter)).toList();
      if (its.isEmpty) continue;
      final d = pd(k);
      final monthKey = '${d.year}-${d.month}';
      if (monthKey != lastMonthKey) {
        lastMonthKey = monthKey;
        groups.add(
          Padding(
            padding: EdgeInsets.fromLTRB(4, groups.isEmpty ? 2 : 10, 4, 8),
            child: Text(
              '${kMonths[d.month - 1]} ${d.year}',
              style: context.tx.body(11.5, weight: FontWeight.w700, color: t.muted),
            ),
          ),
        );
      }
      final diff = pd(k).difference(pd(today)).inDays;
      groups.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Opacity(
            opacity: k.compareTo(today) < 0 ? .55 : 1,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => actions.compose(date: k),
                  child: SizedBox(
                    width: 60,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Column(
                        children: <Widget>[
                          Text('${d.day}', style: context.tx.agdBig.copyWith(color: k == today ? t.accent : t.text)),
                          Text('${kDayShort[d.weekday % 7]} · ${kMonthShort[d.month - 1]}', style: context.tx.agdSmall),
                          if (k == today)
                            Container(
                              margin: const EdgeInsets.only(top: 4),
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(color: t.accent, borderRadius: BorderRadius.circular(t.rPill)),
                              child: Text('Today', style: context.tx.tagNow.copyWith(color: t.onAccent)),
                            )
                          else if (diff == 1)
                            Container(
                              margin: const EdgeInsets.only(top: 4),
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(color: t.accentSoft, borderRadius: BorderRadius.circular(t.rPill)),
                              child: Text('Tmrw', style: context.tx.tagNow.copyWith(color: t.accent)),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: SurfaceCard(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Column(
                        children: <Widget>[
                          for (var j = 0; j < its.length; j++)
                            its[j].type == ItemType.task
                                ? SwipeTaskRow(
                                    key: ValueKey<String>('ag-swipe-${its[j].id}-$k'),
                                    done: its[j].done,
                                    borderRadius: BorderRadius.zero,
                                    onThresholdHaptic: () => actions.buzz(Haptics.tapSmall),
                                    onComplete: () => actions.toggleTask(its[j].id),
                                    onTomorrow: its[j].done
                                        ? null
                                        : () {
                                            final next = addKey(k, 1);
                                            actions.rolloverTask(its[j].id, nextDate: next);
                                          },
                                    onFocus: its[j].done
                                        ? null
                                        : () => actions.openFocus(itemId: its[j].id, title: its[j].title),
                                    child: TaskRowView(
                                      item: its[j],
                                      today: today,
                                      compact: compact,
                                      showTopBorder: j > 0,
                                      onToggle: () => actions.toggleTask(its[j].id),
                                      onTap: () => actions.openItem(its[j].id, date: k),
                                    ),
                                  )
                                : ItemRow(
                                    item: its[j],
                                    hour: hour,
                                    compact: compact,
                                    showTopBorder: j > 0,
                                    onTap: () => actions.openItem(its[j].id, date: k),
                                  ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }
    const baseLabels = <AgendaFilter, String>{
      AgendaFilter.all: 'All',
      AgendaFilter.events: 'Events',
      AgendaFilter.tasks: 'Tasks',
      AgendaFilter.reminders: 'Reminders',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.only(bottom: 14),
          child: Row(
            children: <Widget>[
              for (final f in AgendaFilter.values) ...<Widget>[
                if (f != AgendaFilter.values.first) const SizedBox(width: 8),
                CalyxChip(
                  label: (counts[f] ?? 0) > 0 ? '${baseLabels[f]!} (${counts[f]})' : baseLabels[f]!,
                  selected: filter == f,
                  onTap: () => ref.read(navProvider.notifier).setFilter(f),
                ),
              ],
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: GhostButton(
            label: 'Show earlier',
            leadingIcon: 'chevL',
            onTap: () {
              actions.buzz(Haptics.tapSmall);
              ref.read(navProvider.notifier).setAgenda(addKey(start, -7), days + 7);
            },
          ),
        ),
        if (groups.isEmpty)
          SurfaceCard(
            child: EmptyBox(
              icon: 'cal',
              message: 'Nothing matches this filter in the next few weeks.',
              footer: AddButton(
                label: 'Add item',
                icon: 'plus',
                onTap: () => actions.compose(date: today),
              ),
            ),
          )
        else
          ...groups,
        GhostButton(
          label: 'Show more days',
          onTap: () => ref.read(navProvider.notifier).setAgenda(start, days + 30),
        ),
      ],
    );
  }
}
