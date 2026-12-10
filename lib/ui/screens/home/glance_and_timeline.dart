import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../screen_exports.dart';

/// `.glance` — "Today at a glance" strip with interactive timeline scrubbing,
/// event/reminder blocks, the live now marker, hour ticks, an animated
/// inspection panel and interactive stats.
class GlanceCard extends ConsumerStatefulWidget {
  const GlanceCard({super.key, required this.staggerIndex});

  final int staggerIndex;

  static const int s0 = 7 * 60;
  static const int span = 16 * 60;

  @override
  ConsumerState<GlanceCard> createState() => _GlanceCardState();
}

class _GlanceCardState extends ConsumerState<GlanceCard> {
  double? _scrubMin;
  bool _dragging = false;
  String? _lastHapticKey;

  void _scrubToDx(double dx, double width, List<Item> day, double nm) {
    if (width <= 0) return;
    final frac = (dx / width).clamp(0.0, 1.0);
    final rawMin = GlanceCard.s0 + frac * GlanceCard.span;
    // Snap gently to 5-minute increments for crisp time readouts.
    final snapped = ((rawMin / 5).round() * 5).toDouble().clamp(
          GlanceCard.s0.toDouble(),
          (GlanceCard.s0 + GlanceCard.span).toDouble(),
        );
    final hits = _itemsAt(day, snapped);
    final hapticKey = hits.isNotEmpty ? hits.map((e) => e.id).join(',') : 'h${(snapped / 60).floor()}';
    if (_lastHapticKey != hapticKey) {
      _lastHapticKey = hapticKey;
      ref.read(appActionsProvider).buzz(Haptics.tapSmall);
    }
    setState(() => _scrubMin = snapped);
  }

  void _clearScrub() {
    if (_scrubMin == null) return;
    ref.read(appActionsProvider).buzz(Haptics.tapSmall);
    setState(() {
      _scrubMin = null;
      _dragging = false;
      _lastHapticKey = null;
    });
  }

  List<Item> _itemsAt(List<Item> day, double min) {
    final out = <Item>[];
    for (final it in day) {
      if (it.start == null) continue;
      if (it.type == ItemType.event) {
        final s = minOf(it.start!).toDouble();
        final en = minOf(endOf(it)).toDouble();
        if (min >= s && min <= en) out.add(it);
      } else if (it.type == ItemType.reminder) {
        final s = minOf(it.start!).toDouble();
        if ((min - s).abs() <= 15) out.add(it);
      }
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final items = itemsOrEmpty(ref.watch(itemsProvider));
    final prefs = ref.watch(prefsProvider).value;
    final hour = prefs?.hour ?? '24h';
    final actions = ref.read(appActionsProvider);
    final now = ref.watch(clockTickProvider).value ?? ref.watch(clockProvider).now();
    final k = ymd(now);
    final nm = nowMin(now);
    final day = itemsOn(items, k);
    final evs = day.where((i) => i.type == ItemType.event).toList();
    final rems = day.where((i) => i.type == ItemType.reminder && i.start != null).toList();
    final allDayItems = day.where((i) => i.allDay || i.type == ItemType.birthday).toList();
    final tasks = items.where((i) => i.type == ItemType.task && i.date == k).toList();
    final free = freeLeft(items, now);
    final nowPct = ((nm - GlanceCard.s0) / GlanceCard.span * 100).clamp(0.0, 100.0);
    final scrub = _scrubMin;
    final scrubPct = scrub == null ? null : ((scrub - GlanceCard.s0) / GlanceCard.span * 100).clamp(0.0, 100.0);
    final reduce = ref.watch(reduceMotionProvider);

    return SurfaceCard(
      padding: EdgeInsets.all(t.pad),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SecHeader(
            title: 'Today at a glance',
            action: scrub != null ? 'Reset' : 'Calendar',
            glance: true,
            onAction: scrub != null ? _clearScrub : () => actions.goTab(Tab.cal),
          ),
          LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              return GestureDetector(
                key: const ValueKey<String>('glance-scrub-bar'),
                behavior: HitTestBehavior.opaque,
                onTapDown: (d) => _scrubToDx(d.localPosition.dx, width, day, nm),
                onHorizontalDragStart: (d) {
                  _dragging = true;
                  _scrubToDx(d.localPosition.dx, width, day, nm);
                },
                onHorizontalDragUpdate: (d) => _scrubToDx(d.localPosition.dx, width, day, nm),
                onHorizontalDragEnd: (_) => setState(() => _dragging = false),
                onHorizontalDragCancel: () => setState(() => _dragging = false),
                child: SizedBox(
                  height: 48,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: <Widget>[
                      Positioned.fill(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: t.surface2,
                            borderRadius: BorderRadius.circular(t.rSm),
                          ),
                        ),
                      ),
                      // Subtle shading for elapsed time before `now`.
                      if (nowPct > 0)
                        Positioned(
                          left: 0,
                          width: (nowPct / 100 * width).clamp(0.0, width),
                          top: 0,
                          bottom: 0,
                          child: IgnorePointer(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: t.text.withValues(alpha: 0.04),
                                borderRadius: BorderRadius.horizontal(
                                  left: Radius.circular(t.rSm),
                                  right: nowPct >= 99.5 ? Radius.circular(t.rSm) : Radius.zero,
                                ),
                              ),
                            ),
                          ),
                        ),
                      // Faint hour grid lines inside the track.
                      for (final h in <int>[9, 12, 15, 18, 21])
                        Positioned(
                          left: (h * 60 - GlanceCard.s0) / GlanceCard.span * width,
                          top: 6,
                          bottom: 6,
                          width: 1,
                          child: IgnorePointer(
                            child: ColoredBox(color: t.hair.withValues(alpha: 0.7)),
                          ),
                        ),
                      // Event blocks.
                      for (final e in evs.where((e) => e.start != null))
                        ..._block(context, e, nm, width, scrub, reduce),
                      // Timed reminder ticks.
                      for (final r in rems) _reminderTick(context, r, nm, width, scrub),
                      // Live `now` marker.
                      Positioned(
                        left: nowPct / 100 * width - 1.5,
                        top: -5,
                        bottom: -5,
                        width: 3,
                        child: IgnorePointer(
                          child: Opacity(
                            opacity: scrub == null ? 1.0 : 0.32,
                            child: CustomPaint(painter: _NowMarkerPainter(color: t.text)),
                          ),
                        ),
                      ),
                      // Active scrub cursor + floating time pill.
                      if (scrubPct != null && scrub != null) ...<Widget>[
                        Positioned(
                          left: (scrubPct / 100 * width - 1.5).clamp(0.0, width - 3),
                          top: -6,
                          bottom: -6,
                          width: 3,
                          child: IgnorePointer(
                            child: CustomPaint(painter: _NowMarkerPainter(color: t.accent)),
                          ),
                        ),
                        _scrubBubble(context, scrubPct / 100 * width, width, scrub, hour),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 18,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                return Stack(
                  clipBehavior: Clip.none,
                  children: <Widget>[
                    for (final h in <int>[9, 12, 15, 18, 21])
                      Positioned(
                        left: (h * 60 - GlanceCard.s0) / GlanceCard.span * width,
                        top: 0,
                        child: FractionalTranslation(
                          translation: const Offset(-.5, 0),
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => _scrubToDx(
                              (h * 60 - GlanceCard.s0) / GlanceCard.span * width,
                              width,
                              day,
                              nm,
                            ),
                            child: Text(
                              hour == '24h' ? '$h' : '${h % 12 == 0 ? 12 : h % 12}${h >= 12 ? 'p' : 'a'}',
                              style: context.tx.hours,
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
          AnimatedSize(
            duration: reduce ? Duration.zero : const Duration(milliseconds: 220),
            curve: Motion.spring,
            alignment: Alignment.topCenter,
            child: scrub == null
                ? const SizedBox.shrink()
                : _ScrubInspector(
                    scrubMin: scrub,
                    nowMin: nm,
                    hour: hour,
                    dateKey: k,
                    day: day,
                    hits: _itemsAt(day, scrub),
                    allDay: allDayItems,
                    onClose: _clearScrub,
                    onOpenItem: (it) => actions.openItem(it.id, date: k),
                    onAddAtTime: () => actions.compose(date: k),
                  ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.only(top: 14),
            decoration: BoxDecoration(border: Border(top: BorderSide(color: t.hair))),
            child: Row(
              children: <Widget>[
                _stat(
                  context,
                  '${evs.length}',
                  'events',
                  first: true,
                  onTap: () => actions.goTab(Tab.cal),
                ),
                _stat(
                  context,
                  '${tasks.where((x) => x.done).length}/${tasks.length}',
                  'tasks done',
                  onTap: () => actions.goTab(Tab.tasks),
                ),
                _stat(
                  context,
                  dur(free),
                  'free today',
                  onTap: () {
                    final next = evs.where((e) => e.start != null && minOf(e.start!) > nm).firstOrNull;
                    if (next != null) {
                      ref.read(appActionsProvider).buzz(Haptics.tapSmall);
                      setState(() => _scrubMin = minOf(next.start!).toDouble().clamp(
                            GlanceCard.s0.toDouble(),
                            (GlanceCard.s0 + GlanceCard.span).toDouble(),
                          ));
                    } else {
                      actions.goTab(Tab.cal);
                    }
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _scrubBubble(BuildContext context, double x, double width, double scrub, String hour) {
    final t = context.t;
    final label = fmtT(hm(scrub.round()), hour: hour);
    const bubbleW = 58.0;
    final left = (x - bubbleW / 2).clamp(0.0, (width - bubbleW).clamp(0.0, double.infinity));
    return Positioned(
      left: left,
      top: -28,
      width: bubbleW,
      child: IgnorePointer(
        child: AnimatedScale(
          duration: const Duration(milliseconds: 120),
          scale: _dragging ? 1.06 : 1.0,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
            decoration: BoxDecoration(
              color: t.accent,
              borderRadius: BorderRadius.circular(t.rPill),
              boxShadow: t.shadows,
            ),
            alignment: Alignment.center,
            child: Text(
              label,
              maxLines: 1,
              style: context.tx.body(11, weight: FontWeight.w700, color: t.onAccent),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _block(BuildContext context, Item e, double nm, double width, double? scrub, bool reduce) {
    final t = context.t;
    final rawS = minOf(e.start!).toDouble();
    final rawEn = minOf(endOf(e)).toDouble();
    final s = rawS < GlanceCard.s0 ? GlanceCard.s0.toDouble() : rawS;
    final en = rawEn > GlanceCard.s0 + GlanceCard.span ? (GlanceCard.s0 + GlanceCard.span).toDouble() : rawEn;
    if (en <= s) return const <Widget>[];
    final hovered = scrub != null && scrub >= rawS && scrub <= rawEn;
    final color = colOf(e, t.ck, t.hi, t.md, t.lo);
    final radius = (t.rSm - 3).clamp(0.0, 999.0);
    final blockW = (en - s) / GlanceCard.span * width;
    return <Widget>[
      Positioned(
        left: (s - GlanceCard.s0) / GlanceCard.span * width,
        width: blockW < 5 ? 5 : blockW,
        top: hovered ? 2 : 5,
        bottom: hovered ? 2 : 5,
        child: AnimatedOpacity(
          duration: reduce ? Duration.zero : const Duration(milliseconds: 140),
          opacity: hovered || en > nm ? 1.0 : 0.38,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(radius),
              border: hovered ? Border.all(color: t.surface, width: 1.5) : null,
            ),
          ),
        ),
      ),
    ];
  }

  Widget _reminderTick(BuildContext context, Item r, double nm, double width, double? scrub) {
    final t = context.t;
    final m = minOf(r.start!).toDouble();
    if (m < GlanceCard.s0 || m > GlanceCard.s0 + GlanceCard.span) return const SizedBox.shrink();
    final hovered = scrub != null && (scrub - m).abs() <= 15;
    final color = colOf(r, t.ck, t.hi, t.md, t.lo);
    return Positioned(
      left: ((m - GlanceCard.s0) / GlanceCard.span * width - 2).clamp(0.0, width - 4),
      width: hovered ? 5 : 4,
      top: hovered ? 5 : 10,
      bottom: hovered ? 5 : 10,
      child: Opacity(
        opacity: hovered || m > nm ? 1.0 : 0.45,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(999),
          ),
        ),
      ),
    );
  }

  Widget _stat(BuildContext context, String value, String label, {bool first = false, VoidCallback? onTap}) {
    final t = context.t;
    return Expanded(
      child: Press(
        onTap: onTap ?? () {},
        child: Container(
          padding: EdgeInsets.only(left: first ? 0 : 12),
          decoration: BoxDecoration(
            border: first ? null : Border(left: BorderSide(color: t.hair)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(value, style: context.tx.statBig.copyWith(color: t.text)),
              Text(label, style: context.tx.statSmall),
            ],
          ),
        ),
      ),
    );
  }
}

class _ScrubInspector extends StatelessWidget {
  const _ScrubInspector({
    required this.scrubMin,
    required this.nowMin,
    required this.hour,
    required this.dateKey,
    required this.day,
    required this.hits,
    required this.allDay,
    required this.onClose,
    required this.onOpenItem,
    required this.onAddAtTime,
  });

  final double scrubMin;
  final double nowMin;
  final String hour;
  final String dateKey;
  final List<Item> day;
  final List<Item> hits;
  final List<Item> allDay;
  final VoidCallback onClose;
  final void Function(Item) onOpenItem;
  final VoidCallback onAddAtTime;

  String _relativeLabel() {
    final diff = (scrubMin - nowMin).round();
    if (diff.abs() <= 4) return 'Right now';
    return diff < 0 ? '${dur(-diff)} ago' : 'in ${dur(diff)}';
  }

  String _gapSummary() {
    Item? prev;
    Item? next;
    for (final it in day) {
      if (it.type != ItemType.event || it.start == null) continue;
      final s = minOf(it.start!).toDouble();
      final en = minOf(endOf(it)).toDouble();
      if (en < scrubMin) prev = it;
      if (s > scrubMin && next == null) next = it;
    }
    if (next != null) {
      final until = minOf(next.start!) - scrubMin;
      return '${dur(until)} until ${next.title} (${fmtT(next.start, hour: hour)})';
    }
    if (prev != null) {
      final since = scrubMin - minOf(endOf(prev));
      return '${dur(since)} after ${prev.title}';
    }
    return 'No timed events scheduled';
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final timeStr = fmtT(hm(scrubMin.round()), hour: hour);
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: t.surface2,
        borderRadius: BorderRadius.circular(t.rMd),
        border: Border.all(color: t.line, width: t.bw),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: t.accent, shape: BoxShape.circle),
              ),
              const SizedBox(width: 8),
              Text(
                timeStr,
                style: context.tx.body(14, weight: FontWeight.w700, color: t.text),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  _relativeLabel(),
                  style: context.tx.body(12.5, color: t.muted),
                ),
              ),
              Press(
                onTap: onClose,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: t.surface,
                    borderRadius: BorderRadius.circular(t.rPill),
                    border: Border.all(color: t.line, width: t.bw),
                  ),
                  child: Text('Live', style: context.tx.body(11.5, weight: FontWeight.w600, color: t.accent)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (hits.isEmpty)
            Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text('Free window', style: context.tx.body(13.5, weight: FontWeight.w600, color: t.text)),
                      const SizedBox(height: 2),
                      Text(_gapSummary(), style: context.tx.body(12.5, color: t.muted)),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                AddButton(label: 'Add', icon: 'plus', onTap: onAddAtTime),
              ],
            )
          else
            Column(
              children: <Widget>[
                for (var i = 0; i < hits.length; i++) ...<Widget>[
                  if (i > 0) const SizedBox(height: 6),
                  _hitRow(context, hits[i]),
                ],
              ],
            ),
          if (allDay.isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.only(top: 8),
              decoration: BoxDecoration(border: Border(top: BorderSide(color: t.hair))),
              child: Text(
                'All day: ${allDay.map((e) => e.title).join(' · ')}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.tx.body(12, color: t.muted),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _hitRow(BuildContext context, Item it) {
    final t = context.t;
    final color = colOf(it, t.ck, t.hi, t.md, t.lo);
    final isReminder = it.type == ItemType.reminder;
    final s = minOf(it.start!).toDouble();
    final en = isReminder ? s : minOf(endOf(it)).toDouble();
    final isPast = en <= nowMin;
    final isNow = !isReminder && s <= nowMin && nowMin < en;
    final status = isNow ? 'Now' : (isPast ? 'Past' : 'Later');
    final timeRange = isReminder
        ? fmtT(it.start, hour: hour)
        : '${fmtT(it.start, hour: hour)} – ${fmtT(endOf(it), hour: hour)}';

    return Press(
      onTap: () => onOpenItem(it),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(t.rSm),
          border: Border.all(color: t.line, width: t.bw),
        ),
        child: Row(
          children: <Widget>[
            Container(
              width: 4,
              height: 28,
              decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(999)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    it.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.tx.body(14, weight: FontWeight.w600, color: t.text),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    [
                      timeRange,
                      if (!isReminder) dur((en - s).round()),
                      if (it.loc != null && it.loc!.isNotEmpty) it.loc!,
                    ].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.tx.body(12, color: t.muted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: isNow ? t.accentSoft : t.surface2,
                borderRadius: BorderRadius.circular(t.rPill),
              ),
              child: Text(
                status,
                style: context.tx.body(11, weight: FontWeight.w700, color: isNow ? t.accent : t.muted),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NowMarkerPainter extends CustomPainter {
  _NowMarkerPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, size.width, size.height), const Radius.circular(2));
    canvas.drawRRect(r, Paint()..color = color);
    canvas.drawCircle(Offset(size.width / 2, 0), 4.5, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_NowMarkerPainter old) => old.color != color;
}

/// Today's timeline (`itemsOn(today)`, tasks excluded) and the "Due today"
/// list. Both live in one file so the home composition stays small.
class TimelineCard extends ConsumerWidget {
  const TimelineCard({super.key, required this.staggerIndex});

  final int staggerIndex;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockTickProvider).value ?? ref.watch(clockProvider).now();
    final items = itemsOrEmpty(ref.watch(itemsProvider));
    final hour = ref.watch(prefsProvider).value?.hour ?? '24h';
    final compact = context.compactDensity;
    final k = ymd(now);
    final nm = nowMin(now);
    final nav = ref.read(navProvider.notifier);
    final rows = itemsOn(items, k).where((i) => i.type != ItemType.task).toList();
    final focusToday = focusOrEmpty(ref.watch(focusSessionsProvider))
        .where((f) => f.date == k && f.status.name == 'completed')
        .toList();
    if (rows.isEmpty && focusToday.isEmpty) {
      return const SurfaceCard(child: EmptyBox(icon: 'cal', message: 'Nothing scheduled today.'));
    }
    return SurfaceCard(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          children: <Widget>[
            for (var i = 0; i < rows.length; i++)
              TimelineRow(
                item: rows[i],
                hour: hour,
                nowMin: nm,
                compact: compact,
                isFirst: i == 0,
                isLast: i == rows.length - 1 && focusToday.isEmpty,
                onTap: () => nav.openSheet(SheetRoute(kind: SheetKind.item, id: rows[i].id, date: k)),
              ),
            for (var j = 0; j < focusToday.length; j++)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Row(
                  children: <Widget>[
                    Container(
                      width: 3,
                      height: 22,
                      decoration: BoxDecoration(
                        color: context.t.accent,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        focusToday[j].title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.tx.body(13.5, weight: FontWeight.w600, color: context.t.text),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: context.t.accentSoft,
                        borderRadius: BorderRadius.circular(context.t.rPill),
                      ),
                      child: Text(
                        'Focus · ${(focusToday[j].actualSeconds / 60).ceil().clamp(1, 999)}m',
                        style: context.tx.body(11, weight: FontWeight.w700, color: context.t.accent),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// `.taskRow` group for "Due today" on Home.
class DueTodayCard extends ConsumerWidget {
  const DueTodayCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider).now();
    final k = ymd(now);
    final items = itemsOrEmpty(ref.watch(itemsProvider));
    final today = ref.watch(todayProvider);
    final compact = context.compactDensity;
    final nav = ref.read(navProvider.notifier);
    final actions = ref.read(appActionsProvider);
    final due = items
        .where((i) => i.type == ItemType.task && (i.date == k || (!i.done && i.date != null && i.date!.compareTo(k) < 0)))
        .toList()
      ..sort((a, b) => (a.date ?? k).compareTo(b.date ?? k));
    if (due.isEmpty) {
      return SurfaceCard(
        child: EmptyBox(
          icon: 'tasks',
          message: 'No tasks due. Nice.',
          footer: AddButton(
            label: 'Plan a task',
            icon: 'plus',
            onTap: () => actions.compose(type: ItemType.task, date: k),
          ),
        ),
      );
    }
    return SurfaceCard(
      child: Column(
        children: <Widget>[
          for (var i = 0; i < due.length; i++)
            TaskRowView(
              item: due[i],
              today: today,
              compact: compact,
              showTopBorder: i > 0,
              showSubs: !due[i].done && due[i].subs.isNotEmpty,
              onSubCheck: (idx) => actions.toggleSub(due[i].id, idx),
              onTap: () => nav.openSheet(SheetRoute(kind: SheetKind.item, id: due[i].id, date: k)),
              onToggle: () => actions.toggleTask(due[i].id),
            ),
        ],
      ),
    );
  }
}

/// Re-export so home_screen composes with the stagger wrapper imported once.
typedef HomeStagger = Staggered;
const List<int> kHomeStagger = <int>[0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11];
