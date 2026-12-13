import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../core/icons/calyx_icon.dart';
import '../../core/theme/token_scope.dart';

/// The living microphone orb: pulses with the input level, spins a soft arc
/// while understanding, and turns into a check when the capture is committed.
class VoiceOrb extends StatelessWidget {
  const VoiceOrb({
    super.key,
    required this.pulse,
    required this.level,
    required this.listening,
    required this.thinking,
    required this.done,
    required this.error,
    required this.reduceMotion,
    required this.onTap,
  });

  final double pulse;
  final double level;
  final bool listening;
  final bool thinking;
  final bool done;
  final bool error;
  final bool reduceMotion;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final color = error ? t.hi : t.accent;
    final icon = done ? 'check' : (error ? 'x' : 'mic');
    final content = SizedBox(
      width: 196,
      height: 196,
      child: CustomPaint(
        painter: _HaloPainter(
          color: color,
          accent: t.accent,
          level: level,
          pulse: reduceMotion ? .35 : pulse,
          active: listening,
          thinking: thinking,
          reduceMotion: reduceMotion,
        ),
        child: Center(
          child: AnimatedContainer(
            duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 380),
            width: listening ? 138 : 126,
            height: listening ? 138 : 126,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: <Color>[
                  color,
                  Color.from(
                    alpha: 1,
                    red: color.r * .82,
                    green: color.g * .82,
                    blue: color.b * .82,
                  ),
                ],
              ),
              shape: BoxShape.circle,
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: color.withValues(alpha: listening ? .42 : .26),
                  blurRadius: listening ? 46 : 32,
                  spreadRadius: listening ? 10 : 3,
                ),
                BoxShadow(
                  color: t.bg.withValues(alpha: .5),
                  blurRadius: 2,
                  spreadRadius: 0,
                ),
              ],
            ),
            child: Center(
              child: CalyxIcon(icon, size: done || error ? 52 : 46, color: t.onAccent),
            ),
          ),
        ),
      ),
    );
    return GestureDetector(behavior: HitTestBehavior.opaque, onTap: onTap, child: content);
  }
}

class _HaloPainter extends CustomPainter {
  _HaloPainter({
    required this.color,
    required this.accent,
    required this.level,
    required this.pulse,
    required this.active,
    required this.thinking,
    required this.reduceMotion,
  });

  final Color color;
  final Color accent;
  final double level;
  final double pulse;
  final bool active;
  final bool thinking;
  final bool reduceMotion;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final r = size.width / 2;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..isAntiAlias = true;

    if (active && !reduceMotion) {
      for (var i = 0; i < 3; i++) {
        final phase = (pulse + i * .28) % 1;
        final radius = 70 + phase * 20 + i * 6;
        final fade = (1 - phase) * (.22 - i * .05);
        stroke.color = color.withValues(alpha: fade.clamp(0, .3));
        canvas.drawCircle(center, radius, stroke);
      }
    }

    if (active) {
      final bars = 30;
      final wave = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round
        ..color = accent.withValues(alpha: .5);
      for (var i = 0; i < bars; i++) {
        final angle = (i / bars) * math.pi * 2 - math.pi / 2;
        final wobble = .5 + .5 * math.sin(i * 1.7 + pulse * 7);
        final len = 3 + level * 17 * (.25 + .75 * wobble);
        final start = center + Offset(math.cos(angle), math.sin(angle)) * (r - 22);
        final end = center + Offset(math.cos(angle), math.sin(angle)) * (r - 22 + len);
        canvas.drawLine(start, end, wave);
      }
    }

    if (thinking && !reduceMotion) {
      final arc = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..color = accent.withValues(alpha: .8);
      final rect = Rect.fromCircle(center: center, radius: r - 14);
      canvas.drawArc(rect, pulse * math.pi * 2, 1.1, false, arc);
      final inner = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = accent.withValues(alpha: .22);
      canvas.drawCircle(center, r - 5, inner);
    }

    if (reduceMotion && !thinking) {
      stroke.color = accent.withValues(alpha: .18);
      canvas.drawCircle(center, 76, stroke);
    }
  }

  @override
  bool shouldRepaint(_HaloPainter old) =>
      old.color != color ||
      old.accent != accent ||
      old.level != level ||
      old.pulse != pulse ||
      old.active != active ||
      old.thinking != thinking ||
      old.reduceMotion != reduceMotion;
}
