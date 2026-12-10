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
  final Set<String> _completing = <String>{};
  final Set<String> _leaving = <String>{};
  final Set<String> _toggledSubs = <String>{};

  Future<void> _toggle(Item t, TaskTab tab) async {
    final actions = ref.read(appActionsProvider);
    final reduce = ref.read(reduceMotionProvider);
    if (!t.done && tab != TaskTab.done) {
      if (_completing.contains(t.id) || _leaving.contains(t.id)) return;
      // Show checked + strikethrough state briefly, then collapse smoothly before moving to Done.
      setState(() => _completing.add(t.id));
      await Future<void>.delayed(
        reduce ? Duration.zero : const Duration(milliseconds: 260),
        () {},
      );
      if (!mounted) return;
      setState(() => _leaving.add(t.id));
      await Future<void>.delayed(
        reduce ? Duration.zero : const Duration(milliseconds: 300),
        () {},
      );
      await actions.toggleTask(t.id);
      if (mounted) {
        setState(() {
          _completing.remove(t.id);
          _leaving.remove(t.id);
        });
      }
      return;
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
    final allTasks = items.where((i) => i.type == ItemType.task).toList();
    final open = allTasks.where((i) => !i.done).length;
    final doneCount = allTasks.length - open;
    final doneRatio = allTasks.isEmpty ? 0.0 : (doneCount / allTasks.length).clamp(0.0, 1.0);
    final g = groups;
    Widget stg(int i, Widget child) => Staggered(
          key: ValueKey<String>('tasks-${widget.navSeq}-$i'),
          index: i,
          child: child,
        );

    Widget row(Item it) {
      final visualItem = _completing.contains(it.id) ? it.copyWith(done: true) : it;
      // Open tasks show subtasks expanded by default; done tasks default collapsed.
      final defaultOpen = !visualItem.done;
      final showSubs = _toggledSubs.contains(it.id) ? !defaultOpen : defaultOpen;
      return AnimatedTaskRow(
        key: ValueKey<String>('task-${it.id}'),
        item: visualItem,
        today: today,
        compact: compact,
        showTopBorder: false,
        leaving: _leaving.contains(it.id),
        showSubs: showSubs,
        onSubCheck: (idx) => actions.toggleSub(it.id, idx),
        onToggleSubs: it.subs.isEmpty
            ? null
            : () => setState(() {
                  if (_toggledSubs.contains(it.id)) {
                    _toggledSubs.remove(it.id);
                  } else {
                    _toggledSubs.add(it.id);
                  }
                }),
        onTap: () => actions.openItem(it.id),
        onToggle: () => _toggle(it, nav.taskTab),
      );
    }

    Widget card(List<Item> list, {required String emptyIcon, required String emptyMessage, bool reorderable = false}) {
      if (list.isEmpty) return SurfaceCard(child: EmptyBox(icon: emptyIcon, message: emptyMessage));
      final tomorrow = addKey(today, 1);

      Widget taskCard(Item it) => SwipeTaskRow(
            key: ValueKey<String>('swipe-${it.id}'),
            done: it.done,
            tomorrowLabel: it.date == tomorrow ? '+1d' : 'Tmrw',
            onThresholdHaptic: () => actions.buzz(Haptics.tapSmall),
            onComplete: () => _toggle(it, nav.taskTab),
            onTomorrow: it.done
                ? null
                : () {
                    final target = (it.date != null && it.date!.compareTo(tomorrow) >= 0)
                        ? addKey(it.date!, 1)
                        : tomorrow;
                    actions.rolloverTask(it.id, nextDate: target);
                  },
            onFocus: it.done ? null : () => actions.openFocus(itemId: it.id, title: it.title),
            child: SurfaceCard(child: row(it)),
          );

      final canReorder = reorderable && list.length > 1 && Overlay.maybeOf(context) != null;
      if (canReorder) {
        return ReorderableList(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: list.length,
          onReorderItem: (oldIndex, newIndex) {
            final ids = list.map((e) => e.id).toList();
            if (newIndex == oldIndex || newIndex < 0 || newIndex >= ids.length) return;
            final moved = ids.removeAt(oldIndex);
            ids.insert(newIndex, moved);
            actions.reorderTaskBucket(ids);
          },
          proxyDecorator: (child, index, animation) => DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(t.rLg),
              boxShadow: const <BoxShadow>[
                BoxShadow(color: Color.fromRGBO(0, 0, 0, .18), offset: Offset(0, 10), blurRadius: 24, spreadRadius: -4),
              ],
            ),
            child: child,
          ),
          itemBuilder: (context, i) => Padding(
            key: ValueKey<String>('reord-${list[i].id}'),
            padding: EdgeInsets.only(top: i > 0 ? 10 : 0),
            child: ReorderableDelayedDragStartListener(
              index: i,
              child: taskCard(list[i]),
            ),
          ),
        );
      }

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (var i = 0; i < list.length; i++) ...<Widget>[
            if (i > 0) const SizedBox(height: 10),
            taskCard(list[i]),
          ],
        ],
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
                  card(od, emptyIcon: 'tasks', emptyMessage: 'You are all caught up for today.', reorderable: true),
                ],
                if (td.isNotEmpty) ...<Widget>[
                  SectionHead(od.isNotEmpty ? 'Due today' : 'Today'),
                  card(td, emptyIcon: 'tasks', emptyMessage: 'You are all caught up for today.', reorderable: true),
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
                      emptyIcon: 'tasks', emptyMessage: 'Nothing scheduled ahead.', reorderable: true),
                ],
              ],
            );
          }
        case TaskTab.anytime:
          body = card(g.anytime, emptyIcon: 'tasks', emptyMessage: 'No open-ended tasks. Add one below.', reorderable: true);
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
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: <Widget>[
                    CountUp(value: open, style: context.tx.theadBig.copyWith(color: t.text)),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Text('open tasks', style: context.tx.theadP.copyWith(color: t.text)),
                            Text(
                              '${g?.today.length ?? 0} due today or overdue',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.tx.theadSmall,
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (allTasks.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8, right: 6),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: t.accentSoft,
                            borderRadius: BorderRadius.circular(t.rPill),
                          ),
                          child: Text(
                            '$doneCount/${allTasks.length} done',
                            style: context.tx.body(11.5, weight: FontWeight.w600, color: t.accent),
                          ),
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: AddButton(
                        label: 'Routines',
                        icon: 'spark',
                        onTap: () => actions.openRoutines(date: today),
                      ),
                    ),
                  ],
                ),
                if (allTasks.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 5,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: t.surface2,
                        borderRadius: BorderRadius.circular(3),
                      ),
                      child: FractionallySizedBox(
                        alignment: Alignment.centerLeft,
                        widthFactor: doneRatio,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: t.accent,
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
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
        stg(
          2,
          () {
            final reduce = ref.read(reduceMotionProvider) || (MediaQuery.maybeDisableAnimationsOf(context) ?? false);
            return TweenAnimationBuilder<double>(
              key: ValueKey<TaskTab>(nav.taskTab),
              tween: Tween<double>(begin: reduce ? 1.0 : 0.0, end: 1.0),
              duration: reduce ? Duration.zero : const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              builder: (context, v, child) => Opacity(
                opacity: v,
                child: Transform.translate(
                  offset: Offset(0, (1 - v) * 8),
                  child: child,
                ),
              ),
              child: body,
            );
          }(),
        ),
      ],
    );
  }
}
