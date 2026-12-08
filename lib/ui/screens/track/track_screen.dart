import 'since_grid.dart';
import 'until_list.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../screen_exports.dart';

/// The Track tab: Since/Until segmented control and the matching view.

class TrackScreen extends ConsumerStatefulWidget {
  const TrackScreen({super.key, required this.navSeq});

  final int navSeq;

  @override
  ConsumerState<TrackScreen> createState() => _TrackScreenState();
}

class _TrackScreenState extends ConsumerState<TrackScreen> {
  late TrackTab _shown = ref.read(navProvider).trackTab;
  int _swap = 0;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final nav = ref.watch(navProvider);
    final actions = ref.read(appActionsProvider);
    final logCount = ref.watch(logsWithStatsProvider).length;
    final cdCount = countdownsOrEmpty(ref.watch(countdownsProvider)).length;
    final since = _shown == TrackTab.since;
    Widget stg(int i, Widget child) => Staggered(
          key: ValueKey<String>('track-${widget.navSeq}-$_swap-$i'),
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
            value: nav.trackTab.name,
            onHaptic: () => actions.buzz(Haptics.tapSmall),
            onChanged: (v) {
              final tab = TrackTab.values.firstWhere((x) => x.name == v);
              ref.read(navProvider.notifier).setTrackTab(tab);
              final reduce = ref.read(reduceMotionProvider) || (MediaQuery.maybeDisableAnimationsOf(context) ?? false);
              Future<void>.delayed(reduce ? Duration.zero : const Duration(milliseconds: 190), () {
                if (!mounted) return;
                setState(() {
                  _shown = tab;
                  _swap++;
                });
              });
            },
          ),
        ),
        _shown == TrackTab.since
            ? SinceGrid(key: ValueKey<String>('since-$_swap-${widget.navSeq}'))
            : UntilList(key: ValueKey<String>('until-$_swap-${widget.navSeq}')),
      ],
    );
  }
}
