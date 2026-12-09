import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app.dart';
import '../screen_exports.dart';
import 'account_sync_section.dart';
import 'appearance_section.dart';
import 'data_section.dart';
import 'reminders_section.dart';

/// Settings page (`.page`): Look and feel, Calendar, Reminders and alarms,
/// Account and sync, Your data and About.
class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  bool _welcome = false;

  Future<void> _pickTheme(String id, Offset globalPoint) async {
    final actions = ref.read(appActionsProvider);
    final prefs = ref.read(prefsProvider).value ?? const Prefs();
    if (id == prefs.theme) return;
    actions.buzz(Haptics.tapSmall);
    final reduce = prefs.reduce || (MediaQuery.maybeDisableAnimationsOf(context) ?? false);
    if (reduce) {
      await actions.setTheme(id);
      return;
    }
    await revealToTheme(ref, id, globalPoint);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final actions = ref.read(appActionsProvider);
    final prefs = ref.watch(prefsProvider).value ?? const Prefs();
    final nav = ref.read(navProvider.notifier);
    return Stack(
      children: <Widget>[
        Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Row(
                children: <Widget>[
                  IconBtn(icon: 'chevL', label: 'Back', onTap: nav.closePage),
                  const SizedBox(width: 12),
                  Expanded(child: Text('Settings', style: context.tx.phead.copyWith(color: t.text))),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    const Ssec('Look and feel'),
                    AppearanceSection(onPickTheme: _pickTheme),
                    const Ssec('Calendar'),
                    SurfaceCard(
                      child: Column(
                        children: <Widget>[
                          SrowCol(
                            title: 'Week starts on',
                            child: RowSeg(
                              options: const <SegOption>[
                                SegOption('1', 'Monday'),
                                SegOption('0', 'Sunday'),
                                SegOption('6', 'Saturday'),
                              ],
                              value: '${prefs.week}',
                              onChanged: (v) => actions.setPrefer((p) => p.copyWith(week: int.parse(v))),
                            ),
                          ),
                          SrowCol(
                            title: 'Time format',
                            child: RowSeg(
                              options: const <SegOption>[
                                SegOption('12h', '12-hour'),
                                SegOption('24h', '24-hour'),
                              ],
                              value: prefs.hour,
                              onChanged: (v) => actions.setPrefer((p) => p.copyWith(hour: v)),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Ssec('Reminders and alarms'),
                    RemindersSection(prefs: prefs),
                    const Ssec('Account and sync'),
                    const AccountSyncSection(),
                    const Ssec('Your data'),
                    const DataSection(),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(10, 22, 10, 10),
                      child: Column(
                        children: <Widget>[
                          ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: Image.asset(
                              'assets/images/main-icon-leaf.png',
                              width: 52,
                              height: 52,
                              fit: BoxFit.cover,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text('Calyx 1.0.0', style: context.tx.aboutTitle.copyWith(color: t.text)),
                          const SizedBox(height: 2),
                          Text(
                            'Local-first. Sync is optional and off by default.\nZero telemetry.',
                            textAlign: TextAlign.center,
                            style: context.tx.about,
                          ),
                          const SizedBox(height: 12),
                          AddButton(label: 'Replay welcome', onTap: () => setState(() => _welcome = true)),
                          const SizedBox(height: 18),
                          Container(height: 1, width: 120, color: t.hair),
                          const SizedBox(height: 14),
                          Text(
                            'Crafted by Hariharen',
                            style: context.tx.body(12.5, weight: FontWeight.w600, color: t.muted),
                          ),
                          const SizedBox(height: 6),
                          GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () async {
                              actions.buzz(Haptics.tapSmall);
                              try {
                                await const MethodChannel('calyx.permissions').invokeMethod<void>(
                                  'openUrl',
                                  <String, String>{'url': 'https://hariharen.space'},
                                );
                              } on Object {
                                actions.toast('https://hariharen.space');
                              }
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: t.accentSoft,
                                borderRadius: BorderRadius.circular(t.rPill),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  Text(
                                    'hariharen.space',
                                    style: context.tx.body(12.5, weight: FontWeight.w700, color: t.accent),
                                  ),
                                  const SizedBox(width: 4),
                                  CalyxIcon('chevR', size: 12, color: t.accent),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        if (_welcome)
          Positioned.fill(
            child: WelcomeScreen(
              themeId: prefs.theme,
              onPick: (id) => revealToTheme(ref, id, Offset.zero),
              onStart: () => setState(() => _welcome = false),
            ),
          ),
      ],
    );
  }
}
