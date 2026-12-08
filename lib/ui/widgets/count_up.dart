import 'package:flutter/widgets.dart';

import '../../core/theme/motion.dart';

/// `countUp()` — 800 ms ease-out cubic on first display of each number.
class CountUp extends StatefulWidget {
  const CountUp({
    super.key,
    required this.value,
    required this.style,
    this.suffix,
    this.suffixStyle,
    this.textAlign,
  });

  final int value;
  final TextStyle style;
  final String? suffix;
  final TextStyle? suffixStyle;
  final TextAlign? textAlign;

  @override
  State<CountUp> createState() => _CountUpState();
}

class _CountUpState extends State<CountUp> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: Motion.countUp);
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final reduce = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (reduce) {
      _c.value = 1;
    } else {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final n = (widget.value * Motion.easeOutCubic(_c.value)).round();
        return Text.rich(
          TextSpan(
            text: '$n',
            style: widget.style,
            children: <InlineSpan>[
              if (widget.suffix != null) TextSpan(text: widget.suffix, style: widget.suffixStyle),
            ],
          ),
          textAlign: widget.textAlign,
        );
      },
    );
  }
}
