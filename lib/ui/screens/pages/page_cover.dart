import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../../data/models/note_page.dart';
import '../screen_exports.dart';

/// Procedural artistic cover banner painted in the page's accent color.
class PageCoverBanner extends StatelessWidget {
  const PageCoverBanner({
    super.key,
    required this.pattern,
    required this.accentColor,
    this.height = 116,
    this.borderRadius,
  });

  final CoverPattern pattern;
  final Color accentColor;
  final double height;
  final BorderRadius? borderRadius;

  @override
  Widget build(BuildContext context) {
    if (pattern == CoverPattern.none) return const SizedBox.shrink();
    final t = context.t;
    final paint = SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _CoverPainter(
          pattern: pattern,
          accent: accentColor,
          surface: t.surface2,
          bg: t.bg,
        ),
      ),
    );
    if (borderRadius == null) return paint;
    return ClipRRect(borderRadius: borderRadius!, child: paint);
  }
}

class _CoverPainter extends CustomPainter {
  const _CoverPainter({
    required this.pattern,
    required this.accent,
    required this.surface,
    required this.bg,
  });

  final CoverPattern pattern;
  final Color accent;
  final Color surface;
  final Color bg;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final basePaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[
          CalyxTokens.mixTransparent(accent, 34),
          CalyxTokens.mixTransparent(accent, 14),
          surface,
        ],
      ).createShader(rect);
    canvas.drawRect(rect, basePaint);

    switch (pattern) {
      case CoverPattern.none:
        return;
      case CoverPattern.gradient:
        final orb1 = Paint()
          ..shader = RadialGradient(
            colors: <Color>[CalyxTokens.mixTransparent(accent, 44), const Color(0x00000000)],
          ).createShader(Rect.fromCircle(center: Offset(size.width * 0.82, size.height * 0.28), radius: size.height * 0.95));
        canvas.drawCircle(Offset(size.width * 0.82, size.height * 0.28), size.height * 0.95, orb1);
        final orb2 = Paint()
          ..shader = RadialGradient(
            colors: <Color>[CalyxTokens.mixTransparent(accent, 30), const Color(0x00000000)],
          ).createShader(Rect.fromCircle(center: Offset(size.width * 0.18, size.height * 0.78), radius: size.height * 0.85));
        canvas.drawCircle(Offset(size.width * 0.18, size.height * 0.78), size.height * 0.85, orb2);
      case CoverPattern.dots:
        final dot = Paint()..color = CalyxTokens.mixTransparent(accent, 42);
        const step = 16.0;
        for (var y = 8.0; y < size.height; y += step) {
          for (var x = 8.0; x < size.width; x += step) {
            final r = 1.4 + ((x + y) % 32 == 0 ? 0.9 : 0.0);
            canvas.drawCircle(Offset(x, y), r, dot);
          }
        }
      case CoverPattern.grid:
        final line = Paint()
          ..color = CalyxTokens.mixTransparent(accent, 28)
          ..strokeWidth = 1;
        const step = 20.0;
        for (var x = step; x < size.width; x += step) {
          canvas.drawLine(Offset(x, 0), Offset(x, size.height), line);
        }
        for (var y = step; y < size.height; y += step) {
          canvas.drawLine(Offset(0, y), Offset(size.width, y), line);
        }
      case CoverPattern.waves:
        for (var w = 0; w < 3; w++) {
          final path = Path();
          final yBase = size.height * (0.45 + w * 0.2);
          final amp = 8.0 + w * 3.0;
          path.moveTo(0, size.height);
          path.lineTo(0, yBase);
          for (var x = 0.0; x <= size.width; x += 6) {
            final y = yBase + math.sin((x / size.width) * math.pi * (2.2 + w * 0.6) + w * 1.1) * amp;
            path.lineTo(x, y);
          }
          path.lineTo(size.width, size.height);
          path.close();
          canvas.drawPath(path, Paint()..color = CalyxTokens.mixTransparent(accent, 14 + w * 9));
        }
    }
  }

  @override
  bool shouldRepaint(covariant _CoverPainter old) =>
      old.pattern != pattern || old.accent != accent || old.surface != surface || old.bg != bg;
}
