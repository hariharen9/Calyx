import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/icons/calyx_icon.dart';
import '../../core/theme/token_scope.dart';
import '../../core/time/date_utils.dart';
import '../../state/app_actions.dart';
import '../../state/focus_controller.dart';
import '../../state/nav_state.dart';

/// Live floating pill shown above the dock whenever a Focus session is active.
class FocusPill extends ConsumerWidget {
  const FocusPill({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final focus = ref.watch(focusControllerProvider);
    if (!focus.active) return const SizedBox.shrink();
    final s = focus.session!;
    final t = context.t;
    final ctl = ref.read(focusControllerProvider.notifier);
    final mins = focus.remainingSeconds ~/ 60;
    final secs = focus.remainingSeconds % 60;
    final timeStr = '${pad2(mins)}:${pad2(secs)}';

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => ref.read(navProvider.notifier).openSheet(const SheetRoute(kind: SheetKind.focus)),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 8, 10, 8),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(t.rPill),
          border: Border.all(color: t.accent.withValues(alpha: 0.4), width: 1.3),
          boxShadow: t.shadows,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: focus.running ? t.accent : t.muted,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              timeStr,
              style: context.tx.num(14, weight: FontWeight.w800, color: t.accent),
            ),
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 140),
              child: Text(
                s.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.tx.body(13, weight: FontWeight.w600, color: t.text),
              ),
            ),
            const SizedBox(width: 8),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                ref.read(appActionsProvider).buzz(6);
                focus.running ? ctl.pause() : ctl.resume();
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: t.accentSoft,
                  borderRadius: BorderRadius.circular(t.rPill),
                ),
                child: Text(
                  focus.running ? 'Pause' : 'Resume',
                  style: context.tx.body(11.5, weight: FontWeight.w700, color: t.accent),
                ),
              ),
            ),
            const SizedBox(width: 4),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => ctl.complete(),
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: CalyxIcon('check', size: 15, color: t.accent),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
