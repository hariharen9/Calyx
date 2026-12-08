import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../core/theme/token_scope.dart';

/// `.ring` — 118 px hero ring: r = 44, stroke 7, rotated -90°, animated
/// stroke offset at 1 s linear, with the editorial butt cap and the focus
/// drop-shadow.
class HeroRing extends StatelessWidget {
  const HeroRing({
    super.key,
    required this.fraction,
    required this.main,
    required this.small,
    this.size = 118,
    this.center,
  });

  final double fraction;
  final String main;
  final String small;
  final double size;
  final Widget? center;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        children: <Widget>[
          Positioned.fill(
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(end: fraction.isNaN ? 0 : fraction.clamp(0.0, 1.0)),
              duration: const Duration(seconds: 1),
              curve: Curves.linear,
              builder: (context, v, _) => CustomPaint(
                painter: _RingPainter(
                  fraction: v,
                  track: t.heroTrack,
                  ring: t.heroRing,
                  glow: t.heroRingGlow,
                  butt: t.id == 'editorial',
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: Center(
              child: center ??
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(main, style: context.tx.ringBig.copyWith(color: t.heroInk)),
                      const SizedBox(height: 1),
                      Text(small, style: context.tx.ringSmall),
                    ],
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.fraction,
    required this.track,
    required this.ring,
    required this.glow,
    required this.butt,
  });

  final double fraction;
  final Color track;
  final Color ring;
  final List<Shadow> glow;
  final bool butt;

  @override
  void paint(Canvas canvas, Size size) {
    final r = 44 / 100 * size.width;
    final c = Offset(size.width / 2, size.height / 2);
    final stroke = 7 / 100 * size.width;
    final trackPaint = Paint()
      ..color = track
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    canvas.drawCircle(c, r, trackPaint);

    final progress = Paint()
      ..color = ring
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = butt ? StrokeCap.butt : StrokeCap.round;
    if (glow.isNotEmpty) {
      progress.maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
      final glowPaint = Paint()
        ..color = ring.withValues(alpha: .55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke;
      canvas.drawArc(Rect.fromCircle(center: c, radius: r), -math.pi / 2,
          2 * math.pi * fraction, false, glowPaint);
    }
    canvas.drawArc(Rect.fromCircle(center: c, radius: r), -math.pi / 2, 2 * math.pi * fraction, false, progress);
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.fraction != fraction || old.ring != ring || old.track != track || old.butt != butt;
}

/// `.pr` — the small 44 px progress ring on log cards.
class MiniRing extends StatelessWidget {
  const MiniRing({
    super.key,
    required this.ratio,
    this.track,
    this.progress,
    this.child,
  });

  final double ratio;
  final Color? track;
  final Color? progress;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return SizedBox(
      width: 44,
      height: 44,
      child: Stack(
        alignment: Alignment.center,
        children: <Widget>[
          TweenAnimationBuilder<double>(
            tween: Tween<double>(end: ratio.clamp(0.0, 1.0)),
            duration: const Duration(milliseconds: 800),
            curve: Curves.easeOutCubic,
            builder: (context, v, _) => CustomPaint(
              size: const Size(44, 44),
              painter: _MiniPainter(
                fraction: v,
                track: track ?? t.hair,
                progress: progress ?? t.k1,
              ),
            ),
          ),
          ?child,
        ],
      ),
    );
  }
}

class _MiniPainter extends CustomPainter {
  _MiniPainter({required this.fraction, required this.track, required this.progress});
  final double fraction;
  final Color track;
  final Color progress;

  @override
  void paint(Canvas canvas, Size size) {
    final r = 20 / 44 * size.width;
    final c = Offset(size.width / 2, size.height / 2);
    final sw = 3 / 44 * size.width;
    canvas.drawCircle(
        c, r, Paint()
          ..color = track
          ..style = PaintingStyle.stroke
          ..strokeWidth = sw);
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r),
      -math.pi / 2,
      2 * math.pi * fraction,
      false,
      Paint()
        ..color = progress
        ..style = PaintingStyle.stroke
        ..strokeWidth = sw
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_MiniPainter old) =>
      old.fraction != fraction || old.track != track || old.progress != progress;
}
