import 'package:flutter/widgets.dart';

import '../../core/voice/voice_models.dart';
import '../screens/screen_exports.dart';

/// One understood capture shown under the voice orb. The title is editable for
/// a single create, the type can be flipped, and alternate log/item matches
/// appear as one-tap chips.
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

  bool get _command =>
      draft.intent == VoiceIntent.completeTask ||
      draft.intent == VoiceIntent.reopenTask ||
      draft.intent == VoiceIntent.deleteItem ||
      draft.intent == VoiceIntent.navigate ||
      draft.intent == VoiceIntent.focus ||
      draft.intent == VoiceIntent.createPage ||
      draft.intent == VoiceIntent.undo ||
      draft.intent == VoiceIntent.cancel;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final tx = context.tx;
    final primary = index == 0;
    final chips = _chips();
    final editable = titleController != null && count == 1 && draft.intent.isCreate;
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
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: draft.valid ? t.accentSoft : CalyxTokens.mixTransparent(t.hi, 14),
                  borderRadius: BorderRadius.circular(t.rSm),
                ),
                alignment: Alignment.center,
                child: CalyxIcon(
                  draft.valid ? draft.intent.icon : 'bell',
                  size: 18,
                  color: draft.valid ? t.accent : t.hi,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      count > 1 ? '${index + 1} · ${draft.intent.label}' : draft.intent.label,
                      style: tx.body(12, weight: FontWeight.w800, color: draft.valid ? t.accent : t.hi),
                    ),
                    Text(
                      _confidenceLabel,
                      style: tx.body(11.5, weight: FontWeight.w600, color: t.muted),
                    ),
                  ],
                ),
              ),
              _ConfidenceBar(value: draft.confidence, color: draft.valid ? t.accent : t.hi),
            ],
          ),
          const SizedBox(height: 10),
          if (editable)
            Inp(
              controller: titleController,
              placeholder: 'What is it?',
              onChanged: (_) => onTitleChanged?.call(),
              onSubmitted: (_) => onTitleChanged?.call(),
            )
          else
            Text(
              draft.title.isEmpty ? draft.intent.label : draft.title,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: tx.disp(22, color: t.text).copyWith(height: 1.08),
            ),
          if (chips.isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                for (var i = 0; i < chips.length; i++)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      color: i == 0 ? t.accent : t.surface2,
                      borderRadius: BorderRadius.circular(t.rPill),
                    ),
                    child: Text(
                      chips[i],
                      style: tx.body(11.5, weight: FontWeight.w700).copyWith(
                        color: i == 0 ? t.onAccent : t.text,
                      ),
                    ),
                  ),
              ],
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
                  Expanded(
                    child: Text(
                      draft.reason,
                      style: tx.body(12, weight: FontWeight.w600, color: t.hi),
                    ),
                  ),
                ],
              ),
            ),
          ] else if (draft.reason.isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            Text(draft.reason, style: tx.body(11.5, color: t.muted)),
          ],
          if (!_command && count == 1 && onType != null) ...<Widget>[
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

  String get _confidenceLabel {
    if (!draft.valid) return 'Needs another try';
    if (draft.confidence >= .86) return 'High confidence';
    if (draft.confidence >= .68) return 'Check the details';
    return 'Low confidence';
  }

  List<String> _chips() {
    final c = <String>[];
    final d = draft;
    if (d.intent == VoiceIntent.completeTask) {
      c.add('Mark complete');
      if (d.date != null) c.add(dayLabel(d.date!, today: today));
      return c;
    }
    if (d.intent == VoiceIntent.reopenTask) {
      c.add('Reopen');
      if (d.date != null) c.add(dayLabel(d.date!, today: today));
      return c;
    }
    if (d.intent == VoiceIntent.deleteItem) {
      c.add('Delete');
      if (d.date != null) c.add(dayLabel(d.date!, today: today));
      return c;
    }
    if (d.intent == VoiceIntent.navigate) {
      c.add(d.title);
      return c;
    }
    if (d.intent == VoiceIntent.focus) {
      if (d.focusMinutes != null) c.add('${d.focusMinutes} min');
      c.add('Timer');
      return c;
    }
    if (d.intent == VoiceIntent.createPage) {
      c.add('New page');
      return c;
    }
    if (d.date != null) c.add(dayLabel(d.date!, today: today));
    if (d.allDay) {
      c.add('All day');
    } else if (d.start != null) {
      final start = fmtT(d.start, hour: hour);
      if (d.end != null && d.intent == VoiceIntent.event) {
        final mins = minOf(d.end!) - minOf(d.start!);
        c.add('$start – ${fmtT(d.end, hour: hour)}${mins > 0 ? ' · ${dur(mins)}' : ''}');
      } else {
        c.add(start);
      }
    } else if (d.intent == VoiceIntent.task) {
      c.add('Anytime');
    }
    if (d.isLoud) c.add('Loud alarm');
    if (d.repeat != null) c.add(repLabel(d.repeat));
    if (d.pri != null && d.intent == VoiceIntent.task) {
      c.add(const <String, String>{'high': 'High priority', 'med': 'Medium priority', 'low': 'Low priority'}[d.pri] ?? 'Priority');
    }
    if (d.loc != null && d.loc!.isNotEmpty) c.add('@${d.loc}');
    if (d.cost != null) c.add(_money(d.cost!));
    if (d.intent == VoiceIntent.logEntry && d.logName != null) c.add('Log entry');
    if (d.intent == VoiceIntent.countdown) c.add('Countdown');
    return c;
  }

  static String _money(double value) {
    if (value == value.roundToDouble()) return '\$${value.toInt()}';
    return '\$${value.toStringAsFixed(2)}';
  }
}

class _ConfidenceBar extends StatelessWidget {
  const _ConfidenceBar({required this.value, required this.color});

  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return SizedBox(
      width: 54,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          Text(
            '${(value * 100).round()}%',
            style: context.tx.num(10.5, weight: FontWeight.w700, color: t.muted),
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: Container(
              height: 4,
              color: t.surface2,
              child: FractionallySizedBox(
                widthFactor: value.clamp(.04, 1),
                alignment: Alignment.centerLeft,
                child: ColoredBox(color: color),
              ),
            ),
          ),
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
