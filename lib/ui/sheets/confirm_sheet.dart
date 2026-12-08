import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/prefs.dart';
import '../../data/repos/backup_service.dart';
import '../screens/screen_exports.dart';

/// Confirmation before a destructive replacement: Demo data, backup import and
/// the "log deleted" flows all land here.
class ConfirmSheet extends ConsumerWidget {
  const ConfirmSheet({super.key, required this.kind, this.id, this.payload});

  /// `demo` or `import` (older callers pass a plain string).
  final String kind;
  final String? id;

  /// For imports: `{'data': BackupData, 'prefs': Prefs}`.
  final Object? payload;

  static const String demoTitle = 'Replace everything with demo data?';
  static const String demoBody =
      'Your current events, tasks, logs and countdowns will be replaced by the sample schedule. You can undo this right after.';
  static const String importTitle = 'Replace everything with this backup?';
  static const String importBody =
      'Every event, task, reminder, birthday, log and countdown on this phone is replaced by the backup. You can undo this right after.';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.t;
    final actions = ref.read(appActionsProvider);
    final today = ref.watch(todayProvider);
    final data = <String, Object?>{};
    final raw = payload;
    if (raw is Map) data.addAll(Map<String, Object?>.from(raw));
    final isImport = kind == 'import' || data['kind'] == 'import';
    final backup = data['data'] as BackupData?;
    final prefs = data['prefs'] as Prefs?;
    final counts = isImport && backup != null
        ? _counts(backup.items, backup.logs.length, backup.countdowns.length)
        : _counts(itemsOrEmpty(ref.watch(itemsProvider)), ref.watch(logsWithStatsProvider).length,
            countdownsOrEmpty(ref.watch(countdownsProvider)).length);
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
                Text(isImport ? importTitle : demoTitle, style: context.tx.shead.copyWith(color: t.text)),
                const SizedBox(height: 8),
                Text(isImport ? importBody : demoBody, style: context.tx.sheadSmall),
                const SizedBox(height: 12),
                Text(
                  isImport ? 'Coming in: $counts' : 'Being replaced: $counts',
                  style: context.tx.srowSmall,
                ),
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
                        label: isImport ? 'Import' : 'Load demo',
                        onTap: () {
                          if (isImport) {
                            if (backup != null && prefs != null) actions.applyImport(backup, prefs);
                          } else {
                            actions.loadDemo(today);
                          }
                        },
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

  String _counts(List<Item>? items, int logs, int countdowns) {
    final all = items ?? const <Item>[];
    final tasks = all.where((i) => i.type == ItemType.task).length;
    final events = all.length - tasks;
    return '$events items, $tasks tasks, $logs logs, $countdowns countdowns';
  }
}
