import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../screens/screen_exports.dart';

/// Sign-in sheet (PLAN.md 3.K.2). Firebase is optional and off in FOSS
/// builds, so this sheet explains the state without pretending to connect.
class SignInSheet extends ConsumerStatefulWidget {
  const SignInSheet({super.key});

  @override
  ConsumerState<SignInSheet> createState() => _SignInSheetState();
}

class _SignInSheetState extends ConsumerState<SignInSheet> {
  final TextEditingController email = TextEditingController();
  final TextEditingController password = TextEditingController();
  bool create = false;
  int shake = 0;

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final sync = ref.watch(syncStateProvider);
    final actions = ref.read(appActionsProvider);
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
                Text('Sign in', style: context.tx.shead.copyWith(color: t.text)),
                const SizedBox(height: 4),
                Text('Back up and sync across your devices', style: context.tx.sheadSmall),
                const SizedBox(height: 16),
                CalyxButton(
                  label: 'Continue with Google',
                  kind: BtnKind.secondary,
                  icon: 'globe',
                  onTap: () => actions.toast("Cloud sync isn't set up in this build."),
                ),
                const SizedBox(height: 16),
                Container(
                  height: 1,
                  color: t.hair,
                  margin: const EdgeInsets.only(bottom: 16),
                ),
                SegControl(
                  small: true,
                  options: const <SegOption>[
                    SegOption('signin', 'Sign in'),
                    SegOption('create', 'Create account'),
                  ],
                  value: create ? 'create' : 'signin',
                  onChanged: (v) => setState(() => create = v == 'create'),
                ),
                Fld(
                  label: 'Email',
                  child: Inp(controller: email, placeholder: 'you@example.com', keyboardType: TextInputType.emailAddress, shakeKey: shake),
                ),
                Fld(
                  label: 'Password',
                  child: Inp(controller: password, placeholder: 'At least 6 characters', obscure: true),
                ),
                const SizedBox(height: 4),
                CalyxButton(
                  label: create ? 'Create account' : 'Sign in',
                  onTap: () {
                    if (!sync.available) {
                      setState(() => shake++);
                      actions.toast("Cloud sync isn't set up in this build.");
                    }
                  },
                ),
                const SizedBox(height: 12),
                Center(
                  child: AddButton(
                    label: 'Forgot password',
                    background: const Color(0x00000000),
                    onTap: () => actions.toast("Cloud sync isn't set up in this build."),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
