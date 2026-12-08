import 'package:flutter/widgets.dart';

import '../../core/icons/calyx_icon.dart';
import '../../core/theme/motion.dart';
import '../../core/theme/token_scope.dart';
import 'press.dart';

/// `.ibtn` — 44 px square icon button with the per-theme radius.
class IconBtn extends StatelessWidget {
  const IconBtn({
    super.key,
    required this.icon,
    required this.onTap,
    this.label,
    this.size = 44,
    this.iconSize = 20,
    this.background,
    this.color,
  });

  final String icon;
  final VoidCallback onTap;
  final String? label;
  final double size;
  final double iconSize;
  final Color? background;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final radius = t.ibtnRadius ?? t.rPill;
    return Semantics(
      label: label,
      button: true,
      child: Press(
        onTap: onTap,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: background ?? t.surface,
            borderRadius: BorderRadius.circular(radius),
            border: t.bw > 0 ? Border.all(color: t.line, width: t.bw) : null,
            boxShadow: background != null ? null : t.shadows,
          ),
          child: Center(child: CalyxIcon(icon, size: iconSize, color: color ?? t.text)),
        ),
      ),
    );
  }
}

/// `.pillbtn` — 44 px text button used by the calendar header.
class PillBtn extends StatelessWidget {
  const PillBtn({super.key, required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Press(
      onTap: onTap,
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(t.rPill),
          border: t.bw > 0 ? Border.all(color: t.line, width: t.bw) : null,
          boxShadow: t.shadows,
        ),
        alignment: Alignment.center,
        child: Text(label, style: context.tx.pillBtn.copyWith(color: t.text)),
      ),
    );
  }
}

/// `.mhead .nav button` — 38 px chevron button.
class NavChevron extends StatelessWidget {
  const NavChevron({super.key, required this.icon, required this.label, required this.onTap});
  final String icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final radius = t.mheadNavRadius ?? t.rPill;
    return Semantics(
      label: label,
      button: true,
      child: Press(
        onTap: onTap,
        child: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: t.surface,
            borderRadius: BorderRadius.circular(radius),
            border: t.bw > 0 ? Border.all(color: t.line, width: t.bw) : null,
          ),
          child: Center(child: CalyxIcon(icon, size: 18, color: t.text)),
        ),
      ),
    );
  }
}

/// `.ghost` — full width surface2 row with a centered label and optional
/// chevrons.
class GhostButton extends StatelessWidget {
  const GhostButton({super.key, required this.label, required this.onTap, this.leadingIcon, this.trailingIcon});
  final String label;
  final VoidCallback onTap;
  final String? leadingIcon;
  final String? trailingIcon;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Press(
      onTap: onTap,
      child: Container(
        height: 46,
        decoration: BoxDecoration(color: t.surface2, borderRadius: BorderRadius.circular(t.rPill)),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            if (leadingIcon != null) ...<Widget>[
              CalyxIcon(leadingIcon!, size: 16, color: t.muted),
              const SizedBox(width: 6),
            ],
            Text(label, style: context.tx.ghost),
            if (trailingIcon != null) ...<Widget>[
              const SizedBox(width: 6),
              CalyxIcon(trailingIcon!, size: 16, color: t.muted),
            ],
          ],
        ),
      ),
    );
  }
}

/// Spinning accent spinner for the inline Settings loading rows.
class InlineSpinner extends StatelessWidget {
  const InlineSpinner({super.key, this.size = 14});
  final double size;

  @override
  Widget build(BuildContext context) => CalyxSpinner(size: size, color: context.t.accent);

  static const Duration spin = Motion.themeReveal;
}
