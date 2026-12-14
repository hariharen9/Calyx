import 'day_list.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../screen_exports.dart';

/// `.mhead` + `.dow` + `.mgrid` (42 cells, 54 px / 48 px compact) plus the
/// selected day list.

class MonthView extends ConsumerWidget {
  const MonthView({super.key, required this.navSeq});

  final int navSeq;

  static const List<String> _letters = <String>['S', 'M', 'T', 'W', 'T', 'F', 'S'];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.t;
    final nav = ref.watch(navProvider);
    final actions = ref.read(appActionsProvider);
    final hour = ref.watch(prefsProvider).value?.hour ?? '24h';
    final weekStart = ref.watch(prefsProvider).value?.week ?? 1;
    final today = ref.watch(todayProvider);
    final items = ref.watch(calendarItemsProvider);
    final now = ref.watch(clockProvider).now();
    final year = nav.calYear ?? now.year;
    final month = nav.calMonth ?? now.month;
    final selected = nav.selected ?? today;
    final compact = context.compactDensity;
    final cellHeight = compact ? 52.0 : 58.0;
    final first = DateTime(year, month, 1);
    final off = (first.weekday % 7 - weekStart + 7) % 7;
    final start = addD(first, -off);

    void shift(int delta) {
      final d = DateTime(year, month + delta, 1);
      ref.read(navProvider.notifier)
        ..setCal(d.year, d.month)
        ..setSelected(
          (d.year == now.year && d.month == now.month) ? today : ymd(d),
        );
      actions.buzz(HapticsTap.tiny);
    }

    // Count active items falling in the visible month for a quick summary pill.
    final monthPrefix = '$year-${month.toString().padLeft(2, '0')}';
    final monthCount = items.where((it) => it.date?.startsWith(monthPrefix) ?? false).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Row(
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        '${kMonths[month - 1]} $year',
                        style: context.tx.mhead.copyWith(color: t.text),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (monthCount > 0) ...<Widget>[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: t.accentSoft,
                          borderRadius: BorderRadius.circular(t.rPill),
                        ),
                        child: Text(
                          '$monthCount',
                          style: context.tx.body(
                            11.5,
                            weight: FontWeight.w600,
                            color: t.accent,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              NavChevron(icon: 'chevL', label: 'Previous month', onTap: () => shift(-1)),
              const SizedBox(width: 6),
              NavChevron(icon: 'chevR', label: 'Next month', onTap: () => shift(1)),
            ],
          ),
        ),
        GestureDetector(
          onHorizontalDragEnd: (details) {
            final v = details.primaryVelocity ?? 0;
            if (v < -250) {
              shift(1);
            } else if (v > 250) {
              shift(-1);
            }
          },
          child: SurfaceCard(
            padding: const EdgeInsets.fromLTRB(4, 6, 4, 8),
            child: Column(
              children: <Widget>[
                Row(
                  children: <Widget>[
                    for (var i = 0; i < 7; i++)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Text(
                            _letters[(weekStart + i) % 7],
                            textAlign: TextAlign.center,
                            style: context.tx.dow.copyWith(
                              color: ((weekStart + i) % 7 == 0 || (weekStart + i) % 7 == 6)
                                  ? t.accent
                                  : t.muted,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                for (var row = 0; row < 6; row++)
                  Row(
                    children: <Widget>[
                      for (var col = 0; col < 7; col++)
                        Expanded(
                          child: SizedBox(
                            height: cellHeight,
                            child: () {
                              final cellDate = addD(start, row * 7 + col);
                              final cellKey = ymd(cellDate);
                              return _MonthCell(
                                date: cellDate,
                                currentMonth: month,
                                height: cellHeight,
                                selected: selected,
                                today: today,
                                hour: hour,
                                dots: dotsFor(
                                  items,
                                  cellKey,
                                  t.ck,
                                  t.hi,
                                  t.md,
                                  t.lo,
                                  expandTaskRepeats: nav.showTaskRepeats,
                                ),
                                onTap: (k) {
                                  final navNotifier = ref.read(navProvider.notifier);
                                  if (cellDate.month != month || cellDate.year != year) {
                                    navNotifier.setCal(cellDate.year, cellDate.month);
                                  }
                                  navNotifier.setSelected(k);
                                  actions.buzz(HapticsTap.tiny);
                                },
                              );
                            }(),
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 4),
        DayListWidget(date: selected, hour: hour, today: today),
      ],
    );
  }
}

class _MonthCell extends StatelessWidget {
  const _MonthCell({
    required this.date,
    required this.currentMonth,
    required this.height,
    required this.selected,
    required this.today,
    required this.hour,
    required this.dots,
    required this.onTap,
  });

  final DateTime date;
  final int currentMonth;
  final double height;
  final String selected;
  final String today;
  final String hour;
  final Dots dots;
  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final k = ymd(date);
    final dim = date.month != currentMonth;
    final isSel = k == selected;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onTap(k),
      child: Semantics(
        label: longDate(k),
        button: true,
        selected: isSel,
        child: Opacity(
          opacity: dim ? .5 : 1,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 1),
            child: Column(
              children: <Widget>[
                const SizedBox(height: 4),
                AnimatedScale(
                  duration: const Duration(milliseconds: 400),
                  curve: Motion.spring,
                  scale: isSel ? 1.08 : 1,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 280),
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: isSel ? t.accent : (k == today ? t.accentSoft : null),
                      shape: BoxShape.circle,
                      border: (k == today && !isSel)
                          ? Border.all(color: t.accent, width: 1.5)
                          : null,
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      '${date.day}',
                      style: t.dayNumberStyle(t, 16).copyWith(
                        color: isSel ? t.onAccent : (k == today ? t.accent : (dim ? t.muted : t.text)),
                        fontWeight: (isSel || k == today) ? FontWeight.w600 : null,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                SizedBox(
                  height: 12,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: <Widget>[
                      for (var i = 0; i < dots.colors.length; i++)
                        Container(
                          width: 5,
                          height: 5,
                          margin: const EdgeInsets.symmetric(horizontal: 1.5),
                          decoration: BoxDecoration(
                            color: dots.colors[i],
                            borderRadius: BorderRadius.circular(t.dotsSquare ? 0 : 2.5),
                          ),
                        ),
                      if (dots.extra > 0)
                        Padding(
                          padding: const EdgeInsets.only(left: 1.5),
                          child: Text(
                            '+${dots.extra}',
                            style: context.tx.dotsMore.copyWith(height: 1),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Tiny haptic durations used by month navigation, mirroring the mock.
class HapticsTap {
  const HapticsTap._();
  static const int tiny = 5;
}

/// Re-used across the calendar screens to count items on a day.
int countOn(List<Item> items, String k) => itemsOn(items, k).length;
