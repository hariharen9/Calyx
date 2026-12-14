import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../screen_exports.dart';

/// One calendar day and its items (the mock's `dayList(k)`).

class DayListWidget extends ConsumerWidget {
  const DayListWidget({
    super.key,
    required this.date,
    required this.hour,
    required this.today,
    this.showHead = true,
  });

  final String date;
  final String hour;
  final String today;
  final bool showHead;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final actions = ref.read(appActionsProvider);
    final expandRepeats = ref.watch(navProvider.select((n) => n.showTaskRepeats));
    final items = itemsOn(ref.watch(calendarItemsProvider), date, expandTaskRepeats: expandRepeats);
    final compact = context.compactDensity;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (showHead)
          _DayHead(date: date, items: items, today: today, onAdd: () => actions.compose(date: date)),
        SurfaceCard(
          child: items.isEmpty
              ? EmptyBox(
                  icon: 'cal',
                  message: 'A clear day. Tap Add to plan something.',
                  footer: AddButton(
                    label: 'Plan this day',
                    icon: 'plus',
                    onTap: () => actions.compose(date: date),
                  ),
                )
              : Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    children: <Widget>[
                      for (var i = 0; i < items.length; i++)
                        items[i].type == ItemType.task
                            ? SwipeTaskRow(
                                key: ValueKey<String>('dl-swipe-${items[i].id}-$date'),
                                done: items[i].done,
                                borderRadius: BorderRadius.zero,
                                onThresholdHaptic: () => actions.buzz(Haptics.tapSmall),
                                onComplete: () => actions.toggleTask(items[i].id),
                                onTomorrow: items[i].done
                                    ? null
                                    : () => actions.rolloverTask(items[i].id, nextDate: addKey(date, 1)),
                                onFocus: items[i].done
                                    ? null
                                    : () => actions.openFocus(itemId: items[i].id, title: items[i].title),
                                child: TaskRowView(
                                  item: items[i],
                                  today: today,
                                  compact: compact,
                                  showTopBorder: i > 0,
                                  onToggle: () => actions.toggleTask(items[i].id),
                                  onTap: () => actions.openItem(items[i].id, date: date),
                                ),
                              )
                            : ItemRow(
                                item: items[i],
                                hour: hour,
                                compact: compact,
                                showTopBorder: i > 0,
                                onTap: () => actions.openItem(items[i].id, date: date),
                              ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}

class _DayHead extends StatelessWidget {
  const _DayHead({required this.date, required this.items, required this.today, required this.onAdd});
  final String date;
  final List<Item> items;
  final String today;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final diff = pd(date).difference(pd(today)).inDays;
    final relTitle = switch (diff) {
      0 => 'Today',
      1 => 'Tomorrow',
      -1 => 'Yesterday',
      _ => longDate(date),
    };
    final events = items.where((it) => it.type == ItemType.event).length;
    final tasks = items.where((it) => it.type == ItemType.task).length;
    final others = items.length - events - tasks;
    final parts = <String>[
      if (events > 0) '$events ${events == 1 ? 'event' : 'events'}',
      if (tasks > 0) '$tasks ${tasks == 1 ? 'task' : 'tasks'}',
      if (others > 0) '$others ${others == 1 ? 'reminder' : 'reminders'}',
      if (diff >= -1 && diff <= 1) longDate(date),
    ];
    final sub = items.isEmpty
        ? (diff >= -1 && diff <= 1 ? 'Nothing planned yet · ${longDate(date)}' : 'Nothing planned yet')
        : parts.join(' · ');
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 18, 4, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  relTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.tx.dayhead.copyWith(color: t.text),
                ),
                const SizedBox(height: 2),
                Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tx.dayheadSmall),
              ],
            ),
          ),
          AddButton(label: 'Add', icon: 'plus', onTap: onAdd),
        ],
      ),
    );
  }
}
