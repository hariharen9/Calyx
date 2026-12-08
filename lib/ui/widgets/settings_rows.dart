import 'package:flutter/widgets.dart';

import '../../core/icons/calyx_icon.dart';
import '../../core/theme/token_scope.dart';
import 'press.dart';
import 'seg_control.dart';
import 'toggle_switch.dart';

/// `.ssec` — muted section label above a group of settings rows.
class Ssec extends StatelessWidget {
  const Ssec(this.label, {super.key});
  final String label;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(6, 20, 6, 8),
        child: Text(label, style: context.tx.ssec),
      );
}

/// `.srow` — title/sub on the left, any control on the right.
class Srow extends StatelessWidget {
  const Srow({
    super.key,
    required this.title,
    this.sub,
    this.trailing,
    this.onTap,
    this.titleColor,
  });

  final String title;
  final String? sub;
  final Widget? trailing;
  final VoidCallback? onTap;
  final Color? titleColor;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final content = Container(
      padding: EdgeInsets.symmetric(horizontal: t.pad, vertical: 14),
      child: Row(
        children: <Widget>[
          Expanded(child: TitleSub(title: title, sub: sub, titleColor: titleColor)),
          if (trailing != null) ...<Widget>[const SizedBox(width: 12), trailing!],
        ],
      ),
    );
    if (onTap == null) return content;
    return Press(scale: .99, onTap: onTap, child: content);
  }
}

/// `.srow.col` — stacked: title/sub then the control underneath.
class SrowCol extends StatelessWidget {
  const SrowCol({super.key, required this.title, this.sub, required this.child});

  final String title;
  final String? sub;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: t.pad, vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          TitleSub(title: title, sub: sub),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}

class TitleSub extends StatelessWidget {
  const TitleSub({super.key, required this.title, this.sub, this.titleColor});
  final String title;
  final String? sub;
  final Color? titleColor;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(title, style: context.tx.srowTitle.copyWith(color: titleColor ?? t.text)),
        if (sub != null)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(sub!, style: context.tx.srowSmall),
          ),
      ],
    );
  }
}

/// Footer of a card with two `.addbtn`s side by side.
class RowActions extends StatelessWidget {
  const RowActions({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (var i = 0; i < children.length; i++) ...<Widget>[
            if (i > 0) const SizedBox(width: 8),
            children[i],
          ],
        ],
      );
}

/// `.tg` wrapper that follows [value] without rebuilding the row layout.
class Tg extends StatelessWidget {
  const Tg({super.key, required this.on, required this.onChanged});
  final bool on;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => ToggleSwitch(value: on, onChanged: onChanged);
}

/// Chevron used at the end of tappable settings rows.
class SrowChevron extends StatelessWidget {
  const SrowChevron({super.key});
  @override
  Widget build(BuildContext context) => CalyxIcon('chevR', size: 18, color: context.t.muted);
}

/// Segmented control with the settings row margin removed.
class RowSeg extends StatelessWidget {
  const RowSeg({super.key, required this.options, required this.value, required this.onChanged});
  final List<SegOption> options;
  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => InlineSeg(options: options, value: value, onChanged: onChanged);
}

/// Hairline colour used between rows (`+ .srow { border-top }`).
Color hairline(BuildContext context) => context.t.hair;

/// Card border width helpers shared by settings sections.
double settingsBorder(BuildContext context) => context.t.bw;
