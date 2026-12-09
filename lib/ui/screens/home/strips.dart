import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/widgets.dart';
import '../screen_exports.dart';
import '../track/since_grid.dart';

/// `.hs` + `.mini` — the top five days-since logs by due ratio, with the
/// quick "log now" plus button and the horizontal scroll strip.
class DaysSinceStrip extends ConsumerWidget {
  const DaysSinceStrip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logs = ref.watch(logsWithStatsProvider);
    final sorted = logs.toList()..sort((a, b) => b.stats.ratio.compareTo(a.stats.ratio));
    final top = sorted.take(5).toList();
    if (top.isEmpty) return const SurfaceCard(child: EmptyBox(icon: 'track', message: 'No logs yet.'));
    final actions = ref.read(appActionsProvider);
    return SizedBox(
      height: 148,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(0, 2, 0, 6),
        clipBehavior: Clip.none,
        itemCount: top.length + 1,
        separatorBuilder: (context, _) => const SizedBox(width: 12),
        itemBuilder: (context, i) {
          if (i == top.length) {
            return DashedAddCard(width: 148, height: 140, onTap: () => actions.compose());
          }
          return MiniLogCard(
            entry: top[i],
            onOpen: () => actions.openLog(top[i].def.id),
            onLogNow: () => actions.logNow(top[i].def.id),
          );
        },
      ),
    );
  }
}

/// `.mini` — a 148 px days-since card.
class MiniLogCard extends StatelessWidget {
  const MiniLogCard({super.key, required this.entry, required this.onOpen, required this.onLogNow});

  final LogWithStats entry;
  final VoidCallback onOpen;
  final VoidCallback onLogNow;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final st = entry.stats;
    final l = entry.def;
    final color = t.ck(l.k);
    final due = st.ratio >= 1;
    final label = due
        ? (st.since == l.target ? 'Due today' : '${st.since - l.target}d overdue')
        : 'due in ${l.target - st.since}d';
    return SizedBox(
      width: 148,
      child: Stack(
        children: <Widget>[
          SurfaceCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    CalyxIcon(l.icon, size: 16, color: color),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(l.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tx.miniTop.copyWith(color: t.text)),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text.rich(
                  TextSpan(
                    text: '${st.since}',
                    children: <InlineSpan>[
                      TextSpan(text: ' d', style: context.tx.body(14, weight: FontWeight.w700, color: t.muted)),
                    ],
                  ),
                  style: context.tx.miniNum.copyWith(color: t.text),
                ),
                const Spacer(),
                ClipRRect(
                  borderRadius: BorderRadius.circular(t.rPill),
                  child: SizedBox(
                    height: 5,
                    child: LayoutBuilder(
                      builder: (context, c) {
                        final pct = (st.ratio * 100).clamp(4.0, 100.0);
                        return Row(
                          children: <Widget>[
                            Container(width: c.maxWidth * pct / 100, color: due ? t.hi : color),
                            Expanded(child: Container(color: t.surface2)),
                          ],
                        );
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tx.miniSmall),
              ],
            ),
          ),
          Positioned.fill(child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: onOpen)),
          Positioned(
            top: 10,
            right: 10,
            child: GestureDetector(
              onTap: onLogNow,
              child: Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(color: t.accentSoft, shape: BoxShape.circle),
                child: Center(child: CalyxIcon('plus', size: 16, color: t.accent)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Home "Counting down" strip: the next four `.cdm` cards with a live day
/// count.
class CountdownStrip extends ConsumerWidget {
  const CountdownStrip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final cds = ref.watch(allCountdownsProvider).where((c) => c.date.compareTo(today) >= 0).toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    final next = cds.take(4).toList();
    if (next.isEmpty) return const SizedBox.shrink();
    final actions = ref.read(appActionsProvider);
    return SizedBox(
      height: 132,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(0, 2, 0, 6),
        clipBehavior: Clip.none,
        itemCount: next.length + 1,
        separatorBuilder: (context, _) => const SizedBox(width: 12),
        itemBuilder: (context, i) {
          if (i == next.length) {
            return DashedAddCard(
              width: 132,
              height: 124,
              label: 'New countdown',
              onTap: ref.read(appActionsProvider).newCountdown,
            );
          }
          return CdmCard(
            c: next[i],
            days: diffD(today, next[i].date),
            onTap: () {
              final id = next[i].id;
              if (id.startsWith(birthdayCountdownPrefix)) {
                actions.openItem(id.substring(birthdayCountdownPrefix.length), date: next[i].date);
              } else {
                actions.openCountdown(id);
              }
            },
          );
        },
      ),
    );
  }
}

/// `.cdm` — a 132 px countdown card (`.e`, `.b`, `small`).
class CdmCard extends StatelessWidget {
  const CdmCard({super.key, required this.c, required this.days, required this.onTap});

  final Countdown c;
  final int days;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final isToday = days == 0;
    final sub = isToday ? c.title : (days == 1 ? 'day to ${c.title}' : 'days to ${c.title}');
    return GestureDetector(
      onTap: onTap,
      child: SurfaceCard(
        padding: const EdgeInsets.all(14),
        color: isToday ? t.accentSoft : null,
        child: SizedBox(
          width: 132 - 28,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(c.emoji, style: context.tx.cdmEmoji),
              const SizedBox(height: 4),
              Text(
                isToday ? 'Today!' : '$days',
                style: isToday
                    ? context.tx.body(18, weight: FontWeight.w800, color: t.accent)
                    : context.tx.cdmBig.copyWith(color: t.text),
              ),
              Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.tx.cdmSmall),
            ],
          ),
        ),
      ),
    );
  }
}
