import 'package:flutter/material.dart' show ColorScheme, Theme, TimeOfDay, showDatePicker, showTimePicker;
import 'package:flutter/widgets.dart';

import '../../core/voice/voice_models.dart';
import '../screens/screen_exports.dart';

/// Small modal editor for one interpreted field (date, time, priority, repeat,
/// location, cost). It returns an updated [VoiceDraft], or null when the user
/// dismisses it. Built from the app's own controls; the only Material surfaces
/// are the themed date/time pickers the app already uses elsewhere.
Future<VoiceDraft?> showVoiceFieldEditor(
  BuildContext context, {
  required VoiceField field,
  required VoiceDraft draft,
  required String today,
  required String hour,
}) {
  return showGeneralDialog<VoiceDraft>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close',
    barrierColor: CalyxTokens.mixTransparent(context.t.text, 40),
    transitionDuration: const Duration(milliseconds: 220),
    pageBuilder: (context, _, _) => VoiceFieldEditor(
      field: field,
      draft: draft,
      today: today,
      hour: hour,
    ),
    transitionBuilder: (context, anim, _, child) {
      final curve = CurvedAnimation(parent: anim, curve: Motion.spring);
      return FadeTransition(
        opacity: anim,
        child: ScaleTransition(
          scale: Tween<double>(begin: .96, end: 1).animate(curve),
          child: child,
        ),
      );
    },
  );
}

class VoiceFieldEditor extends StatefulWidget {
  const VoiceFieldEditor({
    super.key,
    required this.field,
    required this.draft,
    required this.today,
    required this.hour,
  });

  final VoiceField field;
  final VoiceDraft draft;
  final String today;
  final String hour;

  @override
  State<VoiceFieldEditor> createState() => _VoiceFieldEditorState();
}

class _VoiceFieldEditorState extends State<VoiceFieldEditor> {
  late VoiceDraft _draft = widget.draft;
  late String _day = widget.draft.date ?? widget.today;
  late String _time = widget.draft.start ?? '09:00';

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final tx = context.tx;
    final title = switch (widget.field.id) {
      VoiceFieldId.date => 'When is it?',
      VoiceFieldId.time => widget.draft.intent == VoiceIntent.reminder ? 'Remind me at' : 'What time?',
      VoiceFieldId.priority => 'Priority',
      VoiceFieldId.repeat => 'Repeat',
      VoiceFieldId.location => 'Where',
      VoiceFieldId.cost => 'Cost',
      VoiceFieldId.title => 'Title',
      VoiceFieldId.type => 'Type',
    };
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: SurfaceCard(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(child: Text(title, style: tx.shead.copyWith(color: t.text))),
                      IconBtn(icon: 'x', label: 'Close', onTap: () => Navigator.of(context).pop()),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ..._body(context),
                  const SizedBox(height: 14),
                  _QuickRow(labels: _quickLabels, onPick: _applyQuick),
                  const SizedBox(height: 12),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: CalyxButton(
                          label: 'Cancel',
                          kind: BtnKind.secondary,
                          small: true,
                          onTap: () => Navigator.of(context).pop(),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: CalyxButton(
                          label: 'Done',
                          small: true,
                          icon: 'check',
                          onTap: () => Navigator.of(context).pop(_draft),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _body(BuildContext context) {
    final t = context.t;
    switch (widget.field.id) {
      case VoiceFieldId.date:
        return <Widget>[
          _DateStrip(
            today: widget.today,
            selected: _day,
            onPick: (k) => setState(() {
              _day = k;
              _draft = _draft.copyWith(date: k);
            }),
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Text('Exact date', style: context.tx.body(12, weight: FontWeight.w700, color: t.muted)),
              const SizedBox(width: 8),
              Expanded(
                child: CalyxChip(
                  label: dayLabel(_day, today: widget.today),
                  selected: true,
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: pd(_day),
                      firstDate: DateTime(2000),
                      lastDate: DateTime(2100),
                      builder: (BuildContext ctx, Widget? child) => Theme(
                        data: Theme.of(ctx).copyWith(colorScheme: ColorScheme.fromSeed(seedColor: t.accent)),
                        child: child ?? const SizedBox.shrink(),
                      ),
                    );
                    if (picked != null) {
                      setState(() {
                        _day = ymd(picked);
                        _draft = _draft.copyWith(date: _day);
                      });
                    }
                  },
                ),
              ),
            ],
          ),
        ];
      case VoiceFieldId.time:
        return <Widget>[
          Row(
            children: <Widget>[
              Text(fmtT(_time, hour: widget.hour), style: context.tx.disp(26, color: t.text)),
              const Spacer(),
              CalyxChip(
                label: 'Set time',
                selected: false,
                icon: 'clock',
                onTap: () async {
                  final picked = await showTimePicker(
                    context: context,
                    initialTime: TimeOfDay(hour: minOf(_time) ~/ 60, minute: minOf(_time) % 60),
                  );
                  if (picked != null) {
                    setState(() {
                      _time = hm(picked.hour * 60 + picked.minute);
                      _draft = _draft.copyWith(start: _time, end: null, allDay: false);
                    });
                  }
                },
              ),
            ],
          ),
          const SizedBox(height: 10),
          _QuickRow(
            labels: const <String>['08:00', '09:00', '12:00', '17:00', '18:00', '20:00'],
            format: (s) => fmtT(s, hour: widget.hour),
            onPick: (s) => setState(() {
              _time = s;
              _draft = _draft.copyWith(start: s, end: null, allDay: false);
            }),
          ),
          if (_draft.intent == VoiceIntent.event) ...<Widget>[
            const SizedBox(height: 12),
            Text('How long?', style: context.tx.body(12, weight: FontWeight.w700, color: t.muted)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                for (final mins in const <int>[30, 45, 60, 90, 120])
                  CalyxChip(
                    label: mins < 60 ? '$mins min' : (mins % 60 == 0 ? '${mins ~/ 60} h' : '${mins ~/ 60} h ${mins % 60}'),
                    selected: _draft.end != null && minOf(_draft.end!) - minOf(_time) == mins,
                    height: 32,
                    onTap: () => setState(() {
                      _draft = _draft.copyWith(start: _time, end: hm(minOf(_time) + mins));
                    }),
                  ),
              ],
            ),
          ],
        ];
      case VoiceFieldId.priority:
        return <Widget>[
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              for (final p in const <String>['high', 'med', 'low'])
                CalyxChip(
                  label: const <String, String>{'high': 'High', 'med': 'Medium', 'low': 'Low'}[p]!,
                  selected: (_draft.pri ?? 'med') == p,
                  onTap: () => setState(() => _draft = _draft.copyWith(pri: p)),
                ),
            ],
          ),
        ];
      case VoiceFieldId.repeat:
        const presets = <String, String>{
          'none': 'Never',
          'daily': 'Every day',
          'weekdays': 'Weekdays',
          'weekly': 'Every week',
          'monthly': 'Every month',
          'yearly': 'Every year',
        };
        return <Widget>[
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              for (final e in presets.entries)
                CalyxChip(
                  label: e.value,
                  selected: (e.key == 'none' && _draft.repeat == null) || (_draft.repeat != null && kRepeatPresets[e.key] == _draft.repeat),
                  onTap: () => setState(() {
                    _draft = _draft.copyWith(repeat: kRepeatPresets[e.key]);
                  }),
                ),
            ],
          ),
        ];
      case VoiceFieldId.location:
        return <Widget>[
          Inp(
            initial: _draft.loc ?? '',
            placeholder: 'Add a place',
            autofocus: true,
            onChanged: (v) => _draft = _draft.copyWith(loc: v.trim().isEmpty ? null : v.trim()),
            onSubmitted: (v) => _draft = _draft.copyWith(loc: v.trim().isEmpty ? null : v.trim()),
          ),
        ];
      case VoiceFieldId.cost:
        return <Widget>[
          Inp(
            initial: _draft.cost == null
                ? ''
                : (_draft.cost! == _draft.cost!.roundToDouble() ? _draft.cost!.toInt().toString() : _draft.cost!.toStringAsFixed(2)),
            placeholder: 'Amount',
            autofocus: true,
            onChanged: (v) => _draft = _draft.copyWith(cost: double.tryParse(v.replaceAll(RegExp(r'[^0-9.]'), ''))),
          ),
        ];
      default:
        return <Widget>[Text(widget.field.value, style: context.tx.body(13, color: t.text))];
    }
  }

  List<String> get _quickLabels {
    switch (widget.field.id) {
      case VoiceFieldId.date:
        final d = widget.today;
        return <String>[d, addKey(d, 1), addKey(d, 7), _nextWeekday(d, 1), _nextWeekday(d, 6)];
      default:
        return const <String>[];
    }
  }

  void _applyQuick(String value) {
    setState(() {
      if (widget.field.id == VoiceFieldId.time) {
        _time = value;
        _draft = _draft.copyWith(start: value, end: null, allDay: false);
      } else if (widget.field.id == VoiceFieldId.date) {
        _day = value;
        _draft = _draft.copyWith(date: value);
      }
    });
  }

  static String _nextWeekday(String today, int weekday) {
    var d = pd(today);
    for (var i = 0; i < 7; i++) {
      d = addD(d, 1);
      if (d.weekday == weekday) return ymd(d);
    }
    return ymd(d);
  }
}

class _QuickRow extends StatelessWidget {
  const _QuickRow({required this.labels, required this.onPick, this.format});

  final List<String> labels;
  final ValueChanged<String> onPick;
  final String Function(String)? format;

  @override
  Widget build(BuildContext context) {
    if (labels.isEmpty) return const SizedBox.shrink();
    final today = ymd(DateTime.now());
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: <Widget>[
        for (final l in labels)
          CalyxChip(
            label: format != null
                ? format!(l)
                : (RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(l) ? dayLabel(l, today: today) : l),
            selected: false,
            height: 32,
            onTap: () => onPick(l),
          ),
      ],
    );
  }
}

/// Seven relative-day chips for the upcoming week.
class _DateStrip extends StatelessWidget {
  const _DateStrip({required this.today, required this.selected, required this.onPick});

  final String today;
  final String selected;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final days = <String>[for (var i = 0; i < 7; i++) addKey(today, i)];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: <Widget>[
          for (final k in days) ...<Widget>[
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onPick(k),
              child: Container(
                width: 44,
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: selected == k ? t.accent : t.surface2,
                  borderRadius: BorderRadius.circular(t.rMd),
                ),
                child: Column(
                  children: <Widget>[
                    Text(
                      kDayShort[pd(k).weekday % 7],
                      style: context.tx.body(10, weight: FontWeight.w700, color: selected == k ? t.onAccent : t.muted),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${pd(k).day}',
                      style: context.tx.num(16, weight: FontWeight.w800, color: selected == k ? t.onAccent : t.text),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 6),
          ],
        ],
      ),
    );
  }
}
