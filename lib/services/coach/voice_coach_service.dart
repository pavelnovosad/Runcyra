import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Service for real-time voice-to-text input in the AI Coach chat.
///
/// Uses the `speech_to_text` package for on-device speech recognition.
/// Falls back to simulated transcript when STT is unavailable
/// (e.g. on simulators, CI, or when microphone permission is denied).
///
/// Usage:
/// ```dart
/// final service = VoiceCoachService();
/// await service.initialize();
/// final text = await service.listen(localeId: 'cs_CZ');
/// ```
class VoiceCoachService {
  VoiceCoachService();

  final SpeechToText _stt = SpeechToText();
  bool _isInitialized = false;
  bool _isListening = false;
  bool _isAvailable = false;

  /// Whether the service has been initialized.
  bool get isInitialized => _isInitialized;

  /// Whether the service is currently listening.
  bool get isListening => _isListening;

  /// Whether speech recognition is available on this device.
  bool get isAvailable => _isAvailable;

  /// Stream of partial recognition results for live UI updates.
  final StreamController<String> _partialResultController =
      StreamController<String>.broadcast();
  Stream<String> get partialResults => _partialResultController.stream;

  /// Initialize the speech recognition engine.
  ///
  /// Returns `true` if the engine is available and ready.
  /// Returns `false` if the platform does not support speech recognition
  /// (safe to continue with simulated voice in that case).
  Future<bool> initialize() async {
    if (_isInitialized) return _isAvailable;

    try {
      _isAvailable = await _stt.initialize(
        onError: (error) {
          debugPrint('[VoiceCoachService] STT error: ${error.errorMsg}');
          _isListening = false;
        },
        onStatus: (status) {
          debugPrint('[VoiceCoachService] STT status: $status');
        },
      );
      _isInitialized = true;
      debugPrint('[VoiceCoachService] Initialized (available: $_isAvailable)');
      return _isAvailable;
    } catch (e) {
      debugPrint('[VoiceCoachService] Init failed: $e — using simulated mode');
      _isInitialized = true;
      _isAvailable = false;
      return false;
    }
  }

  /// Listen for speech and return the recognized text.
  ///
  /// [localeId] defaults to Czech (`cs_CZ`).
  /// [maxDuration] is the maximum listening time.
  /// [customSimulatedTranscript] overrides the default simulated text
  /// when STT is unavailable.
  ///
  /// Returns recognized text, or `null` if nothing was recognized
  /// or if speech recognition is unavailable.
  ///
  /// While listening, partial results are emitted on [partialResults].
  Future<String?> listen({
    String localeId = 'cs_CZ',
    Duration maxDuration = const Duration(seconds: 10),
    String? customSimulatedTranscript,
  }) async {
    if (!_isInitialized) {
      await initialize();
    }

    if (!_isAvailable) {
      debugPrint(
        '[VoiceCoachService] Not available — returning simulated text',
      );
      return _simulateSpeech(
        customSimulatedTranscript ?? _getSimulatedTranscript(localeId),
      );
    }

    _isListening = true;
    final completer = Completer<String?>();
    String lastWords = '';

    try {
      await _stt.listen(
        onResult: (result) {
          lastWords = result.recognizedWords;
          _partialResultController.add(lastWords);

          if (result.finalResult) {
            _isListening = false;
            if (!completer.isCompleted) {
              completer.complete(lastWords.isNotEmpty ? lastWords : null);
            }
          }
        },
        listenOptions: SpeechListenOptions(
          listenMode: ListenMode.confirmation,
          cancelOnError: true,
          partialResults: true,
          autoPunctuation: true,
        ),
      );

      // Timeout fallback — if no final result received within maxDuration + buffer
      Future.delayed(maxDuration + const Duration(seconds: 2), () {
        if (!completer.isCompleted) {
          _stt.stop();
          _isListening = false;
          completer.complete(lastWords.isNotEmpty ? lastWords : null);
        }
      });

      return await completer.future;
    } catch (e) {
      debugPrint('[VoiceCoachService] Listen error: $e');
      _isListening = false;
      if (!completer.isCompleted) completer.complete(null);
      return null;
    }
  }

  /// Stop listening immediately.
  void stop() {
    _isListening = false;
    _stt.stop();
    debugPrint('[VoiceCoachService] Stopped');
  }

  /// Simulate speech by emitting words one-by-one (for simulators/CI).
  Future<String?> _simulateSpeech(String? text) async {
    if (text == null) return null;

    final words = text.split(' ');
    for (int i = 0; i < words.length; i++) {
      await Future.delayed(const Duration(milliseconds: 300));
      if (!_isListening && i > 0) break;
      _partialResultController.add(words.sublist(0, i + 1).join(' '));
    }
    return text;
  }

  /// Get a simulated transcript based on locale.
  String _getSimulatedTranscript(String localeId) {
    if (localeId.startsWith('cs')) {
      return 'Jaké jsou moje slabé stránky a na co se zaměřit?';
    } else if (localeId.startsWith('de')) {
      return 'Was sind meine Schwächen und worauf sollte ich mich konzentrieren?';
    }
    return 'What are my weak areas and what should I focus on?';
  }

  /// Dispose resources.
  void dispose() {
    _stt.stop();
    _partialResultController.close();
  }
}
