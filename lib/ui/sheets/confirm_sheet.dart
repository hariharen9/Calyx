import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../screens/screen_exports.dart';

/// Confirm sheet for destructive replacements: Demo data and backup import.
class ConfirmSheet extends ConsumerWidget {
  const ConfirmSheet({super.key, required this.kind, this.id});

  /// 'demo' or 'import'.
  final String kind;
  final String? id;

  static const String demoTitle = 'Replace everything with demo data?';
  static const String demoBody = 'Your current events, tasks, logs and countdowns will be replaced by the sample schedule. You can undo this right after.';
  static const String importTitle = 'Replace everything with this backup?';
  static const String importBody = 'Every event, task, reminder, birthday, log and countdown on this phone is replaced by the backup. This cannot be undone after you close the app.';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.t;
    final actions = ref.read(appActionsProvider);
    final demo = kind == 'demo';
    final today = ref.watch(todayProvider);
    final counts = countsText(ref.watch(itemsProvider).value, ref.watch(logsWithStatsProvider).length, countdownsOrEmpty(ref.watch(countdownsProvider)).length);
    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const GrabHandle(),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(demo ? demoTitle : importTitle, style: context.tx.shead.copyWith(color: t.text)),
                const SizedBox(height: 8),
                Text(demo ? demoBody : importBody, style: context.tx.sheadSmall),
                const SizedBox(height: 12),
                Text('Being replaced: $counts', style: context.tx.srowSmall),
                const SizedBox(height: 18),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: CalyxButton(
                        label: 'Cancel',
                        kind: BtnKind.secondary,
                        onTap: () => ref.read(navProvider.notifier).closeSheet(),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: CalyxButton(
                        label: demo ? 'Load demo' : 'Import',
                        onTap: demo
                            ? () => actions.loadDemo(today)
                            : () => ref.read(navProvider.notifier).closeSheet(),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String countsText(List<Item>? items, int logs, int countdowns) {
    final all = items ?? const <Item>[];
    final tasks = all.where((i) => i.type == ItemType.task).length;
    final events = all.where((i) => i.type != ItemType.task).length;
    return '$events items, $tasks tasks, $logs logs, $countdowns countdowns';
  }
}
