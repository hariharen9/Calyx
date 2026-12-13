import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../core/voice/voice_engine.dart';
import '../../core/voice/voice_models.dart';
import '../../data/voice/speech_service.dart';
import '../../state/voice_providers.dart';
import '../screens/screen_exports.dart';
import '../widgets/voice_orb.dart';
import 'voice_draft_card.dart';
import 'voice_field_sheet.dart';

enum _Stage { idle, listening, thinking, review, done, error }

const List<String> _examples = <String>[
  'Remind me in 5 minutes to cook',
  'Dentist Friday 4pm',
  'Mark pay rent done',
  'Start a 10 minute timer',
  'I got a haircut today for 25 dollars',
  'Buy milk and then call mom tomorrow',
];

/// Voice capture sheet. Opens listening immediately, understands the final
/// transcript, and either shows a review card with editable details or, when
/// the user has asked for it, auto-adds a confident capture after a countdown
/// they can stop at any moment.
class VoiceSheet extends ConsumerStatefulWidget {
  const VoiceSheet({super.key, this.quick = false});

  /// Launched from the home-screen widget: the same flow, just labelled.
  final bool quick;

  @override
  ConsumerState<VoiceSheet> createState() => _VoiceSheetState();
}

class _VoiceSheetState extends ConsumerState<VoiceSheet> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  )..repeat(reverse: true);
  final TextEditingController _title = TextEditingController();

  _Stage _stage = _Stage.idle;
  String _transcript = '';
  String _finalTranscript = '';
  double _level = 0;
  VoiceAnalysis? _analysis;
  VoiceDraft? _edited;
  String? _error;
  bool _permissionError = false;
  bool _starting = false;
  bool _committing = false;
  bool _autoPending = false;
  bool _dirty = false;
  int _autoSeq = 0;
  String? _localeLabel;
  Timer? _autoTimer;
  Timer? _closeTimer;

  late final VoiceSpeechEngine _speech;
  Prefs get _prefs => ref.read(prefsProvider).value ?? const Prefs();

  bool get _autoAllowed => _prefs.voiceAutoAdd && (!kIsWeb || _prefs.voiceAutoAddOnWeb);

  @override
  void initState() {
    super.initState();
    // Captured here because `dispose()` cannot use `ref`.
    _speech = ref.read(voiceSpeechProvider);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _start();
    });
  }

  @override
  void dispose() {
    _autoTimer?.cancel();
    _closeTimer?.cancel();
    unawaited(_speech.cancel());
    _pulse.dispose();
    _title.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    if (_starting || _committing || _stage == _Stage.listening) return;
    _starting = true;
    _autoTimer?.cancel();
    _closeTimer?.cancel();
    if (mounted) {
      setState(() {
        _stage = _Stage.listening;
        _transcript = '';
        _finalTranscript = '';
        _analysis = null;
        _edited = null;
        _error = null;
        _permissionError = false;
        _autoPending = false;
        _dirty = false;
        _level = 0;
      });
    }
    ref.read(appActionsProvider).buzz(Haptics.tapTab);

    final prefs = _prefs;
    final result = await _speech.start(
      onDevice: prefs.voiceOnDevice,
      localeId: prefs.voiceLocale,
      onTranscript: (t) {
        if (!mounted) return;
        if (t.isFinal) {
          unawaited(_handleFinal(t.words));
        } else if (_stage == _Stage.listening) {
          setState(() => _transcript = t.words);
        }
      },
      onLevel: (level) {
        if (!mounted || _stage != _Stage.listening) return;
        final next = ((level + 2) / 12).clamp(.02, 1.0);
        if ((next - _level).abs() >= .015) setState(() => _level = next);
      },
      onFailure: (failure) {
        if (!mounted) return;
        if (_stage == _Stage.thinking || _stage == _Stage.review || _stage == _Stage.done) return;
        // A recognizer that simply timed out is not an error worth a wall of red.
        if (failure.noSpeech && _transcript.trim().isEmpty) {
          setState(() => _stage = _Stage.idle);
          return;
        }
        setState(() {
          _stage = _Stage.error;
          _error = failure.message;
          _permissionError = failure.permission;
        });
        ref.read(appActionsProvider).buzz(Haptics.tapSmall);
      },
      onListening: (on) {
        if (!mounted || on) return;
        if (_stage == _Stage.listening && _transcript.trim().isNotEmpty) {
          unawaited(_handleFinal(_transcript));
        } else if (_stage == _Stage.listening) {
          setState(() => _stage = _Stage.idle);
        }
      },
    );

    _starting = false;
    if (!mounted) return;
    if (result == VoiceStartResult.unavailable) {
      setState(() {
        _stage = _Stage.error;
        _error = 'No speech recognizer is available on this device. You can still type in the command bar.';
        _permissionError = false;
      });
      return;
    }
    if (result == VoiceStartResult.error && _stage == _Stage.listening) {
      setState(() {
        _stage = _Stage.error;
        _error ??= 'Could not start listening. Tap the mic and try again.';
      });
      return;
    }
    final locale = await _speech.systemLocaleLabel();
    if (mounted && locale != null) setState(() => _localeLabel = locale);
  }

  Future<void> _stopListening() async {
    if (_transcript.trim().isNotEmpty) {
      await _handleFinal(_transcript);
      return;
    }
    await _speech.stop();
    if (mounted) setState(() => _stage = _Stage.idle);
  }

  Future<void> _handleFinal(String words) async {
    if (!mounted) return;
    final text = words.trim();
    if (_committing) return;
    if (text.isEmpty) {
      if (mounted) {
        setState(() {
          _stage = _Stage.error;
          _error = 'I did not catch that. Tap the mic and try again.';
          _permissionError = false;
        });
      }
      return;
    }
    if (_stage == _Stage.thinking || _stage == _Stage.review || _stage == _Stage.done) return;
    if (mounted) {
      setState(() {
        _stage = _Stage.thinking;
        _transcript = text;
        _finalTranscript = text;
        _analysis = null;
        _edited = null;
        _error = null;
      });
    }
    ref.read(appActionsProvider).buzz(const <int>[7, 18]);
    await _speech.stop();
    await _analyzeText(text);
  }

  VoiceAnalysis _run(String text, {VoiceIntent? intent, VoiceOption? option, bool single = false}) {
    return ref.read(voiceEngineProvider).analyze(
          text,
          items: itemsOrEmpty(ref.read(itemsProvider)),
          logs: defsOrEmpty(ref.read(logDefsProvider)),
          now: ref.read(clockProvider).now(),
          forceIntent: option?.intent ?? intent,
          forceLogId: option?.logId,
          forceItemId: option?.itemId,
          single: single,
        );
  }

  Future<void> _analyzeText(String text) async {
    if (!mounted) return;
    final analysis = _run(text);
    if (!mounted) return;
    if (analysis.leads.isEmpty) {
      setState(() {
        _stage = _Stage.error;
        _error = analysis.error ?? 'I could not turn that into anything yet.';
        _permissionError = false;
      });
      return;
    }
    _applyAnalysis(analysis, allowAuto: true);
  }

  void _applyAnalysis(VoiceAnalysis analysis, {required bool allowAuto, bool resetTitle = true}) {
    final primary = analysis.primary;
    if (primary == null) return;
    _autoTimer?.cancel();
    if (resetTitle) _title.text = primary.title;
    final auto = allowAuto &&
        _autoAllowed &&
        analysis.leads.length == 1 &&
        primary.valid &&
        primary.confident;
    setState(() {
      _analysis = analysis;
      _edited = null;
      _dirty = false;
      _stage = _Stage.review;
      _error = null;
      _permissionError = false;
      _autoPending = auto;
      _autoSeq++;
    });
    ref.read(appActionsProvider).buzz(const <int>[8, 20, 10]);
    if (auto) {
      final wait = (_prefs.voiceAutoAddSeconds.clamp(2, 10)) * 1000;
      _autoTimer = Timer(Duration(milliseconds: wait), () {
        if (mounted && _stage == _Stage.review && !_dirty) {
          setState(() => _autoPending = false);
          unawaited(_commit());
        }
      });
    }
  }

  void _pickType(VoiceIntent intent) {
    final analysis = _analysis;
    if (analysis == null || _finalTranscript.isEmpty) return;
    final primary = analysis.primary;
    if (primary != null && primary.intent == intent) return;
    _cancelAuto();
    final next = _run(_finalTranscript, intent: intent, single: true);
    if (next.leads.isEmpty) {
      setState(() {
        _stage = _Stage.error;
        _error = 'That does not work as a ${intent.label.toLowerCase()}. Try “${primary?.title ?? 'something else'}”.';
      });
      return;
    }
    ref.read(appActionsProvider).buzz(Haptics.tapSmall);
    _applyAnalysis(next, allowAuto: false);
  }

  void _pickOption(VoiceOption option) {
    if (_finalTranscript.isEmpty) return;
    _cancelAuto();
    final next = _run(_finalTranscript, option: option, single: true);
    if (next.leads.isEmpty) return;
    ref.read(appActionsProvider).buzz(Haptics.tapSmall);
    _applyAnalysis(next, allowAuto: false);
  }

  /// Re-runs understanding from the typed title, keeping any chosen type.
  void _onTitleChanged(String value) {
    final analysis = _analysis;
    if (analysis == null) return;
    _cancelAuto();
    final draft = _currentPrimary();
    if (draft == null) return;
    final next = _run(value, intent: draft.intent, single: true);
    final lead = next.primary;
    if (lead == null) {
      setState(() => _dirty = true);
      return;
    }
    setState(() {
      _dirty = true;
      _autoPending = false;
      _edited = lead.copyWith(title: cleanTitle(value, fallback: value), spoken: draft.spoken);
    });
    // Keep the typed text exactly as the user wrote it.
    _title.text = value;
    _title.selection = TextSelection.collapsed(offset: value.length);
  }

  VoiceDraft? _currentPrimary() {
    final analysis = _analysis;
    if (analysis == null) return null;
    return _edited ?? analysis.primary;
  }

  Future<void> _editField(VoiceField field) async {
    final draft = _currentPrimary();
    if (draft == null) return;
    _cancelAuto();
    final now = ref.read(clockProvider).now();
    final result = await showVoiceFieldEditor(
      context,
      field: field,
      draft: draft,
      today: ymd(now),
      hour: _prefs.hour,
    );
    if (!mounted || result == null) return;
    setState(() {
      _edited = result;
      _dirty = true;
    });
    ref.read(appActionsProvider).buzz(Haptics.tapSmall);
  }

  void _cancelAuto() {
    _autoTimer?.cancel();
    if (_autoPending && mounted) setState(() => _autoPending = false);
  }

  Future<void> _commit() async {
    final analysis = _analysis;
    if (_committing || analysis == null) return;
    final primary = _currentPrimary();
    if (primary == null) return;
    if (primary.intent == VoiceIntent.cancel) {
      _close();
      return;
    }
    if (primary.intent == VoiceIntent.undo) {
      await ref.read(appActionsProvider).undoLastVoice();
      _close();
      return;
    }
    if (!primary.valid) {
      _retry();
      return;
    }
    final single = analysis.leads.length == 1;
    final titleValue = _title.text.trim();
    if (single && primary.intent.isCreate && titleValue.isEmpty) {
      setState(() {
        _stage = _Stage.error;
        _error = 'Add a title first.';
      });
      return;
    }
    _cancelAuto();
    _committing = true;
    if (mounted) setState(() => _stage = _Stage.done);
    final drafts = <VoiceDraft>[primary, ...(primary.companions)];
    if (!single) {
      final rest = analysis.drafts.where((d) => !identical(d, analysis.primary));
      drafts
        ..clear()
        ..add(primary)
        ..addAll(primary.companions)
        ..addAll(rest);
    }
    final ok = await ref.read(appActionsProvider).voiceCommit(
          drafts,
          editedTitle: single && primary.intent.isCreate ? titleValue : null,
          editedDraft: single ? primary : null,
        );
    if (!mounted) return;
    if (!ok) {
      _committing = false;
      setState(() {
        _stage = _Stage.error;
        _error = "Couldn't save that. Try again.";
      });
      return;
    }
    if (primary.intent == VoiceIntent.navigate) return;
    _closeTimer = Timer(const Duration(milliseconds: 680), () {
      if (mounted) _close();
    });
  }

  void _retry() {
    _autoTimer?.cancel();
    _closeTimer?.cancel();
    unawaited(_speech.cancel());
    _committing = false;
    if (mounted) {
      setState(() {
        _stage = _Stage.idle;
        _analysis = null;
        _edited = null;
        _transcript = '';
        _finalTranscript = '';
        _error = null;
        _permissionError = false;
        _autoPending = false;
        _dirty = false;
        _level = 0;
      });
    }
    unawaited(_start());
  }

  void _useExample(String text) {
    if (_committing) return;
    unawaited(_speech.cancel());
    _autoTimer?.cancel();
    setState(() {
      _stage = _Stage.thinking;
      _transcript = text;
      _finalTranscript = text;
      _analysis = null;
      _edited = null;
      _error = null;
      _permissionError = false;
      _autoPending = false;
      _dirty = false;
    });
    unawaited(_analyzeText(text));
  }

  void _close() {
    _autoTimer?.cancel();
    _closeTimer?.cancel();
    unawaited(_speech.cancel());
    ref.read(navProvider.notifier).closeSheet();
  }

  void _openSettings() {
    _close();
    ref.read(appActionsProvider).openSettings();
  }

  Future<void> _openPermissionSettings() async {
    try {
      await openAppSettings();
    } on Object {
      // No settings screen on this host.
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final tx = context.tx;
    final analysis = _analysis;
    final primary = _currentPrimary();
    final nowTick = ref.watch(clockTickProvider).value ?? ref.watch(clockProvider).now();
    final reduce = ref.watch(reduceMotionProvider) || (MediaQuery.maybeDisableAnimationsOf(context) ?? false);
    final listening = _stage == _Stage.listening;
    final thinking = _stage == _Stage.thinking;
    final review = _stage == _Stage.review;
    final done = _stage == _Stage.done;
    final validCount = primary == null ? 0 : (primary.valid ? 1 : 0) + primary.companions.where((c) => c.valid).length;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const GrabHandle(),
          Row(
            children: <Widget>[
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: t.accentSoft,
                  borderRadius: BorderRadius.circular(t.rSm),
                ),
                alignment: Alignment.center,
                child: CalyxIcon('mic', size: 19, color: t.accent),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text('Voice', style: tx.shead.copyWith(color: t.text)),
                    Text(
                      widget.quick ? 'From your home screen — just talk' : 'Speak naturally. Calyx sorts it out.',
                      style: tx.sheadSmall,
                    ),
                  ],
                ),
              ),
              IconBtn(icon: 'settings', label: 'Voice settings', onTap: _openSettings),
              const SizedBox(width: 6),
              IconBtn(icon: 'x', label: 'Close voice', onTap: _close),
            ],
          ),
          const SizedBox(height: 6),
          Center(
            child: AnimatedBuilder(
              animation: _pulse,
              builder: (context, _) => VoiceOrb(
                pulse: _pulse.value,
                level: _level,
                listening: listening,
                thinking: thinking,
                done: done,
                error: _stage == _Stage.error,
                reduceMotion: reduce,
                onTap: () {
                  if (listening) {
                    unawaited(_stopListening());
                  } else if (thinking) {
                    // Let understanding finish.
                  } else if (done) {
                    _close();
                  } else {
                    _retry();
                  }
                },
              ),
            ),
          ),
          Center(
            child: Text(
              _statusTitle(listening, thinking, review, done),
              textAlign: TextAlign.center,
              style: tx.disp(24, color: t.text).copyWith(height: 1.05),
            ),
          ),
          const SizedBox(height: 4),
          Center(
            child: Text(
              _statusSub(listening, thinking, review, done),
              textAlign: TextAlign.center,
              style: tx.body(12.5, weight: FontWeight.w600, color: t.muted),
            ),
          ),
          if (_localeLabel != null && (listening || _stage == _Stage.idle)) ...<Widget>[
            const SizedBox(height: 8),
            Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: t.surface2,
                  borderRadius: BorderRadius.circular(t.rPill),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    CalyxIcon(_prefs.voiceEngine == 'whisper' ? 'wave' : 'globe', size: 12, color: t.accent),
                    const SizedBox(width: 5),
                    Text(
                      '${_prefs.voiceOnDevice ? 'On-device preferred' : 'System recognizer'} · $_localeLabel',
                      style: tx.body(10.5, weight: FontWeight.w700, color: t.muted),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),
          if (_stage == _Stage.error && _error != null)
            _ErrorCard(
              message: _error!,
              permission: _permissionError,
              onSettings: _permissionError ? _openPermissionSettings : null,
            ),
          if (listening && _transcript.isNotEmpty) _TranscriptCard(text: _transcript, partial: true),
          if (thinking && _transcript.isNotEmpty) _TranscriptCard(text: _transcript, partial: false),
          if (review && primary != null) ...<Widget>[
            if (_transcript.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(2, 2, 2, 8),
                child: Text(
                  '“$_transcript”',
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: tx.body(12.5, weight: FontWeight.w500, color: t.muted),
                ),
              ),
            VoiceDraftCard(
              draft: primary,
              index: 0,
              count: analysis?.leads.length ?? 1,
              today: ymd(nowTick),
              hour: _prefs.hour,
              titleController: primary.isEditable || primary.intent == VoiceIntent.addSubtask || primary.intent == VoiceIntent.focus || primary.intent == VoiceIntent.createPage
                  ? _title
                  : null,
              onType: (analysis?.leads.length ?? 1) == 1 && !primary.intent.isItemCommand ? _pickType : null,
              onOption: (analysis?.leads.length ?? 1) == 1 ? _pickOption : null,
              onTitleChanged: () => _onTitleChanged(_title.text),
              onField: _editField,
            ),
            if (analysis != null && analysis.leads.length > 1)
              for (var i = 1; i < analysis.leads.length; i++) ...<Widget>[
                const SizedBox(height: 8),
                VoiceDraftCard(
                  draft: analysis.leads[i],
                  index: i,
                  count: analysis.leads.length,
                  today: ymd(nowTick),
                  hour: _prefs.hour,
                ),
              ],
            if (_autoPending) ...<Widget>[
              const SizedBox(height: 8),
              _AutoAddBar(
                key: ValueKey<int>(_autoSeq),
                seconds: _prefs.voiceAutoAddSeconds.clamp(2, 10),
                onReview: _cancelAuto,
              ),
            ],
          ],
          if (done) ...<Widget>[
            const SizedBox(height: 8),
            SurfaceCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              color: t.accentSoft,
              shadows: const <BoxShadow>[],
              child: Row(
                children: <Widget>[
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(color: t.accent, shape: BoxShape.circle),
                    alignment: Alignment.center,
                    child: CalyxIcon('check', size: 16, color: t.onAccent),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Added. Undo is in the toast if you change your mind.',
                      style: tx.body(13, weight: FontWeight.w600, color: t.text),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (_stage == _Stage.idle || (listening && _transcript.isEmpty) || (review && primary == null)) ...<Widget>[
            const SizedBox(height: 6),
            Text('Try saying', style: tx.body(11, weight: FontWeight.w700, color: t.muted)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                for (final ex in _examples)
                  CalyxChip(
                    label: ex,
                    selected: false,
                    height: 34,
                    padding: const EdgeInsets.symmetric(horizontal: 11),
                    fontSize: 12,
                    onTap: () => _useExample(ex),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 16),
          if (review && primary != null)
            CalyxButton(
              label: _primaryLabel(primary, validCount),
              icon: primary.valid ? primary.intent.icon : 'mic',
              onTap: primary.valid ? _commit : _retry,
            ),
          if (review && !_autoPending) ...<Widget>[
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                Expanded(
                  child: CalyxButton(
                    label: 'Try again',
                    kind: BtnKind.secondary,
                    small: true,
                    icon: 'undo',
                    onTap: _retry,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: CalyxButton(
                    label: 'Close',
                    kind: BtnKind.secondary,
                    small: true,
                    icon: 'x',
                    onTap: _close,
                  ),
                ),
              ],
            ),
          ],
          if (_stage == _Stage.error) ...<Widget>[
            const SizedBox(height: 8),
            CalyxButton(label: 'Try again', icon: 'mic', onTap: _retry),
            const SizedBox(height: 8),
            CalyxButton(
              label: 'Type instead',
              kind: BtnKind.secondary,
              small: true,
              icon: 'spark',
              onTap: () {
                _close();
                ref.read(navProvider.notifier).setCommand(true);
              },
            ),
          ],
          if (listening) ...<Widget>[
            const SizedBox(height: 8),
            CalyxButton(
              label: 'I’m done talking',
              icon: 'check',
              kind: BtnKind.secondary,
              small: true,
              onTap: () => unawaited(_stopListening()),
            ),
          ],
          if (_stage == _Stage.idle) ...<Widget>[
            const SizedBox(height: 8),
            CalyxButton(label: 'Start listening', icon: 'mic', onTap: _retry),
          ],
          const SizedBox(height: 6),
          Center(
            child: Text(
              'Audio is handled by your device’s speech recognizer. Calyx stores only the words you confirm.',
              textAlign: TextAlign.center,
              style: tx.body(10.5, color: t.muted).copyWith(height: 1.4),
            ),
          ),
        ],
      ),
    );
  }

  String _statusTitle(bool listening, bool thinking, bool review, bool done) {
    if (done) return 'Added';
    if (thinking) return 'Understanding…';
    if (review) {
      final n = _analysis?.leads.length ?? 1;
      return n > 1 ? '$n things heard' : 'Here’s what I heard';
    }
    if (listening) return _transcript.trim().isEmpty ? 'Listening…' : 'Go on…';
    if (_stage == _Stage.error) return 'Try again';
    return 'Tap to speak';
  }

  String _statusSub(bool listening, bool thinking, bool review, bool done) {
    if (done) return 'Saved to Calyx';
    if (thinking) return 'Matching times, logs and existing items';
    if (review) return _autoPending ? 'Adding in a moment — tap anything to review first' : 'Tap a chip to change it, then add';
    if (listening) return 'Say a task, event, reminder, timer, log or command';
    if (_stage == _Stage.error) return 'Check the message above';
    return 'Tap the mic, or tap an example below';
  }

  String _primaryLabel(VoiceDraft primary, int validCount) {
    if (!primary.valid) return 'Try again';
    final multi = (_analysis?.leads.length ?? 1) > 1 || primary.companions.isNotEmpty;
    if (multi) {
      final creates = primary.companions.every((c) => c.intent.isCreate) && primary.intent.isCreate;
      final total = validCount + primary.companions.where((c) => c.valid).length;
      return creates ? 'Add $total things' : 'Do $total things';
    }
    return switch (primary.intent) {
      VoiceIntent.event => 'Add event',
      VoiceIntent.task => 'Add task',
      VoiceIntent.reminder => 'Set reminder',
      VoiceIntent.alarm => 'Set alarm',
      VoiceIntent.birthday => 'Add birthday',
      VoiceIntent.countdown => 'Start countdown',
      VoiceIntent.logEntry => 'Log ${primary.title}',
      VoiceIntent.logCreate => 'Start tracking',
      VoiceIntent.completeTask => 'Mark done',
      VoiceIntent.reopenTask => 'Reopen',
      VoiceIntent.deleteItem => 'Delete',
      VoiceIntent.addSubtask => 'Add step',
      VoiceIntent.createPage => 'Create page',
      VoiceIntent.focus => primary.isTimer ? 'Start timer' : 'Start focus',
      VoiceIntent.navigate => 'Open ${primary.title}',
      VoiceIntent.undo => 'Undo',
      VoiceIntent.cancel => 'Close',
      VoiceIntent.unknown => 'Try again',
    };
  }
}

class _TranscriptCard extends StatelessWidget {
  const _TranscriptCard({required this.text, required this.partial});

  final String text;
  final bool partial;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return SurfaceCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      color: t.surface2,
      shadows: const <BoxShadow>[],
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            margin: const EdgeInsets.only(top: 4),
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: partial ? t.accent : t.muted,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: context.tx.disp(20, color: t.text).copyWith(height: 1.15),
            ),
          ),
          if (partial)
            Padding(
              padding: const EdgeInsets.only(left: 8),
              child: Text('live', style: context.tx.body(10, weight: FontWeight.w700, color: t.accent)),
            ),
        ],
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({
    required this.message,
    required this.permission,
    this.onSettings,
  });

  final String message;
  final bool permission;
  final Future<void> Function()? onSettings;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return SurfaceCard(
      padding: const EdgeInsets.all(14),
      color: CalyxTokens.mixTransparent(t.hi, 10),
      shadows: const <BoxShadow>[],
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: CalyxTokens.mixTransparent(t.hi, 18),
              borderRadius: BorderRadius.circular(t.rSm),
            ),
            alignment: Alignment.center,
            child: CalyxIcon('bell', size: 17, color: t.hi),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(message, style: context.tx.body(13, weight: FontWeight.w600, color: t.text)),
                if (permission && onSettings != null) ...<Widget>[
                  const SizedBox(height: 8),
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onSettings!(),
                    child: Text(
                      'Open Android settings',
                      style: context.tx.body(12.5, weight: FontWeight.w800, color: t.hi),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Countdown bar shown when auto-add is on. It is fully cancellable until the
/// last moment.
class _AutoAddBar extends StatelessWidget {
  const _AutoAddBar({super.key, required this.seconds, required this.onReview});

  final int seconds;
  final VoidCallback onReview;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: t.accentSoft,
        borderRadius: BorderRadius.circular(t.rMd),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              CalyxSpinner(size: 14, color: t.accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Adding automatically in ${seconds}s…',
                  style: context.tx.body(12.5, weight: FontWeight.w700, color: t.text),
                ),
              ),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onReview,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(color: t.surface, borderRadius: BorderRadius.circular(t.rPill)),
                  child: Text(
                    'Review first',
                    style: context.tx.body(12, weight: FontWeight.w800, color: t.accent),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(2),
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0, end: 1),
              duration: Duration(seconds: seconds),
              builder: (context, value, _) => SizedBox(
                height: 3,
                child: FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: value,
                  child: ColoredBox(color: t.accent),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
