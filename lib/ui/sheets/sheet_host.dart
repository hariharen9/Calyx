import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../screens/screen_exports.dart';
import 'sheet_router.dart';

/// SheetHost: renders the current [SheetRoute] over the shell inside the
/// draggable [SheetLayer]. The kind-to-widget table lives in
/// `sheet_router.dart`.
class SheetHost extends ConsumerWidget {
  const SheetHost({super.key, required this.route});

  final SheetRoute? route;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = route;
    if (r == null) return const SizedBox.shrink();
    final content = sheetFor(context, ref, r);
    if (content == null) return const SizedBox.shrink();
    return SheetLayer(
      key: ValueKey<int>(r.countKey ?? 0),
      onDismiss: () => ref.read(navProvider.notifier).closeSheet(),
      child: content,
    );
  }
}
