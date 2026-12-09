import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'shell_exports.dart';

/// Custom, theme-aware floating toast with spring entrance, countdown bar,
/// swipe-to-dismiss, and an optional Undo pill.
class ToastHost extends ConsumerStatefulWidget {
  const ToastHost({super.key, required this.raised, required this.bottom});

  /// Raised above the QuickAddBar on the Tasks tab.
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
          if (next != null) _shown = next;
          _visible = next != null;
        });
      }
    });
    final live = ref.watch(toastProvider);
    final data = live ?? _shown;
    if (data == null) return const SizedBox.shrink();
    final t = context.t;
    final radius = t.toastRadius ?? t.rLg;
    final bottomOffset = widget.raised ? (widget.bottom + 80) : widget.bottom;
    final reduce = ref.watch(reduceMotionProvider) || (MediaQuery.maybeDisableAnimationsOf(context) ?? false);

    return Positioned(
      left: 16,
      right: 16,
      bottom: bottomOffset,
      child: IgnorePointer(
        ignoring: !_visible,
        child: GestureDetector(
          onVerticalDragEnd: (details) {
            if ((details.primaryVelocity ?? 0) > 160) {
              ref.read(toastProvider.notifier).hide();
            }
          },
          onHorizontalDragEnd: (details) {
            if ((details.primaryVelocity ?? 0).abs() > 220) {
              ref.read(toastProvider.notifier).hide();
            }
          },
          child: AnimatedSlide(
            duration: reduce ? Duration.zero : Motion.toast,
            curve: Motion.spring,
            offset: _visible ? Offset.zero : const Offset(0, 0.55),
            child: AnimatedScale(
              duration: reduce ? Duration.zero : Motion.toast,
              curve: Motion.spring,
              scale: _visible ? 1 : 0.94,
              child: AnimatedOpacity(
                duration: reduce ? Duration.zero : const Duration(milliseconds: 220),
                opacity: _visible ? 1 : 0,
                child: Container(
                  decoration: BoxDecoration(
                    color: t.surface,
                    borderRadius: BorderRadius.circular(radius),
                    border: t.bw > 0
                        ? Border.all(color: t.line, width: t.bw)
                        : Border.all(color: t.accent.withValues(alpha: 0.25), width: 1.2),
                    boxShadow: t.shadows,
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(radius),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Padding(
                          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                          child: Row(
                            children: <Widget>[
                              Container(
                                width: 28,
                                height: 28,
                                decoration: BoxDecoration(
                                  color: t.accentSoft,
                                  borderRadius: BorderRadius.circular(t.rSm),
                                ),
                                alignment: Alignment.center,
                                child: CalyxIcon('check', size: 15, color: t.accent),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  data.message,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: context.tx.toast.copyWith(
                                    color: t.text,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              if (data.undo != null) ...<Widget>[
                                const SizedBox(width: 10),
                                GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () => ref.read(toastProvider.notifier).runUndo(),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: t.accentSoft,
                                      borderRadius: BorderRadius.circular(t.rPill),
                                    ),
                                    child: Text(
                                      'Undo',
                                      style: context.tx.body(
                                        13.5,
                                        weight: FontWeight.w700,
                                        color: t.accent,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        if (_visible)
                          SizedBox(
                            height: 2.5,
                            child: TweenAnimationBuilder<double>(
                              key: ValueKey<int>(data.seq),
                              tween: Tween<double>(begin: 1.0, end: 0.0),
                              duration: Assumptions.toastLifetime,
                              builder: (context, value, _) => FractionallySizedBox(
                                alignment: Alignment.centerLeft,
                                widthFactor: value,
                                child: DecoratedBox(
                                  decoration: BoxDecoration(color: t.accent),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
