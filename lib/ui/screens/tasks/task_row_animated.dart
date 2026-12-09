import 'package:flutter/widgets.dart';
import '../screen_exports.dart';

/// Task row wrapped in the mock's `leaving` collapse: the row is measured,
/// clamped to its height and then animated to zero over 0.38 s.

class AnimatedTaskRow extends StatefulWidget {
  const AnimatedTaskRow({
    super.key,
    required this.item,
    required this.today,
    required this.compact,
    required this.showTopBorder,
    required this.leaving,
    required this.onTap,
    required this.onToggle,
    this.onSubCheck,
    this.showSubs = false,
    this.onToggleSubs,
  });

  final Item item;
  final String today;
  final bool compact;
  final bool showTopBorder;
  final bool leaving;
  final VoidCallback onTap;
  final VoidCallback onToggle;
  final void Function(int index)? onSubCheck;
  final bool showSubs;
  final VoidCallback? onToggleSubs;

  @override
  State<AnimatedTaskRow> createState() => _AnimatedTaskRowState();
}

class _AnimatedTaskRowState extends State<AnimatedTaskRow> {
  bool _collapsed = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // MediaQuery can only be read from here (or build), never initState.
    if (widget.leaving && !_collapsed) _syncLeaving();
  }

  @override
  void didUpdateWidget(covariant AnimatedTaskRow old) {
    super.didUpdateWidget(old);
    if (old.leaving != widget.leaving) _syncLeaving();
  }

  void _syncLeaving() {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (widget.leaving && !_collapsed) {
      if (reduce) {
        _collapsed = true;
      } else {
        Future<void>.microtask(() {
          if (mounted) setState(() => _collapsed = true);
        });
      }
    } else if (!widget.leaving && _collapsed) {
      _collapsed = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return TaskRowView(
      item: widget.item,
      today: widget.today,
      compact: widget.compact,
      showTopBorder: widget.showTopBorder,
      leaving: _collapsed,
      onTap: widget.onTap,
      onToggle: widget.onToggle,
      onSubCheck: widget.onSubCheck,
      showSubs: widget.showSubs,
      onToggleSubs: widget.onToggleSubs,
    );
  }
}
