import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../domain/rhythm_stats.dart';
import '../screen_exports.dart';

/// On-device Life Rhythm Insights page (`PageKind.insights`).
class InsightsPage extends ConsumerStatefulWidget {
  const InsightsPage({super.key});

  @override
  ConsumerState<InsightsPage> createState() => _InsightsPageState();
}

class _InsightsPageState extends ConsumerState<InsightsPage> {
  int _periodDays = 7;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final nav = ref.read(navProvider.notifier);
    final today = ref.watch(todayProvider);
    final items = itemsOrEmpty(ref.watch(itemsProvider));
    final focus = focusOrEmpty(ref.watch(focusSessionsProvider));
    final defs = defsOrEmpty(ref.watch(logDefsProvider));
    final entries = entriesOrEmpty(ref.watch(logEntriesProvider));

    final stats = computeRhythmStats(
      items: items,
      focusSessions: focus,
      logDefs: defs,
      logEntries: entries,
      today: today,
      periodDays: _periodDays,
    );

    final focusHours = (stats.focusMinutes / 60).toStringAsFixed(1);
    final schedHours = (stats.scheduledMinutes / 60).toStringAsFixed(1);

    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Row(
            children: <Widget>[
              IconBtn(icon: 'chevL', label: 'Back', onTap: nav.closePage),
              const SizedBox(width: 12),
              Expanded(child: Text('Life rhythm', style: context.tx.phead.copyWith(color: t.text))),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                SegControl(
                  options: const <SegOption>[
                    SegOption('7', '7 days'),
                    SegOption('30', '30 days'),
                    SegOption('365', 'This year'),
                  ],
                  value: '$_periodDays',
                  onChanged: (v) => setState(() => _periodDays = int.parse(v)),
                ),
                const SizedBox(height: 14),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: _MetricTile(
                        value: '${stats.streakDays}d',
                        label: 'Active streak',
                        accent: t.accent,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _MetricTile(
                        value: '${stats.completedTasks}',
                        label: 'Tasks done',
                        accent: t.text,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _MetricTile(
                        value: '${focusHours}h',
                        label: 'Deep focus',
                        accent: t.accent,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                SurfaceCard(
                  padding: EdgeInsets.all(t.pad),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text('Weekday rhythm', style: context.tx.body(15, weight: FontWeight.w700, color: t.text)),
                          ),
                          Text(
                            '${schedHours}h scheduled',
                            style: context.tx.body(12, weight: FontWeight.w600, color: t.muted),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        height: 132,
                        child: CustomPaint(
                          painter: _WeekdayChartPainter(
                            weekdays: stats.weekdays,
                            accent: t.accent,
                            soft: t.accentSoft,
                            muted: t.muted,
                            hair: t.hair,
                            editorial: t.id == 'editorial',
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: <Widget>[
                              for (final w in stats.weekdays)
                                Expanded(
                                  child: Padding(
                                    padding: const EdgeInsets.only(top: 112),
                                    child: Text(
                                      w.label,
                                      textAlign: TextAlign.center,
                                      style: context.tx.body(11, weight: FontWeight.w600, color: t.muted),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                SurfaceCard(
                  padding: EdgeInsets.all(t.pad),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text('Priority breakdown', style: context.tx.body(15, weight: FontWeight.w700, color: t.text)),
                          ),
                          Text('${stats.openTasks} open', style: context.tx.body(12, color: t.muted)),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: <Widget>[
                          _PriChip(label: 'High', count: stats.highDone, color: t.hi),
                          const SizedBox(width: 8),
                          _PriChip(label: 'Medium', count: stats.medDone, color: t.md),
                          const SizedBox(width: 8),
                          _PriChip(label: 'Low', count: stats.lowDone, color: t.lo),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                SurfaceCard(
                  padding: EdgeInsets.all(t.pad),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text('Days-since adherence', style: context.tx.body(15, weight: FontWeight.w700, color: t.text)),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(color: t.accentSoft, borderRadius: BorderRadius.circular(t.rPill)),
                            child: Text(
                              '${stats.adherencePct}% on track',
                              style: context.tx.body(11.5, weight: FontWeight.w700, color: t.accent),
                            ),
                          ),
                        ],
                      ),
                      if (stats.yearSpend > 0) ...<Widget>[
                        const SizedBox(height: 6),
                        Text(
                          'Tracked spend: ${stats.monthSpend.toStringAsFixed(0)} this month · ${stats.yearSpend.toStringAsFixed(0)} this year',
                          style: context.tx.body(12.5, color: t.muted),
                        ),
                      ],
                      const SizedBox(height: 10),
                      if (stats.logStats.isEmpty)
                        Text('No trackers logged yet.', style: context.tx.body(13, color: t.muted))
                      else
                        for (var i = 0; i < stats.logStats.length; i++)
                          Container(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            decoration: BoxDecoration(border: i > 0 ? Border(top: BorderSide(color: t.hair)) : null),
                            child: Row(
                              children: <Widget>[
                                CalyxIcon(stats.logStats[i].def.icon, size: 16, color: t.ck(stats.logStats[i].def.k)),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    stats.logStats[i].def.name,
                                    style: context.tx.body(13.5, weight: FontWeight.w600, color: t.text),
                                  ),
                                ),
                                if (stats.logStats[i].yearCost > 0) ...<Widget>[
                                  Text(
                                    stats.logStats[i].yearCost.toStringAsFixed(0),
                                    style: context.tx.body(12, color: t.muted),
                                  ),
                                  const SizedBox(width: 10),
                                ],
                                Text(
                                  stats.logStats[i].onTrack ? 'On track' : 'Due',
                                  style: context.tx.body(
                                    12,
                                    weight: FontWeight.w700,
                                    color: stats.logStats[i].onTrack ? t.accent : t.hi,
                                  ),
                                ),
                              ],
                            ),
                          ),
                    ],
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

class _MetricTile extends StatelessWidget {
  const _MetricTile({required this.value, required this.label, required this.accent});
  final String value;
  final String label;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return SurfaceCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(value, style: context.tx.num(24, weight: FontWeight.w800, color: accent)),
          const SizedBox(height: 2),
          Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tx.body(11.5, color: context.t.muted)),
        ],
      ),
    );
  }
}

class _PriChip extends StatelessWidget {
  const _PriChip({required this.label, required this.count, required this.color});
  final String label;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: CalyxTokens.mixTransparent(color, 14),
          borderRadius: BorderRadius.circular(context.t.rMd),
        ),
        child: Column(
          children: <Widget>[
            Text('$count', style: context.tx.num(18, weight: FontWeight.w800, color: color)),
            Text(label, style: context.tx.body(11, weight: FontWeight.w600, color: color)),
          ],
        ),
      ),
    );
  }
}

class _WeekdayChartPainter extends CustomPainter {
  _WeekdayChartPainter({
    required this.weekdays,
    required this.accent,
    required this.soft,
    required this.muted,
    required this.hair,
    required this.editorial,
  });

  final List<WeekdayRhythm> weekdays;
  final Color accent;
  final Color soft;
  final Color muted;
  final Color hair;
  final bool editorial;

  @override
  void paint(Canvas canvas, Size size) {
    final chartH = size.height - 24;
    final colW = size.width / weekdays.length;
    final maxScore = weekdays.fold<int>(
      1,
      (m, w) => math.max(m, w.completedTasks * 20 + w.focusMinutes),
    );

    final basePaint = Paint()
      ..color = hair
      ..strokeWidth = 1;
    canvas.drawLine(Offset(0, chartH), Offset(size.width, chartH), basePaint);

    final barPaint = Paint()..color = accent;
    final bgPaint = Paint()..color = soft;

    for (var i = 0; i < weekdays.length; i++) {
      final w = weekdays[i];
      final score = w.completedTasks * 20 + w.focusMinutes;
      final ratio = score / maxScore;
      final barW = math.min(20.0, colW * 0.45);
      final left = i * colW + (colW - barW) / 2;
      final r = editorial ? const Radius.circular(2) : const Radius.circular(6);

      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(left, 4, barW, chartH - 4), r),
        bgPaint,
      );
      if (score > 0) {
        final h = math.max(8.0, (chartH - 4) * ratio);
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(left, chartH - h, barW, h), r),
          barPaint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _WeekdayChartPainter old) =>
      old.weekdays != weekdays || old.accent != accent || old.editorial != editorial;
}
