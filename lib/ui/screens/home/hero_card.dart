import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../screen_exports.dart';

/// Hero card: "Happening now" / "Up next" built from `curNext()`, with the
/// 118 px ring and the live time-left readout. Only this widget (plus the
/// countdown cards and the free-time glance) listens to the 1 Hz tick.

class HeroCard extends ConsumerWidget {
  const HeroCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = itemsOrEmpty(ref.watch(itemsProvider));
    final prefs = ref.watch(prefsProvider).value;
    final hour = prefs?.hour ?? '24h';
    final now = ref.watch(clockTickProvider).value ?? ref.watch(clockProvider).now();
    final k = ymd(now);
    final nm = nowMin(now);
    final which = curNext(items, now);
    final t = context.t;

    void openItem(Item it) {
      ref.read(navProvider.notifier).openSheet(SheetRoute(kind: SheetKind.item, id: it.id, date: k));
    }

    Widget card(Widget content) => SurfaceCard(
          color: t.heroBg,
          borderColor: t.line,
          padding: EdgeInsets.all(t.pad),
          child: content,
        );

    if (which.cur != null) {
      final e = which.cur!;
      final s = minOf(e.start!).toDouble();
      final en = minOf(endOf(e)).toDouble();
      final left = (en - nm) * 60;
      final next = which.next;
      return GestureDetector(
        onTap: () => openItem(e),
        child: card(
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    _LiveLabel(label: 'Happening now'),
                    const SizedBox(height: 6),
                    Text(e.title, style: context.tx.heroTitle.copyWith(color: t.heroInk)),
                    const SizedBox(height: 6),
                    Text(
                      '${fmtT(e.start, hour: hour)} – ${fmtT(endOf(e), hour: hour)}${e.loc != null && e.loc!.isNotEmpty ? ' · ${e.loc}' : ''}',
                      style: context.tx.heroLine,
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.only(top: 10),
                      decoration: BoxDecoration(
                        border: Border(top: BorderSide(color: t.heroTrack)),
                      ),
                      child: Text.rich(
                        TextSpan(
                          text: 'Next: ',
                          children: <InlineSpan>[
                            TextSpan(text: next?.title ?? '', style: TextStyle(color: t.heroInk, fontWeight: FontWeight.w400)),
                            if (next != null) TextSpan(text: ' at ${fmtT(next.start, hour: hour)}'),
                          ],
                        ),
                        style: context.tx.heroNext,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              HeroRing(fraction: left / 60 / (en - s), main: fmtLeft(left), small: 'left'),
            ],
          ),
        ),
      );
    }
    if (which.next != null) {
      final e = which.next!;
      final s = minOf(e.start!).toDouble();
      final until = s - nm;
      return GestureDetector(
        onTap: () => openItem(e),
        child: card(
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    _LiveLabel(label: 'Up next'),
                    const SizedBox(height: 6),
                    Text(e.title, style: context.tx.heroTitle.copyWith(color: t.heroInk)),
                    const SizedBox(height: 6),
                    Text(
                      '${fmtT(e.start, hour: hour)} – ${fmtT(endOf(e), hour: hour)}${e.loc != null && e.loc!.isNotEmpty ? ' · ${e.loc}' : ''}',
                      style: context.tx.heroLine,
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.only(top: 10),
                      decoration: BoxDecoration(border: Border(top: BorderSide(color: t.heroTrack))),
                      child: Text.rich(
                        TextSpan(
                          text: 'Starts ',
                          children: <InlineSpan>[
                            TextSpan(
                              text: relIn(until),
                              style: TextStyle(color: t.heroInk, fontWeight: FontWeight.w400),
                            ),
                          ],
                        ),
                        style: context.tx.heroNext,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              HeroRing(fraction: until / 180, main: fmtLeft(until * 60), small: 'to start'),
            ],
          ),
        ),
      );
    }
    return card(
      Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text('Today', style: context.tx.heroLabel),
                const SizedBox(height: 6),
                Text("You're all clear", style: context.tx.heroTitle.copyWith(color: t.heroInk)),
                const SizedBox(height: 6),
                Text('Nothing left on the calendar. Enjoy the evening.', style: context.tx.heroLine),
              ],
            ),
          ),
          const SizedBox(width: 14),
          HeroRing(
            fraction: 0,
            main: '',
            small: '',
            center: CalyxIcon('check', size: 34, color: t.heroRing),
          ),
        ],
      ),
    );
  }
}

class _LiveLabel extends StatelessWidget {
  const _LiveLabel({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Row(
      children: <Widget>[
        _PulseDot(color: t.heroRing),
        const SizedBox(width: 8),
        Text(label, style: context.tx.heroLabel),
      ],
    );
  }
}

class _PulseDot extends StatefulWidget {
  const _PulseDot({required this.color});
  final Color color;

  @override
  State<_PulseDot> createState() => _PulseDotState();
}

class _PulseDotState extends State<_PulseDot> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        // @keyframes pulse { 50% { transform: scale(1.7); opacity: .35 } }
        final v = _c.value;
        return Opacity(
          opacity: 1 - .65 * v,
          child: Transform.scale(scale: 1 + .7 * v, child: Container(width: 8, height: 8, decoration: BoxDecoration(color: widget.color, shape: BoxShape.circle))),
        );
      },
    );
  }
}
