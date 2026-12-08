import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../screen_exports.dart';

/// The log page (`.page`): hero stat, next-due bar, metrics, gap history,
/// occurrence history and the two footer buttons.

class LogPage extends ConsumerWidget {
  const LogPage({super.key, required this.logId});

  final String logId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.t;
    final actions = ref.read(appActionsProvider);
    final today = ref.watch(todayProvider);
    final entry = ref.watch(logsWithStatsProvider).where((l) => l.def.id == logId).firstOrNull;
    final nav = ref.read(navProvider.notifier);
    if (entry == null) return const SizedBox.shrink();
    final l = entry.def;
    final st = entry.stats;
    final over = st.since > l.target;
    final left = l.target - st.since;
    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Row(
            children: <Widget>[
              IconBtn(icon: 'chevL', label: 'Back', onTap: nav.closePage),
              const SizedBox(width: 12),
              Expanded(
                child: Row(
                  children: <Widget>[
                    CalyxIcon(l.icon, size: 26, color: t.ck(l.k)),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(l.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tx.phead.copyWith(color: t.text)),
                    ),
                  ],
                ),
              ),
              IconBtn(icon: 'more', label: 'More', onTap: () => actions.openLogMenu(l.id)),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(0, 10, 0, 4),
                  child: Column(
                    children: <Widget>[
                      Text('${st.since}', style: context.tx.bigNum.copyWith(color: t.text), textAlign: TextAlign.center),
                      const SizedBox(height: 6),
                      Text(
                        '${st.since == 1 ? 'day' : 'days'} since last ${l.name.toLowerCase()}',
                        style: context.tx.bigLabel,
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: SurfaceCard(
                    padding: EdgeInsets.all(t.pad),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                left > 0
                                    ? 'Next due in $left ${left == 1 ? 'day' : 'days'}'
                                    : left == 0
                                        ? 'Due today'
                                        : 'Overdue by ${-left} ${-left == 1 ? 'day' : 'days'}',
                                style: context.tx.nextRow.copyWith(color: t.text),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Text(dayLabel(st.next, today: today, short: true), style: context.tx.nextRow.copyWith(color: t.muted)),
                          ],
                        ),
                        const SizedBox(height: 10),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(t.rPill),
                          child: SizedBox(
                            height: 8,
                            child: LayoutBuilder(
                              builder: (context, cons) => Stack(
                                children: <Widget>[
                                  Container(color: t.surface2),
                                  Container(
                                    width: cons.maxWidth * (st.ratio * 100).clamp(3.0, 100.0) / 100,
                                    color: over ? t.hi : t.accent,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SectionHead('Metrics and cycle', margin: EdgeInsets.fromLTRB(6, 4, 6, 8)),
                SurfaceCard(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  child: Column(
                    children: <Widget>[
                      _Mrow(label: 'Last occurred', value: st.last ?? 'Never', number: true),
                      _Mrow(label: 'Average gap', value: '${st.avg} days'),
                      _TargetRow(logId: l.id, target: l.target),
                      _Mrow(label: 'Next due', value: st.next, number: true),
                      _Mrow(label: 'Count 30 / 90 days / all', value: '${st.c30} / ${st.c90} / ${st.all}', number: true),
                      if (st.spent > 0) _Mrow(label: 'Total spent', value: st.spent.toStringAsFixed(2), number: true),
                    ],
                  ),
                ),
                const SectionHead('Gap history'),
                SurfaceCard(child: _Chart(target: l.target, since: st.since, gaps: st.gaps)),
                SectionHead('History · ${st.entries.length}'),
                SurfaceCard(
                  child: st.entries.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.all(18),
                          child: Text('No entries yet', style: context.tx.empty, textAlign: TextAlign.center),
                        )
                      : Column(
                          children: <Widget>[
                            for (var i = 0; i < st.entries.length; i++)
                              _HistoryRow(
                                date: st.entries[i].d,
                                note: st.entries[i].note,
                                cost: st.entries[i].cost,
                                showTop: i > 0,
                                onTap: () => actions.menuForEntry(l.id, st.entries[i].id),
                              ),
                          ],
                        ),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
          child: Row(
            children: <Widget>[
              Expanded(child: CalyxButton(label: 'Log it now', icon: 'check', onTap: () => actions.logNow(l.id))),
              const SizedBox(width: 10),
              Expanded(
                child: CalyxButton(label: 'Backdate', kind: BtnKind.secondary, onTap: () => actions.backdateSheet(l.id)),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Mrow extends StatelessWidget {
  const _Mrow({required this.label, required this.value, this.number = false});
  final String label;
  final String value;
  final bool number;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(border: Border(top: BorderSide(color: t.hair))),
      child: Row(
        children: <Widget>[
          Expanded(child: Text(label, style: context.tx.mrow.copyWith(color: t.muted))),
          Flexible(
            flex: 2,
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: number ? context.tx.num(14.5, weight: FontWeight.w600, color: t.text) : context.tx.mrow.copyWith(color: t.text),
            ),
          ),
        ],
      ),
    );
  }
}

class _TargetRow extends ConsumerWidget {
  const _TargetRow({required this.logId, required this.target});
  final String logId;
  final int target;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.t;
    final actions = ref.read(appActionsProvider);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(border: Border(top: BorderSide(color: t.hair))),
      child: Row(
        children: <Widget>[
          Expanded(child: Text('Target interval', style: context.tx.mrow.copyWith(color: t.muted))),
          _StepBtn(label: '−', semantic: 'Decrease', onTap: () => actions.changeTarget(logId, -1)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Text('$target days', style: context.tx.num(14, weight: FontWeight.w700, color: t.text)),
          ),
          _StepBtn(label: '+', semantic: 'Increase', onTap: () => actions.changeTarget(logId, 1)),
        ],
      ),
    );
  }
}

class _StepBtn extends StatelessWidget {
  const _StepBtn({required this.label, required this.semantic, required this.onTap});
  final String label;
  final String semantic;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Semantics(
      label: semantic,
      button: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(color: t.surface2, borderRadius: BorderRadius.circular(t.rPill)),
          alignment: Alignment.center,
          child: Text(label, style: context.tx.body(16, weight: FontWeight.w700, color: t.text)),
        ),
      ),
    );
  }
}

class _Chart extends StatelessWidget {
  const _Chart({required this.target, required this.since, required this.gaps});

  final int target;
  final int since;
  final List<int> gaps;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final bars = <double>[
      ...gaps.take(6).toList().reversed.map((g) => g.toDouble()),
      since.toDouble(),
    ];
    var maxV = target * 1.35;
    for (final b in bars) {
      if (b > maxV) maxV = b;
    }
    if (maxV < 1) maxV = 1;
    return SizedBox(
      height: 140,
      child: LayoutBuilder(
        builder: (context, cons) {
          final pad = t.pad;
          final targetBottom = (14 + target / maxV * 100).clamp(14.0, 132.0);
          return Stack(
            clipBehavior: Clip.none,
            children: <Widget>[
              Positioned(
                left: pad,
                right: pad,
                bottom: targetBottom,
                child: Container(height: 2, color: t.accent.withValues(alpha: .6)),
              ),
              Positioned(
                right: pad,
                bottom: targetBottom - 18,
                child: Text('target ${target}d', style: context.tx.chartTarget),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(pad, 26, pad, 14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: <Widget>[
                    for (var i = 0; i < bars.length; i++)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: <Widget>[
                              Text('${bars[i].toInt()}', style: context.tx.chartCol),
                              const SizedBox(height: 4),
                              ClipRRect(
                                borderRadius: BorderRadius.circular((t.rSm - 2).clamp(0.0, 99.0)),
                                child: ImageBar(
                                  height: (bars[i] / maxV * 100).clamp(4.0, 100.0),
                                  color: i == bars.length - 1 ? t.accent : t.accentSoft,
                                  borderColor: t.chartBarBorder ? (i == bars.length - 1 ? t.accent : t.text) : null,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// `.chart .col i` — a bar that grows from the bottom.
class ImageBar extends StatelessWidget {
  const ImageBar({super.key, required this.height, required this.color, this.borderColor});
  final double height;
  final Color color;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: height),
      duration: const Duration(milliseconds: 700),
      curve: Motion.ease,
      builder: (context, v, _) => Container(
        height: v,
        width: double.infinity,
        decoration: BoxDecoration(
          color: color,
          border: borderColor == null ? null : Border.all(color: borderColor!, width: 2),
        ),
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({
    required this.date,
    required this.note,
    required this.cost,
    required this.showTop,
    required this.onTap,
  });

  final String date;
  final String note;
  final double cost;
  final bool showTop;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Container(
      decoration: BoxDecoration(border: Border(top: BorderSide(color: showTop ? t.hair : const Color(0x00000000)))),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(date, style: context.tx.hrowDate.copyWith(color: t.text)),
                Text(note.isEmpty ? 'No note' : note, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tx.hrowNote),
              ],
            ),
          ),
          if (cost != 0) Text(cost.toStringAsFixed(1), style: context.tx.hrowCost),
          GestureDetector(
            onTap: onTap,
            child: SizedBox(
              width: 34,
              height: 34,
              child: Center(child: CalyxIcon('more', size: 17, color: t.muted)),
            ),
          ),
        ],
      ),
    );
  }
}
