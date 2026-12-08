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
              IconBtn(icon: 'settings', label: 'Settings', onTap: actions.openSettings),
            ],
          ),
        ),
        stg(1, CommandPill(onTap: () => ref.read(navProvider.notifier).setCommand(true))),
        const SizedBox(height: 14),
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
        _CountdownSection(seq: navSeq, stg: stg),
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
    final has = countdownsOrEmpty(ref.watch(countdownsProvider)).any((c) => c.date.compareTo(today) >= 0);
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
