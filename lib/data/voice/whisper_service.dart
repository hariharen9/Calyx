import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';
import 'package:whisper_ggml/whisper_ggml.dart';

import 'speech_service.dart';

/// Metadata for selectable offline Whisper models.
class WhisperModelOption {
  const WhisperModelOption({
    required this.id,
    required this.model,
    required this.label,
    required this.subtitle,
  });

  final String id;
  final WhisperModel model;
  final String label;
  final String subtitle;

  String get sizeLabel => '${(model.sizeBytes / (1024 * 1024)).round()} MB';
}

const List<WhisperModelOption> kWhisperModelOptions = <WhisperModelOption>[
  WhisperModelOption(
    id: 'tiny.en',
    model: WhisperModel.tinyEn,
    label: 'Tiny (English)',
    subtitle: 'Fastest on-device · 74 MB',
  ),
  WhisperModelOption(
    id: 'base.en',
    model: WhisperModel.baseEn,
    label: 'Base (English)',
    subtitle: 'Higher accuracy · 141 MB',
  ),
  WhisperModelOption(
    id: 'tiny',
    model: WhisperModel.tiny,
    label: 'Tiny (Multilingual)',
    subtitle: '99 languages · 74 MB',
  ),
  WhisperModelOption(
    id: 'base',
    model: WhisperModel.base,
    label: 'Base (Multilingual)',
    subtitle: '99 languages, higher accuracy · 141 MB',
  ),
];

WhisperModelOption whisperOptionForId(String id) {
  for (final opt in kWhisperModelOptions) {
    if (opt.id == id) return opt;
  }
  return kWhisperModelOptions.first;
}

/// Manages local `ggml-*.bin` Whisper models (status, SHA-256 verified download, removal).
class WhisperModelManager {
  WhisperModelManager({WhisperController? controller})
      : _controller = controller ?? WhisperController();

  final WhisperController _controller;

  Future<bool> isSupportedPlatform() async {
    if (kIsWeb) return false;
    return Platform.isAndroid || Platform.isIOS || Platform.isMacOS || Platform.isWindows || Platform.isLinux;
  }

  Future<bool> isDownloaded(String modelId) async {
    if (!await isSupportedPlatform()) return false;
    final opt = whisperOptionForId(modelId);
    try {
      final path = await _controller.getPath(opt.model);
      final file = File(path);
      if (!file.existsSync()) return false;
      return file.lengthSync() == opt.model.sizeBytes;
    } on Object {
      return false;
    }
  }

  Future<String> download(String modelId) async {
    final opt = whisperOptionForId(modelId);
    return _controller.downloadModel(opt.model);
  }

  Future<void> remove(String modelId) async {
    if (!await isSupportedPlatform()) return;
    final opt = whisperOptionForId(modelId);
    try {
      await _controller.releaseModel();
    } on Object {
      // Nothing loaded.
    }
    try {
      final path = await _controller.getPath(opt.model);
      final file = File(path);
      if (file.existsSync()) {
        await file.delete();
      }
    } on Object {
      // Ignore delete error.
    }
  }
}

/// Voice speech engine that uses offline `whisper.cpp` (`whisper_ggml`) when
/// the selected model is downloaded and `useWhisper()` is true, and seamlessly
/// falls back to the OS [SpeechToTextEngine] otherwise.
class HybridVoiceSpeechEngine implements VoiceSpeechEngine {
  HybridVoiceSpeechEngine({
    required this.useWhisper,
    required this.modelId,
    WhisperModelManager? models,
    WhisperController? controller,
    SpeechToTextEngine? fallback,
  })  : _models = models ?? WhisperModelManager(controller: controller),
        _controller = controller ?? WhisperController(),
        _fallback = fallback ?? SpeechToTextEngine();

  final bool Function() useWhisper;
  final String Function() modelId;
  final WhisperModelManager _models;
  final WhisperController _controller;
  final SpeechToTextEngine _fallback;

  AudioRecorder? _recorder;
  WhisperLiveSession? _session;
  StreamSubscription<String>? _partialsSub;
  StreamSubscription<Uint8List>? _audioSub;
  StreamController<Uint8List>? _pcmCtrl;

  bool _usingFallback = false;
  bool _whisperListening = false;
  bool _cancelled = false;
  ValueChanged<VoiceTranscript>? _onTranscript;
  ValueChanged<bool>? _onListening;

  @override
  bool get listening => _usingFallback ? _fallback.listening : _whisperListening;

  @override
  Future<VoiceStartResult> start({
    required bool onDevice,
    String? localeId,
    required ValueChanged<VoiceTranscript> onTranscript,
    required ValueChanged<double> onLevel,
    required ValueChanged<VoiceSpeechFailure> onFailure,
    required ValueChanged<bool> onListening,
  }) async {
    _cancelled = false;
    _onTranscript = onTranscript;
    _onListening = onListening;

    final selectedModelId = modelId();
    final canWhisper = useWhisper() && await _models.isDownloaded(selectedModelId);

    if (!canWhisper) {
      _usingFallback = true;
      return _fallback.start(
        onDevice: onDevice,
        localeId: localeId,
        onTranscript: onTranscript,
        onLevel: onLevel,
        onFailure: onFailure,
        onListening: onListening,
      );
    }

    if (!kIsWeb) {
      var status = await Permission.microphone.status;
      if (!status.isGranted) {
        status = await Permission.microphone.request();
      }
      if (!status.isGranted) {
        onFailure(VoiceSpeechFailure(
          message: 'Microphone access is blocked. Allow it in Android settings and try again.',
          code: 'permission_denied',
          permission: true,
          permanent: status.isPermanentlyDenied,
        ));
        return VoiceStartResult.error;
      }
    }

    _usingFallback = false;
    final opt = whisperOptionForId(selectedModelId);

    try {
      await _cleanupWhisper();
      final recorder = AudioRecorder();
      _recorder = recorder;
      final pcmStream = await recorder.startStream(
        const RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: 16000,
          numChannels: 1,
        ),
      );

      final pcmCtrl = StreamController<Uint8List>();
      _pcmCtrl = pcmCtrl;
      _audioSub = pcmStream.listen(
        (chunk) {
          if (!_cancelled && !pcmCtrl.isClosed) {
            pcmCtrl.add(chunk);
            onLevel(_pcmRmsLevel(chunk));
          }
        },
        onError: (Object e) {
          if (!pcmCtrl.isClosed) pcmCtrl.addError(e);
        },
        onDone: () {
          if (!pcmCtrl.isClosed) pcmCtrl.close();
        },
      );

      final session = await _controller.transcribeLive(
        model: opt.model,
        pcm16Stream: pcmCtrl.stream,
        lang: opt.model.modelName.endsWith('.en') ? 'en' : 'auto',
        initialPrompt: 'Schedule events, tasks, reminders, alarms, birthdays, countdowns, and daily logs.',
        keepModelLoaded: true,
      );
      _session = session;
      _whisperListening = true;
      onListening(true);

      _partialsSub = session.partials.listen(
        (partial) {
          if (_cancelled) return;
          final clean = partial.trim();
          if (clean.isNotEmpty) {
            onTranscript(VoiceTranscript(words: clean, isFinal: false));
          }
        },
        onError: (Object e) {
          if (_cancelled) return;
          onFailure(VoiceSpeechFailure(
            message: 'Offline Whisper stopped unexpectedly. Tap the mic to try again.',
            code: e.toString(),
          ));
        },
      );

      return VoiceStartResult.started;
    } on Object {
      await _cleanupWhisper();
      // Fall back transparently to the OS recognizer if Whisper audio capture fails.
      _usingFallback = true;
      return _fallback.start(
        onDevice: onDevice,
        localeId: localeId,
        onTranscript: onTranscript,
        onLevel: onLevel,
        onFailure: onFailure,
        onListening: onListening,
      );
    }
  }

  @override
  Future<void> stop() async {
    if (_usingFallback) {
      await _fallback.stop();
      return;
    }
    if (!_whisperListening) return;
    _whisperListening = false;
    final session = _session;
    final onTranscript = _onTranscript;
    final onListening = _onListening;

    try {
      await _recorder?.stop();
    } on Object {
      // Ignore recorder stop error.
    }
    try {
      await _pcmCtrl?.close();
    } on Object {
      // Ignore stream close error.
    }

    String finalText = '';
    if (session != null) {
      try {
        finalText = (await session.stop()).trim();
      } on Object {
        finalText = '';
      }
    }
    await _cleanupWhisper();
    onListening?.call(false);
    if (!_cancelled && finalText.isNotEmpty) {
      onTranscript?.call(VoiceTranscript(words: finalText, isFinal: true));
    }
  }

  @override
  Future<void> cancel() async {
    _cancelled = true;
    _whisperListening = false;
    if (_usingFallback) {
      await _fallback.cancel();
      return;
    }
    try {
      await _recorder?.cancel();
    } on Object {
      // Ignore.
    }
    try {
      await _session?.stop();
    } on Object {
      // Ignore.
    }
    await _cleanupWhisper();
  }

  @override
  Future<String?> systemLocaleLabel() async {
    final opt = whisperOptionForId(modelId());
    if (useWhisper() && await _models.isDownloaded(opt.id)) {
      return 'Offline Whisper · ${opt.label}';
    }
    return _fallback.systemLocaleLabel();
  }

  @override
  Future<void> dispose() async {
    await cancel();
    await _fallback.dispose();
  }

  Future<void> _cleanupWhisper() async {
    await _partialsSub?.cancel();
    _partialsSub = null;
    await _audioSub?.cancel();
    _audioSub = null;
    if (_pcmCtrl != null && !_pcmCtrl!.isClosed) {
      await _pcmCtrl!.close();
    }
    _pcmCtrl = null;
    try {
      await _recorder?.dispose();
    } on Object {
      // Ignore.
    }
    _recorder = null;
    _session = null;
  }

  static double _pcmRmsLevel(Uint8List bytes) {
    if (bytes.length < 2) return -2;
    var sumSq = 0.0;
    final samples = bytes.length ~/ 2;
    for (var i = 0; i + 1 < bytes.length; i += 2) {
      var sample = bytes[i] | (bytes[i + 1] << 8);
      if (sample >= 0x8000) sample -= 0x10000;
      final norm = sample / 32768.0;
      sumSq += norm * norm;
    }
    final rms = math.sqrt(sumSq / math.max(1, samples));
    // Map normalized RMS [0..0.35] onto the [-2..10] scale expected by VoiceSheet.
    return (rms * 32.0).clamp(0.0, 10.0) - 2.0;
  }
}
