import 'package:flutter/widgets.dart';

import '../../core/theme/motion.dart';

/// `.press` — scale 0.965 with a 0.22 s ease on every tappable.
class Press extends StatefulWidget {
  const Press({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.scale = .965,
    this.duration = Motion.press,
    this.enabled = true,
    this.fill = false,
    this.haptic,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double scale;
  final Duration duration;
  final bool enabled;
  final bool fill;
  final VoidCallback? haptic;

  @override
  State<Press> createState() => _PressState();
}

class _PressState extends State<Press> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final tappable = widget.enabled && (widget.onTap != null || widget.onLongPress != null);
    final content = AnimatedScale(
      scale: _down && tappable ? widget.scale : 1,
      duration: widget.duration,
      curve: Motion.ease,
      child: widget.child,
    );
    if (!tappable) return content;
    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _set(true),
        onTapUp: (_) => _set(false),
        onTapCancel: () => _set(false),
        onTap: widget.onTap == null
            ? null
            : () {
                widget.haptic?.call();
                widget.onTap!();
              },
        onLongPress: widget.onLongPress,
        child: content,
      ),
    );
  }
}
