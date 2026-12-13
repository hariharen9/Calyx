import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../screen_exports.dart';

/// Voice preferences: privacy mode, auto-add, and a direct mic test.
class VoiceSection extends ConsumerWidget {
  const VoiceSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(prefsProvider).value ?? const Prefs();
    final actions = ref.read(appActionsProvider);
    final nav = ref.read(navProvider.notifier);
    return SurfaceCard(
      child: Column(
        children: <Widget>[
          Srow(
            title: 'On-device recognition',
            sub: 'Prefer the offline model installed on this phone. Falls back only if that language is unavailable.',
            trailing: ToggleSwitch(
              value: prefs.voiceOnDevice,
              onChanged: (v) {
                actions.buzz(Haptics.toggle);
                actions.setPrefer((p) => p.copyWith(voiceOnDevice: v));
              },
            ),
            onTap: () {
              actions.buzz(Haptics.toggle);
              actions.setPrefer((p) => p.copyWith(voiceOnDevice: !prefs.voiceOnDevice));
            },
          ),
          Srow(
            title: 'Add confident captures automatically',
            sub: 'High-confidence single captures are added after a short countdown. You can still tap “Review first”.',
            trailing: ToggleSwitch(
              value: prefs.voiceAutoAdd,
              onChanged: (v) {
                actions.buzz(Haptics.toggle);
                actions.setPrefer((p) => p.copyWith(voiceAutoAdd: v));
              },
            ),
            onTap: () {
              actions.buzz(Haptics.toggle);
              actions.setPrefer((p) => p.copyWith(voiceAutoAdd: !prefs.voiceAutoAdd));
            },
          ),
          Srow(
            title: 'Try voice capture',
            sub: 'Speak a task, event, reminder, alarm, log or command',
            trailing: AddButton(
              label: 'Speak',
              icon: 'mic',
              onTap: () {
                actions.buzz(Haptics.tapSmall);
                nav.openSheet(const SheetRoute(kind: SheetKind.voice));
              },
            ),
          ),
          Srow(
            title: 'Language',
            sub: prefs.voiceLocale ?? 'System language · change it in Android settings',
            trailing: IconBtn(
              icon: 'globe',
              label: 'Language information',
              onTap: () => actions.toast(
                'Speech uses the language set in Android Settings → System → Languages. The on-device switch prefers an offline pack for it.',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
