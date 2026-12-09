import 'since_grid.dart';
import 'until_list.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../screen_exports.dart';

/// The Track tab: Since/Until segmented control and the matching view.

class TrackScreen extends ConsumerWidget {
  const TrackScreen({super.key, required this.navSeq});

  final int navSeq;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.t;
    final nav = ref.watch(navProvider);
    final actions = ref.read(appActionsProvider);
    final logCount = ref.watch(logsWithStatsProvider).length;
    final cdCount = ref.watch(allCountdownsProvider).length;
    final tab = nav.trackTab;
    final since = tab == TrackTab.since;
    final reduce = ref.watch(reduceMotionProvider) || (MediaQuery.maybeDisableAnimationsOf(context) ?? false);
    Widget stg(int i, Widget child) => Staggered(
          key: ValueKey<String>('track-$navSeq-$i'),
          index: i,
          child: child,
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        stg(
          0,
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text('Time since and time until', style: context.tx.topSub),
                      const SizedBox(height: 2),
                      Text('Track', style: context.tx.h1.copyWith(color: t.text)),
                    ],
                  ),
                ),
                AddButton(
                  label: since ? 'New log' : 'New countdown',
                  icon: 'plus',
                  onTap: () => since ? actions.newLog() : actions.newCountdown(),
                ),
              ],
            ),
          ),
        ),
        stg(
          1,
          SegControl(
            options: <SegOption>[
              SegOption('since', 'Days since', badge: logCount),
              SegOption('until', 'Days until', badge: cdCount),
            ],
            value: tab.name,
            onHaptic: () => actions.buzz(Haptics.tapSmall),
            onChanged: (v) {
              final next = TrackTab.values.firstWhere((x) => x.name == v);
              ref.read(navProvider.notifier).setTrackTab(next);
            },
          ),
        ),
        TweenAnimationBuilder<double>(
          key: ValueKey<TrackTab>(tab),
          tween: Tween<double>(begin: reduce ? 1.0 : 0.0, end: 1.0),
          duration: reduce ? Duration.zero : const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          builder: (context, v, child) => Opacity(
            opacity: v,
            child: Transform.translate(
              offset: Offset(0, (1 - v) * 8),
              child: child,
            ),
          ),
          child: since
              ? const SinceGrid(key: ValueKey<String>('track-since'))
              : const UntilList(key: ValueKey<String>('track-until')),
        ),
      ],
    );
  }
}
