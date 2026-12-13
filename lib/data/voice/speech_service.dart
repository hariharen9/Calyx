import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// One transcription update from the OS recognizer.
class VoiceTranscript {
  const VoiceTranscript({required this.words, required this.isFinal, this.confidence = 0});

  final String words;
  final bool isFinal;
  final double confidence;
}

/// A recoverable microphone/recognition problem.
class VoiceSpeechFailure {
  const VoiceSpeechFailure({
    required this.message,
    this.code = '',
    this.permission = false,
    this.permanent = false,
  });

  final String message;
  final String code;
  final bool permission;
  final bool permanent;

  bool get noSpeech => code.contains('no_match') || code.contains('speech_timeout');
}

enum VoiceStartResult { started, unavailable, error }

/// Thin, injectable wrapper around `speech_to_text` so the sheet can be tested
/// with a fake and the app can degrade when no recognizer exists.
abstract interface class VoiceSpeechEngine {
  bool get listening;

  Future<VoiceStartResult> start({
    required bool onDevice,
    String? localeId,
    required ValueChanged<VoiceTranscript> onTranscript,
    required ValueChanged<double> onLevel,
    required ValueChanged<VoiceSpeechFailure> onFailure,
    required ValueChanged<bool> onListening,
  });

  Future<void> stop();
  Future<void> cancel();
  Future<String?> systemLocaleLabel();
  Future<void> dispose();
}

class SpeechToTextEngine implements VoiceSpeechEngine {
  SpeechToTextEngine({SpeechToText? speech}) : _speech = speech ?? SpeechToText();

  final SpeechToText _speech;
  bool _initialized = false;
  int _session = 0;
  bool _allowOnlineFallback = false;
  bool _retriedOnline = false;
  SpeechListenOptions? _currentOptions;
  ValueChanged<VoiceTranscript>? _onTranscript;
  ValueChanged<double>? _onLevel;
  ValueChanged<VoiceSpeechFailure>? _onFailure;
  ValueChanged<bool>? _onListening;

  @override
  bool get listening => _speech.isListening;

  Future<VoiceStartResult?> _ensureReady() async {
    if (!kIsWeb) {
      var status = await Permission.microphone.status;
      if (!status.isGranted) {
        status = await Permission.microphone.request();
      }
      if (!status.isGranted) {
        _onFailure?.call(VoiceSpeechFailure(
          message: 'Microphone access is blocked. Allow it in Android settings and try again.',
          code: 'permission_denied',
          permission: true,
          permanent: status.isPermanentlyDenied,
        ));
        return VoiceStartResult.error;
      }
    }

    if (_initialized) return null;
    try {
      final ok = await _speech.initialize(
        onError: (error) {
          final failure = _mapError(error);
          if (failure.permission) {
            _initialized = false;
          }
          final code = failure.code.toLowerCase();
          final canFallback = _allowOnlineFallback &&
              !_retriedOnline &&
              !failure.permission &&
              !failure.noSpeech &&
              !code.contains('busy');
          if (canFallback) {
            _retriedOnline = true;
            _allowOnlineFallback = false;
            unawaited(_retryOnline(_session));
            return;
          }
          _onFailure?.call(failure);
        },
        onStatus: (status) {
          if (status == 'listening') {
            _onListening?.call(true);
          } else if (status == 'done' || status == 'notListening' || status == 'doneNoResult') {
            _onListening?.call(false);
          }
        },
        finalTimeout: const Duration(milliseconds: 900),
      );
      _initialized = ok;
      return ok ? null : VoiceStartResult.unavailable;
    } on Object catch (e) {
      _initialized = false;
      _onFailure?.call(VoiceSpeechFailure(
        message: 'Speech recognition is not available on this device.',
        code: e.toString(),
      ));
      return VoiceStartResult.unavailable;
    }
  }

  Future<void> _retryOnline(int session) async {
    final options = _currentOptions;
    final onTranscript = _onTranscript;
    final onLevel = _onLevel;
    if (session != _session || options == null || onTranscript == null || onLevel == null) return;
    try {
      await _speech.cancel();
      if (session != _session) return;
      await _speech.listen(
        onResult: (result) {
          onTranscript(VoiceTranscript(
            words: result.recognizedWords.trim(),
            isFinal: result.finalResult,
            confidence: result.alternates.isNotEmpty ? result.alternates.first.confidence : 0,
          ));
        },
        onSoundLevelChange: onLevel,
        listenOptions: options.copyWith(onDevice: false),
      );
      _onListening?.call(true);
    } on Object catch (e) {
      if (session != _session) return;
      _onFailure?.call(VoiceSpeechFailure(
        message: 'Could not start listening. Try again.',
        code: e.toString(),
      ));
    }
  }

  @override
  Future<VoiceStartResult> start({
    required bool onDevice,
    String? localeId,
    required ValueChanged<VoiceTranscript> onTranscript,
    required ValueChanged<double> onLevel,
    required ValueChanged<VoiceSpeechFailure> onFailure,
    required ValueChanged<bool> onListening,
  }) async {
    final session = ++_session;
    _onTranscript = onTranscript;
    _onLevel = onLevel;
    _onFailure = onFailure;
    _onListening = onListening;
    _allowOnlineFallback = onDevice;
    _retriedOnline = false;

    final initFailure = await _ensureReady();
    if (initFailure != null) return initFailure;

    final options = SpeechListenOptions(
      partialResults: true,
      cancelOnError: true,
      onDevice: onDevice,
      listenFor: const Duration(seconds: 45),
      pauseFor: const Duration(seconds: 2, milliseconds: 400),
      localeId: localeId,
    );
    _currentOptions = options;

    Future<void> listen(bool useOnDevice) => _speech.listen(
          onResult: (result) {
            onTranscript(VoiceTranscript(
              words: result.recognizedWords.trim(),
              isFinal: result.finalResult,
              confidence: result.alternates.isNotEmpty ? result.alternates.first.confidence : 0,
            ));
          },
          onSoundLevelChange: onLevel,
          listenOptions: options.copyWith(onDevice: useOnDevice),
        );

    try {
      await listen(onDevice);
      onListening(true);
      return VoiceStartResult.started;
    } on SpeechToTextNotInitializedException {
      _initialized = false;
      final retryInit = await _ensureReady();
      if (retryInit == null) {
        try {
          _allowOnlineFallback = false;
          _retriedOnline = true;
          await listen(false);
          onListening(true);
          return VoiceStartResult.started;
        } on Object catch (e) {
          onFailure(VoiceSpeechFailure(message: 'Could not start listening. Try again.', code: e.toString()));
          return VoiceStartResult.error;
        }
      }
      return retryInit;
    } on Object catch (e) {
      if (onDevice) {
        _allowOnlineFallback = false;
        _retriedOnline = true;
        // Android normally falls back itself; iOS fails hard. Retry online.
        try {
          await listen(false);
          onListening(true);
          return VoiceStartResult.started;
        } on Object {
          // Fall through to the friendly failure below.
        }
      }
      if (session == _session) {
        onFailure(VoiceSpeechFailure(message: 'Could not start listening. Try again.', code: e.toString()));
      }
      return VoiceStartResult.error;
    }
  }

  @override
  Future<void> stop() async {
    _allowOnlineFallback = false;
    try {
      await _speech.stop();
    } on Object {
      // Nothing to stop.
    }
  }

  @override
  Future<void> cancel() async {
    _session++;
    _allowOnlineFallback = false;
    try {
      await _speech.cancel();
    } on Object {
      // Nothing to cancel.
    }
  }

  @override
  Future<String?> systemLocaleLabel() async {
    if (await _ensureReady() != null) return null;
    try {
      final locale = await _speech.systemLocale();
      return locale?.name;
    } on Object {
      return null;
    }
  }

  @override
  Future<void> dispose() async {
    await cancel();
  }

  static VoiceSpeechFailure _mapError(SpeechRecognitionError error) {
    final code = error.errorMsg.toLowerCase();
    final permission = code.contains('permission') || code.contains('insufficient');
    final noMatch = code.contains('no_match') || code.contains('speech_timeout');
    final String message;
    if (permission) {
      message = 'Microphone access is blocked. Allow it in Android settings and try again.';
    } else if (noMatch) {
      message = 'I did not catch that. Tap the mic and try again.';
    } else if (code.contains('network')) {
      message = 'Speech recognition needs a connection for this language. Try again or download the offline language pack.';
    } else if (code.contains('busy')) {
      message = 'The recognizer is busy. Wait a second and tap the mic again.';
    } else if (code.contains('language')) {
      message = 'That language is not installed for speech recognition.';
    } else {
      message = 'Speech recognition stopped. Tap the mic to try again.';
    }
    return VoiceSpeechFailure(
      message: message,
      code: error.errorMsg,
      permission: permission,
      permanent: error.permanent,
    );
  }
}
