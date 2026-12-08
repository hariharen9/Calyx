import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/prefs.dart';
import '../../data/repos/backup_service.dart';
import '../../state/account_providers.dart';
import '../screens/screen_exports.dart';

/// The kinds of destructive or irreversible action that ask first.
enum ConfirmKind { demo, import, enableSync, deleteCloud }

/// Confirmation sheet for Demo data, backup import, turning sync on and
/// deleting cloud data. Everything here uses the mock's sheet components.
class ConfirmSheet extends ConsumerWidget {
  const ConfirmSheet({super.key, required this.kind, this.id, this.payload});

  final String kind;
  final String? id;
  final Object? payload;

  static const String demoTitle = 'Replace everything with demo data?';
  static const String demoBody =
      'Your current events, tasks, logs and countdowns will be replaced by the sample schedule. You can undo this right after.';
  static const String importTitle = 'Replace everything with this backup?';
  static const String importBody =
      'Every event, task, reminder, birthday, log and countdown on this phone is replaced by the backup. You can undo this right after.';
  static const String syncTitle = 'Back up and sync this phone’s data?';
  static const String syncBody =
      'Your events, tasks, logs and countdowns are copied to your account and kept in sync across devices. You can turn this off any time; your data always stays on this phone.';
  static const String cloudTitle = 'Delete the cloud copy?';
  static const String cloudBody =
      'The backup stored in your account is removed and sync turns off. Everything on this phone stays exactly as it is.';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.t;
    final actions = ref.read(appActionsProvider);
    final today = ref.watch(todayProvider);

    final data = <String, Object?>{};
    final raw = payload;
    if (raw is Map) data.addAll(Map<String, Object?>.from(raw));

    final isImport = kind == 'import' || data['kind'] == 'import';
    final isSync = kind == 'enableSync';
    final isCloud = kind == 'deleteCloud';
    final backup = data['data'] as BackupData?;
    final prefs = data['prefs'] as Prefs?;

    final title = isImport
        ? importTitle
        : isSync
            ? syncTitle
            : isCloud
                ? cloudTitle
                : demoTitle;
    final body = isImport
        ? importBody
        : isSync
            ? syncBody
            : isCloud
                ? cloudBody
                : demoBody;
    final confirmLabel = isImport
        ? 'Import'
        : isSync
            ? 'Turn on sync'
            : isCloud
                ? 'Delete'
                : 'Load demo';

    final counts = isImport && backup != null
        ? _counts(backup.items, backup.logs.length, backup.countdowns.length)
        : _counts(
            itemsOrEmpty(ref.watch(itemsProvider)),
            ref.watch(logsWithStatsProvider).length,
            countdownsOrEmpty(ref.watch(countdownsProvider)).length,
          );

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
                Text(title, style: context.tx.shead.copyWith(color: t.text)),
                const SizedBox(height: 8),
                Text(body, style: context.tx.sheadSmall),
                if (!isSync && !isCloud) ...<Widget>[
                  const SizedBox(height: 12),
                  Text(
                    isImport ? 'Coming in: $counts' : 'Being replaced: $counts',
                    style: context.tx.srowSmall,
                  ),
                ],
                if (isSync) ...<Widget>[
                  const SizedBox(height: 12),
                  Text('Sending: $counts', style: context.tx.srowSmall),
                ],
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
                        label: confirmLabel,
                        kind: isCloud ? BtnKind.danger : BtnKind.primary,
                        onTap: () async {
                          final account = ref.read(accountProvider.notifier);
                          if (isImport) {
                            if (backup != null && prefs != null) actions.applyImport(backup, prefs);
                          } else if (isSync) {
                            ref.read(navProvider.notifier).closeSheet();
                            final ok = await account.enableSync();
                            if (!context.mounted) return;
                            actions.toast(ok ? 'Sync is on' : 'Could not start sync. Check your connection.');
                          } else if (isCloud) {
                            ref.read(navProvider.notifier).closeSheet();
                            final ok = await account.deleteCloudData();
                            if (!context.mounted) return;
                            actions.toast(ok ? 'Cloud data deleted' : 'Could not delete cloud data. Try again.');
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
