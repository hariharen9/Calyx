import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'shell_exports.dart';

/// The floating `.toast` with the optional Undo action.
class ToastHost extends ConsumerStatefulWidget {
  const ToastHost({super.key, required this.raised, required this.bottom});

  /// `#main.tq .toast { bottom: 152px }` on the Tasks tab.
  final bool raised;
  final double bottom;

  @override
  ConsumerState<ToastHost> createState() => _ToastHostState();
}

class _ToastHostState extends ConsumerState<ToastHost> {
  ToastData? _shown;
  bool _visible = false;

  @override
  Widget build(BuildContext context) {
    ref.listen<ToastData?>(toastProvider, (_, next) {
      if (mounted) {
        setState(() {
          _shown = next;
          _visible = next != null;
        });
      }
    });
    final data = ref.watch(toastProvider) ?? _shown;
    if (data == null) return const SizedBox.shrink();
    final t = context.t;
    final radius = t.toastRadius ?? t.rMd;
    final undoColor = (t.id == 'calm' || t.id == 'friendly')
        ? Color.lerp(const Color(0xFFFFFFFF), t.accent, .6)!
        : t.accent;
    return Positioned(
      left: 16,
      right: 16,
      bottom: widget.raised ? 152 : widget.bottom,
      child: IgnorePointer(
        ignoring: !_visible,
        child: AnimatedSlide(
          duration: Motion.toast,
          curve: Motion.spring,
          offset: _visible ? Offset.zero : const Offset(0, 30 / 48),
          child: AnimatedScale(
            duration: Motion.toast,
            curve: Motion.spring,
            scale: _visible ? 1 : .95,
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 250),
              opacity: _visible ? 1 : 0,
              child: Container(
                padding: const EdgeInsets.fromLTRB(18, 12, 14, 12),
                decoration: BoxDecoration(color: t.text, borderRadius: BorderRadius.circular(radius)),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        data.message,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: context.tx.toast.copyWith(color: t.bg),
                      ),
                    ),
                    if (data.undo != null) ...<Widget>[
                      const SizedBox(width: 12),
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => ref.read(toastProvider.notifier).runUndo(),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          child: Text('Undo', style: context.tx.body(14.5, weight: FontWeight.w800, color: undoColor)),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
