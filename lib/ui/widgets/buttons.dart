import '../../core/icons/calyx_icon.dart';
import '../../core/theme/token_scope.dart';
import '../../core/theme/tokens.dart';
import 'press.dart';
import 'package:flutter/widgets.dart';

/// `.addbtn` — accent-soft pill; editorial inverts to solid accent.
class AddButton extends StatelessWidget {
  const AddButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.color,
    this.background,
  });

  final String label;
  final VoidCallback onTap;
  final String? icon;
  final Color? color;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final fg = color ?? (t.id == 'editorial' ? const Color(0xFFFFFFFF) : t.accent);
    final bg = background ?? (t.id == 'editorial' ? t.accent : t.accentSoft);
    return Press(
      onTap: onTap,
      child: Container(
        height: 38,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(t.rPill)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (icon != null) ...<Widget>[
              CalyxIcon(icon!, size: 16, color: fg),
              const SizedBox(width: 6),
            ],
            Text(label, style: context.tx.addBtn.copyWith(color: fg)),
          ],
        ),
      ),
    );
  }
}

/// `.chip` — used for quick date choices and the agenda filters.
class CalyxChip extends StatelessWidget {
  const CalyxChip({
    super.key,
    required this.label,
    required this.onTap,
    this.selected = false,
    this.icon,
    this.background,
    this.foreground,
    this.fontSize = 13.5,
    this.height = 38,
    this.padding = const EdgeInsets.symmetric(horizontal: 16),
  });

  final String label;
  final VoidCallback onTap;
  final bool selected;
  final String? icon;
  final Color? background;
  final Color? foreground;
  final double fontSize;
  final double height;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final fg = foreground ?? (selected ? t.onAccent : t.muted);
    return Press(
      scale: .94,
      onTap: onTap,
      child: Container(
        height: height,
        padding: padding,
        decoration: BoxDecoration(
          color: background ?? (selected ? t.accent : t.surface),
          borderRadius: BorderRadius.circular(t.rPill),
          border: background != null || selected || t.bw == 0 ? null : Border.all(color: t.line, width: t.bw),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (icon != null) ...<Widget>[
              CalyxIcon(icon!, size: 16, color: selected ? t.onAccent : t.accent),
              const SizedBox(width: 8),
            ],
            Text(label, maxLines: 1, style: context.tx.body(fontSize, weight: FontWeight.w700, color: fg)),
          ],
        ),
      ),
    );
  }
}

/// `.btn` / `.btn.sec` / `.btn.dng` / `.btn.sm`.
enum BtnKind { primary, secondary, danger }

class CalyxButton extends StatelessWidget {
  const CalyxButton({
    super.key,
    required this.label,
    required this.onTap,
    this.kind = BtnKind.primary,
    this.small = false,
    this.icon,
    this.expand = true,
  });

  final String label;
  final VoidCallback onTap;
  final BtnKind kind;
  final bool small;
  final String? icon;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    late Color bg;
    late Color fg;
    Color? border;
    switch (kind) {
      case BtnKind.primary:
        bg = t.accent;
        fg = t.onAccent;
        border = t.bw > 0 ? t.line : null;
      case BtnKind.secondary:
        bg = t.surface;
        fg = t.text;
        border = t.bw > 0 ? t.line : null;
      case BtnKind.danger:
        bg = const Color(0x00000000);
        fg = t.hi;
        border = CalyxTokens.mixTransparent(t.hi, 40);
    }
    final radius = t.btnRadius ?? t.rPill;
    return Press(
      onTap: onTap,
      scale: .97,
      child: Container(
        height: small ? 46 : 54,
        width: expand ? double.infinity : null,
        padding: expand ? null : const EdgeInsets.symmetric(horizontal: 20),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(radius),
          border: (border != null && border.a > 0)
              ? Border.all(color: border, width: kind == BtnKind.danger ? 1 : (t.bw > 0 ? t.bw : 1))
              : null,
          boxShadow: kind == BtnKind.primary ? t.shadows : null,
        ),
        alignment: Alignment.center,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            if (icon != null) ...<Widget>[
              CalyxIcon(icon!, size: small ? 17 : 20, color: fg),
              const SizedBox(width: 8),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.tx.btn.copyWith(fontSize: small ? 14.5 : 16, color: fg),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
