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
    final items = itemsOn(itemsOrEmpty(ref.watch(itemsProvider)), date);
    final compact = context.compactDensity;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (showHead)
          _DayHead(date: date, count: items.length, today: today, onAdd: () => actions.compose(date: date)),
        SurfaceCard(
          child: items.isEmpty
              ? const EmptyBox(icon: 'cal', message: 'A clear day. Tap Add to plan something.')
              : Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    children: <Widget>[
                      for (var i = 0; i < items.length; i++)
                        items[i].type == ItemType.task
                            ? TaskRowView(
                                item: items[i],
                                today: today,
                                compact: compact,
                                showTopBorder: i > 0,
                                onToggle: () => actions.toggleTask(items[i].id),
                                onTap: () => actions.openItem(items[i].id, date: date),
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
  const _DayHead({required this.date, required this.count, required this.today, required this.onAdd});
  final String date;
  final int count;
  final String today;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final isToday = date == today;
    final sub = count == 0
        ? 'Nothing planned yet'
        : '$count ${count > 1 ? 'items' : 'item'}${isToday ? ' · ${longDate(date)}' : ''}';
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
                  isToday ? 'Today' : longDate(date),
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
