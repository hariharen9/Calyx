import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../core/theme/token_scope.dart';

/// `.inp` — 50 px field, r-md radius, accent ring on focus and the `err`
/// shake. No Material decoration is involved.
class Inp extends StatefulWidget {
  const Inp({
    super.key,
    this.controller,
    this.initial,
    this.placeholder,
    this.onChanged,
    this.onSubmitted,
    this.focusNode,
    this.keyboardType,
    this.obscure = false,
    this.autofocus = false,
    this.shakeKey,
    this.height = 50,
    this.textAlign = TextAlign.start,
    this.inputFormatters,
    this.maxLines = 1,
    this.readOnly = false,
    this.onTap,
    this.keyboardAction = TextInputAction.done,
  });

  final TextEditingController? controller;
  final String? initial;
  final String? placeholder;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final FocusNode? focusNode;
  final TextInputType? keyboardType;
  final bool obscure;
  final bool autofocus;

  /// Bump to replay the `.inp.err` shake.
  final Object? shakeKey;
  final double height;
  final TextAlign textAlign;
  final List<TextInputFormatter>? inputFormatters;
  final int maxLines;
  final bool readOnly;
  final VoidCallback? onTap;
  final TextInputAction keyboardAction;

  @override
  State<Inp> createState() => _InpState();
}

class _InpState extends State<Inp> with SingleTickerProviderStateMixin {
  late final AnimationController _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 400),
  );
  late final FocusNode _node = widget.focusNode ?? FocusNode();
  late final TextEditingController _controller =
      widget.controller ?? TextEditingController(text: widget.initial);
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _node.addListener(_onFocus);
  }

  @override
  void didUpdateWidget(covariant Inp old) {
    super.didUpdateWidget(old);
    if (widget.shakeKey != null && old.shakeKey != widget.shakeKey) {
      _shake.forward(from: 0);
      _node.requestFocus();
    }
  }

  void _onFocus() {
    if (mounted) setState(() => _focused = _node.hasFocus);
  }

  @override
  void dispose() {
    _node.removeListener(_onFocus);
    if (widget.focusNode == null) _node.dispose();
    if (widget.controller == null) _controller.dispose();
    _shake.dispose();
    super.dispose();
  }

  double _offset(double v) {
    if (!_shake.isAnimating) return 0;
    // shake 0.4s: 20% -> -6, 40% -> 6, 60% -> -6, 80% -> 6
    final seg = (v * 100 / 20).floor().clamp(0, 4);
    final sign = seg == 0 || seg == 2 ? -1.0 : 1.0;
    final local = (v * 100) % 20 / 20;
    return sign * 6 * (1 - local);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final multiline = widget.maxLines > 1;
    return AnimatedBuilder(
      animation: _shake,
      builder: (context, child) =>
          Transform.translate(offset: Offset(_offset(_shake.value), 0), child: child),
      child: Container(
        constraints: BoxConstraints(minHeight: widget.height),
        height: multiline ? null : widget.height,
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(t.rMd),
          border: Border.all(
            color: _focused ? t.accent : t.line,
            width: t.id == 'editorial' ? 2 : t.bw,
          ),
          boxShadow: _focused ? <BoxShadow>[BoxShadow(color: t.accentSoft, spreadRadius: 3)] : null,
        ),
        alignment: Alignment.centerLeft,
        padding: EdgeInsets.symmetric(horizontal: 14, vertical: multiline ? 14 : 0),
        child: Stack(
          alignment: multiline ? Alignment.topLeft : Alignment.centerLeft,
          children: <Widget>[
            // The hint sits under the editable text and hides as soon as there
            // is content, like a CSS ::placeholder.
            if (widget.placeholder != null)
              IgnorePointer(
                child: ValueListenableBuilder<TextEditingValue>(
                  valueListenable: _controller,
                  builder: (context, value, _) => value.text.isEmpty
                      ? Text(
                          widget.placeholder!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.tx.inp.copyWith(color: t.muted, fontWeight: FontWeight.w500),
                        )
                      : const SizedBox.shrink(),
                ),
              ),
            EditableText(
          controller: _controller,
          focusNode: _node,
          style: context.tx.inp.copyWith(color: t.text, height: multiline ? 1.4 : null),
          cursorColor: t.accent,
          cursorWidth: 2,
          backgroundCursorColor: t.muted,
          keyboardType: widget.keyboardType ??
              (multiline ? TextInputType.multiline : TextInputType.text),
          textAlign: widget.textAlign,
          obscureText: widget.obscure,
          autofocus: widget.autofocus,
          readOnly: widget.readOnly,
          maxLines: widget.maxLines,
          inputFormatters: widget.inputFormatters,
          textInputAction: widget.keyboardAction,
          onChanged: widget.onChanged,
          onSubmitted: widget.onSubmitted,
          selectionColor: t.accentSoft,
            ),
          ],
        ),
      ),
    );
  }
}
