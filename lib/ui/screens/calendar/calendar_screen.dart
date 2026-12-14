import 'agenda_view.dart';
import 'month_view.dart';
import 'week_view.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../screen_exports.dart';

/// The Calendar tab: `.top` header, the Month/Week/Agenda segmented control
/// (the content swaps 190 ms after the tap) and the active view.

class CalendarScreen extends ConsumerWidget {
  const CalendarScreen({super.key, required this.navSeq});

  final int navSeq;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nav = ref.watch(navProvider);
    final actions = ref.read(appActionsProvider);
    final today = ref.watch(todayProvider);
    final sel = nav.selected ?? today;
    final weekStart = ref.watch(prefsProvider).value?.week ?? 1;
    final view = nav.calView;
    final reduce = ref.watch(reduceMotionProvider) || (MediaQuery.maybeDisableAnimationsOf(context) ?? false);
    final sub = switch (view) {
      CalView.month => '${kMonths[pd(sel).month - 1]} ${pd(sel).year}',
      CalView.week => 'Week of ${longDate(addKey(sel, -((pd(sel).weekday % 7 - weekStart) + 7) % 7))}',
      CalView.agenda => 'Next few weeks',
    };

    Widget stg(int i, Widget child) => Staggered(
          key: ValueKey<String>('cal-$navSeq-$i'),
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
              _RepeatsToggle(
                active: nav.showTaskRepeats,
                onTap: () {
                  actions.buzz(Haptics.tapSmall);
                  ref.read(navProvider.notifier).toggleShowTaskRepeats();
                },
              ),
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
            value: view.name,
            onHaptic: () => actions.buzz(Haptics.tapSmall),
            onChanged: (v) {
              final next = CalView.values.firstWhere((x) => x.name == v);
              ref.read(navProvider.notifier).setCalView(next);
            },
          ),
        ),
        TweenAnimationBuilder<double>(
          key: ValueKey<CalView>(view),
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
          child: switch (view) {
            CalView.month => MonthView(key: const ValueKey<String>('cal-month'), navSeq: navSeq),
            CalView.week => WeekView(key: const ValueKey<String>('cal-week'), navSeq: navSeq),
            CalView.agenda => AgendaView(key: const ValueKey<String>('cal-agenda'), navSeq: navSeq),
          },
        ),
      ],
    );
  }
}

/// Shared formatter re-export for calendar subviews.
String shortDate(String k) => dayLabel(k, today: k, short: true);

class _RepeatsToggle extends StatelessWidget {
  const _RepeatsToggle({required this.active, required this.onTap});

  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: 34,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: active ? t.accentSoft : t.surface,
          borderRadius: BorderRadius.circular(t.rPill),
          border: Border.all(
            color: active ? t.accent : t.line,
            width: t.bw,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            CalyxIcon('repeat', size: 13, color: active ? t.accent : t.muted),
            const SizedBox(width: 4),
            Text(
              'Repeats',
              style: context.tx.body(
                12.5,
                weight: FontWeight.w600,
                color: active ? t.accent : t.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}