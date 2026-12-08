import 'package:flutter/widgets.dart';

import '../../core/theme/motion.dart';
import '../../core/theme/token_scope.dart';

/// `.tg` — 54×32 toggle, 24 px knob travelling 22 px, spring at 0.45 s.
class ToggleSwitch extends StatelessWidget {
  const ToggleSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    this.width = 54,
    this.height = 32,
    this.knob = 24,
    this.travel = 22,
  });

  final bool value;
  final ValueChanged<bool> onChanged;
  final double width;
  final double height;
  final double knob;
  final double travel;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final knobColor = value ? t.onAccent : (t.tgKnobColor ?? t.text);
    return Semantics(
      toggled: value,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onChanged(!value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          width: width,
          height: height,
          decoration: BoxDecoration(
            color: value ? t.accent : t.surface2,
            borderRadius: BorderRadius.circular(t.rPill),
            border: t.bw > 0 ? Border.all(color: t.line, width: t.bw) : null,
          ),
          child: Stack(
            children: <Widget>[
              AnimatedPositioned(
                duration: const Duration(milliseconds: 450),
                curve: Motion.spring,
                left: 3 + (value ? travel : 0),
                top: 3,
                width: knob,
                height: knob,
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 300),
                  opacity: value ? 1 : .5,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: knobColor,
                      borderRadius: BorderRadius.circular(t.rPill),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
