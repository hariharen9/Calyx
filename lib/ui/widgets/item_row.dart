import 'package:flutter/widgets.dart';

import '../../core/icons/calyx_icon.dart';
import '../../core/recurrence/recurrence.dart';
import '../../core/theme/motion.dart';
import '../../core/theme/token_scope.dart';
import '../../core/theme/tokens.dart';
import '../../core/time/date_utils.dart';
import '../../core/time/formatters.dart';
import '../../data/models/item.dart';
import '../../domain/queries.dart';
import 'check_box.dart';
import 'press.dart';

/// `.tl-row` — the home timeline row.
class TimelineRow extends StatelessWidget {
  const TimelineRow({
    super.key,
    required this.item,
    required this.onTap,
    required this.hour,
    required this.nowMin,
    required this.isFirst,
    required this.isLast,
    this.compact = false,
  });

  final Item item;
  final VoidCallback onTap;
  final String hour;
  final double nowMin;
  final bool isFirst;
  final bool isLast;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final color = colOf(item, t.ck, t.hi, t.md, t.lo);
    final s = item.allDay ? 0.0 : minOf(item.start ?? '00:00').toDouble();
    final e = item.allDay ? 0.0 : minOf(endOf(item)).toDouble();
    final past = !item.allDay && (item.type == ItemType.event ? e <= nowMin : s < nowMin);
    final isCur = item.type == ItemType.event && !item.allDay && s <= nowMin && nowMin < e;
    final String sub;
    if (item.type == ItemType.event) {
      sub = '${dur(e - s)}${item.loc != null && item.loc!.isNotEmpty ? ' · ${item.loc}' : ''}';
    } else if (item.type == ItemType.reminder) {
      sub = 'Reminder';
    } else {
      sub = 'Birthday';
    }
    final vPad = compact ? 8.0 : 11.0;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 300),
        opacity: past ? .45 : 1,
        child: CustomPaint(
          painter: _ConnectorPainter(
            color: t.hair.withValues(alpha: .7),
            first: isFirst,
            last: isLast,
            squareDot: t.tlDotSquare,
          ),
          child: Padding(
            padding: EdgeInsets.fromLTRB(14, vPad, t.pad, vPad),
            child: Row(
              children: <Widget>[
                SizedBox(
                  width: 62,
                  child: Text(
                    item.allDay ? 'All day' : fmtT(item.start, hour: hour),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.tx.tlTime.copyWith(color: isCur ? t.accent : t.muted),
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 14,
                  child: Center(
                    child: Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: color,
                        borderRadius: BorderRadius.circular(t.tlDotSquare ? 0 : 6),
                        boxShadow: isCur
                            ? <BoxShadow>[BoxShadow(color: CalyxTokens.mixTransparent(color, 28), spreadRadius: 5)]
                            : null,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(item.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.tx.tlTitle.copyWith(color: t.text)),
                      Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tx.tlSub),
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

class _ConnectorPainter extends CustomPainter {
  _ConnectorPainter({required this.color, required this.first, required this.last, required this.squareDot});
  final Color color;
  final bool first;
  final bool last;
  final bool squareDot;

  @override
  void paint(Canvas canvas, Size size) {
    if (first && last) return;
    // .tl-row::after { left: 91px; top: 0; bottom: 0; width: 2px }
    const left = 91.0;
    final top = first ? size.height / 2 : 0.0;
    final bottom = last ? size.height / 2 : size.height;
    canvas.drawRect(
      Rect.fromLTRB(left, top, left + 2, bottom),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_ConnectorPainter old) => old.first != first || old.last != last || old.color != color;
}

/// `.irow` — dense row used by the day list and agenda.
class ItemRow extends StatelessWidget {
  const ItemRow({
    super.key,
    required this.item,
    required this.onTap,
    required this.hour,
    this.compact = false,
    this.showTopBorder = true,
  });

  final Item item;
  final VoidCallback onTap;
  final String hour;
  final bool compact;
  final bool showTopBorder;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final color = colOf(item, t.ck, t.hi, t.md, t.lo);
    final String sub;
    if (item.type == ItemType.event) {
      final s = minOf(item.start ?? '00:00');
      sub = '${dur(minOf(endOf(item)) - s)}${item.loc != null && item.loc!.isNotEmpty ? ' · ${item.loc}' : ''}';
    } else if (item.type == ItemType.reminder) {
      sub = 'Reminder';
    } else {
      sub = 'Birthday';
    }
    final vPad = compact ? 8.0 : 12.0;
    return Press(
      scale: .985,
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 34 + 24),
        decoration: BoxDecoration(
          border: showTopBorder
              ? Border(top: BorderSide(color: t.hair, width: 1))
              : null,
        ),
        padding: EdgeInsets.fromLTRB(t.pad - 4, vPad, t.pad, vPad),
        child: Row(
          children: <Widget>[
            Container(
              width: 4,
              height: compact ? 34 : 40,
              decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2)),
            ),
            const SizedBox(width: 12),
            SizedBox(
              width: 52,
              child: Text(
                item.allDay ? 'All day' : fmtT(item.start, hour: hour),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.tx.irowTime,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(item.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.tx.irowTitle.copyWith(color: t.text)),
                  Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tx.irowSub),
                ],
              ),
            ),
            if (item.repeat != null) ...<Widget>[
              const SizedBox(width: 8),
              CalyxIcon('repeat', size: 16, color: t.muted),
            ],
          ],
        ),
      ),
    );
  }
}

/// `.trow` — task row with the checkbox, animated strikethrough, priority
/// marker and the collapsing `leaving` exit.
class TaskRowView extends StatelessWidget {
  const TaskRowView({
    super.key,
    required this.item,
    required this.today,
    required this.onTap,
    required this.onToggle,
    this.compact = false,
    this.leaving = false,
    this.showTopBorder = true,
    this.onSubCheck,
    this.showSubs = false,
    this.onToggleSubs,
    this.hour = '24h',
  });

  final Item item;
  final String today;
  final VoidCallback onTap;
  final VoidCallback onToggle;
  final bool compact;
  final bool leaving;
  final bool showTopBorder;
  final void Function(int index)? onSubCheck;
  final bool showSubs;
  final VoidCallback? onToggleSubs;
  final String hour;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final subs = item.subs;
    final sd = subs.where((s) => s.d).length;
    final over = !item.done && item.date != null && item.date!.compareTo(today) < 0;
    final hasTime = item.start != null && item.start!.isNotEmpty;
    final dueBase = item.date != null ? (over ? 'Overdue · ' : '') + dayLabel(item.date!, today: today, short: true) : null;
    final dueText = dueBase != null && hasTime ? '$dueBase · ${fmtT(item.start, hour: hour)}' : (dueBase ?? (hasTime ? fmtT(item.start, hour: hour) : null));
    final repText = item.repeat != null ? repLabel(item.repeat) : null;
    final priKey = item.pri ?? 'med';
    final priColor = <String, Color>{'high': t.hi, 'med': t.md, 'low': t.lo}[priKey] ?? t.md;
    final priLabel = <String, String>{'high': 'High', 'med': 'Medium', 'low': 'Low'}[priKey] ?? 'Medium';
    // The mock draws the strike with `background-size` (0 → 100% width) so only
    // completed tasks get a line. In Flutter a null decoration means "inherit",
    // so it must be set explicitly.
    final ttl = Text(
      item.title,
      style: context.tx.taskTitle.copyWith(
        color: item.done ? t.muted : t.text,
        decoration: item.done ? TextDecoration.lineThrough : TextDecoration.none,
        decorationColor: t.muted,
        decorationThickness: 1.5,
      ),
    );
    return ClipRect(
      child: AnimatedSize(
        duration: Motion.taskLeave,
        curve: Motion.ease,
        alignment: Alignment.topCenter,
        child: leaving
            ? const SizedBox(width: double.infinity, height: 0)
            : Container(
                decoration: BoxDecoration(
                  border: showTopBorder ? Border(top: BorderSide(color: t.hair)) : null,
                ),
                padding: EdgeInsets.symmetric(horizontal: t.pad, vertical: compact ? 10 : 14),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Container(
                            width: 3.5,
                            margin: const EdgeInsets.only(right: 10, top: 2, bottom: 2),
                            decoration: BoxDecoration(
                              color: item.done ? priColor.withValues(alpha: 0.3) : priColor,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                          Align(
                            alignment: Alignment.topCenter,
                            child: Padding(
                              padding: const EdgeInsets.only(top: 1),
                              child: CheckBox(checked: item.done, onTap: onToggle),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: onTap,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  ttl,
                                  const SizedBox(height: 6),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 6,
                                    crossAxisAlignment: WrapCrossAlignment.center,
                                    children: <Widget>[
                                      if (dueText != null)
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: over ? CalyxTokens.mixTransparent(t.hi, 14) : t.surface2,
                                            borderRadius: BorderRadius.circular(t.rPill),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: <Widget>[
                                              CalyxIcon('clock', size: 12, color: over ? t.hi : t.muted),
                                              const SizedBox(width: 4),
                                              Text(
                                                dueText,
                                                style: context.tx.meta.copyWith(
                                                  color: over ? t.hi : t.muted,
                                                  fontWeight: over ? FontWeight.w600 : null,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      _PriorityPill(label: priLabel, color: priColor),
                                      if (repText != null && repText.isNotEmpty)
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: t.surface2,
                                            borderRadius: BorderRadius.circular(t.rPill),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: <Widget>[
                                              CalyxIcon('repeat', size: 11, color: t.muted),
                                              const SizedBox(width: 4),
                                              Text(repText, style: context.tx.meta.copyWith(color: t.muted)),
                                            ],
                                          ),
                                        ),
                                      if (subs.isNotEmpty)
                                        _SubProgressPill(
                                          done: sd,
                                          total: subs.length,
                                          expanded: showSubs,
                                          onTap: onToggleSubs,
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (showSubs && subs.isNotEmpty)
                      Container(
                        margin: const EdgeInsets.only(left: 14, top: 10),
                        decoration: BoxDecoration(
                          color: t.surface2,
                          borderRadius: BorderRadius.circular(t.rMd),
                          border: Border.all(color: t.hair),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            for (var i = 0; i < subs.length; i++) ...<Widget>[
                              if (i > 0) Container(height: 1, color: t.hair),
                              _SubRow(
                                sub: subs[i],
                                onTap: onSubCheck == null ? null : () => onSubCheck!(i),
                              ),
                            ],
                          ],
                        ),
                      ),
                  ],
                ),
              ),
      ),
    );
  }
}

class _PriorityPill extends StatelessWidget {
  const _PriorityPill({required this.label, required this.color});
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: t.priBorder ? null : CalyxTokens.mixTransparent(color, 14),
        borderRadius: BorderRadius.circular(t.rPill),
        border: t.priBorder ? Border.all(color: color, width: 1.5) : null,
      ),
      child: Text(label, style: context.tx.pri.copyWith(color: color)),
    );
  }
}

class _SubProgressPill extends StatelessWidget {
  const _SubProgressPill({
    required this.done,
    required this.total,
    required this.expanded,
    this.onTap,
  });

  final int done;
  final int total;
  final bool expanded;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final ratio = total == 0 ? 0.0 : (done / total).clamp(0.0, 1.0);
    final allDone = total > 0 && done == total;
    final fg = allDone ? t.accent : t.muted;
    final pill = Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: allDone ? t.accentSoft : t.surface2,
        borderRadius: BorderRadius.circular(t.rPill),
        border: Border.all(color: allDone ? t.accent.withValues(alpha: 0.35) : t.hair),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            '$done/$total',
            style: context.tx.meta.copyWith(
              color: fg,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(width: 6),
          SizedBox(
            width: 24,
            height: 4,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: t.hair,
                borderRadius: BorderRadius.circular(2),
              ),
              child: FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: ratio,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: t.accent,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            ),
          ),
          if (onTap != null) ...<Widget>[
            const SizedBox(width: 4),
            CalyxIcon(expanded ? 'chevD' : 'chevR', size: 11, color: fg),
          ],
        ],
      ),
    );
    return onTap == null ? pill : GestureDetector(behavior: HitTestBehavior.opaque, onTap: onTap, child: pill);
  }
}

class _SubRow extends StatelessWidget {
  const _SubRow({required this.sub, this.onTap});
  final Sub sub;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Row(
          children: <Widget>[
            CheckBox(checked: sub.d, size: 20, onTap: onTap ?? () {}),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                sub.t,
                style: context.tx.taskTitle.copyWith(
                  fontSize: 13.5,
                  fontWeight: sub.d ? FontWeight.w400 : FontWeight.w500,
                  color: sub.d ? t.muted : t.text,
                  decoration: sub.d ? TextDecoration.lineThrough : TextDecoration.none,
                  decorationColor: t.muted,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// `.dots` — calendar event dots.
class EventDots extends StatelessWidget {
  const EventDots({super.key, required this.dots, this.size = 5, this.showExtra = true});
  final Dots dots;
  final double size;
  final bool showExtra;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    if (dots.isEmpty) return SizedBox(height: 6, child: SizedBox(width: 0, height: size));
    return SizedBox(
      height: 8,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (final c in dots.colors)
            Container(
              width: size,
              height: size,
              margin: const EdgeInsets.only(right: 3),
              decoration: BoxDecoration(
                color: c,
                borderRadius: BorderRadius.circular(t.dotsSquare ? 0 : size / 2),
              ),
            ),
          if (dots.extra > 0 && showExtra)
            Text('+${dots.extra}', style: context.tx.dotsMore.copyWith(height: 1)),
        ],
      ),
    );
  }
}

