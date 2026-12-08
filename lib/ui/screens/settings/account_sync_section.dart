import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../state/account_providers.dart';
import '../../../state/nav_state.dart';
import '../../widgets/controls.dart';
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
            sub: account.syncEnabled ? account.status.label : 'Sync is off. Your data stays on this phone.',
            trailing: Tg(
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
                  return;
                }
              },
            ),
          ),
          Srow(
            title: 'Sync now',
            sub: account.syncEnabled ? 'Pull changes, then push this phone’s data' : 'Turn on Sync first',
            trailing: account.status.busy
                ? const CalyxSpinner(size: 16)
                : AddButton(
                    label: 'Sync',
                    onTap: account.syncEnabled
                        ? () => ref.read(accountProvider.notifier).syncNow()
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
