import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/widgets.dart';
import '../screen_exports.dart';

/// `.cdc` list — the first future countdown is the big hero card with live
/// days-hours-minutes-seconds; the rest show whole days.
class UntilList extends ConsumerWidget {
  const UntilList({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final actions = ref.read(appActionsProvider);
    final today = ref.watch(todayProvider);
    final now = ref.watch(clockTickProvider).value ?? ref.watch(clockProvider).now();
    final list = ref.watch(allCountdownsProvider).toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    if (list.isEmpty) {
      return SurfaceCard(
        child: EmptyBox(
          icon: 'hourglass',
          message: 'Count down to anything that matters. Tap New countdown.',
          footer: AddButton(label: 'New countdown', icon: 'plus', onTap: actions.newCountdown),
        ),
      );
    }
    String? firstFuture;
    for (final c in list) {
      if (c.date.compareTo(today) >= 0) {
        firstFuture = c.id;
        break;
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (var i = 0; i < list.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Staggered(
              key: ValueKey<String>('cd-${list[i].id}-$i'),
              index: i + 2,
              child: CountdownCard(
                c: list[i],
                today: today,
                now: now,
                big: list[i].id == firstFuture,
                onTap: () {
                  final id = list[i].id;
                  if (id.startsWith(birthdayCountdownPrefix)) {
                    actions.openItem(id.substring(birthdayCountdownPrefix.length), date: list[i].date);
                  } else {
                    actions.openCountdown(id);
                  }
                },
              ),
            ),
          ),
      ],
    );
  }
}

class CountdownCard extends StatelessWidget {
  const CountdownCard({
    super.key,
    required this.c,
    required this.today,
    required this.now,
    required this.big,
    required this.onTap,
  });

  final Countdown c;
  final String today;
  final DateTime now;
  final bool big;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final gone = countdownProgress(c.created, c.date, today);
    final days = diffD(today, c.date);
    final p = cdParts(c, now);
    final fg = big ? t.heroInk : t.text;
    final muted = big ? t.heroMuted : t.muted;
    final emojiBg = big ? (t.id == 'calm' || t.id == 'focus' ? t.accentSoft : const Color(0x29FFFFFF)) : t.accentSoft;
    return GestureDetector(
      onTap: onTap,
      child: SurfaceCard(
        color: big ? t.heroBg : null,
        padding: EdgeInsets.all(t.pad),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(color: emojiBg, borderRadius: BorderRadius.circular(t.rMd)),
                  alignment: Alignment.center,
                  child: Text(c.emoji, style: const TextStyle(fontSize: 28, height: 1)),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(c.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tx.cdcTitle.copyWith(color: fg)),
                      const SizedBox(height: 2),
                      Text(longDate(c.date), style: context.tx.cdcSmall.copyWith(color: muted)),
                      const SizedBox(height: 4),
                      Text.rich(_value(context, p, days, fg, muted)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(t.rPill),
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(end: gone),
                duration: const Duration(milliseconds: 900),
                curve: Curves.easeOutCubic,
                builder: (context, v, _) => SizedBox(
                  height: 6,
                  child: LayoutBuilder(
                    builder: (context, cons) => Stack(
                      children: <Widget>[
                        Container(color: big ? t.heroTrack : t.surface2),
                        Container(width: cons.maxWidth * v, color: big ? t.heroRing : t.accent),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  TextSpan _value(BuildContext context, CdParts p, int days, Color fg, Color muted) {
    if (big) {
      return TextSpan(text: '${p.d}d ${pad2(p.h)}:${pad2(p.m)}:${pad2(p.s)}', style: context.tx.cdcValue.copyWith(color: fg));
    }
    final unit = context.tx.cdcEm.copyWith(color: muted);
    if (days < 0) {
      return TextSpan(
        text: '${-days}',
        style: context.tx.cdcValue.copyWith(color: fg),
        children: <InlineSpan>[TextSpan(text: ' days ago', style: unit)],
      );
    }
    return TextSpan(
      text: '$days',
      style: context.tx.cdcValue.copyWith(color: fg),
      children: <InlineSpan>[TextSpan(text: days == 1 ? ' day' : ' days', style: unit)],
    );
  }
}
