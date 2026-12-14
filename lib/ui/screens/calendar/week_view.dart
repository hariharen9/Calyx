import 'month_view.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../screen_exports.dart';

import 'dart:math' as math;




/// `.wstrip` + the all-day chips + the `.dview` hour grid with the now line.
class WeekView extends ConsumerWidget {
  const WeekView({super.key, required this.navSeq});

  final int navSeq;

  static const double h0 = 6;
  static const double h1 = 24;
  static const double hh = 56;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.t;
    final nav = ref.watch(navProvider);
    final actions = ref.read(appActionsProvider);
    final prefs = ref.watch(prefsProvider).value;
    final weekStart = prefs?.week ?? 1;
    final hour = prefs?.hour ?? '24h';
    final today = ref.watch(todayProvider);
    final items = ref.watch(calendarItemsProvider);
    final now = ref.watch(clockProvider).now();
    final sel = nav.selected ?? today;
    final sd = pd(sel);
    final off = (sd.weekday % 7 - weekStart + 7) % 7;
    final start = addD(sd, -off);
    final end = addD(start, 6);
    final range = start.month == end.month
        ? '${start.day} – ${end.day} ${kMonthShort[end.month - 1]}'
        : '${start.day} ${kMonthShort[start.month - 1]} – ${end.day} ${kMonthShort[end.month - 1]}';

    final selItems = itemsOn(items, sel, expandTaskRepeats: nav.showTaskRepeats);
    final allday = selItems.where((i) => i.allDay || i.type == ItemType.task).toList();
    final timedItems = selItems
        .where((i) => !i.allDay && i.type != ItemType.task && i.start != null)
        .toList();
    final blocks = layoutCols(<TimedBlock>[
      for (var i = 0; i < timedItems.length; i++)
        TimedBlock(
          index: i,
          s: minOf(timedItems[i].start!),
          e: timedItems[i].type == ItemType.event
              ? minOf(endOf(timedItems[i]))
              : minOf(timedItems[i].start!) + 30,
        ),
    ]);
    final nm = nowMin(now);
    final isToday = sel == today;

    void slide(int dir) {
      ref.read(navProvider.notifier).setSelected(addKey(sel, 7 * dir));
      actions.buzz(HapticsTap.tiny);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Row(
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        range,
                        style: context.tx.mhead.copyWith(color: t.text),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: selItems.isEmpty ? t.surface2 : t.accentSoft,
                        borderRadius: BorderRadius.circular(t.rPill),
                      ),
                      child: Text(
                        selItems.isEmpty
                            ? 'Clear day'
                            : '${selItems.length} ${selItems.length == 1 ? 'item' : 'items'}',
                        style: context.tx.body(
                          11.5,
                          weight: FontWeight.w600,
                          color: selItems.isEmpty ? t.muted : t.accent,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              NavChevron(icon: 'chevL', label: 'Previous week', onTap: () => slide(-1)),
              const SizedBox(width: 6),
              NavChevron(icon: 'chevR', label: 'Next week', onTap: () => slide(1)),
            ],
          ),
        ),
        GestureDetector(
          onHorizontalDragEnd: (details) {
            final v = details.primaryVelocity ?? 0;
            if (v < -250) {
              slide(1);
            } else if (v > 250) {
              slide(-1);
            }
          },
          child: Row(
            children: <Widget>[
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(right: i < 6 ? 6 : 0),
                    child: _WeekDay(
                      date: addD(start, i),
                      selected: sel,
                      today: today,
                      dots: dotsFor(items, ymd(addD(start, i)), t.ck, t.hi, t.md, t.lo),
                      onTap: (k) {
                        ref.read(navProvider.notifier).setSelected(k);
                        actions.buzz(HapticsTap.tiny);
                      },
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (allday.isNotEmpty) ...<Widget>[
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final i in allday)
                  _AdChip(item: i, onTap: () => actions.openItem(i.id, date: sel)),
              ],
            ),
          ),
        ],
        if (timedItems.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: GestureDetector(
              onTap: () => actions.compose(date: sel),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: t.surface2,
                  borderRadius: BorderRadius.circular(t.rMd),
                  border: Border.all(color: t.hair),
                ),
                child: Row(
                  children: <Widget>[
                    CalyxIcon('cal', size: 16, color: t.accent),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'No timed events · Tap any hour to schedule',
                        style: context.tx.body(12.5, color: t.muted),
                      ),
                    ),
                    CalyxIcon('plus', size: 16, color: t.accent),
                  ],
                ),
              ),
            ),
          ),
        Container(
          decoration: BoxDecoration(
            color: t.surface,
            borderRadius: BorderRadius.circular(t.rLg),
            border: t.bw > 0 ? Border.all(color: t.line, width: t.bw) : null,
            boxShadow: t.shadows,
          ),
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(t.rLg),
            child: Padding(
              padding: const EdgeInsets.only(left: 52, right: 12),
              child: Stack(
                children: <Widget>[
                  SizedBox(
                    height: (h1 - h0) * hh,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: <Widget>[
                        for (var h = h0.toInt(); h < h1; h++)
                          Positioned(
                            left: -52,
                            right: -12,
                            top: (h - h0) * hh,
                            height: hh,
                            child: GestureDetector(
                              behavior: HitTestBehavior.translucent,
                              onTap: () => actions.compose(date: sel),
                              child: Stack(
                                clipBehavior: Clip.none,
                                children: <Widget>[
                                  Container(
                                    height: 1,
                                    color: t.hair,
                                    child: Transform.translate(
                                      offset: const Offset(0, -9),
                                      child: Align(
                                        alignment: Alignment.centerLeft,
                                        child: Padding(
                                          padding: const EdgeInsets.only(left: 10),
                                          child: Container(
                                            color: t.surface,
                                            padding: const EdgeInsets.symmetric(horizontal: 4),
                                            child: Text(
                                              hour == '24h'
                                                  ? '${pad2(h)}:00'
                                                  : '${h % 12 == 0 ? 12 : h % 12}${h >= 12 ? ' pm' : ' am'}',
                                              style: context.tx.hline,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        for (final b in blocks)
                          Positioned(
                            top: math.max(0, (b.s - h0 * 60) / 60 * hh),
                            left: 0,
                            right: 0,
                            child: _BlockOverlay(
                              block: b,
                              item: timedItems[b.index],
                              hour: hour,
                              height: math.max(28, (b.e - b.s) / 60 * hh - 3),
                              onTap: () => actions.openItem(timedItems[b.index].id, date: sel),
                            ),
                          ),
                        if (isToday && nm >= h0 * 60 && nm <= h1 * 60)
                          Positioned(
                            left: -46,
                            right: -12,
                            top: (nm - h0 * 60) / 60 * hh,
                            child: IgnorePointer(
                              child: Row(
                                children: <Widget>[
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                    decoration: BoxDecoration(
                                      color: t.hi,
                                      borderRadius: BorderRadius.circular(t.rPill),
                                    ),
                                    child: Text(
                                      fmtTime(hm(nm.round()), hour),
                                      style: context.tx.body(
                                        10,
                                        weight: FontWeight.w700,
                                        color: t.onAccent,
                                      ),
                                    ),
                                  ),
                                  Expanded(child: Container(height: 2, color: t.hi)),
                                ],
                              ),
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
      ],
    );
  }
}

class _WeekDay extends StatelessWidget {
  const _WeekDay({
    required this.date,
    required this.selected,
    required this.today,
    required this.dots,
    required this.onTap,
  });

  final DateTime date;
  final String selected;
  final String today;
  final Dots dots;
  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final k = ymd(date);
    final isSel = k == selected;
    final isToday = k == today;
    final fg = isSel ? t.onAccent : (isToday ? t.accent : t.text);
    return GestureDetector(
      onTap: () => onTap(k),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 280),
        decoration: BoxDecoration(
          color: isSel ? t.accent : (isToday ? t.accentSoft : t.surface),
          borderRadius: BorderRadius.circular(t.wdRadius ?? t.rMd),
          border: (isToday && !isSel)
              ? Border.all(color: t.accent, width: 1.5)
              : (t.bw > 0 ? Border.all(color: t.line, width: t.bw) : null),
        ),
        padding: const EdgeInsets.only(top: 8, bottom: 7),
        child: Column(
          children: <Widget>[
            Text(
              kDayShort[date.weekday % 7],
              style: context.tx.wdSmall.copyWith(color: isSel ? t.onAccent.withValues(alpha: .8) : (isToday ? t.accent : t.muted)),
            ),
            Text('${date.day}', style: context.tx.wdBig.copyWith(color: fg)),
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: SizedBox(
                height: 8,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    for (final c in dots.colors)
                      Container(
                        width: 5,
                        height: 5,
                        margin: const EdgeInsets.symmetric(horizontal: 1.5),
                        decoration: BoxDecoration(
                          color: isSel ? t.onAccent : c,
                          borderRadius: BorderRadius.circular(t.dotsSquare ? 0 : 2.5),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AdChip extends StatelessWidget {
  const _AdChip({required this.item, required this.onTap});
  final Item item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final c = colOf(item, t.ck, t.hi, t.md, t.lo);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(color: CalyxTokens.mix(c, 15, t.surface), borderRadius: BorderRadius.circular(t.rPill)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            CalyxIcon(item.type == ItemType.task ? 'tasks' : 'gift', size: 16, color: c),
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 180),
              child: Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tx.body(13.5, weight: FontWeight.w700, color: t.text)),
            ),
          ],
        ),
      ),
    );
  }
}

class _BlockOverlay extends StatelessWidget {
  const _BlockOverlay({
    required this.block,
    required this.item,
    required this.hour,
    required this.height,
    required this.onTap,
  });

  final TimedBlock block;
  final Item item;
  final String hour;
  final double height;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final c = colOf(item, t.ck, t.hi, t.md, t.lo);
    final bg = t.evbBackground ?? CalyxTokens.mix(c, t.id == 'focus' ? 22 : 18, t.surface);
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        return Row(
          children: <Widget>[
            SizedBox(width: w * block.col / block.n + 2),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTap,
              child: Container(
                width: w / block.n - 4,
                constraints: BoxConstraints(minHeight: height, maxHeight: height),
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(t.rSm + 2),
                  border: t.id == 'editorial'
                      ? Border(
                          left: BorderSide(color: c, width: 6),
                          top: BorderSide(color: c, width: 2),
                          right: BorderSide(color: c, width: 2),
                          bottom: BorderSide(color: c, width: 2),
                        )
                      : Border(left: BorderSide(color: c, width: 4)),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                child: ClipRect(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(item.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.tx.evbTitle.copyWith(color: t.text)),
                      if (height > 40)
                        Text(
                          '${fmtTime(item.start, hour)}${item.type == ItemType.event ? ' – ${fmtTime(endOf(item), hour)}' : ''}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.tx.evbSub,
                        ),
                      if (height > 64 && (item.loc?.isNotEmpty ?? false))
                        Text(
                          item.loc!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.tx.body(11, color: t.muted),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Small indirection so the week view imports the formatter only once.
String fmtTime(String? t, String hour) => _fmt(t, hour);

String _fmt(String? t, String h) {
  if (t == null || t.isEmpty) return '';
  if (h == '24h') return t;
  final m = minOf(t);
  final hh = (m ~/ 60) % 24;
  final mm = m % 60;
  final ap = hh >= 12 ? 'pm' : 'am';
  final h12 = hh % 12 == 0 ? 12 : hh % 12;
  return mm != 0 ? '$h12:${pad2(mm)} $ap' : '$h12 $ap';
}