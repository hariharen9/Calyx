import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:path_drawing/path_drawing.dart';

import '../theme/token_scope.dart';
import '../theme/tokens.dart';
import 'icon_paths.dart';

/// Stroke icon drawn from the mock's verbatim SVG markup with the theme's
/// `--icon-w` stroke width and `--cap` line cap.
class CalyxIcon extends StatelessWidget {
  const CalyxIcon(
    this.name, {
    super.key,
    this.size = 20,
    this.color,
    this.tokens,
    this.strokeScale = 1,
  });

  final String name;
  final double size;
  final Color? color;

  /// Overrides the ambient tokens (theme tiles render with their own palette).
  final CalyxTokens? tokens;
  final double strokeScale;

  @override
  Widget build(BuildContext context) {
    final t = tokens ?? context.t;
    final markup = kIconMarkup[name] ?? '';
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _IconPainter(
          markup: markup,
          color: color ?? t.text,
          strokeWidth: t.iconWidth * strokeScale * (size / 24),
          squareCap: t.iconSquareCap,
        ),
      ),
    );
  }
}

class _IconPainter extends CustomPainter {
  _IconPainter({
    required this.markup,
    required this.color,
    required this.strokeWidth,
    required this.squareCap,
  });

  final String markup;
  final Color color;
  final double strokeWidth;
  final bool squareCap;

  @override
  void paint(Canvas canvas, Size size) {
    if (markup.isEmpty) return;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = squareCap ? StrokeCap.square : StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;
    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);
    for (final element in parseSvgMarkup(markup)) {
      canvas.save();
      canvas.transform(element.matrix.storage);
      canvas.drawPath(element.path, paint);
      canvas.restore();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_IconPainter old) =>
      old.markup != markup ||
      old.color != color ||
      old.strokeWidth != strokeWidth ||
      old.squareCap != squareCap;
}

/// One SVG primitive reduced to a single [Path] plus its transform.
class SvgElement {
  const SvgElement(this.path, this.matrix);
  final Path path;
  final Matrix4 matrix;
}

/// Parses the three primitives the mock uses: `path`, `rect` (with `rx`) and
/// `circle`, honouring `transform="rotate(angle cx cy)"`.
List<SvgElement> parseSvgMarkup(String markup) {
  final out = <SvgElement>[];
  final tag = RegExp(r'<(path|rect|circle)\b([^>]*)/?>');
  for (final m in tag.allMatches(markup)) {
    final kind = m[1]!;
    final attrs = _attributes(m[2] ?? '');
    final matrix = _transform(attrs['transform']);
    Path? path;
    switch (kind) {
      case 'path':
        final d = attrs['d'];
        if (d != null && d.isNotEmpty) path = parseSvgPathData(d);
      case 'rect':
        final x = _num(attrs['x']);
        final y = _num(attrs['y']);
        final w = _num(attrs['width']);
        final h = _num(attrs['height']);
        final rx = attrs['rx'] != null ? _num(attrs['rx']) : 0.0;
        path = Path()..addRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(rx)));
      case 'circle':
        final cx = _num(attrs['cx']);
        final cy = _num(attrs['cy']);
        final r = _num(attrs['r']);
        path = Path()..addOval(Rect.fromCircle(center: Offset(cx, cy), radius: r));
    }
    if (path != null) out.add(SvgElement(path, matrix));
  }
  return out;
}

Map<String, String> _attributes(String source) {
  final out = <String, String>{};
  for (final m in RegExp(r'''([a-zA-Z-]+)\s*=\s*["']([^"']*)["']''').allMatches(source)) {
    out[m[1]!] = m[2]!;
  }
  return out;
}

double _num(String? raw) => raw == null ? 0 : (double.tryParse(raw.trim()) ?? 0);

Matrix4 _transform(String? raw) {
  final m = Matrix4.identity();
  if (raw == null) return m;
  final rotate = RegExp(r'rotate\(\s*(-?[\d.]+)(?:[\s,]+(-?[\d.]+)[\s,]+(-?[\d.]+))?\s*\)').firstMatch(raw);
  if (rotate == null) return m;
  final deg = _num(rotate[1]);
  final cx = _num(rotate[2]);
  final cy = _num(rotate[3]);
  final rad = deg * math.pi / 180;
  // rotate(deg cx cy) === translate(cx, cy) rotate(deg) translate(-cx, -cy)
  return m
    ..translate(cx, cy)
    ..rotateZ(rad)
    ..translate(-cx, -cy);
}

/// Spinning accent icon used for the inline loading states.
class CalyxSpinner extends StatefulWidget {
  const CalyxSpinner({super.key, this.size = 16, this.color});

  final double size;
  final Color? color;

  @override
  State<CalyxSpinner> createState() => _CalyxSpinnerState();
}

class _CalyxSpinnerState extends State<CalyxSpinner> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color ?? context.t.accent;
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => CustomPaint(
          painter: _SpinnerPainter(angle: _c.value * 6.28318, color: color),
        ),
      ),
    );
  }
}

class _SpinnerPainter extends CustomPainter {
  _SpinnerPainter({required this.angle, required this.color});

  final double angle;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(Offset.zero & size, angle, 1.8, false, paint);
  }

  @override
  bool shouldRepaint(_SpinnerPainter old) => old.angle != angle || old.color != color;
}
