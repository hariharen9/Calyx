import 'package:flutter/widgets.dart';

import '../../core/theme/token_scope.dart';
import '../../data/models/item.dart';
import '../../domain/queries.dart';
import 'item_row.dart';
import 'press.dart';

/// `.trow` task list with the collapsing exit animation between groups.
class TaskRow extends StatelessWidget {
  const TaskRow({
    super.key,
    required this.item,
    required this.today,
    required this.onTap,
    required this.onToggle,
    this.compact = false,
    this.leaving = false,
    this.showTopBorder = true,
  });

  final Item item;
  final String today;
  final VoidCallback onTap;
  final VoidCallback onToggle;
  final bool compact;
  final bool leaving;
  final bool showTopBorder;

  @override
  Widget build(BuildContext context) => TaskRowView(
        item: item,
        today: today,
        onTap: onTap,
        onToggle: onToggle,
        compact: compact,
        leaving: leaving,
        showTopBorder: showTopBorder,
      );
}

/// `.sbh` — small muted section header.
class SectionHead extends StatelessWidget {
  const SectionHead(this.label, {super.key, this.margin = const EdgeInsets.fromLTRB(6, 16, 6, 8)});
  final String label;
  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context) => Padding(
        padding: margin,
        child: Text(label, style: context.tx.sbh),
      );
}

/// Large `.sh` header with a trailing accent action.
class SecHeader extends StatelessWidget {
  const SecHeader({
    super.key,
    required this.title,
    this.action,
    this.onAction,
    this.margin = const EdgeInsets.fromLTRB(4, 20, 4, 10),
    this.glance = false,
  });

  final String title;
  final String? action;
  final VoidCallback? onAction;
  final EdgeInsetsGeometry margin;
  final bool glance;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Padding(
      padding: glance ? const EdgeInsets.fromLTRB(0, 0, 0, 12) : margin,
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              title,
              overflow: TextOverflow.ellipsis,
              style: context.tx.shTitle.copyWith(color: t.text),
            ),
          ),
          if (action != null)
            Press(
              onTap: onAction ?? () {},
              child: Text(action!, style: context.tx.shAction),
            ),
        ],
      ),
    );
  }
}

/// Item colors re-exported for rows that need `colOf` without importing
/// queries directly.
Color itemColor(BuildContext context, Item item) {
  final t = context.t;
  return colOf(item, t.ck, t.hi, t.md, t.lo);
}
