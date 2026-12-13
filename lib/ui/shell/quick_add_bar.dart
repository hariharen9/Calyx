import 'package:flutter/widgets.dart';

import '../../core/icons/calyx_icon.dart';
import '../../core/theme/token_scope.dart';
import '../widgets/press.dart';

/// `.cmdpill` on Home — opens the command bar. Mock copy:
/// "Add or find anything" with the `dentist fri 4pm` hint.
class CommandPill extends StatelessWidget {
  const CommandPill({super.key, required this.onTap, this.onVoice});

  final VoidCallback onTap;
  final VoidCallback? onVoice;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final radius = t.cmdPillRadius ?? t.rPill;
    return Press(
      onTap: onTap,
      child: Container(
        height: 50,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(radius),
          border: t.bw > 0 ? Border.all(color: t.line, width: t.bw) : null,
          boxShadow: t.shadows,
        ),
        child: Row(
          children: <Widget>[
            CalyxIcon('spark', size: 20, color: t.accent),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Add or find anything',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.tx.cmdPill,
              ),
            ),
            if (onVoice != null)
              Press(
                onTap: onVoice,
                scale: .9,
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: t.accentSoft,
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: CalyxIcon('mic', size: 17, color: t.accent),
                ),
              )
            else
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: t.surface2,
                  borderRadius: BorderRadius.circular(t.rSm),
                ),
                child: Text('dentist fri 4pm', style: context.tx.cmdPillKbd),
              ),
          ],
        ),
      ),
    );
  }
}

/// `.top` header: sub line, `.h1` title and the trailing actions.
class PageHeader extends StatelessWidget {
  const PageHeader({
    super.key,
    required this.sub,
    required this.title,
    this.actions = const <Widget>[],
    this.margin = const EdgeInsets.fromLTRB(4, 8, 4, 14),
  });

  final String sub;
  final String title;
  final List<Widget> actions;
  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Padding(
      padding: margin,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Text(sub, style: context.tx.topSub),
                ),
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.tx.h1.copyWith(color: t.text),
                ),
              ],
            ),
          ),
          if (actions.isNotEmpty) ...<Widget>[
            const SizedBox(width: 12),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                for (var i = 0; i < actions.length; i++) ...<Widget>[
                  if (i > 0) const SizedBox(width: 8),
                  actions[i],
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}
