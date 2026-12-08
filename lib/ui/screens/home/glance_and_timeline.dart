import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../screen_exports.dart';

/// `.glance` — "Today at a glance" strip with the event blocks, the now
/// marker, the hour ticks and the three stats.

class GlanceCard extends ConsumerWidget {
  const GlanceCard({super.key, required this.staggerIndex});

  final int staggerIndex;

  static const int s0 = 7 * 60;
  static const int span = 16 * 60;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.t;
    final items = itemsOrEmpty(ref.watch(itemsProvider));
    final prefs = ref.watch(prefsProvider).value;
    final hour = prefs?.hour ?? '24h';
    final now = ref.watch(clockTickProvider).value ?? ref.watch(clockProvider).now();
    final k = ymd(now);
    final nm = nowMin(now);
    final day = itemsOn(items, k);
    final evs = day.where((i) => i.type == ItemType.event).toList();
    final tasks = items.where((i) => i.type == ItemType.task && i.date == k).toList();
    final free = freeLeft(items, now);
    final nowPct = ((nm - s0) / span * 100).clamp(0.0, 100.0);

    return SurfaceCard(
      padding: EdgeInsets.all(t.pad),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SecHeader(
            title: 'Today at a glance',
            action: 'Calendar',
            glance: true,
            onAction: () => ref.read(navProvider.notifier).go(Tab.cal),
          ),
          LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              return SizedBox(
                height: 46,
                child: Stack(
                  children: <Widget>[
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: t.surface2,
                          borderRadius: BorderRadius.circular(t.rSm),
                        ),
                      ),
                    ),
                    for (final e in evs.where((e) => e.start != null))
                      ..._block(context, e, nm, width),
                    Positioned(
                      left: nowPct / 100 * width - 1.5,
                      top: -5,
                      bottom: -5,
                      width: 3,
                      child: IgnorePointer(
                        child: CustomPaint(painter: _NowMarkerPainter(color: t.text)),
                      ),
                    ),
                  ],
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
                        left: (h * 60 - s0) / span * width,
                        top: 0,
                        child: FractionalTranslation(
                          translation: const Offset(-.5, 0),
                          child: Text(
                            hour == '24h' ? '$h' : '${h % 12 == 0 ? 12 : h % 12}${h >= 12 ? 'p' : 'a'}',
                            style: context.tx.hours,
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.only(top: 14),
            decoration: BoxDecoration(border: Border(top: BorderSide(color: t.hair))),
            child: Row(
              children: <Widget>[
                _stat(context, '${evs.length}', 'events'),
                _divider(context),
                _stat(context, '${tasks.where((x) => x.done).length}/${tasks.length}', 'tasks done'),
                _divider(context),
                _stat(context, dur(free), 'free today'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _block(BuildContext context, Item e, double nm, double width) {
    final t = context.t;
    final s = (minOf(e.start!) < s0 ? s0 : minOf(e.start!)).toDouble();
    final en = (minOf(endOf(e)) > s0 + span ? s0 + span : minOf(endOf(e))).toDouble();
    if (en <= s) return const <Widget>[];
    final color = colOf(e, t.ck, t.hi, t.md, t.lo);
    final radius = (t.rSm - 3).clamp(0.0, 999.0);
    return <Widget>[
      Positioned(
        left: (s - s0) / span * width,
        width: (en - s) / span * width < 4 ? 4 : (en - s) / span * width,
        top: 5,
        bottom: 5,
        child: Opacity(
          opacity: en <= nm ? .38 : 1,
          child: DecoratedBox(
            decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(radius)),
          ),
        ),
      ),
    ];
  }

  Widget _stat(BuildContext context, String value, String label, {bool first = false}) {
    final t = context.t;
    return Expanded(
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
    );
  }

  Widget _divider(BuildContext context) => const SizedBox.shrink();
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
    if (rows.isEmpty) {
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
                isLast: i == rows.length - 1,
                onTap: () => nav.openSheet(SheetRoute(kind: SheetKind.item, id: rows[i].id, date: k)),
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
    final due = items
        .where((i) => i.type == ItemType.task && (i.date == k || (!i.done && i.date != null && i.date!.compareTo(k) < 0)))
        .toList()
      ..sort((a, b) => (a.date ?? k).compareTo(b.date ?? k));
    if (due.isEmpty) {
      return const SurfaceCard(child: EmptyBox(icon: 'tasks', message: 'No tasks due. Nice.'));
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
              onTap: () => nav.openSheet(SheetRoute(kind: SheetKind.item, id: due[i].id, date: k)),
              onToggle: () => ref.read(itemsRepoProvider).setDone(due[i].id, !due[i].done),
            ),
        ],
      ),
    );
  }
}

/// Re-export so home_screen composes with the stagger wrapper imported once.
typedef HomeStagger = Staggered;
const List<int> kHomeStagger = <int>[0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11];
