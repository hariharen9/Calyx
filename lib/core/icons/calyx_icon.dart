import 'package:flutter/widgets.dart';
import 'package:path_drawing/path_drawing.dart';

import '../theme/token_scope.dart';
import '../theme/tokens.dart';
import 'icon_paths.dart';

/// Stroke icon painted from the mock's verbatim SVG path data with the
/// theme's `--icon-w` stroke width and `--cap` line cap.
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

  /// Overrides the ambient tokens (used by theme tiles rendering with their
  /// own palette).
  final CalyxTokens? tokens;
  final double strokeScale;

  @override
  Widget build(BuildContext context) {
    final t = tokens ?? context.t;
    final data = kIconPaths[name] ?? '';
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _IconPainter(
          data: data,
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
    required this.data,
    required this.color,
    required this.strokeWidth,
    required this.squareCap,
  });

  final String data;
  final Color color;
  final double strokeWidth;
  final bool squareCap;

  @override
  void paint(Canvas canvas, Size size) {
    if (data.isEmpty) return;
    final path = parseSvgPathData(data);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = squareCap ? StrokeCap.square : StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;
    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);
    canvas.drawPath(path, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_IconPainter old) =>
      old.data != data ||
      old.color != color ||
      old.strokeWidth != strokeWidth ||
      old.squareCap != squareCap;
}

/// Spinning accent icon used for the inline loading states in Settings.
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
    final rect = Offset.zero & size;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect.deflate(1), angle, 1.8, false, paint);
  }

  @override
  bool shouldRepaint(_SpinnerPainter old) => old.angle != angle || old.color != color;
}
