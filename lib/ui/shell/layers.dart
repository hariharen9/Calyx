import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/widgets.dart';

import '../../core/theme/motion.dart';
import '../../core/theme/token_scope.dart';
import '../../core/theme/tokens.dart';
import '../widgets/surface_card.dart';

/// `#overlays` page layer — slides in from the right over 0.5 s (`--ease`),
/// used by the log page and Settings.
class PageLayer extends StatefulWidget {
  const PageLayer({super.key, required this.child});

  final Widget child;

  @override
  State<PageLayer> createState() => _PageLayerState();
}

class _PageLayerState extends State<PageLayer> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: Motion.page);

  @override
  void initState() {
    super.initState();
    _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return AnimatedBuilder(
      animation: _c,
      builder: (context, child) {
        final v = Motion.ease.transform(_c.value);
        return Transform.translate(offset: Offset(392 * (1 - v), 0), child: child);
      },
      child: Container(color: t.bg, child: widget.child),
    );
  }
}

/// `.layer` — bottom sheet host: dim backdrop, translateY entrance, drag to
/// dismiss past 110 px and `viewInsets` keyboard handling.
class SheetLayer extends StatefulWidget {
  const SheetLayer({
    super.key,
    required this.child,
    required this.onDismiss,
    this.maxHeightFactor = .9,
  });

  final Widget child;
  final VoidCallback onDismiss;
  final double maxHeightFactor;

  @override
  State<SheetLayer> createState() => _SheetLayerState();
}

class _SheetLayerState extends State<SheetLayer> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: Motion.sheet);
  double _dy = 0;

  @override
  void initState() {
    super.initState();
    _c.forward();
  }

  Future<void> dismiss() async {
    if (!_c.isAnimating && _c.value == 0) return;
    await _c.reverse();
    widget.onDismiss();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _onDragUpdate(DragUpdateDetails d) {
    if (d.delta.dy <= 0 && _dy <= 0) return;
    setState(() => _dy = (_dy + d.delta.dy).clamp(0.0, 600.0));
  }

  void _onDragEnd(DragEndDetails d) {
    if (_dy > 110) {
      dismiss();
    } else {
      setState(() => _dy = 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final size = MediaQuery.sizeOf(context);
    final height = size.height;
    final isWideWeb = kIsWeb && size.width >= 760;
    return AnimatedBuilder(
      animation: _c,
      builder: (context, child) {
        final v = Motion.ease.transform(_c.value.clamp(0.0, 1.0));
        return Stack(
          fit: StackFit.expand,
          children: <Widget>[
            GestureDetector(
              onTap: dismiss,
              child: ColoredBox(color: t.backdrop.withValues(alpha: t.backdrop.a * v)),
            ),
            if (isWideWeb)
              Center(
                child: Padding(
                  padding: EdgeInsets.only(bottom: keyboard, left: 24, right: 24),
                  child: Transform.scale(
                    scale: 0.96 + 0.04 * v,
                    child: Opacity(opacity: v, child: child),
                  ),
                ),
              )
            else
              Positioned(
                left: 0,
                right: 0,
                bottom: keyboard,
                child: Transform.translate(
                  offset: Offset(0, (1 - v) * (height * widget.maxHeightFactor + 60) + _dy),
                  child: child,
                ),
              ),
          ],
        );
      },
      child: GestureDetector(
        onVerticalDragUpdate: isWideWeb ? null : _onDragUpdate,
        onVerticalDragEnd: isWideWeb ? null : _onDragEnd,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: isWideWeb ? 560 : double.infinity,
            maxHeight: (height - keyboard) * (isWideWeb ? 0.86 : widget.maxHeightFactor),
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: t.bg,
              border: t.bw > 0
                  ? (isWideWeb ? Border.all(color: t.line, width: t.bw) : Border(top: BorderSide(color: t.line, width: t.bw)))
                  : null,
              borderRadius: isWideWeb ? BorderRadius.circular(t.rLg) : sheetTopRadius(t),
              boxShadow: isWideWeb
                  ? const <BoxShadow>[
                      BoxShadow(color: Color.fromRGBO(0, 0, 0, .28), offset: Offset(0, 24), blurRadius: 60, spreadRadius: -14),
                    ]
                  : null,
            ),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

/// `.grab` — the sticky 42 × 5 drag handle.
class GrabHandle extends StatelessWidget {
  const GrabHandle({super.key});
  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Center(
        child: Container(
          width: 42,
          height: 5,
          decoration: BoxDecoration(
            // `filter: brightness(.9)` on the hair color
            color: Color.from(
              alpha: t.grabColor.a,
              red: t.grabColor.r * .9,
              green: t.grabColor.g * .9,
              blue: t.grabColor.b * .9,
            ),
            borderRadius: BorderRadius.circular(3),
          ),
        ),
      ),
    );
  }
}

/// Measured shell constants (dock, quick-add, scroll padding).
class ShellMetrics {
  const ShellMetrics._();
  static const double dockHeight = 66;
  static const double dockBottom = 14;
  static const double quickAddBottom = 92;
  static const double viewBottomPad = 150;
}

/// A `BoxDecoration` for the sheet body.
BoxDecoration sheetDecoration(CalyxTokens t) => BoxDecoration(
      color: t.bg,
      border: t.bw > 0 ? Border(top: BorderSide(color: t.line, width: t.bw)) : null,
      borderRadius: sheetTopRadius(t),
    );
