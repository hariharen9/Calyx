import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../core/theme/motion.dart';

/// `.entering .stg` — rise from 14 px with fade over 0.55 s, delayed by
/// `i * 55ms`. Recreated (with a fresh key) only on tab navigation.
class Staggered extends StatefulWidget {
  const Staggered({super.key, required this.index, required this.child, this.active = true});

  final int index;
  final Widget child;
  final bool active;

  @override
  State<Staggered> createState() => _StaggeredState();
}

class _StaggeredState extends State<Staggered> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: Motion.stagger);
  Timer? _delay;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _run();
  }

  void _run() {
    final reduce = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (!widget.active || reduce) {
      _c.value = 1;
      return;
    }
    _c.value = 0;
    _delay = Timer(Motion.staggerStep * widget.index, () {
      if (mounted) _c.forward();
    });
  }

  @override
  void dispose() {
    _delay?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (context, child) {
        final v = Motion.ease.transform(_c.value);
        return Opacity(
          opacity: v,
          child: Transform.translate(offset: Offset(0, 14 * (1 - v)), child: child),
        );
      },
    );
  }
}
