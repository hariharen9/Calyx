import 'package:flutter/widgets.dart';


import '../../core/icons/calyx_icon.dart';
import '../../core/theme/token_scope.dart';
import 'press.dart';

/// `.inp` variants that open a picker instead of a keyboard.
class PickerInp extends StatelessWidget {
  const PickerInp({
    super.key,
    required this.kind,
    required this.value,
    required this.onTap,
    this.placeholder,
    this.height = 50,
  });

  /// 'date' or 'time' (kept as a string so this file stays dependency light).
  final String kind;
  final String value;
  final VoidCallback onTap;
  final String? placeholder;
  final double height;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final filled = value.isNotEmpty;
    return Press(
      onTap: onTap,
      child: Container(
        height: height,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(t.rMd),
          border: Border.all(color: t.line, width: t.id == 'editorial' ? 2 : t.bw),
        ),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Text(
                filled ? value : (placeholder ?? ''),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.tx.inp.copyWith(color: filled ? t.text : t.muted),
              ),
            ),
            CalyxIcon(kind == 'date' ? 'cal' : 'clock', size: 18, color: t.muted),
          ],
        ),
      ),
    );
  }
}

/// `.fld` — label plus field, 14 px bottom margin.
class Fld extends StatelessWidget {
  const Fld({super.key, required this.label, required this.child, this.margin = const EdgeInsets.only(bottom: 14)});

  final String label;
  final Widget child;
  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: margin,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Padding(padding: const EdgeInsets.only(bottom: 6), child: Text(label, style: context.tx.fld)),
          child,
        ],
      ),
    );
  }
}

/// `select.inp` — styled field that opens a small popup menu.
class SelectInp extends StatelessWidget {
  const SelectInp({
    super.key,
    required this.value,
    required this.options,
    required this.onChanged,
    this.height = 50,
  });

  final String value;
  final List<(String, String)> options;
  final ValueChanged<String> onChanged;
  final double height;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    String label = value;
    for (final o in options) {
      if (o.$1 == value) label = o.$2;
    }
    return TapRegion(
      child: PopupMenuAnchor(
        options: options,
        onSelected: onChanged,
        child: Container(
          height: height,
          padding: const EdgeInsets.only(left: 14, right: 38),
          decoration: BoxDecoration(
            color: t.surface,
            borderRadius: BorderRadius.circular(t.rMd),
            border: Border.all(color: t.line, width: t.id == 'editorial' ? 2 : t.bw),
          ),
          alignment: Alignment.centerLeft,
          child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tx.inp.copyWith(color: t.text)),
        ),
      ),
    );
  }
}

/// Minimal anchor that shows the options in a themed overlay below the field.
class PopupMenuAnchor extends StatefulWidget {
  const PopupMenuAnchor({super.key, required this.child, required this.options, required this.onSelected});

  final Widget child;
  final List<(String, String)> options;
  final ValueChanged<String> onSelected;

  @override
  State<PopupMenuAnchor> createState() => _PopupMenuAnchorState();
}

class _PopupMenuAnchorState extends State<PopupMenuAnchor> {
  final LayerLink _link = LayerLink();
  OverlayEntry? _entry;

  void _open() {
    final t = context.t;
    _entry = OverlayEntry(
      builder: (context) => Positioned.fill(
        child: Stack(
          children: <Widget>[
            Positioned.fill(
              child: GestureDetector(onTap: _close, child: const ColoredBox(color: Color(0x00000000))),
            ),
            CompositedTransformFollower(
              link: _link,
              showWhenUnlinked: false,
              offset: const Offset(0, 54),
              child: Align(
                alignment: Alignment.topLeft,
                child: CupertinoLessMaterial(
                  child: Container(
                    width: 220,
                    decoration: BoxDecoration(
                      color: t.surface,
                      borderRadius: BorderRadius.circular(t.rMd),
                      border: t.bw > 0 ? Border.all(color: t.line, width: t.bw) : null,
                      boxShadow: t.shadows,
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        for (final o in widget.options)
                          Press(
                            onTap: () {
                              _close();
                              widget.onSelected(o.$1);
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: Text(o.$2, style: context.tx.body(15, weight: FontWeight.w600, color: t.text)),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    Overlay.of(context).insert(_entry!);
  }

  void _close() {
    _entry?.remove();
    _entry = null;
  }

  @override
  void dispose() {
    _close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CompositedTransformTarget(
      link: _link,
      child: GestureDetector(onTap: _open, child: PopupMenuAnchorChild(child: widget.child)),
    );
  }
}

class PopupMenuAnchorChild extends StatelessWidget {
  const PopupMenuAnchorChild({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}
/// Transparent material stand-in so overlays receive taps without an
/// `InkWell`/ripple surface.
class CupertinoLessMaterial extends StatelessWidget {
  const CupertinoLessMaterial({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}