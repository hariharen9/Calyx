import 'package:flutter/widgets.dart';

import '../../core/theme/motion.dart';
import '../../core/theme/token_scope.dart';
import '../../core/theme/tokens.dart';

/// `.chk` — custom checkbox with the stroke-draw check and the `pop` bounce.
class CheckBox extends StatefulWidget {
  const CheckBox({
    super.key,
    required this.checked,
    required this.onTap,
    this.size = 26,
  });

  final bool checked;
  final VoidCallback onTap;
  final double size;

  @override
  State<CheckBox> createState() => _CheckBoxState();
}

class _CheckBoxState extends State<CheckBox> with TickerProviderStateMixin {
  late final AnimationController _draw = AnimationController(
    vsync: this,
    duration: Motion.checkDraw,
    value: widget.checked ? 1 : 0,
  );
  late final AnimationController _pop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 400),
    value: 1,
  );
  late final Animation<double> _popScale = TweenSequence<double>(<TweenSequenceItem<double>>[
    TweenSequenceItem(
      tween: Tween<double>(begin: 1, end: 1.28).chain(CurveTween(curve: const Cubic(.34, 1.5, .5, 1))),
      weight: 40,
    ),
    TweenSequenceItem(tween: Tween<double>(begin: 1.28, end: 1), weight: 60),
  ]).animate(_pop);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _draw.value = widget.checked ? 1 : 0;
      _pop.value = 1;
    }
  }

  @override
  void didUpdateWidget(covariant CheckBox old) {
    super.didUpdateWidget(old);
    if (old.checked != widget.checked) {
      final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
      if (reduce) {
        _draw.value = widget.checked ? 1 : 0;
        _pop.value = 1;
      } else {
        if (widget.checked) {
          _draw.forward();
        } else {
          _draw.reverse();
        }
        _pop.forward(from: 0);
      }
    }
  }

  @override
  void dispose() {
    _draw.dispose();
    _pop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final radius = t.rChk < 0 ? widget.size / 2 : t.rChk;
    return Semantics(
      checked: widget.checked,
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: ScaleTransition(
          scale: _popScale,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            curve: Motion.ease,
            width: widget.size,
            height: widget.size,
            decoration: BoxDecoration(
              color: widget.checked ? t.accent : const Color(0x00000000),
              borderRadius: BorderRadius.circular(radius),
              border: Border.all(
                color: widget.checked ? t.accent : CalyxTokens.mixTransparent(t.muted, 70),
                width: 2,
              ),
            ),
            child: Center(
              child: CustomPaint(
                size: Size(widget.size * 16 / 26, widget.size * 16 / 26),
                painter: CheckPainter(progress: _draw, color: t.onAccent),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The stroke-draw check (`.chk svg` dash offset animation).
class CheckPainter extends CustomPainter {
  CheckPainter({required this.progress, required this.color}) : super(repaint: progress);

  final Animation<double> progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = progress.value;
    if (p <= .001) return;
    // Path M5 12.5 l4.5 4.5 L19 7.5 on a 24 grid.
    final s = size.width / 24;
    final path = Path()
      ..moveTo(5 * s, 12.5 * s)
      ..lineTo(9.5 * s, 17 * s)
      ..lineTo(19 * s, 7.5 * s);
    final metric = path.computeMetrics().first;
    final drawn = metric.extractPath(0, metric.length * p);
    canvas.drawPath(
      drawn,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.2 * s
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(CheckPainter old) => old.color != color;
}
