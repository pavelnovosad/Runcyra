import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../haptic_service.dart';
import '../preferences/unit_preferences_service.dart';
import '../../utils/formatters.dart';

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

  static const String _prefEnabledKey = 'audio_coach_enabled';
  static const String _prefLanguageOverrideKey =
      'audio_coach_language_override';
  static const String _prefSplitsEnabledKey = 'audio_coach_splits_enabled';
  static const String _prefPaceCorrectionsEnabledKey =
      'audio_coach_pace_corrections_enabled';
  static const String _prefVolumeKey = 'audio_coach_volume';

  Timer? _cadenceHapticTimer;
  bool _isMetronomeRunning = false;
  int _currentBpm = 180;
  AudioCoachLanguage _currentLanguage = AudioCoachLanguage.en;
  String? _languageOverrideCode;
  bool _isEnabled = true;
  double _volume = 1.0;
  bool _splitAnnouncementsEnabled = true;
  bool _paceCorrectionsEnabled = true;
  bool _preferencesLoaded = false;

  final FlutterTts _flutterTts = FlutterTts();
  bool _isTtsInitialized = false;
  Completer<void>? _activeSpeechCompleter;
  bool _isSpeaking = false;
  final ValueNotifier<bool> isSpeakingNotifier = ValueNotifier<bool>(false);

  bool _isAudioDuckingActive = false;
  final StreamController<AudioCoachEvent> _eventStreamController =
      StreamController<AudioCoachEvent>.broadcast();

  bool get isMetronomeRunning => _isMetronomeRunning;
  int get currentBpm => _currentBpm;
  bool get isAudioDuckingActive => _isAudioDuckingActive;
  bool get isSpeaking => _isSpeaking;
  double get volume => _volume;
  AudioCoachLanguage get currentLanguage => _currentLanguage;
  String? get languageOverrideCode => _languageOverrideCode;
  bool get isEnabled => _isEnabled;
  bool get splitAnnouncementsEnabled => _splitAnnouncementsEnabled;
  bool get paceCorrectionsEnabled => _paceCorrectionsEnabled;
  String get ttsLocaleTag => _ttsLocaleFor(_currentLanguage);
  Stream<AudioCoachEvent> get events => _eventStreamController.stream;

  String _ttsLocaleFor(AudioCoachLanguage lang) {
    switch (lang) {
      case AudioCoachLanguage.cs:
        return 'cs-CZ';
      case AudioCoachLanguage.de:
        return 'de-DE';
      case AudioCoachLanguage.es:
        return 'es-ES';
      case AudioCoachLanguage.en:
        return 'en-US';
    }
  }

  String? _normalizeOverrideCode(String? code) {
    if (code == null) return null;
    final trimmed = code.trim().toLowerCase();
    if (trimmed.isEmpty || trimmed == 'auto') return null;
    if (trimmed == 'cs' ||
        trimmed == 'de' ||
        trimmed == 'es' ||
        trimmed == 'en') {
      return trimmed;
    }
    return null;
  }

  Future<void> loadPreferences({String? appLocaleCode}) async {
    final prefs = await SharedPreferences.getInstance();
    _isEnabled = prefs.getBool(_prefEnabledKey) ?? true;
    _volume = (prefs.getDouble(_prefVolumeKey) ?? 1.0).clamp(0.0, 1.0);
    _splitAnnouncementsEnabled = prefs.getBool(_prefSplitsEnabledKey) ?? true;
    _paceCorrectionsEnabled =
        prefs.getBool(_prefPaceCorrectionsEnabledKey) ?? true;
    _languageOverrideCode = _normalizeOverrideCode(
      prefs.getString(_prefLanguageOverrideKey),
    );
    _preferencesLoaded = true;
    final effectiveCode = _languageOverrideCode ?? appLocaleCode ?? 'en';
    setLanguage(effectiveCode);
  }

  Future<void> syncWithAppLocale(String appLocaleCode) async {
    if (!_preferencesLoaded) {
      await loadPreferences(appLocaleCode: appLocaleCode);
      return;
    }
    if (_languageOverrideCode == null) {
      setLanguage(appLocaleCode);
    }
  }

  void _setSpeaking(bool speaking) {
    _isSpeaking = speaking;
    if (isSpeakingNotifier.value != speaking) {
      isSpeakingNotifier.value = speaking;
    }
  }

  /// Sets independent voice-coach volume in `[0.0, 1.0]` and persists it.
  Future<void> setVolume(double volume) async {
    final clamped = volume.isFinite ? volume.clamp(0.0, 1.0) : 1.0;
    _volume = clamped;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_prefVolumeKey, clamped);
    try {
      await _flutterTts.setVolume(clamped);
    } catch (_) {
      // Safe fallback in headless unit test environments without TTS channel
    }
    if (clamped == 0.0) {
      await stopSpeaking();
    }
  }

  /// Immediately stops active speech output and restores background audio.
  Future<void> stopSpeaking() async {
    try {
      await _flutterTts.stop();
    } catch (_) {
      // Safe fallback in headless unit test environments without TTS channel
    }
    if (_activeSpeechCompleter != null &&
        !_activeSpeechCompleter!.isCompleted) {
      _activeSpeechCompleter!.complete();
    }
    _setSpeaking(false);
    restoreBackgroundMusic();
  }

  /// Pauses active speech output (falling back to stop when unsupported) and
  /// restores background audio.
  Future<void> pauseSpeaking() async {
    try {
      await _flutterTts.pause();
    } catch (_) {
      await stopSpeaking();
      return;
    }
    _setSpeaking(false);
    restoreBackgroundMusic();
  }

  Future<void> setEnabled(bool enabled) async {
    _isEnabled = enabled;
    if (!enabled) {
      await stopSpeaking();
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefEnabledKey, enabled);
  }

  Future<void> setLanguageOverride(
    String? code, {
    String? appLocaleCode,
  }) async {
    final normalized = _normalizeOverrideCode(code);
    _languageOverrideCode = normalized;
    final prefs = await SharedPreferences.getInstance();
    if (normalized == null) {
      await prefs.remove(_prefLanguageOverrideKey);
    } else {
      await prefs.setString(_prefLanguageOverrideKey, normalized);
    }
    setLanguage(normalized ?? appLocaleCode ?? 'en');
  }

  Future<void> setSplitAnnouncementsEnabled(bool enabled) async {
    _splitAnnouncementsEnabled = enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefSplitsEnabledKey, enabled);
  }

  Future<void> setPaceCorrectionsEnabled(bool enabled) async {
    _paceCorrectionsEnabled = enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefPaceCorrectionsEnabledKey, enabled);
  }

  @visibleForTesting
  void resetForTesting() {
    stopCadenceMetronome();
    _currentLanguage = AudioCoachLanguage.en;
    _languageOverrideCode = null;
    _isEnabled = true;
    _volume = 1.0;
    _setSpeaking(false);
    _splitAnnouncementsEnabled = true;
    _paceCorrectionsEnabled = true;
    _preferencesLoaded = false;
    _isTtsInitialized = false;
    _isAudioDuckingActive = false;
  }

  Future<void> _initTts() async {
    if (_isTtsInitialized) return;
    try {
      await _flutterTts.setLanguage(_ttsLocaleFor(_currentLanguage));
      await _flutterTts.setSpeechRate(0.52);
      await _flutterTts.setPitch(1.0);
      await _flutterTts.setVolume(_volume);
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
        _setSpeaking(false);
        restoreBackgroundMusic();
        if (_activeSpeechCompleter != null &&
            !_activeSpeechCompleter!.isCompleted) {
          _activeSpeechCompleter!.complete();
        }
      });

      _flutterTts.setCancelHandler(() {
        _setSpeaking(false);
        restoreBackgroundMusic();
        if (_activeSpeechCompleter != null &&
            !_activeSpeechCompleter!.isCompleted) {
          _activeSpeechCompleter!.complete();
        }
      });

      _flutterTts.setErrorHandler((dynamic msg) {
        debugPrint('[AiPaceAudioCoach] TTS hardware error: $msg');
        _setSpeaking(false);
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
        break;
      case 'de':
        _currentLanguage = AudioCoachLanguage.de;
        break;
      case 'es':
        _currentLanguage = AudioCoachLanguage.es;
        break;
      default:
        _currentLanguage = AudioCoachLanguage.en;
        break;
    }
    try {
      unawaited(
        Future<dynamic>.value(
          _flutterTts.setLanguage(_ttsLocaleFor(_currentLanguage)),
        ).catchError((_) => null),
      );
    } catch (_) {
      // Safe fallback in headless unit test environments without TTS channel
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
    if (!_isEnabled || _volume <= 0.0) return;
    await _initTts();

    _setSpeaking(true);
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
          _setSpeaking(false);
          restoreBackgroundMusic();
        },
      );
    } catch (e) {
      debugPrint('[AiPaceAudioCoach] TTS execution error: $e');
      await Future<void>.delayed(speechDuration);
      _setSpeaking(false);
      restoreBackgroundMusic();
    }
  }

  /// Formats a split announcement cue honoring [UnitPreferencesService.instance.isImperial].
  String formatKmSplitCue({
    required int splitNumber,
    required int splitDurationSeconds,
    required int targetPaceSecondsPerKm,
    int? avgHeartRateBpm,
  }) {
    final imperial = UnitPreferencesService.instance.isImperial;
    final adjustedSplitSec = imperial
        ? (splitDurationSeconds / UnitPreferencesService.kmToMiles).round()
        : splitDurationSeconds;
    final adjustedTargetSec = imperial
        ? (targetPaceSecondsPerKm / UnitPreferencesService.kmToMiles).round()
        : targetPaceSecondsPerKm;
    final splitPaceStr = _formatPace(adjustedSplitSec);
    final deltaSeconds = adjustedSplitSec - adjustedTargetSec;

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
        final unitCs = imperial ? 'míle' : 'kilometr';
        return '$splitNumber. $unitCs za $splitPaceStr.$hrText $deltaText';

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
        final unitEn = imperial ? 'Mile' : 'Kilometer';
        return '$unitEn $splitNumber completed in $splitPaceStr. $deltaText';

      case AudioCoachLanguage.de:
        final String deltaText = deltaSeconds < 0
            ? '${(-deltaSeconds).round()} Sekunden schneller als Zieltempo!'
            : '${deltaSeconds.round()} Sekunden hinter dem Zieltempo.';
        final unitDe = imperial ? 'Meile' : 'Kilometer';
        return '$unitDe $splitNumber in $splitPaceStr. $deltaText';

      case AudioCoachLanguage.es:
        final String deltaText = deltaSeconds < 0
            ? '¡${(-deltaSeconds).round()} segundos más rápido que el objetivo!'
            : '${deltaSeconds.round()} segundos por debajo del objetivo.';
        final unitEs = imperial ? 'Milla' : 'Kilómetro';
        return '$unitEs $splitNumber en $splitPaceStr. $deltaText';
    }
  }

  /// Announces 1 km (or mile) split milestone with split time and delta compared to target pace.
  Future<void> announceKmSplit({
    required int splitKilometer,
    required int splitDurationSeconds,
    required int targetPaceSecondsPerKm,
    int? avgHeartRateBpm,
  }) async {
    if (!_isEnabled || !_splitAnnouncementsEnabled) return;
    final cue = formatKmSplitCue(
      splitNumber: splitKilometer,
      splitDurationSeconds: splitDurationSeconds,
      targetPaceSecondsPerKm: targetPaceSecondsPerKm,
      avgHeartRateBpm: avgHeartRateBpm,
    );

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
    final imperial = UnitPreferencesService.instance.isImperial;
    final adjustedPaceSec = imperial
        ? (targetPaceSecondsPerKm / UnitPreferencesService.kmToMiles).round()
        : targetPaceSecondsPerKm.round();
    final paceStr = customTargetPaceStr ?? _formatPace(adjustedPaceSec);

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
        ? switch (_currentLanguage) {
            AudioCoachLanguage.cs => 'Fanoušek',
            AudioCoachLanguage.de => 'Fan',
            AudioCoachLanguage.es => 'Seguidor',
            AudioCoachLanguage.en => 'Supporter',
          }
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
    if (!_isEnabled || !_paceCorrectionsEnabled) return;
    final rawDelta = currentPaceSecondsPerKm - targetPaceSecondsPerKm;
    final deltaSeconds = UnitPreferencesService.instance.isImperial
        ? rawDelta * UnitPreferencesService.milesToKm
        : rawDelta;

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
    final imperial = UnitPreferencesService.instance.isImperial;
    final adjustedPaceSec = imperial
        ? (targetPaceSecondsPerKm / UnitPreferencesService.kmToMiles).round()
        : targetPaceSecondsPerKm.round();
    final paceStr = _formatPace(adjustedPaceSec);

    switch (_currentLanguage) {
      case AudioCoachLanguage.cs:
        final distanceStr = _formatDistanceCz(distanceMeters);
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
        final distEn = imperial
            ? _formatDistanceEn(distanceMeters)
            : (distanceMeters >= 1000
                  ? '${(distanceMeters / 1000).toStringAsFixed(1)} kilometers'
                  : '${distanceMeters.round()} meters');
        return '${repPrefix}Get ready, in 3, 2, 1... let\'s go! $distEn at $paceStr pace.';

      case AudioCoachLanguage.de:
        final repPrefix = totalReps > 1
            ? 'Intervall $repIndex von $totalReps. '
            : '';
        if (durationSeconds != null && durationSeconds > 0) {
          final mins = (durationSeconds / 60).round();
          return '${repPrefix}Bereitmachen, in 3, 2, 1... Tempo anziehen! $mins Minuten bei $paceStr.';
        }
        final distDe = _formatDistanceDe(distanceMeters);
        return '${repPrefix}Bereitmachen, in 3, 2, 1... Tempo anziehen! $distDe bei $paceStr.';

      case AudioCoachLanguage.es:
        final repPrefix = totalReps > 1
            ? 'Intervalo $repIndex de $totalReps. '
            : '';
        if (durationSeconds != null && durationSeconds > 0) {
          final mins = (durationSeconds / 60).round();
          return '$repPrefix¡Prepárate, en 3, 2, 1... aceleramos! $mins minutos al ritmo de $paceStr.';
        }
        final distEs = _formatDistanceEs(distanceMeters);
        return '$repPrefix¡Prepárate, en 3, 2, 1... aceleramos! $distEs al ritmo de $paceStr.';
    }
  }

  /// Format 50% mid-interval check-in cue:
  /// "Máš za sebou 500 metrů, tempo držíš skvěle."
  String formatMidIntervalCue({
    required double completedDistanceMeters,
    required double currentPaceSecondsPerKm,
    required double targetPaceSecondsPerKm,
  }) {
    final imperial = UnitPreferencesService.instance.isImperial;
    final rawDiff = currentPaceSecondsPerKm - targetPaceSecondsPerKm;
    final paceDiff = imperial
        ? rawDiff / UnitPreferencesService.kmToMiles
        : rawDiff;

    switch (_currentLanguage) {
      case AudioCoachLanguage.cs:
        final distCz = _formatDistanceCz(completedDistanceMeters);
        if (paceDiff.abs() <= 6) {
          return 'Máš za sebou $distCz, tempo držíš skvěle.';
        } else if (paceDiff > 6) {
          return 'Máš za sebou $distCz. Zpomaluješ o ${paceDiff.round()} vteřin, lehce přidej.';
        } else {
          return 'Máš za sebou $distCz. Běžíš o ${(-paceDiff).round()} vteřin rychleji než plán, pošetři síly.';
        }

      case AudioCoachLanguage.en:
        final unitLabel = imperial ? 'mile' : 'kilometer';
        if (paceDiff.abs() <= 6) {
          return 'Halfway point! You have completed ${_formatDistanceEn(completedDistanceMeters)}, pacing is locked in.';
        } else if (paceDiff > 6) {
          return 'Halfway point! Pick up the pace by ${paceDiff.round()} seconds per $unitLabel.';
        } else {
          return 'Halfway mark! You are ${(-paceDiff).round()} seconds fast, maintain control.';
        }

      case AudioCoachLanguage.de:
        if (paceDiff.abs() <= 6) {
          return 'Halbzeit nach ${_formatDistanceDe(completedDistanceMeters)}! Tempo ist genau im Zielbereich.';
        } else {
          return 'Halbzeit nach ${_formatDistanceDe(completedDistanceMeters)}! Passe dein Tempo an den Zielbereich an.';
        }

      case AudioCoachLanguage.es:
        if (paceDiff.abs() <= 6) {
          return '¡Mitad del tramo tras ${_formatDistanceEs(completedDistanceMeters)}! Estás clavando el ritmo.';
        } else {
          return '¡Mitad del tramo tras ${_formatDistanceEs(completedDistanceMeters)}! Ajusta el paso al ritmo objetivo.';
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
        if (recoveryDistanceMeters != null && recoveryDistanceMeters > 0) {
          return 'Intervall geschafft! Jetzt ${_formatDistanceDe(recoveryDistanceMeters)} Erholungstrab.';
        }
        return 'Intervall geschafft! Jetzt $recoveryDurationSeconds Sekunden Erholungstrab.';

      case AudioCoachLanguage.es:
        if (recoveryDistanceMeters != null && recoveryDistanceMeters > 0) {
          return '¡Intervalo completado! Ahora ${_formatDistanceEs(recoveryDistanceMeters)} de trote suave.';
        }
        return '¡Intervalo completado! Ahora $recoveryDurationSeconds segundos de trote suave de recuperación.';
    }
  }

  String formatGymRestCompleteCue() {
    switch (_currentLanguage) {
      case AudioCoachLanguage.cs:
        return 'Pauza skončila, další série!';
      case AudioCoachLanguage.de:
        return 'Pause beendet, nächster Satz!';
      case AudioCoachLanguage.es:
        return '¡Descanso terminado, siguiente serie!';
      case AudioCoachLanguage.en:
        return 'Rest complete, next set!';
    }
  }

  String formatRampTestStartCue(String warmupPaceFormatted) {
    switch (_currentLanguage) {
      case AudioCoachLanguage.cs:
        return 'Začínáme řízený metabolický test. První 3 minuty poběžíme lehký rozklus v tempu $warmupPaceFormatted.';
      case AudioCoachLanguage.de:
        return 'Der gesteuerte Stoffwechseltest beginnt. Die ersten 3 Minuten locker einlaufen bei $warmupPaceFormatted.';
      case AudioCoachLanguage.es:
        return 'Comenzamos el test metabólico guiado. Primeros 3 minutos de trote suave a ritmo $warmupPaceFormatted.';
      case AudioCoachLanguage.en:
        return 'Starting controlled metabolic ramp test. First 3 minutes easy warmup at $warmupPaceFormatted pace.';
    }
  }

  String formatRampTestFinishCue() {
    switch (_currentLanguage) {
      case AudioCoachLanguage.cs:
        return 'Výborná práce! Test byl úspěšně dokončen. Generuji tvůj metabolický certifikát prahů VT1 a VT2.';
      case AudioCoachLanguage.de:
        return 'Stark gemacht! Test erfolgreich abgeschlossen. Dein VT1- und VT2-Stoffwechselzertifikat wird erstellt.';
      case AudioCoachLanguage.es:
        return '¡Excelente trabajo! Test completado con éxito. Generando tu certificado metabólico VT1 y VT2.';
      case AudioCoachLanguage.en:
        return 'Great job! Test completed successfully. Generating your VT1 and VT2 metabolic threshold certificate.';
    }
  }

  String formatRampTestWarningCue(double nextSpeedKmh) {
    final units = UnitPreferencesService.instance;
    final speed = units.speedInPreferredUnit(nextSpeedKmh).toStringAsFixed(1);
    final unit = units.speedUnit;
    switch (_currentLanguage) {
      case AudioCoachLanguage.cs:
        return 'Pozor, za 15 sekund zrychlíme na $speed $unit.';
      case AudioCoachLanguage.de:
        return 'Achtung, in 15 Sekunden steigern wir auf $speed $unit.';
      case AudioCoachLanguage.es:
        return 'Atención, en 15 segundos aceleramos a $speed $unit.';
      case AudioCoachLanguage.en:
        return 'Heads up, increasing speed to $speed $unit in 15 seconds.';
    }
  }

  String formatRampTestStageOneCue(double speedKmh, String paceFormatted) {
    final units = UnitPreferencesService.instance;
    final speed = units.speedInPreferredUnit(speedKmh).toStringAsFixed(1);
    final unit = units.speedUnit;
    switch (_currentLanguage) {
      case AudioCoachLanguage.cs:
        return 'Stupeň 1! Zrychlujeme na $speed $unit v tempu $paceFormatted. Dýchej zhluboka.';
      case AudioCoachLanguage.de:
        return 'Stufe 1! Beschleunigen auf $speed $unit, Tempo $paceFormatted. Ruhig und tief atmen.';
      case AudioCoachLanguage.es:
        return '¡Nivel 1! Aceleramos a $speed $unit a ritmo $paceFormatted. Respira profundo.';
      case AudioCoachLanguage.en:
        return 'Stage 1! Picking up to $speed $unit at $paceFormatted pace. Breathe steadily.';
    }
  }

  String formatRampTestStageAdvanceCue(
    int stageIndex,
    double speedKmh,
    String paceFormatted,
  ) {
    final units = UnitPreferencesService.instance;
    final speed = units.speedInPreferredUnit(speedKmh).toStringAsFixed(1);
    final unit = units.speedUnit;
    switch (_currentLanguage) {
      case AudioCoachLanguage.cs:
        return 'Stupeň $stageIndex: $speed $unit. Tempo $paceFormatted.';
      case AudioCoachLanguage.de:
        return 'Stufe $stageIndex: $speed $unit. Tempo $paceFormatted.';
      case AudioCoachLanguage.es:
        return 'Nivel $stageIndex: $speed $unit. Ritmo $paceFormatted.';
      case AudioCoachLanguage.en:
        return 'Stage $stageIndex: $speed $unit. Pace $paceFormatted.';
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
    final imperial = UnitPreferencesService.instance.isImperial;
    final remainingVal = imperial
        ? remainingDistanceKm * UnitPreferencesService.kmToMiles
        : remainingDistanceKm;
    final unitShort = imperial ? 'mi' : 'km';
    switch (_currentLanguage) {
      case AudioCoachLanguage.cs:
        final markerCs = imperial ? 'Míle' : 'Kilometr';
        return '$markerCs $splitKilometer za $splitPaceFormatted. Průměrný tep $avgHr BPM. Do cíle zbývá ${remainingVal.toStringAsFixed(1)} $unitShort.';
      case AudioCoachLanguage.de:
        final markerDe = imperial ? 'Meile' : 'Kilometer';
        return '$markerDe $splitKilometer in $splitPaceFormatted. Puls $avgHr BPM. Noch ${remainingVal.toStringAsFixed(1)} $unitShort verbleibend.';
      case AudioCoachLanguage.es:
        final markerEs = imperial ? 'Milla' : 'Kilómetro';
        return '$markerEs $splitKilometer en $splitPaceFormatted. FC $avgHr BPM. Quedan ${remainingVal.toStringAsFixed(1)} $unitShort.';
      case AudioCoachLanguage.en:
        final markerEn = imperial ? 'Mile' : 'Kilometer';
        return '$markerEn $splitKilometer completed in $splitPaceFormatted. Average HR $avgHr BPM. ${remainingVal.toStringAsFixed(1)} $unitShort remaining.';
    }
  }

  String _formatPace(int totalSeconds) {
    return RunCyraFormatters.formatPaceSeconds(
      totalSeconds.toDouble(),
      fallback: '0:00',
      respectUnitPreference: false,
    );
  }

  String _formatDistanceCz(double meters) {
    if (UnitPreferencesService.instance.isImperial) {
      final miles = (meters / 1000.0) * UnitPreferencesService.kmToMiles;
      if (miles >= 0.25) {
        final formatted = miles.toStringAsFixed(
          (miles - miles.round()).abs() < 0.05 ? 0 : 1,
        );
        return '$formatted ${miles == 1.0 ? 'míle' : 'mílí'}';
      }
      final feet = (meters * UnitPreferencesService.metersToFeet).round();
      return '$feet stop';
    }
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
    if (UnitPreferencesService.instance.isImperial) {
      final miles = (meters / 1000.0) * UnitPreferencesService.kmToMiles;
      if (miles >= 0.25) {
        return '${miles.toStringAsFixed(miles >= 0.995 ? 1 : 2)} mi';
      }
      return '${(meters * UnitPreferencesService.metersToFeet).round()} ft';
    }
    if (meters >= 1000) {
      final km = meters / 1000.0;
      return '${km.toStringAsFixed(1)} km';
    }
    return '${meters.round()}m';
  }

  String _formatDistanceDe(double meters) {
    if (UnitPreferencesService.instance.isImperial) {
      final miles = (meters / 1000.0) * UnitPreferencesService.kmToMiles;
      if (miles >= 0.25) {
        final formatted = miles.toStringAsFixed(
          (miles - miles.round()).abs() < 0.05 ? 0 : 1,
        );
        return '$formatted ${miles == 1.0 ? 'Meile' : 'Meilen'}';
      }
      return '${(meters * UnitPreferencesService.metersToFeet).round()} Fuß';
    }
    if (meters >= 1000) {
      final km = meters / 1000.0;
      return '${km.toStringAsFixed(km.truncateToDouble() == km ? 0 : 1)} Kilometer';
    }
    return '${meters.round()} Meter';
  }

  String _formatDistanceEs(double meters) {
    if (UnitPreferencesService.instance.isImperial) {
      final miles = (meters / 1000.0) * UnitPreferencesService.kmToMiles;
      if (miles >= 0.25) {
        final formatted = miles.toStringAsFixed(
          (miles - miles.round()).abs() < 0.05 ? 0 : 1,
        );
        return '$formatted ${miles == 1.0 ? 'milla' : 'millas'}';
      }
      return '${(meters * UnitPreferencesService.metersToFeet).round()} pies';
    }
    if (meters >= 1000) {
      final km = meters / 1000.0;
      final label = km == 1.0 ? 'kilómetro' : 'kilómetros';
      return '${km.toStringAsFixed(km.truncateToDouble() == km ? 0 : 1)} $label';
    }
    return '${meters.round()} metros';
  }
}
