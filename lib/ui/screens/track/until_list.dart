import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../screen_exports.dart';

enum _CdFilter { all, upcoming, birthdays, past }

/// Completely redesigned Countdowns ("Days until") view: filter pills,
/// 4-tile live hero countdown, rich upcoming cards with weeks/months breakdown,
/// past section, and quick-create CTA.
class UntilList extends ConsumerStatefulWidget {
  const UntilList({super.key});

  @override
  ConsumerState<UntilList> createState() => _UntilListState();
}

class _UntilListState extends ConsumerState<UntilList> {
  _CdFilter _filter = _CdFilter.all;

  bool _isBirthday(Countdown c) =>
      c.id.startsWith(birthdayCountdownPrefix) || c.emoji == '🎂';

  @override
  Widget build(BuildContext context) {
    final actions = ref.read(appActionsProvider);
    final today = ref.watch(todayProvider);
    final now = ref.watch(clockTickProvider).value ?? ref.watch(clockProvider).now();
    final all = ref.watch(allCountdownsProvider).toList()
      ..sort((a, b) => a.date.compareTo(b.date));

    if (all.isEmpty) {
      return SurfaceCard(
        child: EmptyBox(
          icon: 'hourglass',
          message: 'Count down to trips, milestones, and birthdays. Tap New countdown.',
          footer: AddButton(label: 'New countdown', icon: 'plus', onTap: actions.newCountdown),
        ),
      );
    }

    final upcomingAll = all.where((c) => c.date.compareTo(today) >= 0).toList();
    final pastAll = all.where((c) => c.date.compareTo(today) < 0).toList().reversed.toList();
    final birthdaysAll = all.where(_isBirthday).toList();

    final filtered = switch (_filter) {
      _CdFilter.all => all,
      _CdFilter.upcoming => upcomingAll,
      _CdFilter.birthdays => birthdaysAll,
      _CdFilter.past => pastAll,
    };

    final upcoming = filtered.where((c) => c.date.compareTo(today) >= 0).toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    final past = filtered.where((c) => c.date.compareTo(today) < 0).toList()
      ..sort((a, b) => b.date.compareTo(a.date));

    final hero = upcoming.isNotEmpty ? upcoming.first : null;
    final restUpcoming = upcoming.length > 1 ? upcoming.sublist(1) : const <Countdown>[];

    void openCard(Countdown c) {
      if (c.id.startsWith(birthdayCountdownPrefix)) {
        actions.openItem(c.id.substring(birthdayCountdownPrefix.length), date: c.date);
      } else {
        actions.openCountdown(c.id);
      }
    }

    final chipCounts = <_CdFilter, (String, int)>{
      _CdFilter.all: ('All', all.length),
      _CdFilter.upcoming: ('Upcoming', upcomingAll.length),
      _CdFilter.birthdays: ('Birthdays', birthdaysAll.length),
      if (pastAll.isNotEmpty) _CdFilter.past: ('Past', pastAll.length),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.only(bottom: 14),
          child: Row(
            children: <Widget>[
              for (final entry in chipCounts.entries) ...<Widget>[
                if (entry.key != _CdFilter.all) const SizedBox(width: 8),
                CalyxChip(
                  label: '${entry.value.$1} (${entry.value.$2})',
                  selected: _filter == entry.key,
                  onTap: () {
                    actions.buzz(Haptics.tapSmall);
                    setState(() => _filter = entry.key);
                  },
                ),
              ],
            ],
          ),
        ),
        if (filtered.isEmpty)
          SurfaceCard(
            child: EmptyBox(
              icon: 'hourglass',
              message: 'Nothing in this category yet.',
              footer: AddButton(label: 'New countdown', icon: 'plus', onTap: actions.newCountdown),
            ),
          )
        else ...<Widget>[
          if (hero != null) ...<Widget>[
            const SectionHead('Next up', margin: EdgeInsets.fromLTRB(4, 0, 4, 8)),
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Staggered(
                key: ValueKey<String>('cd-hero-${hero.id}'),
                index: 2,
                child: CountdownCard(
                  c: hero,
                  today: today,
                  now: now,
                  big: true,
                  isBirthday: _isBirthday(hero),
                  onTap: () => openCard(hero),
                ),
              ),
            ),
          ],
          if (restUpcoming.isNotEmpty) ...<Widget>[
            const SectionHead('Coming up', margin: EdgeInsets.fromLTRB(4, 2, 4, 8)),
            for (var i = 0; i < restUpcoming.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Staggered(
                  key: ValueKey<String>('cd-${restUpcoming[i].id}-$i'),
                  index: i + 3,
                  child: CountdownCard(
                    c: restUpcoming[i],
                    today: today,
                    now: now,
                    big: false,
                    isBirthday: _isBirthday(restUpcoming[i]),
                    onTap: () => openCard(restUpcoming[i]),
                  ),
                ),
              ),
          ],
          if (past.isNotEmpty) ...<Widget>[
            const SectionHead('Past', margin: EdgeInsets.fromLTRB(4, 8, 4, 8)),
            for (var i = 0; i < past.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Opacity(
                  opacity: 0.65,
                  child: CountdownCard(
                    c: past[i],
                    today: today,
                    now: now,
                    big: false,
                    isBirthday: _isBirthday(past[i]),
                    onTap: () => openCard(past[i]),
                  ),
                ),
              ),
          ],
        ],
        const SizedBox(height: 4),
        GhostButton(
          label: 'New countdown',
          leadingIcon: 'plus',
          onTap: actions.newCountdown,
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
    this.isBirthday = false,
  });

  final Countdown c;
  final String today;
  final DateTime now;
  final bool big;
  final VoidCallback onTap;
  final bool isBirthday;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final gone = countdownProgress(c.created, c.date, today);
    final days = diffD(today, c.date);
    final p = cdParts(c, now);
    final fg = big ? t.heroInk : t.text;
    final muted = big ? t.heroMuted : t.muted;
    final emojiBg = big ? (t.id == 'calm' || t.id == 'focus' ? t.accentSoft : const Color(0x29FFFFFF)) : t.accentSoft;
    final pct = (gone * 100).round().clamp(0, 100);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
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
                  width: big ? 52 : 46,
                  height: big ? 52 : 46,
                  decoration: BoxDecoration(color: emojiBg, borderRadius: BorderRadius.circular(t.rMd)),
                  alignment: Alignment.center,
                  child: Text(c.emoji, style: TextStyle(fontSize: big ? 26 : 22, height: 1)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Flexible(
                            child: Text(
                              c.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.tx.cdcTitle.copyWith(color: fg),
                            ),
                          ),
                          if (isBirthday) ...<Widget>[
                            const SizedBox(width: 6),
                            _TagPill(
                              label: 'Birthday',
                              bg: big ? t.heroTrack : t.accentSoft,
                              fg: big ? fg : t.accent,
                            ),
                          ],
                          if (days == 0) ...<Widget>[
                            const SizedBox(width: 6),
                            _TagPill(
                              label: 'Today!',
                              bg: big ? t.heroRing : t.accent,
                              fg: t.onAccent,
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(longDate(c.date), style: context.tx.cdcSmall.copyWith(color: muted)),
                    ],
                  ),
                ),
                if (!big) ...<Widget>[
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        days == 0 ? 'Today' : (days < 0 ? '${-days}d' : '${days}d'),
                        style: context.tx.num(
                          22,
                          weight: FontWeight.w800,
                          color: days == 0 ? t.accent : fg,
                        ),
                      ),
                      Text(
                        _breakdown(days),
                        style: context.tx.body(11, weight: FontWeight.w600, color: muted),
                      ),
                    ],
                  ),
                ],
              ],
            ),
            if (big) ...<Widget>[
              const SizedBox(height: 16),
              Row(
                children: <Widget>[
                  Expanded(child: _TimeTile(value: '${p.d}', label: 'DAYS', fg: fg, muted: muted, bg: t.heroTrack, r: t.rMd)),
                  const SizedBox(width: 8),
                  Expanded(child: _TimeTile(value: pad2(p.h), label: 'HRS', fg: fg, muted: muted, bg: t.heroTrack, r: t.rMd)),
                  const SizedBox(width: 8),
                  Expanded(child: _TimeTile(value: pad2(p.m), label: 'MIN', fg: fg, muted: muted, bg: t.heroTrack, r: t.rMd)),
                  const SizedBox(width: 8),
                  Expanded(child: _TimeTile(value: pad2(p.s), label: 'SEC', fg: fg, muted: muted, bg: t.heroTrack, r: t.rMd)),
                ],
              ),
            ],
            const SizedBox(height: 12),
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
            if (big) ...<Widget>[
              const SizedBox(height: 8),
              Row(
                children: <Widget>[
                  Text('$pct% elapsed', style: context.tx.body(11.5, weight: FontWeight.w600, color: muted)),
                  const Spacer(),
                  Text(_breakdown(days), style: context.tx.body(11.5, weight: FontWeight.w600, color: muted)),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _breakdown(int days) {
    if (days == 0) return 'Today';
    if (days < 0) {
      final ad = -days;
      return ad == 1 ? '1 day ago' : '$ad days ago';
    }
    if (days < 7) return days == 1 ? '1 day left' : '$days days left';
    final weeks = days ~/ 7;
    final rem = days % 7;
    return rem == 0 ? '${weeks}w left' : '${weeks}w ${rem}d';
  }
}

class _TimeTile extends StatelessWidget {
  const _TimeTile({
    required this.value,
    required this.label,
    required this.fg,
    required this.muted,
    required this.bg,
    required this.r,
  });

  final String value;
  final String label;
  final Color fg;
  final Color muted;
  final Color bg;
  final double r;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(r),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(value, style: context.tx.num(22, weight: FontWeight.w800, color: fg)),
          const SizedBox(height: 2),
          Text(label, style: context.tx.body(10, weight: FontWeight.w700, color: muted)),
        ],
      ),
    );
  }
}

class _TagPill extends StatelessWidget {
  const _TagPill({required this.label, required this.bg, required this.fg});
  final String label;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(context.t.rPill)),
      child: Text(label, style: context.tx.body(10.5, weight: FontWeight.w700, color: fg)),
    );
  }
}
