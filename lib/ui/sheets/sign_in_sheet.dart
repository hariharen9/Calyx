import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/account_providers.dart';
import '../screens/screen_exports.dart';

/// Sign-in sheet (PLAN.md 3.K.2): Google, a divider, email + password with a
/// Sign in / Create account switch, and forgot password.
class SignInSheet extends ConsumerStatefulWidget {
  const SignInSheet({super.key});

  @override
  ConsumerState<SignInSheet> createState() => _SignInSheetState();
}

class _SignInSheetState extends ConsumerState<SignInSheet> {
  final TextEditingController email = TextEditingController();
  final TextEditingController password = TextEditingController();
  bool create = false;
  bool busy = false;
  int shake = 0;

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> _email() async {
    final e = email.text.trim();
    final p = password.text;
    final actions = ref.read(appActionsProvider);
    if (!e.contains('@') || p.length < 6) {
      setState(() => shake++);
      actions.toast('Enter a valid email and a password with at least 6 characters');
      return;
    }
    setState(() => busy = true);
    final ctl = ref.read(accountProvider.notifier);
    final err = create ? await ctl.createEmail(e, p) : await ctl.signInEmail(e, p);
    if (!mounted) return;
    setState(() => busy = false);
    if (err != null) {
      actions.toast(err);
      return;
    }
    if (ref.read(authServiceProvider).uid == null) return;
    actions.finishSignIn();
  }

  Future<void> _google() async {
    final actions = ref.read(appActionsProvider);
    setState(() => busy = true);
    final err = await ref.read(accountProvider.notifier).signInGoogle();
    if (!mounted) return;
    setState(() => busy = false);
    if (err != null) {
      actions.toast(err);
      return;
    }
    if (ref.read(authServiceProvider).uid == null) return;
    actions.finishSignIn();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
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
                  onTap: busy ? () {} : _google,
                ),
                const SizedBox(height: 16),
                Container(height: 1, color: t.hair, margin: const EdgeInsets.only(bottom: 16)),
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
                  child: Inp(
                    controller: email,
                    placeholder: 'you@example.com',
                    keyboardType: TextInputType.emailAddress,
                    shakeKey: shake,
                  ),
                ),
                Fld(
                  label: 'Password',
                  child: Inp(controller: password, placeholder: 'At least 6 characters', obscure: true),
                ),
                const SizedBox(height: 4),
                if (busy)
                  const Center(child: Padding(padding: EdgeInsets.all(12), child: CalyxSpinner(size: 20)))
                else
                  CalyxButton(
                    label: create ? 'Create account' : 'Sign in',
                    onTap: _email,
                  ),
                const SizedBox(height: 12),
                Center(
                  child: AddButton(
                    label: 'Forgot password',
                    background: const Color(0x00000000),
                    onTap: () async {
                      final e = email.text.trim();
                      if (!e.contains('@')) {
                        actions.toast('Enter your email first');
                        return;
                      }
                      final err = await ref.read(accountProvider.notifier).resetPassword(e);
                      if (!context.mounted) return;
                      actions.toast(err ?? 'Password reset email sent');
                    },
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
