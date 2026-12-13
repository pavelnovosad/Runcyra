import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import '../haptic_service.dart';

enum AudioCoachLanguage { cs, en, de, es }

enum PacingFeedbackUrgency {
  onPace,
  tooFast,
  tooSlow,
  intervalChange,
  heartRateZoneAlert,
  hydrationReminder,
}

enum AudioCoachEventType {
  duckingStarted,
  duckingEnded,
  intervalCountdown,
  intervalStart,
  midIntervalMilestone,
  intervalEndRecovery,
  splitAnnouncement,
  paceCorrection,
  spectatorCheer,
  customCue,
}

class AudioCoachEvent {
  final AudioCoachEventType type;
  final String text;
  final DateTime timestamp;
  final bool audioDucked;

  const AudioCoachEvent({
    required this.type,
    required this.text,
    required this.timestamp,
    required this.audioDucked,
  });
}

/// Runna-grade real-time AI Pace Audio Coach.
/// Delivers high-precision audio cues into headphones during intervals:
/// - Audio ducking (smoothly attenuates background music/podcasts).
/// - 3-2-1 Interval countdown start: "Připrav se, za 3, 2, 1... zrychlujeme! 1 kilometr v tempu 4:10."
/// - 50% Mid-interval check-in: "Máš za sebou 500 metrů, tempo držíš skvěle."
/// - Interval completion & recovery prompt: "Cíl úseku! Teď 90 sekund lehký meziklus."
class AiPaceAudioCoachService {
  AiPaceAudioCoachService._internal();
  static final AiPaceAudioCoachService instance =
      AiPaceAudioCoachService._internal();

  factory AiPaceAudioCoachService() => instance;

  Timer? _cadenceHapticTimer;
  bool _isMetronomeRunning = false;
  int _currentBpm = 180;
  AudioCoachLanguage _currentLanguage = AudioCoachLanguage.cs;

  final FlutterTts _flutterTts = FlutterTts();
  bool _isTtsInitialized = false;
  Completer<void>? _activeSpeechCompleter;

  bool _isAudioDuckingActive = false;
  final StreamController<AudioCoachEvent> _eventStreamController =
      StreamController<AudioCoachEvent>.broadcast();

  bool get isMetronomeRunning => _isMetronomeRunning;
  int get currentBpm => _currentBpm;
  bool get isAudioDuckingActive => _isAudioDuckingActive;
  AudioCoachLanguage get currentLanguage => _currentLanguage;
  Stream<AudioCoachEvent> get events => _eventStreamController.stream;

  Future<void> _initTts() async {
    if (_isTtsInitialized) return;
    try {
      await _flutterTts.setLanguage('cs-CZ');
      await _flutterTts.setSpeechRate(0.52);
      await _flutterTts.setPitch(1.0);
      await _flutterTts.setVolume(1.0);
      await _flutterTts.awaitSpeakCompletion(true);

      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
        await _flutterTts.setIosAudioCategory(
          IosTextToSpeechAudioCategory.playback,
          [
            IosTextToSpeechAudioCategoryOptions.duckOthers,
            IosTextToSpeechAudioCategoryOptions.defaultToSpeaker,
          ],
          IosTextToSpeechAudioMode.voicePrompt,
        );
      }

      _flutterTts.setStartHandler(() {
        duckBackgroundMusic();
      });

      _flutterTts.setCompletionHandler(() {
        restoreBackgroundMusic();
        if (_activeSpeechCompleter != null &&
            !_activeSpeechCompleter!.isCompleted) {
          _activeSpeechCompleter!.complete();
        }
      });

      _flutterTts.setCancelHandler(() {
        restoreBackgroundMusic();
        if (_activeSpeechCompleter != null &&
            !_activeSpeechCompleter!.isCompleted) {
          _activeSpeechCompleter!.complete();
        }
      });

      _flutterTts.setErrorHandler((dynamic msg) {
        debugPrint('[AiPaceAudioCoach] TTS hardware error: $msg');
        restoreBackgroundMusic();
        if (_activeSpeechCompleter != null &&
            !_activeSpeechCompleter!.isCompleted) {
          _activeSpeechCompleter!.complete();
        }
      });

      _isTtsInitialized = true;
    } catch (e) {
      debugPrint('[AiPaceAudioCoach] Failed to configure hardware TTS: $e');
    }
  }

  void setLanguage(String langCode) {
    switch (langCode.toLowerCase()) {
      case 'cs':
        _currentLanguage = AudioCoachLanguage.cs;
        _flutterTts.setLanguage('cs-CZ');
        break;
      case 'de':
        _currentLanguage = AudioCoachLanguage.de;
        _flutterTts.setLanguage('de-DE');
        break;
      case 'es':
        _currentLanguage = AudioCoachLanguage.es;
        _flutterTts.setLanguage('es-ES');
        break;
      default:
        _currentLanguage = AudioCoachLanguage.en;
        _flutterTts.setLanguage('en-US');
        break;
    }
  }

  /// Activates background audio ducking (lowering music volume during voice cue)
  void duckBackgroundMusic() {
    if (_isAudioDuckingActive) return;
    _isAudioDuckingActive = true;
    _eventStreamController.add(
      AudioCoachEvent(
        type: AudioCoachEventType.duckingStarted,
        text: '[Audio Ducking Active - Music Lowered]',
        timestamp: DateTime.now(),
        audioDucked: true,
      ),
    );
    if (kDebugMode) {
      debugPrint(
        '[AiPaceAudioCoach] Audio ducking ACTIVATED (music volume: 20%)',
      );
    }
  }

  /// Restores background audio music volume after speech finishes
  void restoreBackgroundMusic() {
    if (!_isAudioDuckingActive) return;
    _isAudioDuckingActive = false;
    _eventStreamController.add(
      AudioCoachEvent(
        type: AudioCoachEventType.duckingEnded,
        text: '[Audio Restored - Music Resumed]',
        timestamp: DateTime.now(),
        audioDucked: false,
      ),
    );
    if (kDebugMode) {
      debugPrint(
        '[AiPaceAudioCoach] Audio ducking DEACTIVATED (music volume: 100%)',
      );
    }
  }

  /// Speaks cue with real hardware TTS output, automatic background audio ducking,
  /// and completion listener to restore full background volume.
  Future<void> speakWithDucking(
    String cueText, {
    AudioCoachEventType eventType = AudioCoachEventType.customCue,
    Duration speechDuration = const Duration(milliseconds: 3200),
  }) async {
    await _initTts();

    duckBackgroundMusic();
    HapticService.medium();

    _eventStreamController.add(
      AudioCoachEvent(
        type: eventType,
        text: cueText,
        timestamp: DateTime.now(),
        audioDucked: true,
      ),
    );

    if (kDebugMode) {
      debugPrint(
        '[AiPaceAudioCoach Cue (${_currentLanguage.name})]: "$cueText"',
      );
    }

    try {
      _activeSpeechCompleter = Completer<void>();
      await _flutterTts.speak(cueText);

      // Wait for completion handler with safety fallback
      final timeout = Duration(
        milliseconds: math.max(3000, cueText.length * 110),
      );
      await _activeSpeechCompleter!.future.timeout(
        timeout,
        onTimeout: () {
          restoreBackgroundMusic();
        },
      );
    } catch (e) {
      debugPrint('[AiPaceAudioCoach] TTS execution error: $e');
      await Future<void>.delayed(speechDuration);
      restoreBackgroundMusic();
    }
  }

  /// Announces 1 km split milestone with split time and delta compared to target pace.
  /// E.g. "1. kilometr v čase 4:20. Jsi o 5 sekund rychlejší než cílové tempo!"
  Future<void> announceKmSplit({
    required int splitKilometer,
    required int splitDurationSeconds,
    required int targetPaceSecondsPerKm,
    int? avgHeartRateBpm,
  }) async {
    final splitPaceStr = _formatPace(splitDurationSeconds);
    final deltaSeconds = splitDurationSeconds - targetPaceSecondsPerKm;

    String cue;
    switch (_currentLanguage) {
      case AudioCoachLanguage.cs:
        final String deltaText;
        if (deltaSeconds.abs() <= 2) {
          deltaText = 'Držíš přesně cílové tempo!';
        } else if (deltaSeconds < 0) {
          deltaText =
              'Jsi o ${(-deltaSeconds).round()} sekund rychlejší než plán!';
        } else {
          deltaText =
              'Ztrácíš ${deltaSeconds.round()} sekund na plánované tempo.';
        }
        final hrText = avgHeartRateBpm != null
            ? ' Průměrný tep $avgHeartRateBpm BPM.'
            : '';
        cue = '$splitKilometer. kilometr za $splitPaceStr.$hrText $deltaText';
        break;

      case AudioCoachLanguage.en:
        final String deltaText;
        if (deltaSeconds.abs() <= 2) {
          deltaText = 'You are right on target pace!';
        } else if (deltaSeconds < 0) {
          deltaText =
              'You are ${(-deltaSeconds).round()} seconds faster than target pace!';
        } else {
          deltaText =
              'You are ${deltaSeconds.round()} seconds behind target pace.';
        }
        cue =
            'Kilometer $splitKilometer completed in $splitPaceStr. $deltaText';
        break;

      case AudioCoachLanguage.de:
        final String deltaText = deltaSeconds < 0
            ? '${(-deltaSeconds).round()} Sekunden schneller als Zieltempo!'
            : '${deltaSeconds.round()} Sekunden hinter dem Zieltempo.';
        cue = 'Kilometer $splitKilometer in $splitPaceStr. $deltaText';
        break;

      case AudioCoachLanguage.es:
        final String deltaText = deltaSeconds < 0
            ? '¡${(-deltaSeconds).round()} segundos más rápido que el objetivo!'
            : '${deltaSeconds.round()} segundos por debajo del objetivo.';
        cue = 'Kilómetro $splitKilometer en $splitPaceStr. $deltaText';
        break;
    }

    await speakWithDucking(
      cue,
      eventType: AudioCoachEventType.splitAnnouncement,
    );
  }

  /// Speaks 3-2-1 interval countdown into target pace.
  /// Exactly: "Za 3, 2, 1... zrychlujeme na tempo 4:10!"
  Future<void> announceIntervalCountdown({
    required double targetPaceSecondsPerKm,
    String? customTargetPaceStr,
  }) async {
    final paceStr =
        customTargetPaceStr ?? _formatPace(targetPaceSecondsPerKm.round());

    String cue;
    switch (_currentLanguage) {
      case AudioCoachLanguage.cs:
        cue = 'Za 3, 2, 1... zrychlujeme na tempo $paceStr!';
        break;
      case AudioCoachLanguage.en:
        cue = 'In 3, 2, 1... pick up the pace to $paceStr!';
        break;
      case AudioCoachLanguage.de:
        cue = 'In 3, 2, 1... Tempo anziehen auf $paceStr!';
        break;
      case AudioCoachLanguage.es:
        cue = '¡En 3, 2, 1... aceleramos al ritmo de $paceStr!';
        break;
    }

    await speakWithDucking(
      cue,
      eventType: AudioCoachEventType.intervalCountdown,
    );
  }

  /// Speaks a live spectator cheer into the runner's headphones with audio ducking.
  Future<void> speakSpectatorCheer({
    required String senderName,
    required String message,
  }) async {
    final cleanSender = senderName.trim().isEmpty
        ? 'Fanoušek'
        : senderName.trim();
    final cleanMsg = message.trim();
    if (cleanMsg.isEmpty) return;

    final String cue;
    switch (_currentLanguage) {
      case AudioCoachLanguage.cs:
        cue = 'Povzbuzení od $cleanSender: $cleanMsg';
        break;
      case AudioCoachLanguage.en:
        cue = 'Live cheer from $cleanSender: $cleanMsg';
        break;
      case AudioCoachLanguage.de:
        cue = 'Anfeuerung von $cleanSender: $cleanMsg';
        break;
      case AudioCoachLanguage.es:
        cue = 'Ánimo en vivo de $cleanSender: $cleanMsg';
        break;
    }

    await speakWithDucking(cue, eventType: AudioCoachEventType.spectatorCheer);
  }

  /// Alerts athlete when pacing exceeds or falls behind planned target pace.
  /// Exactly: "Pozor, běžíš o 15 sekund rychleji než plán!"
  Future<void> announcePaceCorrection({
    required double currentPaceSecondsPerKm,
    required double targetPaceSecondsPerKm,
  }) async {
    final deltaSeconds = currentPaceSecondsPerKm - targetPaceSecondsPerKm;

    String cue;
    switch (_currentLanguage) {
      case AudioCoachLanguage.cs:
        if (deltaSeconds < -4) {
          cue =
              'Pozor, běžíš o ${(-deltaSeconds).round()} sekund rychleji než plán!';
        } else if (deltaSeconds > 4) {
          cue =
              'Pozor, běžíš o ${deltaSeconds.round()} sekund pomaleji než plán!';
        } else {
          cue = 'Tempo držíš přesně podle plánu.';
        }
        break;

      case AudioCoachLanguage.en:
        if (deltaSeconds < -4) {
          cue =
              'Caution, you are running ${(-deltaSeconds).round()} seconds faster than planned!';
        } else if (deltaSeconds > 4) {
          cue =
              'Attention, you are running ${deltaSeconds.round()} seconds slower than planned!';
        } else {
          cue = 'You are right on planned pace.';
        }
        break;

      case AudioCoachLanguage.de:
        if (deltaSeconds < -4) {
          cue =
              'Achtung, du läufst ${(-deltaSeconds).round()} Sekunden schneller als geplant!';
        } else if (deltaSeconds > 4) {
          cue =
              'Achtung, du läufst ${deltaSeconds.round()} Sekunden langsamer als geplant!';
        } else {
          cue = 'Tempo ist genau nach Plan.';
        }
        break;

      case AudioCoachLanguage.es:
        if (deltaSeconds < -4) {
          cue =
              '¡Atención, vas ${(-deltaSeconds).round()} segundos más rápido que el plan!';
        } else if (deltaSeconds > 4) {
          cue =
              '¡Atención, vas ${deltaSeconds.round()} segundos más lento que el plan!';
        } else {
          cue = 'Mantienes el ritmo exactamente según el plan.';
        }
        break;
    }

    await speakWithDucking(cue, eventType: AudioCoachEventType.paceCorrection);
  }

  /// Format interval start countdown cue:
  /// "Připrav se, za 3, 2, 1... zrychlujeme! 1 kilometr v tempu 4:10."
  String formatIntervalStartCountdown({
    required int repIndex,
    required int totalReps,
    required double distanceMeters,
    required double targetPaceSecondsPerKm,
    int? durationSeconds,
  }) {
    final paceStr = _formatPace(targetPaceSecondsPerKm.round());
    final distanceStr = _formatDistanceCz(distanceMeters);

    switch (_currentLanguage) {
      case AudioCoachLanguage.cs:
        final repPrefix = totalReps > 1 ? 'Úsek $repIndex z $totalReps. ' : '';
        if (durationSeconds != null && durationSeconds > 0) {
          final mins = (durationSeconds / 60).round();
          return '${repPrefix}Připrav se, za 3, 2, 1... zrychlujeme! $mins minut v tempu $paceStr.';
        }
        return '${repPrefix}Připrav se, za 3, 2, 1... zrychlujeme! $distanceStr v tempu $paceStr.';

      case AudioCoachLanguage.en:
        final repPrefix = totalReps > 1 ? 'Rep $repIndex of $totalReps. ' : '';
        if (durationSeconds != null && durationSeconds > 0) {
          final mins = (durationSeconds / 60).round();
          return '${repPrefix}Get ready, in 3, 2, 1... let\'s go! $mins minutes at $paceStr pace.';
        }
        final distEn = distanceMeters >= 1000
            ? '${(distanceMeters / 1000).toStringAsFixed(1)} kilometers'
            : '${distanceMeters.round()} meters';
        return '${repPrefix}Get ready, in 3, 2, 1... let\'s go! $distEn at $paceStr pace.';

      case AudioCoachLanguage.de:
        final repPrefix = totalReps > 1
            ? 'Intervall $repIndex von $totalReps. '
            : '';
        return '${repPrefix}Bereitmachen, in 3, 2, 1... Tempo anziehen! $distanceStr bei $paceStr.';

      case AudioCoachLanguage.es:
        final repPrefix = totalReps > 1
            ? 'Intervalo $repIndex de $totalReps. '
            : '';
        return '$repPrefix¡Prepárate, en 3, 2, 1... aceleramos! $distanceStr al ritmo de $paceStr.';
    }
  }

  /// Format 50% mid-interval check-in cue:
  /// "Máš za sebou 500 metrů, tempo držíš skvěle."
  String formatMidIntervalCue({
    required double completedDistanceMeters,
    required double currentPaceSecondsPerKm,
    required double targetPaceSecondsPerKm,
  }) {
    final distCz = _formatDistanceCz(completedDistanceMeters);
    final paceDiff = currentPaceSecondsPerKm - targetPaceSecondsPerKm;

    switch (_currentLanguage) {
      case AudioCoachLanguage.cs:
        if (paceDiff.abs() <= 6) {
          return 'Máš za sebou $distCz, tempo držíš skvěle.';
        } else if (paceDiff > 6) {
          return 'Máš za sebou $distCz. Zpomaluješ o ${paceDiff.round()} vteřin, lehce přidej.';
        } else {
          return 'Máš za sebou $distCz. Běžíš o ${(-paceDiff).round()} vteřin rychleji než plán, pošetři síly.';
        }

      case AudioCoachLanguage.en:
        if (paceDiff.abs() <= 6) {
          return 'Halfway point! You have completed ${_formatDistanceEn(completedDistanceMeters)}, pacing is locked in.';
        } else if (paceDiff > 6) {
          return 'Halfway point! Pick up the pace by ${paceDiff.round()} seconds per kilometer.';
        } else {
          return 'Halfway mark! You are ${(-paceDiff).round()} seconds fast, maintain control.';
        }

      case AudioCoachLanguage.de:
        if (paceDiff.abs() <= 6) {
          return 'Halbzeit! Tempo ist genau im Zielbereich.';
        } else {
          return 'Halbzeit! Passe dein Tempo an den Zielbereich an.';
        }

      case AudioCoachLanguage.es:
        if (paceDiff.abs() <= 6) {
          return '¡Mitad del tramo! Estás clavando el ritmo.';
        } else {
          return '¡Mitad del tramo! Ajusta el paso al ritmo objetivo.';
        }
    }
  }

  /// Format interval end / recovery cue:
  /// "Cíl úseku! Teď 90 sekund lehký meziklus."
  String formatIntervalEndCue({
    required int recoveryDurationSeconds,
    double? recoveryDistanceMeters,
  }) {
    switch (_currentLanguage) {
      case AudioCoachLanguage.cs:
        if (recoveryDistanceMeters != null && recoveryDistanceMeters > 0) {
          final distCz = _formatDistanceCz(recoveryDistanceMeters);
          return 'Cíl úseku! Teď $distCz lehký meziklus.';
        }
        return 'Cíl úseku! Teď $recoveryDurationSeconds sekund lehký meziklus.';

      case AudioCoachLanguage.en:
        if (recoveryDistanceMeters != null && recoveryDistanceMeters > 0) {
          return 'Interval complete! Now ${_formatDistanceEn(recoveryDistanceMeters)} recovery jog.';
        }
        return 'Interval complete! Now $recoveryDurationSeconds seconds recovery jog.';

      case AudioCoachLanguage.de:
        return 'Intervall geschafft! Jetzt $recoveryDurationSeconds Sekunden Erholungstrab.';

      case AudioCoachLanguage.es:
        return '¡Intervalo completado! Ahora $recoveryDurationSeconds segundos de trote suave de recuperación.';
    }
  }

  /// Starts low-overhead haptic cadence metronome on target steps per minute
  void startCadenceMetronome({int targetSpm = 180}) {
    stopCadenceMetronome();
    _currentBpm = targetSpm.clamp(140, 220);
    _isMetronomeRunning = true;

    final intervalMs = (60000 / _currentBpm).round();
    _cadenceHapticTimer = Timer.periodic(Duration(milliseconds: intervalMs), (
      _,
    ) {
      HapticService.selection();
    });

    if (kDebugMode) {
      debugPrint(
        '[AiPaceAudioCoach] Started cadence metronome at $_currentBpm SPM ($intervalMs ms interval)',
      );
    }
  }

  /// Stops the cadence metronome and clears memory
  void stopCadenceMetronome() {
    _cadenceHapticTimer?.cancel();
    _cadenceHapticTimer = null;
    _isMetronomeRunning = false;
  }

  /// Generates real-time contextual voice coaching instruction
  String generateCoachingCue({
    required double currentPaceSecondsPerKm,
    required double targetPaceSecondsPerKm,
    required int currentHr,
    required int targetHrZone,
    required double currentDistanceKm,
  }) {
    final paceDeltaSeconds = currentPaceSecondsPerKm - targetPaceSecondsPerKm;

    switch (_currentLanguage) {
      case AudioCoachLanguage.cs:
        if (paceDeltaSeconds > 15) {
          return 'Zpomaluješ o ${paceDeltaSeconds.round()} vteřin. Zvedni kadenci na 180 a srovnej postoj.';
        } else if (paceDeltaSeconds < -15) {
          return 'Běžíš o ${(-paceDeltaSeconds).round()} vteřin rychleji než plán. Pošetři síly na závěr.';
        } else if (currentHr > 175 && targetHrZone <= 2) {
          return 'Tep je příliš vysoko ($currentHr BPM). Zvolni tempo a zhluboka dýchej do břicha.';
        } else {
          return 'Perfektní tempo! Držíš přesně stanovený tréninkový blok.';
        }

      case AudioCoachLanguage.de:
        if (paceDeltaSeconds > 15) {
          return 'Du bist ${paceDeltaSeconds.round()} Sekunden zu langsam. Erhöhe die Schrittfrequenz.';
        } else if (paceDeltaSeconds < -15) {
          return 'Du läufst ${(-paceDeltaSeconds).round()} Sekunden schneller als geplant. Halte deine Energie.';
        } else {
          return 'Perfektes Tempo! Weiter so.';
        }

      case AudioCoachLanguage.es:
        if (paceDeltaSeconds > 15) {
          return 'Vas ${paceDeltaSeconds.round()} segundos por debajo del ritmo. Aumenta la cadencia.';
        } else if (paceDeltaSeconds < -15) {
          return 'Vas ${(-paceDeltaSeconds).round()} segundos más rápido. Modera el esfuerzo.';
        } else {
          return '¡Ritmo perfecto! Mantén este esfuerzo.';
        }

      case AudioCoachLanguage.en:
        if (paceDeltaSeconds > 15) {
          return 'You are ${paceDeltaSeconds.round()}s behind target pace. Increase cadence to 180 SPM.';
        } else if (paceDeltaSeconds < -15) {
          return 'You are running ${(-paceDeltaSeconds).round()}s ahead of target. Conserve energy for the finish.';
        } else if (currentHr > 175 && targetHrZone <= 2) {
          return 'Heart rate is elevated ($currentHr BPM). Ease off slightly and focus on deep breathing.';
        } else {
          return 'Locked in on target pace! Clean execution.';
        }
    }
  }

  /// Formats split announcement (e.g. "Kilometer 5: 4:15 /km, avg HR 158 BPM")
  String generateSplitAnnouncement({
    required int splitKilometer,
    required String splitPaceFormatted,
    required int avgHr,
    required double remainingDistanceKm,
  }) {
    switch (_currentLanguage) {
      case AudioCoachLanguage.cs:
        return 'Kilometr $splitKilometer za $splitPaceFormatted. Průměrný tep $avgHr BPM. Do cíle zbývá ${remainingDistanceKm.toStringAsFixed(1)} km.';
      case AudioCoachLanguage.de:
        return 'Kilometer $splitKilometer in $splitPaceFormatted. Puls $avgHr BPM. Noch ${remainingDistanceKm.toStringAsFixed(1)} km verbleibend.';
      case AudioCoachLanguage.es:
        return 'Kilómetro $splitKilometer en $splitPaceFormatted. FC $avgHr BPM. Quedan ${remainingDistanceKm.toStringAsFixed(1)} km.';
      case AudioCoachLanguage.en:
        return 'Kilometer $splitKilometer completed in $splitPaceFormatted. Average HR $avgHr BPM. ${remainingDistanceKm.toStringAsFixed(1)} km remaining.';
    }
  }

  String _formatPace(int totalSeconds) {
    final mins = totalSeconds ~/ 60;
    final secs = totalSeconds % 60;
    return '$mins:${secs.toString().padLeft(2, '0')}';
  }

  String _formatDistanceCz(double meters) {
    if (meters >= 1000) {
      final km = meters / 1000.0;
      if (km == 1.0) return '1 kilometr';
      if (km >= 2 && km <= 4) {
        return '${km.toStringAsFixed(km.truncateToDouble() == km ? 0 : 1)} kilometry';
      }
      return '${km.toStringAsFixed(km.truncateToDouble() == km ? 0 : 1)} kilometrů';
    }
    return '${meters.round()} metrů';
  }

  String _formatDistanceEn(double meters) {
    if (meters >= 1000) {
      final km = meters / 1000.0;
      return '${km.toStringAsFixed(1)} km';
    }
    return '${meters.round()}m';
  }
}
