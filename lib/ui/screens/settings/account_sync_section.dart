import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/sync/sync_service.dart';
import '../../../state/account_providers.dart';
import '../screen_exports.dart';

/// PLAN.md 3.K.1 — Account and sync rows, built from the mock's `.srow`,
/// `.ssec`, `.addbtn` and `.tg` components.
class AccountSyncSection extends ConsumerWidget {
  const AccountSyncSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final account = ref.watch(accountProvider);
    final actions = ref.read(appActionsProvider);
    final t = context.t;

    if (!account.available) {
      return const SurfaceCard(
        child: Srow(title: 'Cloud sync', sub: "Cloud sync isn't set up in this build."),
      );
    }

    if (!account.signedIn) {
      return SurfaceCard(
        child: Srow(
          title: 'Sync and backup',
          sub: 'Optional. Your data stays on this phone unless you sign in.',
          trailing: AddButton(label: 'Sign in', onTap: actions.openSignIn),
        ),
      );
    }

    return SurfaceCard(
      child: Column(
        children: <Widget>[
          Srow(
            title: account.accountName,
            sub: account.google ? 'Signed in with Google' : 'Signed in with email',
            trailing: AddButton(
              label: 'Sign out',
              onTap: () async {
                await ref.read(accountProvider.notifier).signOut();
                actions.toast('Signed out. Your data stays on this phone.');
              },
            ),
          ),
          Srow(
            title: 'Sync',
            sub: account.syncEnabled
                ? (account.status.error != null
                    ? 'Sync error: ${account.status.error}'
                    : _syncSub(account.status))
                : 'Sync is off. Your data stays on this phone.',
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (account.syncEnabled) ...<Widget>[
                  _SyncBadge(status: account.status),
                  const SizedBox(width: 8),
                ],
                Tg(
                  on: account.syncEnabled,
                  onChanged: (on) async {
                    if (on) {
                      final ok = await ref.read(accountProvider.notifier).enableSync();
                      if (!context.mounted) return;
                      actions.toast(ok ? 'Sync turned on' : 'Could not start sync. Check your connection.');
                    } else {
                      await ref.read(accountProvider.notifier).disableSync();
                      if (!context.mounted) return;
                      actions.toast('Sync turned off');
                    }
                  },
                ),
              ],
            ),
          ),
          Srow(
            title: 'Sync now',
            sub: account.syncEnabled
                ? (account.status.lastSynced != null
                    ? 'Last synced ${_fmtSyncTime(account.status.lastSynced!)} · Pull & push changes'
                    : 'Pull changes, then push this phone’s data')
                : 'Turn on Sync first',
            trailing: account.status.busy
                ? const CalyxSpinner(size: 16)
                : AddButton(
                    label: 'Sync',
                    onTap: account.syncEnabled
                        ? () async {
                            await ref.read(accountProvider.notifier).syncNow();
                            if (!context.mounted) return;
                            final st = ref.read(accountProvider).status;
                            actions.toast(
                              st.error != null ? 'Sync failed: ${st.error}' : 'Synced just now',
                            );
                          }
                        : () => actions.toast('Turn on Sync first'),
                  ),
          ),
          Srow(
            title: 'Delete cloud data',
            titleColor: t.hi,
            sub: 'Removes the backup from your account. This phone keeps its data.',
            trailing: AddButton(
              label: 'Delete',
              color: t.hi,
              onTap: () => ref.read(navProvider.notifier).openSheet(
                    const SheetRoute(kind: SheetKind.confirm, payload: 'deleteCloud'),
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

String _fmtSyncTime(DateTime at) {
  final h = at.hour.toString().padLeft(2, '0');
  final m = at.minute.toString().padLeft(2, '0');
  return '$h:$m';
}

String _syncSub(SyncStatus s) {
  if (s.lastSynced == null) return s.label;
  return '${s.label} · ${_fmtSyncTime(s.lastSynced!)}';
}

class _SyncBadge extends StatelessWidget {
  const _SyncBadge({required this.status});
  final SyncStatus status;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final hasErr = status.error != null;
    final text = status.busy ? 'Syncing' : (hasErr ? 'Paused' : (status.lastSynced != null ? 'Live' : 'Ready'));
    final bg = hasErr ? CalyxTokens.mixTransparent(t.hi, 16) : t.accentSoft;
    final fg = hasErr ? t.hi : t.accent;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(t.rPill),
      ),
      child: Text(
        text,
        style: context.tx.body(11, weight: FontWeight.w700, color: fg),
      ),
    );
  }
}
