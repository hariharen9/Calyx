import 'package:flutter/widgets.dart';

import '../../core/icons/calyx_icon.dart';
import '../../core/theme/token_scope.dart';

/// `.empty` — accent icon, muted copy, optional action below.
class EmptyBox extends StatelessWidget {
  const EmptyBox({super.key, required this.icon, required this.message, this.footer});

  final String icon;
  final String message;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 26),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          CalyxIcon(icon, size: 28, color: t.accent),
          const SizedBox(height: 8),
          Text(message, textAlign: TextAlign.center, style: context.tx.empty),
          if (footer != null) ...<Widget>[const SizedBox(height: 8), footer!],
        ],
      ),
    );
  }
}
