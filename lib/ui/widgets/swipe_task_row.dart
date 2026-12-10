import 'package:flutter/widgets.dart';

import '../../core/icons/calyx_icon.dart';
import '../../core/theme/token_scope.dart';
import '../../core/theme/tokens.dart';

/// Natural horizontal swipe wrapper for task rows on Tasks and Agenda:
/// - Swipe right -> Complete / Reopen with haptic feedback
/// - Swipe left -> Reveal Tomorrow / Focus quick actions (or full-swipe to move)
class SwipeTaskRow extends StatefulWidget {
  const SwipeTaskRow({
    super.key,
    required this.child,
    required this.done,
    required this.onComplete,
    this.onTomorrow,
    this.onFocus,
    this.onThresholdHaptic,
    this.tomorrowLabel = 'Tmrw',
    this.borderRadius,
  });

  final Widget child;
  final bool done;
  final VoidCallback onComplete;
  final VoidCallback? onTomorrow;
  final VoidCallback? onFocus;
  final VoidCallback? onThresholdHaptic;
  final String tomorrowLabel;
  final BorderRadius? borderRadius;

  @override
  State<SwipeTaskRow> createState() => _SwipeTaskRowState();
}

class _SwipeTaskRowState extends State<SwipeTaskRow> {
  double _dx = 0;
  bool _dragging = false;
  bool _crossedRight = false;
  bool _crossedLeft = false;

  static const double _rightCompleteThreshold = 68;
  static const double _leftRevealWidth = 148;
  static const double _leftRevealThreshold = 52;
  static const double _leftFullSwipeThreshold = 176;

  void _closeDrawer() {
    if (_dx == 0) return;
    setState(() {
      _dx = 0;
      _crossedRight = false;
      _crossedLeft = false;
    });
  }

  void _onDragStart(DragStartDetails _) {
    _dragging = true;
    _crossedRight = _dx >= _rightCompleteThreshold;
    _crossedLeft = _dx <= -_leftRevealThreshold;
  }

  void _onDragUpdate(DragUpdateDetails d) {
    final minX = (widget.onTomorrow != null || widget.onFocus != null) ? -196.0 : 0.0;
    final next = (_dx + d.delta.dx).clamp(minX, 124.0);
    if (next >= _rightCompleteThreshold && !_crossedRight) {
      _crossedRight = true;
      widget.onThresholdHaptic?.call();
    } else if (next < _rightCompleteThreshold) {
      _crossedRight = false;
    }
    if (next <= -_leftRevealThreshold && !_crossedLeft && minX < 0) {
      _crossedLeft = true;
      widget.onThresholdHaptic?.call();
    } else if (next > -_leftRevealThreshold) {
      _crossedLeft = false;
    }
    setState(() => _dx = next);
  }

  void _onDragEnd(DragEndDetails d) {
    _dragging = false;
    final vx = d.velocity.pixelsPerSecond.dx;
    if (_dx >= _rightCompleteThreshold || (vx > 520 && _dx > 24)) {
      _closeDrawer();
      widget.onComplete();
      return;
    }
    if (widget.onTomorrow != null && _dx <= -_leftFullSwipeThreshold) {
      _closeDrawer();
      widget.onTomorrow!();
      return;
    }
    if (_dx <= -_leftRevealThreshold || (vx < -480 && _dx < -18)) {
      if (widget.onTomorrow != null || widget.onFocus != null) {
        setState(() => _dx = -_leftRevealWidth);
        return;
      }
    }
    _closeDrawer();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final radius = widget.borderRadius ?? BorderRadius.circular(t.rLg);

    return ClipRRect(
      borderRadius: radius,
      child: Stack(
        children: <Widget>[
          if (_dx > 0)
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: t.accentSoft.withValues(alpha: (_dx / _rightCompleteThreshold).clamp(0.45, 1.0)),
                ),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 18),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        CalyxIcon('check', size: 18, color: t.accent),
                        const SizedBox(width: 6),
                        Text(
                          widget.done ? 'Reopen' : 'Done',
                          style: context.tx.body(13, weight: FontWeight.w700, color: t.accent),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          if (_dx < 0)
            Positioned.fill(
              child: ColoredBox(
                color: t.surface2,
                child: Align(
                  alignment: Alignment.centerRight,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        if (widget.onTomorrow != null)
                          GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () {
                              _closeDrawer();
                              widget.onTomorrow!();
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                              decoration: BoxDecoration(
                                color: CalyxTokens.mixTransparent(t.md, 16),
                                borderRadius: BorderRadius.circular(t.rMd),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  CalyxIcon('cal', size: 14, color: t.md),
                                  const SizedBox(width: 5),
                                  Text(
                                    widget.tomorrowLabel,
                                    style: context.tx.body(12.5, weight: FontWeight.w700, color: t.md),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        if (widget.onTomorrow != null && widget.onFocus != null) const SizedBox(width: 6),
                        if (widget.onFocus != null)
                          GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () {
                              _closeDrawer();
                              widget.onFocus!();
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                              decoration: BoxDecoration(
                                color: t.accent,
                                borderRadius: BorderRadius.circular(t.rMd),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  CalyxIcon('clock', size: 14, color: t.onAccent),
                                  const SizedBox(width: 5),
                                  Text(
                                    'Focus',
                                    style: context.tx.body(12.5, weight: FontWeight.w700, color: t.onAccent),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          AnimatedContainer(
            duration: _dragging ? Duration.zero : const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            transform: Matrix4.translationValues(_dx, 0, 0),
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: _dx != 0 ? _closeDrawer : null,
              onHorizontalDragStart: _onDragStart,
              onHorizontalDragUpdate: _onDragUpdate,
              onHorizontalDragEnd: _onDragEnd,
              onHorizontalDragCancel: _closeDrawer,
              child: widget.child,
            ),
          ),
        ],
      ),
    );
  }
}
