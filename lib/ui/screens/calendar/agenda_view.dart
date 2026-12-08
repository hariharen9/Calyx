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
    final items = itemsOrEmpty(ref.watch(itemsProvider));
    final hour = ref.watch(prefsProvider).value?.hour ?? '24h';
    final today = ref.watch(todayProvider);
    final compact = context.compactDensity;
    final start = nav.agendaStart ?? today;
    final days = nav.agendaDays;
    final filter = nav.filter;
    final groups = <Widget>[];
    for (var i = 0; i < days; i++) {
      final k = addKey(start, i);
      final its = itemsOn(items, k)
          .where((x) =>
              filter == AgendaFilter.all ||
              (filter == AgendaFilter.events && (x.type == ItemType.event || x.type == ItemType.birthday)) ||
              (filter == AgendaFilter.tasks && x.type == ItemType.task) ||
              (filter == AgendaFilter.reminders && x.type == ItemType.reminder))
          .toList();
      if (its.isEmpty) continue;
      final d = pd(k);
      groups.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Opacity(
            opacity: k.compareTo(today) < 0 ? .5 : 1,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                SizedBox(
                  width: 58,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Column(
                      children: <Widget>[
                        Text('${d.day}', style: context.tx.agdBig.copyWith(color: k == today ? t.accent : t.text)),
                        Text(kDayShort[d.weekday % 7], style: context.tx.agdSmall),
                        if (k == today)
                          Container(
                            margin: const EdgeInsets.only(top: 4),
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(color: t.accent, borderRadius: BorderRadius.circular(t.rPill)),
                            child: Text('Today', style: context.tx.tagNow.copyWith(color: t.onAccent)),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: SurfaceCard(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Column(
                        children: <Widget>[
                          for (var j = 0; j < its.length; j++)
                            its[j].type == ItemType.task
                                ? TaskRowView(
                                    item: its[j],
                                    today: today,
                                    compact: compact,
                                    showTopBorder: j > 0,
                                    onToggle: () => actions.toggleTask(its[j].id),
                                    onTap: () => actions.openItem(its[j].id, date: k),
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
                  label: <AgendaFilter, String>{
                    AgendaFilter.all: 'All',
                    AgendaFilter.events: 'Events',
                    AgendaFilter.tasks: 'Tasks',
                    AgendaFilter.reminders: 'Reminders',
                  }[f]!,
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
          const SurfaceCard(
            child: EmptyBox(icon: 'cal', message: 'Nothing matches this filter in the next few weeks.'),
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
