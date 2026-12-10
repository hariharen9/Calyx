import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/widgets.dart';
import '../screen_exports.dart';

/// `.lgrid` — one card per log with the count-up day number, the average gap,
/// the 44 px progress ring and the "Due today" state, plus the final dashed
/// add card that opens the composer in log mode.
class SinceGrid extends ConsumerWidget {
  const SinceGrid({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final actions = ref.read(appActionsProvider);
    final logs = ref.watch(logsWithStatsProvider).toList()..sort((a, b) => b.stats.ratio.compareTo(a.stats.ratio));
    if (logs.isEmpty) {
      return SurfaceCard(
        child: EmptyBox(
          icon: 'track',
          message: 'Track anything you repeat, like haircuts or oil changes. Tap New log to start.',
          footer: AddButton(label: 'New log', icon: 'plus', onTap: actions.newLog),
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final avail = constraints.maxWidth.isFinite ? constraints.maxWidth : (MediaQuery.sizeOf(context).width - 32);
        final cols = avail >= 840 ? 4 : (avail >= 600 ? 3 : 2);
        final width = (avail - 12 * (cols - 1)) / cols;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: <Widget>[
            for (var i = 0; i < logs.length; i++)
              Staggered(
                key: ValueKey<String>('log-${logs[i].def.id}-$i'),
                index: i + 2,
                child: SizedBox(width: width, child: LogCard(entry: logs[i])),
              ),
            DashedAddCard(width: width, height: 176, onTap: actions.newLog),
          ],
        );
      },
    );
  }
}

/// `.lcard` — a single log card.
class LogCard extends ConsumerWidget {
  const LogCard({super.key, required this.entry});

  final LogWithStats entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.t;
    final l = entry.def;
    final st = entry.stats;
    final actions = ref.read(appActionsProvider);
    final color = t.ck(l.k);
    final due = st.ratio >= 1;
    final fg = due ? t.onAccent : t.text;
    return Stack(
      children: <Widget>[
        SurfaceCard(
          color: due ? t.accent : null,
          borderColor: due ? t.accent : null,
          padding: EdgeInsets.all(t.pad),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 176),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    CalyxIcon(l.icon, size: 18, color: due ? t.onAccent : color),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(l.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tx.lcardTop.copyWith(color: fg)),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                CountUp(value: st.since, style: context.tx.lcardNum.copyWith(color: fg)),
                const SizedBox(height: 4),
                Text(
                  'days since',
                  style: context.tx.lcardLabel.copyWith(color: due ? t.onAccent.withValues(alpha: .85) : t.muted),
                ),
                const SizedBox(height: 12),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        'avg ${st.avg}d',
                        style: context.tx.lcardFoot.copyWith(color: due ? t.onAccent.withValues(alpha: .85) : t.muted),
                      ),
                    ),
                    GestureDetector(
                      onTap: () => actions.logNow(l.id),
                      child: MiniRing(
                        ratio: st.ratio,
                        track: due ? t.lcardDueTrack : t.hair,
                        progress: due ? t.onAccent : color,
                        child: CalyxIcon('plus', size: 16, color: due ? t.onAccent : color),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        Positioned.fill(
          child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => actions.openLog(l.id)),
        ),
      ],
    );
  }
}

/// The dashed "add" card at the end of the since grid.
class DashedAddCard extends StatelessWidget {
  const DashedAddCard({super.key, required this.width, required this.onTap, this.height = 148, this.label = 'New log'});

  final double width;
  final double height;
  final VoidCallback onTap;
  final String label;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return GestureDetector(
      onTap: onTap,
      child: CustomPaint(
        painter: DashedBorderPainter(color: t.muted.withValues(alpha: .45), radius: t.rLg),
        child: SizedBox(
          width: width,
          height: height,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              CalyxIcon('plus', size: 26, color: t.muted),
              const SizedBox(height: 8),
              Text(label, style: context.tx.body(13.5, weight: FontWeight.w700, color: t.muted)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Dashed rounded outline for the add cards.
class DashedBorderPainter extends CustomPainter {
  DashedBorderPainter({required this.color, required this.radius});
  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius));
    final path = Path()..addRRect(rrect);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    for (final metric in path.computeMetrics()) {
      var d = 0.0;
      while (d < metric.length) {
        canvas.drawPath(metric.extractPath(d, d + 6), paint);
        d += 11;
      }
    }
  }

  @override
  bool shouldRepaint(DashedBorderPainter old) => old.color != color || old.radius != radius;
}
