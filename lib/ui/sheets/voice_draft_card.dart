import 'package:flutter/widgets.dart';

import '../../core/voice/voice_models.dart';
import '../screens/screen_exports.dart';

/// The interpretation card: type badge, editable title, and a row of detail
/// chips (date / time / priority / repeat) that open a small editor when
/// tapped. One-tap alternatives sit underneath.
class VoiceDraftCard extends StatelessWidget {
  const VoiceDraftCard({
    super.key,
    required this.draft,
    required this.index,
    required this.count,
    required this.today,
    required this.hour,
    this.titleController,
    this.onType,
    this.onOption,
    this.onTitleChanged,
    this.onField,
  });

  final VoiceDraft draft;
  final int index;
  final int count;
  final String today;
  final String hour;
  final TextEditingController? titleController;
  final ValueChanged<VoiceIntent>? onType;
  final ValueChanged<VoiceOption>? onOption;
  final VoidCallback? onTitleChanged;
  final ValueChanged<VoiceField>? onField;

  bool get _command =>
      draft.intent.isItemCommand ||
      draft.intent == VoiceIntent.navigate ||
      draft.intent == VoiceIntent.focus ||
      draft.intent == VoiceIntent.createPage ||
      draft.intent == VoiceIntent.undo ||
      draft.intent == VoiceIntent.cancel;

  bool get _editableTitle =>
      titleController != null &&
      (draft.intent.isCreate ||
          draft.intent == VoiceIntent.addSubtask ||
          draft.intent == VoiceIntent.focus ||
          draft.intent == VoiceIntent.createPage);

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final tx = context.tx;
    final primary = index == 0;
    final chips = draft.fields.where((f) => f.id != VoiceFieldId.title).toList();
    final accent = draft.valid ? t.accent : t.hi;
    return SurfaceCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      color: primary ? t.surface : t.surface2,
      shadows: primary ? t.shadows : const <BoxShadow>[],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: draft.valid ? t.accentSoft : CalyxTokens.mixTransparent(t.hi, 14),
                  borderRadius: BorderRadius.circular(t.rSm),
                ),
                alignment: Alignment.center,
                child: CalyxIcon(draft.valid ? draft.intent.icon : 'bell', size: 17, color: accent),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Row(
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        count > 1 ? '${index + 1} of $count · ${draft.intent.label}' : draft.intent.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tx.body(12, weight: FontWeight.w800, color: accent),
                      ),
                    ),
                    if (draft.isLoud) ...<Widget>[
                      const SizedBox(width: 6),
                      _MiniTag(label: 'Loud', color: t.hi),
                    ],
                    if (draft.isTimer) ...<Widget>[
                      const SizedBox(width: 6),
                      _MiniTag(label: 'Timer', color: t.accent),
                    ],
                  ],
                ),
              ),
              _ConfidencePill(value: draft.confidence, valid: draft.valid, color: accent),
            ],
          ),
          const SizedBox(height: 10),
          if (_editableTitle)
            Inp(
              controller: titleController,
              placeholder: draft.intent == VoiceIntent.addSubtask ? 'New step' : 'What is it?',
              onChanged: (_) => onTitleChanged?.call(),
              onSubmitted: (_) => onTitleChanged?.call(),
            )
          else
            Text(
              draft.title.isEmpty ? draft.intent.label : draft.title,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: tx.disp(21, color: t.text).copyWith(height: 1.1),
            ),
          if (chips.isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                for (final f in chips)
                  _FieldChip(
                    field: f,
                    onTap: f.editable && onField != null ? () => onField!(f) : null,
                  ),
              ],
            ),
          ],
          if (draft.companions.isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            for (final c in draft.companions)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Row(
                  children: <Widget>[
                    CalyxIcon('plus', size: 12, color: t.accent),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Also ${c.intent.label.toLowerCase()} · ${c.title}${c.start != null ? ' · ${fmtT(c.start, hour: hour)}' : ''}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tx.body(12, weight: FontWeight.w600, color: t.text),
                      ),
                    ),
                  ],
                ),
              ),
          ],
          if (!draft.valid && draft.reason.isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: CalyxTokens.mixTransparent(t.hi, 12),
                borderRadius: BorderRadius.circular(t.rSm),
              ),
              child: Row(
                children: <Widget>[
                  CalyxIcon('bell', size: 14, color: t.hi),
                  const SizedBox(width: 8),
                  Expanded(child: Text(draft.reason, style: tx.body(12, weight: FontWeight.w600, color: t.hi))),
                ],
              ),
            ),
          ] else if (draft.reason.isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            Text(draft.reason, style: tx.body(11.5, color: t.muted)),
          ],
          if (!_command && onType != null) ...<Widget>[
            const SizedBox(height: 12),
            _VoiceTypeRow(intent: draft.intent, onType: onType!),
          ],
          if (draft.options.isNotEmpty && onOption != null) ...<Widget>[
            const SizedBox(height: 10),
            Text('Also could be', style: tx.body(11, weight: FontWeight.w700, color: t.muted)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                for (final option in draft.options)
                  CalyxChip(
                    label: option.label,
                    selected: false,
                    height: 32,
                    padding: const EdgeInsets.symmetric(horizontal: 11),
                    fontSize: 12,
                    icon: option.intent?.icon,
                    onTap: () => onOption!(option),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _MiniTag extends StatelessWidget {
  const _MiniTag({required this.label, required this.color});
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(color: CalyxTokens.mixTransparent(color, 16), borderRadius: BorderRadius.circular(4)),
      child: Text(label, style: context.tx.body(10, weight: FontWeight.w800, color: color)),
    );
  }
}

class _FieldChip extends StatelessWidget {
  const _FieldChip({required this.field, this.onTap});
  final VoiceField field;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final editable = onTap != null;
    final icon = switch (field.id) {
      VoiceFieldId.date => 'cal',
      VoiceFieldId.time => 'clock',
      VoiceFieldId.priority => 'flag',
      VoiceFieldId.repeat => 'repeat',
      VoiceFieldId.location => 'pin',
      VoiceFieldId.cost => 'flag',
      _ => null,
    };
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.fromLTRB(icon == null ? 10 : 8, 5, editable ? 7 : 10, 5),
        decoration: BoxDecoration(
          color: editable ? t.accentSoft : t.surface2,
          borderRadius: BorderRadius.circular(t.rPill),
          border: editable ? Border.all(color: CalyxTokens.mixTransparent(t.accent, 35), width: 1) : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (icon != null) ...<Widget>[
              CalyxIcon(icon, size: 12, color: editable ? t.accent : t.muted),
              const SizedBox(width: 4),
            ],
            Text(
              field.value,
              style: context.tx.body(11.5, weight: FontWeight.w700, color: editable ? t.accent : t.text),
            ),
            if (editable) ...<Widget>[
              const SizedBox(width: 3),
              CalyxIcon('chevR', size: 10, color: t.accent),
            ],
          ],
        ),
      ),
    );
  }
}

class _ConfidencePill extends StatelessWidget {
  const _ConfidencePill({required this.value, required this.valid, required this.color});

  final double value;
  final bool valid;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final label = !valid ? 'Check' : (value >= .86 ? 'Sure' : (value >= .68 ? 'Likely' : 'Unsure'));
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: CalyxTokens.mixTransparent(color, 14),
        borderRadius: BorderRadius.circular(t.rPill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              for (var i = 0; i < 3; i++)
                Container(
                  margin: EdgeInsets.only(right: i < 2 ? 2.5 : 0),
                  width: 4,
                  height: 4 + i * 3,
                  decoration: BoxDecoration(
                    color: value >= (.4 + i * .22) ? color : CalyxTokens.mixTransparent(color, 30),
                    borderRadius: BorderRadius.circular(1.5),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 6),
          Text(label, style: context.tx.body(10.5, weight: FontWeight.w800, color: color)),
        ],
      ),
    );
  }
}

class _VoiceTypeRow extends StatelessWidget {
  const _VoiceTypeRow({required this.intent, required this.onType});

  final VoiceIntent intent;
  final ValueChanged<VoiceIntent> onType;

  static const List<(VoiceIntent, String)> _types = <(VoiceIntent, String)>[
    (VoiceIntent.event, 'Event'),
    (VoiceIntent.task, 'Task'),
    (VoiceIntent.reminder, 'Reminder'),
    (VoiceIntent.alarm, 'Alarm'),
    (VoiceIntent.birthday, 'Birthday'),
    (VoiceIntent.countdown, 'Countdown'),
  ];

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text('Make it a', style: context.tx.body(11, weight: FontWeight.w700, color: t.muted)),
        const SizedBox(height: 6),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: <Widget>[
              for (final type in _types) ...<Widget>[
                CalyxChip(
                  label: type.$2,
                  selected: intent == type.$1,
                  height: 32,
                  padding: const EdgeInsets.symmetric(horizontal: 11),
                  fontSize: 12,
                  onTap: () => onType(type.$1),
                ),
                const SizedBox(width: 6),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
