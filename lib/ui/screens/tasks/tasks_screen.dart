import 'task_row_animated.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../screen_exports.dart';

/// The Tasks tab: `.thead` count, the four filter tabs and the grouped list.

class TasksScreen extends ConsumerStatefulWidget {
  const TasksScreen({super.key, required this.navSeq});

  final int navSeq;

  @override
  ConsumerState<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends ConsumerState<TasksScreen> {
  final Map<String, TaskTab> _lastSeen = <String, TaskTab>{};
  final Set<String> _leaving = <String>{};

  TaskTab _groupOf(Item t, String today) {
    if (t.done) return TaskTab.done;
    if (t.date == null) return TaskTab.anytime;
    return t.date!.compareTo(today) <= 0 ? TaskTab.today : TaskTab.upcoming;
  }

  Future<void> _toggle(Item t, TaskTab tab) async {
    final actions = ref.read(appActionsProvider);
    final leaving = tab != TaskTab.done ? TaskTab.done : TaskTab.today;
    if (tab == TaskTab.done || tab == TaskTab.today || tab == TaskTab.upcoming || tab == TaskTab.anytime) {
      if (!t.done && leaving == TaskTab.done) {
        setState(() => _leaving.add(t.id));
        await Future<void>.delayed(
          ref.read(reduceMotionProvider) ? Duration.zero : Duration(milliseconds: 380),
          () {},
        );
        if (mounted) setState(() => _leaving.remove(t.id));
      }
    }
    await actions.toggleTask(t.id);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final actions = ref.read(appActionsProvider);
    final groups = ref.watch(taskGroupsProvider).value;
    final items = itemsOrEmpty(ref.watch(itemsProvider));
    final today = ref.watch(todayProvider);
    final nav = ref.watch(navProvider);
    final compact = context.compactDensity;
    final open = items.where((i) => i.type == ItemType.task && !i.done).length;
    final g = groups;
    Widget stg(int i, Widget child) => Staggered(
          key: ValueKey<String>('tasks-${widget.navSeq}-$i'),
          index: i,
          child: child,
        );

    // Tasks moved between groups exit with the 0.38 s collapse.
    final leavingNow = <String>{};
    for (final it in items.where((i) => i.type == ItemType.task)) {
      final prev = _lastSeen[it.id];
      final now = _groupOf(it, today);
      if (prev != null && prev != now) leavingNow.add(it.id);
      _lastSeen[it.id] = now;
    }

    Widget row(Item it, {required bool showTop}) => AnimatedTaskRow(
          key: ValueKey<String>('task-${it.id}'),
          item: it,
          today: today,
          compact: compact,
          showTopBorder: showTop,
          leaving: _leaving.contains(it.id) || leavingNow.contains(it.id),
          onTap: () => actions.openItem(it.id),
          onToggle: () => _toggle(it, nav.taskTab),
        );

    Widget card(List<Item> list, {required String emptyIcon, required String emptyMessage}) {
      if (list.isEmpty) return SurfaceCard(child: EmptyBox(icon: emptyIcon, message: emptyMessage));
      return SurfaceCard(
        child: Column(
          children: <Widget>[
            for (var i = 0; i < list.length; i++) row(list[i], showTop: i > 0),
          ],
        ),
      );
    }

    Widget body = const SizedBox.shrink();
    if (g != null) {
      switch (nav.taskTab) {
        case TaskTab.today:
          final od = g.today.where((x) => x.date!.compareTo(today) < 0).toList();
          final td = g.today.where((x) => x.date == today).toList();
          if (od.isEmpty && td.isEmpty) {
            body = card(const <Item>[], emptyIcon: 'tasks', emptyMessage: 'You are all caught up for today.');
          } else {
            body = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (od.isNotEmpty) ...<Widget>[
                  const SectionHead('Overdue'),
                  card(od, emptyIcon: 'tasks', emptyMessage: 'You are all caught up for today.'),
                ],
                if (td.isNotEmpty) ...<Widget>[
                  SectionHead(od.isNotEmpty ? 'Due today' : 'Today'),
                  card(td, emptyIcon: 'tasks', emptyMessage: 'You are all caught up for today.'),
                ],
              ],
            );
          }
        case TaskTab.upcoming:
          final days = <String>[];
          for (final x in g.upcoming) {
            if (!days.contains(x.date)) days.add(x.date!);
          }
          if (days.isEmpty) {
            body = card(const <Item>[], emptyIcon: 'tasks', emptyMessage: 'Nothing scheduled ahead.');
          } else {
            body = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (final d in days) ...<Widget>[
                  SectionHead(dayLabel(d, today: today)),
                  card(g.upcoming.where((x) => x.date == d).toList(),
                      emptyIcon: 'tasks', emptyMessage: 'Nothing scheduled ahead.'),
                ],
              ],
            );
          }
        case TaskTab.anytime:
          body = card(g.anytime, emptyIcon: 'tasks', emptyMessage: 'No open-ended tasks. Add one below.');
        case TaskTab.done:
          body = card(g.done, emptyIcon: 'check', emptyMessage: 'Completed tasks will land here.');
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        stg(
          0,
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                CountUp(value: open, style: context.tx.theadBig.copyWith(color: t.text)),
                const SizedBox(width: 14),
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text('open tasks', style: context.tx.theadP.copyWith(color: t.text)),
                      Text(
                        '${g?.today.length ?? 0} due today or overdue',
                        style: context.tx.theadSmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        stg(
          1,
          SegControl(
            options: <SegOption>[
              SegOption('today', 'Today', badge: g?.today.length ?? 0),
              SegOption('upcoming', 'Upcoming', badge: g?.upcoming.length ?? 0),
              SegOption('anytime', 'Anytime', badge: g?.anytime.length ?? 0),
              SegOption('done', 'Done', badge: g?.done.length ?? 0),
            ],
            value: nav.taskTab.name,
            onHaptic: () => actions.buzz(6),
            onChanged: (v) => ref.read(navProvider.notifier).setTaskTab(TaskTab.values.firstWhere((x) => x.name == v)),
          ),
        ),
        stg(2, body),
      ],
    );
  }
}
