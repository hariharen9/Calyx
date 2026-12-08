import 'agenda_view.dart';
import 'month_view.dart';
import 'week_view.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../screen_exports.dart';

/// The Calendar tab: `.top` header, the Month/Week/Agenda segmented control
/// (the content swaps 190 ms after the tap) and the active view.

class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key, required this.navSeq});

  final int navSeq;

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  late CalView _shown = ref.read(navProvider).calView;
  int _swap = 0;

  @override
  Widget build(BuildContext context) {
    final nav = ref.watch(navProvider);
    final actions = ref.read(appActionsProvider);
    final today = ref.watch(todayProvider);
    final sel = nav.selected ?? today;
    final weekStart = ref.watch(prefsProvider).value?.week ?? 1;
    final sub = switch (_shown) {
      CalView.month => '${kMonths[pd(sel).month - 1]} ${pd(sel).year}',
      CalView.week => 'Week of ${longDate(addKey(sel, -((pd(sel).weekday % 7 - weekStart) + 7) % 7))}',
      CalView.agenda => 'Next few weeks',
    };

    Widget stg(int i, Widget child) => Staggered(
          key: ValueKey<String>('cal-${widget.navSeq}-$_swap-$i'),
          index: i,
          child: child,
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        stg(
          0,
          PageHeader(
            sub: sub,
            title: 'Calendar',
            actions: <Widget>[
              PillBtn(
                label: 'Today',
                onTap: () {
                  final current = ref.read(clockProvider).now();
                  ref.read(navProvider.notifier)
                    ..setSelected(ymd(current))
                    ..setCal(current.year, current.month);
                  actions.buzz(Haptics.tapSmall);
                },
              ),
              IconBtn(
                icon: 'search',
                label: 'Search',
                onTap: () => ref.read(navProvider.notifier).setCommand(true),
              ),
            ],
          ),
        ),
        stg(
          1,
          SegControl(
            options: const <SegOption>[
              SegOption('month', 'Month'),
              SegOption('week', 'Week'),
              SegOption('agenda', 'Agenda'),
            ],
            value: nav.calView.name,
            onHaptic: () => actions.buzz(Haptics.tapSmall),
            onChanged: (v) {
              final view = CalView.values.firstWhere((x) => x.name == v);
              ref.read(navProvider.notifier).setCalView(view);
              final reduce = ref.read(reduceMotionProvider) || (MediaQuery.maybeDisableAnimationsOf(context) ?? false);
              Future<void>.delayed(reduce ? Duration.zero : Motion.segSwap, () {
                if (!mounted) return;
                setState(() {
                  _shown = view;
                  _swap++;
                });
              });
            },
          ),
        ),
        switch (_shown) {
          CalView.month => MonthView(key: ValueKey<String>('month-$_swap-${widget.navSeq}'), navSeq: widget.navSeq),
          CalView.week => WeekView(key: ValueKey<String>('week-$_swap-${widget.navSeq}'), navSeq: widget.navSeq),
          CalView.agenda => AgendaView(key: ValueKey<String>('agenda-$_swap-${widget.navSeq}'), navSeq: widget.navSeq),
        },
      ],
    );
  }
}

/// Shared formatter re-export for calendar subviews.
String shortDate(String k) => dayLabel(k, today: k, short: true);