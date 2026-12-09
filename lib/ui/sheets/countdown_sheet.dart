import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../screens/screen_exports.dart';

/// Countdown detail and create/edit sheet.
class CountdownSheet extends ConsumerStatefulWidget {
  const CountdownSheet({super.key, this.countdownId, this.create = false});

  final String? countdownId;
  final bool create;

  @override
  ConsumerState<CountdownSheet> createState() => _CountdownSheetState();
}

class _CountdownSheetState extends ConsumerState<CountdownSheet> {
  late final TextEditingController titleCtl;
  late String date;
  late String emoji;
  String created = '';
  bool _editing = false;

  @override
  void initState() {
    super.initState();
    final existing = ref.read(countdownsProvider).value?.where((c) => c.id == widget.countdownId).firstOrNull;
    final today = ymd(ref.read(clockProvider).now());
    titleCtl = TextEditingController(text: existing?.title ?? '');
    date = existing?.date ?? today;
    emoji = existing?.emoji ?? '🎯';
    created = existing?.created ?? today;
    _editing = widget.create || existing == null;
  }

  @override
  void dispose() {
    titleCtl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final actions = ref.read(appActionsProvider);
    final today = ref.watch(todayProvider);
    final existing = ref.watch(countdownsProvider).value?.where((c) => c.id == widget.countdownId).firstOrNull;
    final isForm = _editing || widget.create || existing == null;

    if (isForm) {
      final isNew = existing == null;
      final dToday = pd(today);
      final presets = <(String, String)>[
        ('+1 wk', addKey(today, 7)),
        ('+1 mo', ymd(DateTime(dToday.year, dToday.month + 1, dToday.day))),
        ('+3 mo', ymd(DateTime(dToday.year, dToday.month + 3, dToday.day))),
        ('Next yr', ymd(DateTime(dToday.year + 1, dToday.month, dToday.day))),
      ];
      return SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            const GrabHandle(),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(isNew ? 'Start a countdown' : 'Edit countdown', style: context.tx.shead.copyWith(color: t.text)),
                  const SizedBox(height: 14),
                  Fld(label: 'Title', child: Inp(controller: titleCtl, placeholder: 'What are you counting down to?')),
                  DateField(label: 'Target date', value: date, onChanged: (v) => setState(() => date = v)),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: <Widget>[
                        for (final p in presets)
                          CalyxChip(
                            label: p.$1,
                            selected: date == p.$2,
                            onTap: () {
                              actions.buzz(Haptics.tapSmall);
                              setState(() => date = p.$2);
                            },
                          ),
                      ],
                    ),
                  ),
                  Fld(
                    label: 'Icon',
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: <Widget>[
                        for (final e in const <String>['🎯', '🚀', '🎂', '🏖️', '✈️', '🪔', '🎓', '💍', '🏆', '🎉'])
                          GestureDetector(
                            onTap: () => setState(() => emoji = e),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 260),
                              width: 48,
                              height: 48,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: emoji == e ? t.accentSoft : t.surface,
                                borderRadius: BorderRadius.circular(t.rMd),
                                border: Border.all(
                                  color: emoji == e ? t.accent : t.line,
                                  width: emoji == e ? 2 : (t.bw > 0 ? t.bw : 0),
                                ),
                              ),
                              child: Text(e, style: const TextStyle(fontSize: 24, height: 1)),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  CalyxButton(
                    label: isNew ? 'Start countdown' : 'Save changes',
                    icon: 'check',
                    onTap: () {
                      final title = titleCtl.text.trim();
                      if (title.isEmpty) {
                        actions.toast('Add a title first');
                        return;
                      }
                      actions.saveCountdown(
                        Countdown(
                          id: existing?.id ?? newId(),
                          title: title,
                          date: date,
                          emoji: emoji,
                          created: isNew ? today : created,
                        ),
                        isNew: isNew,
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    final c = existing;
    final days = diffD(today, c.date);
    final p = cdParts(c, ref.watch(clockProvider).now());
    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const GrabHandle(),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Container(
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        color: t.accentSoft,
                        borderRadius: BorderRadius.circular(t.rMd),
                      ),
                      alignment: Alignment.center,
                      child: Text(c.emoji, style: const TextStyle(fontSize: 34, height: 1)),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(c.title, style: context.tx.shead.copyWith(color: t.text)),
                          const SizedBox(height: 4),
                          Text(longDate(c.date), style: context.tx.sheadSmall),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                SurfaceCard(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
                  child: Column(
                    children: <Widget>[
                      _row(context, days >= 0 ? 'Time left' : 'Passed',
                          days >= 0 ? '${p.d}d ${p.h}h ${p.m}m' : '${-days} days ago', t, first: true),
                      _row(context, 'Weeks', (days.abs() / 7).toStringAsFixed(1), t),
                      _row(context, 'Started', longDate(c.created), t),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: CalyxButton(
                        label: 'Edit',
                        kind: BtnKind.secondary,
                        icon: 'edit',
                        onTap: () => setState(() => _editing = true),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: CalyxButton(
                        label: 'Delete',
                        kind: BtnKind.danger,
                        icon: 'trash',
                        onTap: () => actions.deleteCountdown(c.id),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(BuildContext context, String a, String b, CalyxTokens t, {bool first = false}) => Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(border: first ? null : Border(top: BorderSide(color: t.hair))),
        child: Row(
          children: <Widget>[
            Expanded(child: Text(a, style: context.tx.mrow.copyWith(color: t.muted))),
            Text(b, style: context.tx.num(14.5, weight: FontWeight.w600, color: t.text)),
          ],
        ),
      );
}
