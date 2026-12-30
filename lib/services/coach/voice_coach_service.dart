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
  bool _isCancelled = false;
  Timer? _timeoutTimer;
  Completer<String?>? _activeCompleter;
  String _lastWords = '';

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

  void _cancelTimeoutTimer() {
    _timeoutTimer?.cancel();
    _timeoutTimer = null;
  }

  void _finishActiveListen(String? result) {
    _cancelTimeoutTimer();
    _isListening = false;
    final completer = _activeCompleter;
    _activeCompleter = null;
    if (completer != null && !completer.isCompleted) {
      completer.complete(result);
    }
  }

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
          _finishActiveListen(_lastWords.isNotEmpty ? _lastWords : null);
        },
        onStatus: (status) {
          debugPrint('[VoiceCoachService] STT status: $status');
          if ((status == 'done' || status == 'notListening') && _isListening) {
            _finishActiveListen(
              _isCancelled ? null : (_lastWords.isNotEmpty ? _lastWords : null),
            );
          }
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
  /// [maxDuration] defaults to `null` (no content-set timeout; user controls
  /// stop/cancel manually per WCAG 2.2 SC 2.2.1).
  /// [customSimulatedTranscript] overrides the default simulated text
  /// when STT is unavailable.
  ///
  /// Returns recognized text, or `null` if cancelled, nothing was recognized,
  /// or if speech recognition is unavailable.
  ///
  /// While listening, partial results are emitted on [partialResults].
  Future<String?> listen({
    String localeId = 'cs_CZ',
    Duration? maxDuration,
    String? customSimulatedTranscript,
  }) async {
    if (!_isInitialized) {
      await initialize();
    }

    // Ensure no prior session lingers.
    _cancelTimeoutTimer();
    _isCancelled = false;
    _lastWords = '';

    if (!_isAvailable) {
      debugPrint(
        '[VoiceCoachService] Not available — returning simulated text',
      );
      _isListening = true;
      final completer = Completer<String?>();
      _activeCompleter = completer;
      final result = await _simulateSpeech(
        customSimulatedTranscript ?? _getSimulatedTranscript(localeId),
        completer,
      );
      if (identical(_activeCompleter, completer)) {
        _finishActiveListen(result);
      }
      return completer.isCompleted ? completer.future : result;
    }

    _isListening = true;
    final completer = Completer<String?>();
    _activeCompleter = completer;

    try {
      await _stt.listen(
        onResult: (result) {
          if (_isCancelled) return;
          _lastWords = result.recognizedWords;
          if (!_partialResultController.isClosed) {
            _partialResultController.add(_lastWords);
          }

          if (result.finalResult) {
            _finishActiveListen(_lastWords.isNotEmpty ? _lastWords : null);
          }
        },
        listenOptions: SpeechListenOptions(
          listenMode: ListenMode.dictation,
          cancelOnError: true,
          partialResults: true,
          autoPunctuation: true,
        ),
      );

      // Start an optional cancellable timeout only when explicitly requested.
      if (maxDuration != null && !completer.isCompleted) {
        _timeoutTimer = Timer(maxDuration, () {
          if (!completer.isCompleted) {
            _stt.stop();
            _finishActiveListen(_lastWords.isNotEmpty ? _lastWords : null);
          }
        });
      }

      return await completer.future;
    } catch (e) {
      debugPrint('[VoiceCoachService] Listen error: $e');
      _finishActiveListen(null);
      return null;
    }
  }

  /// Stop listening and resolve any active [listen] call with accumulated text.
  void stop() {
    final result = _lastWords.isNotEmpty ? _lastWords : null;
    _cancelTimeoutTimer();
    _isListening = false;
    _stt.stop();
    _finishActiveListen(result);
    debugPrint('[VoiceCoachService] Stopped');
  }

  /// Cancel listening and resolve any active [listen] call with `null`.
  void cancel() {
    _isCancelled = true;
    _cancelTimeoutTimer();
    _isListening = false;
    _lastWords = '';
    _stt.stop();
    _finishActiveListen(null);
    debugPrint('[VoiceCoachService] Cancelled');
  }

  /// Simulate speech by emitting words one-by-one (for simulators/CI).
  Future<String?> _simulateSpeech(
    String? text,
    Completer<String?> completer,
  ) async {
    if (text == null) return null;

    final words = text.split(' ');
    for (int i = 0; i < words.length; i++) {
      await Future.delayed(const Duration(milliseconds: 300));
      if (_isCancelled || completer.isCompleted) return null;
      if (!_isListening) {
        return _lastWords.isNotEmpty ? _lastWords : null;
      }
      _lastWords = words.sublist(0, i + 1).join(' ');
      if (!_partialResultController.isClosed) {
        _partialResultController.add(_lastWords);
      }
    }
    if (_isCancelled || completer.isCompleted) return null;
    return _lastWords.isNotEmpty ? _lastWords : text;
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
    cancel();
    if (!_partialResultController.isClosed) {
      _partialResultController.close();
    }
  }
}
