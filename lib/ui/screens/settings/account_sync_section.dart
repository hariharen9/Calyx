import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../screen_exports.dart';

/// PLAN.md 3.K.1 — Account and sync rows, only when Firebase is configured.
/// Builds without `google-services.json` show the single "isn't set up" row
/// and nothing else Firebase-related runs.

class AccountSyncSection extends ConsumerWidget {
  const AccountSyncSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sync = ref.watch(syncStateProvider);
    final actions = ref.read(appActionsProvider);
    if (!sync.available) {
      return const SurfaceCard(
        child: Srow(title: 'Cloud sync', sub: "Cloud sync isn't set up in this build."),
      );
    }
    return SurfaceCard(
      child: Column(
        children: <Widget>[
          Srow(
            title: 'Sync and backup',
            sub: 'Optional. Your data stays on this phone unless you sign in.',
            trailing: AddButton(label: 'Sign in', onTap: actions.openSignIn),
          ),
        ],
      ),
    );
  }
}
