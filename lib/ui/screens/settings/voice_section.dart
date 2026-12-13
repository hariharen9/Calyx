import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/voice/whisper_service.dart';
import '../../../state/voice_providers.dart';
import '../screen_exports.dart';

/// Voice preferences: offline Whisper model management, privacy mode, auto-add,
/// and a direct mic test.
class VoiceSection extends ConsumerWidget {
  const VoiceSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.t;
    final prefs = ref.watch(prefsProvider).value ?? const Prefs();
    final actions = ref.read(appActionsProvider);
    final nav = ref.read(navProvider.notifier);
    final dl = ref.watch(whisperDownloadProvider);
    final downloadedAsync = !kIsWeb ? ref.watch(whisperModelDownloadedProvider(prefs.voiceWhisperModel)) : null;
    final downloaded = downloadedAsync?.value ?? false;
    final selectedOpt = whisperOptionForId(prefs.voiceWhisperModel);

    return SurfaceCard(
      child: Column(
        children: <Widget>[
          if (!kIsWeb) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text('Speech engine', style: context.tx.srowTitle),
                  const SizedBox(height: 2),
                  Text(
                    prefs.voiceEngine == 'whisper'
                        ? 'Offline Whisper (whisper.cpp) when downloaded, with system fallback'
                        : 'Android / iOS built-in speech recognizer',
                    style: context.tx.srowSmall,
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: <Widget>[
                      CalyxChip(
                        label: 'Offline Whisper',
                        selected: prefs.voiceEngine == 'whisper',
                        onTap: () {
                          actions.buzz(Haptics.tapSmall);
                          actions.setPrefer((p) => p.copyWith(voiceEngine: 'whisper'));
                        },
                      ),
                      CalyxChip(
                        label: 'System speech',
                        selected: prefs.voiceEngine == 'system',
                        onTap: () {
                          actions.buzz(Haptics.tapSmall);
                          actions.setPrefer((p) => p.copyWith(voiceEngine: 'system'));
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (prefs.voiceEngine == 'whisper') ...[
              Container(height: 1, color: t.line),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text('Whisper model · ${selectedOpt.label}', style: context.tx.srowTitle),
                              const SizedBox(height: 2),
                              Text(
                                dl.downloadingModelId == selectedOpt.id
                                    ? 'Downloading & verifying ${selectedOpt.sizeLabel}...'
                                    : downloaded
                                        ? 'Ready offline (${selectedOpt.sizeLabel})'
                                        : 'Not downloaded · ${selectedOpt.subtitle}',
                                style: context.tx.srowSmall,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (dl.isDownloading)
                          CalyxChip(label: 'Downloading...', selected: true, onTap: () {})
                        else if (downloaded)
                          CalyxChip(
                            label: 'Remove',
                            selected: false,
                            onTap: () async {
                              actions.buzz(Haptics.tapSmall);
                              await ref.read(whisperDownloadProvider.notifier).remove(selectedOpt.id);
                              actions.toast('Whisper model removed');
                            },
                          )
                        else
                          AddButton(
                            label: 'Download',
                            icon: 'spark',
                            onTap: () async {
                              actions.buzz(Haptics.tapSmall);
                              actions.toast('Downloading ${selectedOpt.label} (${selectedOpt.sizeLabel})...');
                              final ok = await ref.read(whisperDownloadProvider.notifier).download(selectedOpt.id);
                              actions.toast(ok ? 'Whisper model ready offline' : 'Model download failed');
                            },
                          ),
                      ],
                    ),
                    if (dl.error != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Download failed — check your connection and try again.',
                        style: context.tx.body(11.5, color: t.hi),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: <Widget>[
                        for (final opt in kWhisperModelOptions)
                          CalyxChip(
                            label: '${opt.label} · ${opt.sizeLabel}',
                            selected: prefs.voiceWhisperModel == opt.id,
                            onTap: () {
                              actions.buzz(Haptics.tapSmall);
                              actions.setPrefer((p) => p.copyWith(voiceWhisperModel: opt.id));
                            },
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
            Container(height: 1, color: t.line),
          ],
          Srow(
            title: 'On-device system fallback',
            sub: 'Prefer offline model when using system speech recognizer.',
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
            sub: prefs.voiceAutoAdd
                ? 'A confident, fully understood capture is added after ${prefs.voiceAutoAddSeconds}s. Tap “Review first” to stop the countdown. Reminders, alarms and anything ambiguous never auto-add.'
                : 'Off: every capture opens a review card where you can edit the title, date and time before adding.',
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
          if (prefs.voiceAutoAdd)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 2, 16, 12),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: <Widget>[
                  for (final s in const <int>[2, 3, 4, 6, 8])
                    CalyxChip(
                      label: '${s}s',
                      selected: prefs.voiceAutoAddSeconds == s,
                      onTap: () {
                        actions.buzz(Haptics.tapSmall);
                        actions.setPrefer((p) => p.copyWith(voiceAutoAddSeconds: s));
                      },
                    ),
                ],
              ),
            ),
          Srow(
            title: 'Try voice capture',
            sub: 'Say a reminder, task, event, timer, alarm, log or command',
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
                'Whisper uses the model language you selected. System fallback uses Android Settings → System → Languages.',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
