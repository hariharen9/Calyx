import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../../core/theme/tokens.dart';

/// `.tcard` — a theme preview tile drawn entirely with the tokens of the theme
/// it previews (colours, fonts, radii), never the active one.
class ThemeCard extends StatelessWidget {
  const ThemeCard({
    super.key,
    required this.tokens,
    required this.label,
    required this.selected,
    required this.onTap,
    this.onTapPosition,
    this.showCheck = true,
    this.compact = false,
  });

  final CalyxTokens tokens;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  /// Receives the global tap position (used by the theme reveal).
  final void Function(Offset globalPosition)? onTapPosition;
  final bool showCheck;

  /// Inside a height-constrained strip (welcome screen) the mock bars are
  /// dropped so the tile always fits.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final t = tokens;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapUp: (details) {
        onTap();
        onTapPosition?.call(details.globalPosition);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        curve: const Cubic(.34, 1.5, .5, 1),
        width: 132,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: t.bg,
          borderRadius: BorderRadius.circular(t.rLg),
          border: t.bw > 0 ? Border.all(color: t.line, width: t.bw) : null,
          boxShadow: selected ? <BoxShadow>[BoxShadow(color: t.accent, spreadRadius: 3)] : t.shadows,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              height: 34,
              decoration: BoxDecoration(color: t.accent, borderRadius: BorderRadius.circular(t.rSm)),
              alignment: Alignment.bottomLeft,
              padding: const EdgeInsets.only(left: 8, bottom: 7),
              child: Container(
                width: 47,
                height: 5,
                decoration: BoxDecoration(
                  color: t.onAccent.withValues(alpha: .7),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
            if (!compact) ...<Widget>[
              const SizedBox(height: 8),
              Container(height: 6, decoration: BoxDecoration(color: t.surface2, borderRadius: BorderRadius.circular(4))),
              const SizedBox(height: 6),
              FractionallySizedBox(
                widthFactor: .6,
                child: Container(height: 6, decoration: BoxDecoration(color: t.surface2, borderRadius: BorderRadius.circular(4))),
              ),
            ],
            const SizedBox(height: 4),
            Text(
              '14',
              style: TextStyle(
                fontFamily: t.fontDisplay,
                fontWeight: t.displayWeight,
                fontSize: 28,
                height: t.displayLineHeight,
                letterSpacing: t.displayLetterSpacingEm * 28,
                color: t.text,
                leadingDistribution: TextLeadingDistribution.even,
                fontFeatures: CalyxTokens.tabular,
              ),
            ),
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: t.fontBody,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      color: t.text,
                      height: 1.1,
                    ),
                  ),
                ),
                if (selected && showCheck)
                  SizedBox(width: 18, height: 18, child: CustomPaint(painter: _CheckBadgePainter(onAccent: t.onAccent))),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CheckBadgePainter extends CustomPainter {
  _CheckBadgePainter({required this.onAccent});
  final Color onAccent;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2;
    canvas.drawCircle(Offset(r, r), r, Paint()..color = onAccent);
    final s = size.width / 18 * 14 / 24;
    final offset = (size.width - 24 * s) / 2;
    final path = Path()
      ..moveTo(offset + 5 * s, offset + 12.5 * s)
      ..lineTo(offset + 9.5 * s, offset + 17 * s)
      ..lineTo(offset + 19 * s, offset + 7.5 * s);
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xFF000000)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5 * s
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_CheckBadgePainter old) => old.onAccent != onAccent;
}

/// A snapshot of the screen to mask during the circular theme reveal.
@immutable
class RevealSnapshot {
  const RevealSnapshot({required this.image, required this.globalPosition});
  final ui.Image image;
  final Offset globalPosition;
}
