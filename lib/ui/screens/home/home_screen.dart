import 'glance_and_timeline.dart';
import 'hero_card.dart';
import 'strips.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../screen_exports.dart';

/// The Home tab. `Staggered` wrappers replay only when [navSeq] changes, so
/// data updates never re-run the entrance choreography.

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key, required this.navSeq});

  final int navSeq;

  static const List<String> _parts = <String>['morning', 'afternoon', 'evening'];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider).now();
    final actions = ref.read(appActionsProvider);
    Widget stg(int i, Widget child) => Staggered(
          key: ValueKey<String>('home-$navSeq-$i'),
          index: i,
          child: child,
        );
    final gregorian = now.weekday % 7;
    final sub = '${kDays[gregorian]} ${_parts[now.hour < 12 ? 0 : (now.hour < 17 ? 1 : 2)]}';
    final title = '${now.day} ${kMonths[now.month - 1]}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        stg(
          0,
          PageHeader(
            sub: sub,
            title: title,
            actions: <Widget>[
              PillBtn(label: 'Insights', onTap: actions.openInsights),
              IconBtn(icon: 'settings', label: 'Settings', onTap: actions.openSettings),
            ],
          ),
        ),
        stg(
          1,
          CommandPill(
            onTap: () => ref.read(navProvider.notifier).setCommand(true),
            onVoice: () => ref.read(navProvider.notifier).openSheet(const SheetRoute(kind: SheetKind.voice)),
          ),
        ),
        const SizedBox(height: 12),
        _RitualBanner(now: now),
        const SizedBox(height: 12),
        stg(2, const HeroCard()),
        const SizedBox(height: 14),
        stg(3, const GlanceCard(staggerIndex: 3)),
        const SizedBox(height: 4),
        stg(4, SecHeader(title: 'Timeline', action: 'Add', onAction: () => actions.compose(date: ymd(now)))),
        stg(5, const TimelineCard(staggerIndex: 5)),
        stg(
          6,
          SecHeader(
            title: 'Due today',
            action: 'All tasks',
            onAction: () => actions.goTab(Tab.tasks),
          ),
        ),
        stg(7, const DueTodayCard()),
        stg(
          8,
          SecHeader(
            title: 'Days since',
            action: 'All logs',
            onAction: () => actions.goTab(Tab.track, sub: TrackTab.since),
          ),
        ),
        stg(9, const DaysSinceStrip()),
        _PinnedPagesSection(seq: navSeq, stg: stg),
        _CountdownSection(seq: navSeq, stg: stg),
      ],
    );
  }
}

class _PinnedPagesSection extends ConsumerWidget {
  const _PinnedPagesSection({required this.seq, required this.stg});
  final int seq;
  final Widget Function(int, Widget) stg;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pinned = pagesOrEmpty(ref.watch(pagesProvider)).where((p) => p.pinned).toList();
    if (pinned.isEmpty) return const SizedBox.shrink();
    final t = context.t;
    final tx = context.tx;
    final actions = ref.read(appActionsProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        stg(
          10,
          SecHeader(
            title: 'Pinned pages',
            action: 'All pages',
            onAction: () => actions.goTab(Tab.pages),
          ),
        ),
        stg(
          11,
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: <Widget>[
                for (var i = 0; i < pinned.length; i++)
                  Padding(
                    padding: EdgeInsets.only(right: i < pinned.length - 1 ? 10 : 0),
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => actions.openPageEditor(pinned[i].id),
                      child: SurfaceCard(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Text(pinned[i].emoji, style: const TextStyle(fontSize: 18)),
                            const SizedBox(width: 8),
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 160),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  Text(
                                    pinned[i].title.isEmpty ? 'Untitled' : pinned[i].title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: tx.body(13.5, weight: FontWeight.w700, color: t.text),
                                  ),
                                  Text(
                                    pinned[i].plainSnippet,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: tx.body(11.5, color: t.muted),
                                  ),
                                ],
                              ),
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
      ],
    );
  }
}

class _CountdownSection extends ConsumerWidget {
  const _CountdownSection({required this.seq, required this.stg});
  final int seq;
  final Widget Function(int, Widget) stg;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final has = ref.watch(allCountdownsProvider).any((c) => c.date.compareTo(today) >= 0);
    if (!has) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        stg(
          10,
          SecHeader(
            title: 'Counting down',
            action: 'All',
            onAction: () => ref.read(appActionsProvider).goTab(Tab.track, sub: TrackTab.until),
          ),
        ),
        stg(11, const CountdownStrip()),
      ],
    );
  }
}

class _RitualBanner extends ConsumerWidget {
  const _RitualBanner({required this.now});
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.t;
    final actions = ref.read(appActionsProvider);
    final prefs = ref.watch(prefsProvider).value;
    final today = ymd(now);
    final items = itemsOrEmpty(ref.watch(itemsProvider));
    final openToday = items
        .where((i) => i.type == ItemType.task && !i.done && i.date != null && i.date!.compareTo(today) <= 0)
        .length;

    final isMorning = now.hour >= 5 && now.hour < 12 && prefs?.briefingDismissedDate != today;
    final isEvening = now.hour >= 19 && openToday > 0 && prefs?.rolloverDismissedDate != today;

    if (!isMorning && !isEvening) {
      return Row(
        children: <Widget>[
          Expanded(
            child: CalyxChip(
              label: 'Focus timer',
              selected: false,
              onTap: () => actions.openFocus(),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: CalyxChip(
              label: 'Routines',
              selected: false,
              onTap: () => actions.openRoutines(date: today),
            ),
          ),
        ],
      );
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: isMorning ? actions.openBriefing : actions.openRollover,
      child: SurfaceCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        color: t.accentSoft,
        child: Row(
          children: <Widget>[
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(color: t.surface, borderRadius: BorderRadius.circular(t.rSm)),
              alignment: Alignment.center,
              child: CalyxIcon(isMorning ? 'spark' : 'clock', size: 18, color: t.accent),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    isMorning ? 'Morning briefing' : 'Evening rollover',
                    style: context.tx.body(14, weight: FontWeight.w700, color: t.text),
                  ),
                  Text(
                    isMorning
                        ? 'Review today’s schedule, birthdays & routines'
                        : '$openToday open ${openToday == 1 ? 'task' : 'tasks'} remaining today',
                    style: context.tx.body(12, color: t.muted),
                  ),
                ],
              ),
            ),
            CalyxIcon('chevR', size: 16, color: t.accent),
          ],
        ),
      ),
    );
  }
}
