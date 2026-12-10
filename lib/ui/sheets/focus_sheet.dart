import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/focus_controller.dart';
import '../screens/screen_exports.dart';

/// Deep Focus timer sheet with custom ring painter, duration presets,
/// inline subtask checklist, and session controls.
class FocusSheet extends ConsumerStatefulWidget {
  const FocusSheet({super.key, this.itemId, this.initialTitle, this.initialMinutes});

  final String? itemId;
  final String? initialTitle;
  final int? initialMinutes;

  @override
  ConsumerState<FocusSheet> createState() => _FocusSheetState();
}

class _FocusSheetState extends ConsumerState<FocusSheet> {
  late int _selectedMinutes;

  @override
  void initState() {
    super.initState();
    _selectedMinutes = widget.initialMinutes ?? ref.read(prefsProvider).value?.focusDefaultMinutes ?? 25;
  }

  String _fmtMmSs(int totalSeconds) {
    final m = totalSeconds ~/ 60;
    final s = totalSeconds % 60;
    return '${pad2(m)}:${pad2(s)}';
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final actions = ref.read(appActionsProvider);
    final focus = ref.watch(focusControllerProvider);
    final ctl = ref.read(focusControllerProvider.notifier);
    final linkedId = focus.session?.itemId ?? widget.itemId;
    final linkedItem = linkedId == null ? null : ref.watch(itemByIdProvider(linkedId));
    final title = focus.session?.title ?? linkedItem?.title ?? widget.initialTitle ?? 'Deep focus';
    final subs = linkedItem?.subs ?? const <Sub>[];

    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 14),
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
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(color: t.accentSoft, borderRadius: BorderRadius.circular(t.rSm)),
                      alignment: Alignment.center,
                      child: CalyxIcon('clock', size: 18, color: t.accent),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text('Focus session', style: context.tx.sheadSmall),
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.tx.shead.copyWith(color: t.text, fontSize: 20),
                          ),
                        ],
                      ),
                    ),
                    if (focus.active)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: focus.running ? t.accentSoft : t.surface2,
                          borderRadius: BorderRadius.circular(t.rPill),
                        ),
                        child: Text(
                          focus.running ? 'Running' : 'Paused',
                          style: context.tx.body(11.5, weight: FontWeight.w700, color: focus.running ? t.accent : t.muted),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 20),
                Center(
                  child: SizedBox(
                    width: 210,
                    height: 210,
                    child: CustomPaint(
                      painter: _FocusRingPainter(
                        progress: focus.active ? focus.progress : 0.0,
                        accent: t.accent,
                        track: t.surface2,
                        hair: t.hair,
                        editorial: t.id == 'editorial',
                      ),
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Text(
                              focus.active ? _fmtMmSs(focus.remainingSeconds) : _fmtMmSs(_selectedMinutes * 60),
                              style: context.tx.num(42, weight: FontWeight.w800, color: t.text),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              focus.active
                                  ? '${focus.session!.plannedMinutes} min goal'
                                  : '$_selectedMinutes min session',
                              style: context.tx.body(12.5, weight: FontWeight.w600, color: t.muted),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                if (!focus.active) ...<Widget>[
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      for (final m in const <int>[15, 25, 45, 60])
                        CalyxChip(
                          label: '${m}m',
                          selected: _selectedMinutes == m,
                          onTap: () {
                            actions.buzz(Haptics.tapSmall);
                            setState(() => _selectedMinutes = m);
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  CalyxButton(
                    label: 'Start $_selectedMinutes min focus',
                    icon: 'spark',
                    onTap: () async {
                      actions.buzz(Haptics.tapSmall);
                      await ctl.start(
                        itemId: linkedItem?.id,
                        title: title,
                        minutes: _selectedMinutes,
                        k: linkedItem?.k ?? 1,
                      );
                    },
                  ),
                ] else ...<Widget>[
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    children: <Widget>[
                      CalyxChip(
                        label: '+5m',
                        selected: false,
                        onTap: () {
                          actions.buzz(Haptics.tapSmall);
                          ctl.extend(5);
                        },
                      ),
                      CalyxChip(
                        label: '+10m',
                        selected: false,
                        onTap: () {
                          actions.buzz(Haptics.tapSmall);
                          ctl.extend(10);
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: CalyxButton(
                          label: focus.running ? 'Pause' : 'Resume',
                          kind: BtnKind.secondary,
                          onTap: () {
                            actions.buzz(Haptics.tapSmall);
                            focus.running ? ctl.pause() : ctl.resume();
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: CalyxButton(
                          label: linkedItem != null && linkedItem.type == ItemType.task ? 'Finish & done' : 'Finish',
                          icon: 'check',
                          onTap: () async {
                            actions.buzz(Haptics.tapSmall);
                            final markDone = linkedItem != null && linkedItem.type == ItemType.task;
                            await ctl.complete(markItemDone: markDone);
                            if (context.mounted) {
                              ref.read(navProvider.notifier).closeSheet();
                              actions.toast('Focus session saved');
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  CalyxButton(
                    label: 'Cancel session',
                    kind: BtnKind.danger,
                    small: true,
                    onTap: () async {
                      await ctl.cancel();
                      if (context.mounted) ref.read(navProvider.notifier).closeSheet();
                    },
                  ),
                ],
                if (subs.isNotEmpty) ...<Widget>[
                  const SectionHead('Steps', margin: EdgeInsets.fromLTRB(4, 18, 4, 8)),
                  SurfaceCard(
                    child: Column(
                      children: <Widget>[
                        for (var i = 0; i < subs.length; i++)
                          GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => actions.toggleSub(linkedItem!.id, i),
                            child: Container(
                              decoration: BoxDecoration(
                                border: i > 0 ? Border(top: BorderSide(color: t.hair)) : null,
                              ),
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                              child: Row(
                                children: <Widget>[
                                  CheckBox(
                                    checked: subs[i].d,
                                    size: 20,
                                    onTap: () => actions.toggleSub(linkedItem!.id, i),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      subs[i].t,
                                      style: context.tx.taskTitle.copyWith(
                                        fontSize: 14,
                                        color: subs[i].d ? t.muted : t.text,
                                        decoration: subs[i].d ? TextDecoration.lineThrough : null,
                                      ),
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
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FocusRingPainter extends CustomPainter {
  _FocusRingPainter({
    required this.progress,
    required this.accent,
    required this.track,
    required this.hair,
    required this.editorial,
  });

  final double progress;
  final Color accent;
  final Color track;
  final Color hair;
  final bool editorial;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 12;

    if (editorial) {
      final tickPaint = Paint()
        ..color = hair
        ..strokeWidth = 1.5;
      for (var i = 0; i < 12; i++) {
        final a = -math.pi / 2 + i * (math.pi * 2 / 12);
        final p1 = center + Offset(math.cos(a), math.sin(a)) * (radius - 12);
        final p2 = center + Offset(math.cos(a), math.sin(a)) * (radius - 6);
        canvas.drawLine(p1, p2, tickPaint);
      }
    }

    final trackPaint = Paint()
      ..color = track
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10
      ..strokeCap = editorial ? StrokeCap.butt : StrokeCap.round;

    canvas.drawCircle(center, radius, trackPaint);

    if (progress > 0) {
      final progPaint = Paint()
        ..color = accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10
        ..strokeCap = editorial ? StrokeCap.butt : StrokeCap.round;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        math.pi * 2 * progress.clamp(0.0, 1.0),
        false,
        progPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _FocusRingPainter old) =>
      old.progress != progress || old.accent != accent || old.track != track || old.editorial != editorial;
}
