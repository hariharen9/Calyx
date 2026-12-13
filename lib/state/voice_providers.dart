import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/voice/voice_engine.dart';
import '../data/voice/speech_service.dart';

/// The microphone/recognizer wrapper. Overridden with a fake in widget tests.
final voiceSpeechProvider = Provider<VoiceSpeechEngine>((ref) {
  final engine = SpeechToTextEngine();
  ref.onDispose(engine.dispose);
  return engine;
});

/// Stateless semantic engine.
final voiceEngineProvider = Provider<VoiceEngine>((ref) => const VoiceEngine());
