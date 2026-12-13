import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/voice/voice_engine.dart';
import '../data/voice/speech_service.dart';
import '../data/voice/whisper_service.dart';
import 'providers.dart';

class WhisperDownloadState {
  const WhisperDownloadState({
    this.downloadingModelId,
    this.error,
    this.revision = 0,
  });

  final String? downloadingModelId;
  final String? error;
  final int revision;

  bool get isDownloading => downloadingModelId != null;

  WhisperDownloadState copyWith({
    String? downloadingModelId,
    bool clearDownloading = false,
    String? error,
    bool clearError = false,
    int? revision,
  }) =>
      WhisperDownloadState(
        downloadingModelId: clearDownloading ? null : (downloadingModelId ?? this.downloadingModelId),
        error: clearError ? null : (error ?? this.error),
        revision: revision ?? this.revision,
      );
}

class WhisperDownloadNotifier extends Notifier<WhisperDownloadState> {
  @override
  WhisperDownloadState build() => const WhisperDownloadState();

  Future<bool> download(String modelId) async {
    if (state.isDownloading) return false;
    state = state.copyWith(downloadingModelId: modelId, clearError: true);
    try {
      await ref.read(whisperModelManagerProvider).download(modelId);
      state = WhisperDownloadState(revision: state.revision + 1);
      return true;
    } on Object catch (e) {
      state = WhisperDownloadState(
        error: e.toString(),
        revision: state.revision + 1,
      );
      return false;
    }
  }

  Future<void> remove(String modelId) async {
    if (state.isDownloading) return;
    await ref.read(whisperModelManagerProvider).remove(modelId);
    state = WhisperDownloadState(revision: state.revision + 1);
  }
}

final whisperModelManagerProvider = Provider<WhisperModelManager>((ref) => WhisperModelManager());

final whisperDownloadProvider = NotifierProvider<WhisperDownloadNotifier, WhisperDownloadState>(
  WhisperDownloadNotifier.new,
);

final whisperModelDownloadedProvider = FutureProvider.family<bool, String>((ref, modelId) async {
  ref.watch(whisperDownloadProvider.select((s) => s.revision));
  return ref.read(whisperModelManagerProvider).isDownloaded(modelId);
});

/// The microphone/recognizer wrapper. Overridden with a fake in widget tests.
final voiceSpeechProvider = Provider<VoiceSpeechEngine>((ref) {
  final engine = HybridVoiceSpeechEngine(
    useWhisper: () => (ref.read(prefsProvider).value?.voiceEngine ?? 'whisper') == 'whisper',
    modelId: () => ref.read(prefsProvider).value?.voiceWhisperModel ?? 'tiny.en',
    models: ref.read(whisperModelManagerProvider),
  );
  ref.onDispose(engine.dispose);
  return engine;
});

/// Stateless semantic engine.
final voiceEngineProvider = Provider<VoiceEngine>((ref) => const VoiceEngine());
