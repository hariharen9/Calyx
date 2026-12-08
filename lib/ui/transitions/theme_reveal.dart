import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Circular theme reveal: a full-screen overlay that holds a snapshot of the
/// interface taken *before* the theme changed and clips it away from the tap
/// point over 700 ms, uncovering the already-switched live UI underneath.
class ThemeRevealOverlay extends StatefulWidget {
  const ThemeRevealOverlay({
    super.key,
    required this.snapshot,
    required this.origin,
    required this.onDone,
  });

  final ui.Image snapshot;

  /// Tap position in the overlay's own coordinates.
  final Offset origin;
  final VoidCallback onDone;

  /// Captures the app root behind [key]. Returns null when the tree has not
  /// painted yet (nothing has been drawn, so there is nothing to reveal over).
  static Future<ui.Image?> capture(GlobalKey key, double pixelRatio) async {
    final boundary = key.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null || !boundary.hasSize || boundary.size.isEmpty) return null;
    if (boundary.debugNeedsPaint) return null;
    try {
      return await boundary.toImage(pixelRatio: pixelRatio);
    } on Object {
      return null;
    }
  }

  @override
  State<ThemeRevealOverlay> createState() => _ThemeRevealOverlayState();
}

class _ThemeRevealOverlayState extends State<ThemeRevealOverlay> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  )..forward().whenComplete(widget.onDone);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final t = const Cubic(.4, 0, .2, 1).transform(_c.value);
        // The radius must cover the farthest corner from the tap point.
        final dx = math.max(widget.origin.dx, size.width - widget.origin.dx);
        final dy = math.max(widget.origin.dy, size.height - widget.origin.dy);
        final maxRadius = math.sqrt(dx * dx + dy * dy);
        return ClipPath(
          clipper: _HoleClipper(origin: widget.origin, radius: maxRadius * t),
          child: RawImage(image: widget.snapshot, fit: BoxFit.fill, width: size.width, height: size.height),
        );
      },
    );
  }
}

class _HoleClipper extends CustomClipper<Path> {
  _HoleClipper({required this.origin, required this.radius});
  final Offset origin;
  final double radius;

  @override
  Path getClip(Size size) => Path()
    ..fillType = PathFillType.evenOdd
    ..addRect(Offset.zero & size)
    ..addOval(Rect.fromCircle(center: origin, radius: math.max(0, radius)));

  @override
  bool shouldReclip(_HoleClipper old) => old.radius != radius || old.origin != origin;
}
