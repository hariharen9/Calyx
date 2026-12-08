import 'package:flutter/widgets.dart';

import '../../core/theme/motion.dart';
import '../../core/theme/token_scope.dart';

class SegOption {
  const SegOption(this.value, this.label, {this.badge});
  final String value;
  final String label;
  final int? badge;
}

/// `.seg` — an opaque segmented control. The track uses the theme's `--seg-bg`
/// so scrolling content never shows through it, the thumb is `(100% − 8) / n`
/// wide and slides with the spring curve, and the labels sit above both.
class SegControl extends StatelessWidget {
  const SegControl({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    this.small = false,
    this.margin = const EdgeInsets.only(bottom: 14),
    this.onHaptic,
    this.thumbRadius,
    this.pad = 4,
  });

  final List<SegOption> options;
  final String value;
  final ValueChanged<String> onChanged;
  final bool small;
  final EdgeInsetsGeometry margin;
  final VoidCallback? onHaptic;
  final double? thumbRadius;
  final double pad;

  static const double _height = 38;
  static const double _smallHeight = 36;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final n = options.length;
    final current = options.indexWhere((o) => o.value == value);
    final index = current < 0 ? 0 : current;
    final height = small ? _smallHeight : _height;
    final radius = thumbRadius ?? t.rPill;
    final inner = t.bw; // border inset so the thumb never covers the stroke

    return Padding(
      padding: margin,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: t.segBg,
          borderRadius: BorderRadius.circular(t.rPill),
          border: t.bw > 0 ? Border.all(color: t.line, width: t.bw) : null,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(t.rPill),
          child: SizedBox(
            height: height + pad * 2 + inner * 2,
            child: ColoredBox(
              color: t.segBg,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final thumbWidth = (constraints.maxWidth - (pad + inner) * 2) / n;
                  return Stack(
                    children: <Widget>[
                      AnimatedPositioned(
                        duration: Motion.segThumb,
                        curve: Motion.spring,
                        left: inner + pad + index * thumbWidth,
                        top: inner + pad,
                        bottom: inner + pad,
                        width: thumbWidth,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: t.segThumb,
                            borderRadius: BorderRadius.circular(radius),
                            boxShadow: t.segThumbShadow ?? t.shadows,
                          ),
                        ),
                      ),
                      Positioned.fill(
                        child: Padding(
                          padding: EdgeInsets.symmetric(horizontal: inner, vertical: inner),
                          child: Row(
                            children: <Widget>[
                              for (var i = 0; i < n; i++)
                                Expanded(
                                  child: Semantics(
                                    selected: options[i].value == value,
                                    button: true,
                                    child: GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      onTap: () {
                                        onHaptic?.call();
                                        onChanged(options[i].value);
                                      },
                                      child: _SegLabel(
                                        option: options[i],
                                        selected: options[i].value == value,
                                        small: small,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SegLabel extends StatelessWidget {
  const _SegLabel({required this.option, required this.selected, required this.small});

  final SegOption option;
  final bool selected;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final color = selected ? t.segOn : t.muted;
    final labelStyle = small
        ? context.tx.body(11.5, weight: FontWeight.w700).copyWith(color: color)
        : context.tx.seg.copyWith(color: color);
    final badgeStyle = (small ? context.tx.body(11, weight: FontWeight.w700) : context.tx.segCount)
        .copyWith(color: color.withValues(alpha: .7));
    return Center(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Flexible(
            child: Text(
              option.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: labelStyle,
            ),
          ),
          if (option.badge != null) ...<Widget>[
            const SizedBox(width: 4),
            Text('${option.badge}', style: badgeStyle),
          ],
        ],
      ),
    );
  }
}

/// `.seg` constrained inside a `.srow` (`min-width: 176px`, no margin).
class InlineSeg extends StatelessWidget {
  const InlineSeg({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    this.onHaptic,
    this.minWidth = 176,
  });

  final List<SegOption> options;
  final String value;
  final ValueChanged<String> onChanged;
  final VoidCallback? onHaptic;
  final double minWidth;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(minWidth: minWidth),
      child: SegControl(
        options: options,
        value: value,
        onChanged: onChanged,
        small: true,
        margin: EdgeInsets.zero,
        onHaptic: onHaptic,
      ),
    );
  }
}
