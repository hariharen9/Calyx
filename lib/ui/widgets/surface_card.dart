import 'package:flutter/widgets.dart';

import '../../core/theme/token_scope.dart';
import '../../core/theme/tokens.dart';

/// `.card` — themed container with radius, border, shadow and background.
class SurfaceCard extends StatelessWidget {
  const SurfaceCard({
    super.key,
    required this.child,
    this.color,
    this.borderColor,
    this.radius,
    this.shadows,
    this.padding,
    this.borderWidth,
    this.clip = false,
  });

  final Widget child;
  final Color? color;
  final Color? borderColor;
  final double? radius;
  final List<BoxShadow>? shadows;
  final EdgeInsetsGeometry? padding;
  final double? borderWidth;
  final bool clip;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final r = radius ?? t.rLg;
    final bw = borderWidth ?? t.bw;
    final bg = color ?? t.surface;
    final border = bw > 0 ? Border.all(color: borderColor ?? t.line, width: bw) : null;
    final box = Padding(
      padding: padding ?? EdgeInsets.zero,
      child: clip
          ? ClipRRect(borderRadius: BorderRadius.circular(r), child: child)
          : child,
    );
    // Plain `Container` with a decoration paints the shadow through the
    // default **fill** compound path, which physical-shape clips with
    // antialiasing so blurred edges no longer read as opaque rectangles.
    return DecoratedBox(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(r),
        border: border,
        boxShadow: shadows ?? t.shadows,
      ),
      child: box,
    );
  }
}

/// `.sheet` / `.page` background styles share this radius helper.
BorderRadius sheetTopRadius(CalyxTokens t) => BorderRadius.vertical(top: Radius.circular(t.rLg + 6));
