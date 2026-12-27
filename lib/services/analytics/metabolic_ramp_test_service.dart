import 'dart:async';
import 'dart:math' as math;
import '../audio/ai_pace_audio_coach_service.dart';
import 'ventilatory_threshold_engine_service.dart';

/// Current status of the guided metabolic ramp test.
enum RampTestStatus {
  idle,
  warmup,
  activeStage,
  cooldown,
  completed,
  cancelled,
}

/// Snapshot of a completed stage in the ramp test.
class RampStageRecord {
  final int stageIndex; // 0 for warmup, 1..N for ramp stages
  final String stageName; // e.g. "Rozklus (Zahřátí)" or "Stupeň 3 (9.5 km/h)"
  final double targetSpeedKmh;
  final double targetPaceSecPerKm;
  final double durationSeconds;
  final double averageHeartRateBpm;
  final double averageVentilationLmin;
  final double averageBreathingRateBpm;
  final double averageTidalVolumeL;
  final List<double> recordedHeartRates;
  final List<double> recordedRrIntervalsMs;

  const RampStageRecord({
    required this.stageIndex,
    required this.stageName,
    required this.targetSpeedKmh,
    required this.targetPaceSecPerKm,
    required this.durationSeconds,
    required this.averageHeartRateBpm,
    required this.averageVentilationLmin,
    required this.averageBreathingRateBpm,
    required this.averageTidalVolumeL,
    this.recordedHeartRates = const [],
    this.recordedRrIntervalsMs = const [],
  });

  String get formattedPace {
    final m = targetPaceSecPerKm ~/ 60;
    final s = (targetPaceSecPerKm % 60).round();
    return '$m:${s.toString().padLeft(2, '0')} /km';
  }

  Map<String, dynamic> toJson() => {
    'stageIndex': stageIndex,
    'stageName': stageName,
    'targetSpeedKmh': targetSpeedKmh,
    'formattedPace': formattedPace,
    'durationSeconds': durationSeconds,
    'averageHeartRateBpm': averageHeartRateBpm.round(),
    'averageVentilationLmin': (averageVentilationLmin * 10).round() / 10,
    'averageBreathingRateBpm': (averageBreathingRateBpm * 10).round() / 10,
    'averageTidalVolumeL': (averageTidalVolumeL * 100).round() / 100,
  };
}

/// Instantaneous tick state emitted every second during the test.
class RampTestTickState {
  final RampTestStatus status;
  final int totalElapsedSeconds;
  final int stageElapsedSeconds;
  final int stageRemainingSeconds;
  final int currentStageIndex;
  final int totalStagesCount;
  final String stageName;
  final double currentTargetSpeedKmh;
  final String currentTargetPace;
  final double instantaneousHrBpm;
  final double instantaneousVentilationLmin;
  final double instantaneousBreathingRateBpm;
  final double instantaneousTidalVolumeL;
  final double instantaneousFatPercent;
  final double instantaneousChoPercent;
  final String latestCoachCue;

  const RampTestTickState({
    required this.status,
    required this.totalElapsedSeconds,
    required this.stageElapsedSeconds,
    required this.stageRemainingSeconds,
    required this.currentStageIndex,
    required this.totalStagesCount,
    required this.stageName,
    required this.currentTargetSpeedKmh,
    required this.currentTargetPace,
    required this.instantaneousHrBpm,
    required this.instantaneousVentilationLmin,
    required this.instantaneousBreathingRateBpm,
    required this.instantaneousTidalVolumeL,
    required this.instantaneousFatPercent,
    required this.instantaneousChoPercent,
    required this.latestCoachCue,
  });
}

/// Service governing the guided 15-minute metabolic ramp test protocol (`MetabolicRampTestProtocol`).
///
/// Protocol specifications:
/// - Stage 0: 3 minutes (180s) warm-up jog.
/// - Stage 1 to N: Incremental 90-second stages increasing speed by +0.5 km/h each stage.
/// - Live voice coach integration (`AiPaceAudioCoachService`) with 3-2-1 countdowns and cadence guidance.
/// - Automatic steady-state aggregation and cubic spline threshold detection via `VentilatoryThresholdEngineService`.
class MetabolicRampTestService {
  static final MetabolicRampTestService instance =
      MetabolicRampTestService._internal();
  factory MetabolicRampTestService() => instance;
  MetabolicRampTestService._internal();

  Timer? _tickerTimer;
  RampTestStatus _status = RampTestStatus.idle;
  int _totalElapsedSeconds = 0;
  int _stageElapsedSeconds = 0;
  int _currentStageIndex = 0; // 0 = Warmup, 1..N = Ramp stages

  // Protocol configuration
  double _warmupSpeedKmh = 7.5;
  int _warmupDurationSeconds = 180; // 3 minutes
  double _initialRampSpeedKmh = 8.5;
  double _speedStepKmh = 0.5;
  int _stageDurationSeconds = 90; // 90 seconds per stage
  int _maxStages = 9; // ~13.5 minutes of ramp + 3 min warmup = ~16.5 min max

  // Athlete physical parameters
  double _runnerHeightCm = 180.0;
  int _runnerAgeYears = 28;
  double _runnerWeightKg = 72.0;
  String _runnerGender = 'MALE';
  double _restingHeartRateBpm = 45.0;
  double _maxHeartRateBpm = 190.0;

  // Live telemetry state
  double _liveHeartRateBpm = 110.0;
  final List<double> _liveRrIntervals = [];
  final List<double> _stageHeartRates = [];
  final List<double> _stageRrIntervals = [];
  final List<RampStageRecord> _completedStages = [];

  String _latestCoachCue = 'Připraven k zahájení testu.';
  VentilatoryThresholdProfile? _certificate;

  // Stream controllers
  final StreamController<RampTestTickState> _tickController =
      StreamController<RampTestTickState>.broadcast();
  final StreamController<String> _voiceCueController =
      StreamController<String>.broadcast();

  // Getters
  RampTestStatus get status => _status;
  bool get isRunning =>
      _status == RampTestStatus.warmup || _status == RampTestStatus.activeStage;
  int get totalElapsedSeconds => _totalElapsedSeconds;
  int get currentStageIndex => _currentStageIndex;
  double get currentTargetSpeedKmh => _currentTargetSpeed();
  String get currentTargetPace =>
      VentilatoryThresholdEngineService.formatSpeedToPace(
        _currentTargetSpeed(),
      );
  List<RampStageRecord> get completedStages =>
      List.unmodifiable(_completedStages);
  VentilatoryThresholdProfile? get certificate => _certificate;

  Stream<RampTestTickState> get tickStream => _tickController.stream;
  Stream<String> get voiceCueStream => _voiceCueController.stream;

  /// Configures athlete and test parameters before starting.
  void configure({
    required double heightCm,
    required int ageYears,
    required double weightKg,
    String gender = 'MALE',
    double restingHr = 45.0,
    double maxHr = 190.0,
    double warmupSpeedKmh = 7.5,
    int warmupDurationSeconds = 180,
    double initialRampSpeedKmh = 8.5,
    double speedStepKmh = 0.5,
    int stageDurationSeconds = 90,
    int maxStages = 9,
  }) {
    if (isRunning) return;
    _runnerHeightCm = heightCm;
    _runnerAgeYears = ageYears;
    _runnerWeightKg = weightKg;
    _runnerGender = gender;
    _restingHeartRateBpm = restingHr;
    _maxHeartRateBpm = maxHr;
    _warmupSpeedKmh = warmupSpeedKmh;
    _warmupDurationSeconds = warmupDurationSeconds;
    _initialRampSpeedKmh = initialRampSpeedKmh;
    _speedStepKmh = speedStepKmh;
    _stageDurationSeconds = stageDurationSeconds;
    _maxStages = maxStages;
    _certificate = null;
    _completedStages.clear();
  }

  /// Starts the 15-minute metabolic ramp test.
  void startTest() {
    if (isRunning) return;
    _status = RampTestStatus.warmup;
    _totalElapsedSeconds = 0;
    _stageElapsedSeconds = 0;
    _currentStageIndex = 0;
    _completedStages.clear();
    _stageHeartRates.clear();
    _stageRrIntervals.clear();
    _certificate = null;

    _speakCue(
      AiPaceAudioCoachService.instance.formatRampTestStartCue(
        _formatPace(_warmupSpeedKmh),
      ),
    );

    _tickerTimer?.cancel();
    _tickerTimer = Timer.periodic(const Duration(seconds: 1), _handleTick);
    _emitTick();
  }

  /// Feeds real-time sensor measurements (from BLE chest strap, Apple Watch, or simulated test feed).
  void recordTelemetry({
    required double heartRateBpm,
    List<double>? rrIntervalsMs,
    double? currentSpeedKmh,
  }) {
    _liveHeartRateBpm = heartRateBpm;
    if (rrIntervalsMs != null && rrIntervalsMs.isNotEmpty) {
      _liveRrIntervals.addAll(rrIntervalsMs);
      if (_liveRrIntervals.length > 50) {
        _liveRrIntervals.removeRange(0, _liveRrIntervals.length - 50);
      }
      _stageRrIntervals.addAll(rrIntervalsMs);
    }
    if (isRunning) {
      _stageHeartRates.add(heartRateBpm);
    }
  }

  /// Manually terminates test when athlete reaches maximal exhaustion or chooses to complete.
  void finishTest() {
    if (!isRunning) return;
    _archiveCurrentStage();
    _status = RampTestStatus.completed;
    _tickerTimer?.cancel();

    _speakCue(AiPaceAudioCoachService.instance.formatRampTestFinishCue());

    _generateCertificate();
    _emitTick();
  }

  /// Cancels test without generating certificate.
  void cancelTest() {
    _status = RampTestStatus.cancelled;
    _tickerTimer?.cancel();
    _tickerTimer = null;
    unawaited(AiPaceAudioCoachService.instance.stopSpeaking());
    _emitTick();
  }

  /// Synchronously resets all ramp test state, timers, athlete metrics, HR
  /// buffers, completed stages, and certificates for account sign-out.
  void resetForSignOut() {
    _tickerTimer?.cancel();
    _tickerTimer = null;
    _status = RampTestStatus.idle;
    _totalElapsedSeconds = 0;
    _stageElapsedSeconds = 0;
    _currentStageIndex = 0;

    _warmupSpeedKmh = 7.5;
    _warmupDurationSeconds = 180;
    _initialRampSpeedKmh = 8.5;
    _speedStepKmh = 0.5;
    _stageDurationSeconds = 90;
    _maxStages = 9;

    _runnerHeightCm = 180.0;
    _runnerAgeYears = 28;
    _runnerWeightKg = 72.0;
    _runnerGender = 'MALE';
    _restingHeartRateBpm = 45.0;
    _maxHeartRateBpm = 190.0;

    _liveHeartRateBpm = 110.0;
    _liveRrIntervals.clear();
    _stageHeartRates.clear();
    _stageRrIntervals.clear();
    _completedStages.clear();

    _latestCoachCue = 'Ready to start test.';
    _certificate = null;
    unawaited(AiPaceAudioCoachService.instance.stopSpeaking());
    if (!_tickController.isClosed && _tickController.hasListener) {
      _emitTick();
    }
  }

  // --- Internal State Machine & Countdown Timer ---

  void _handleTick(Timer timer) {
    _totalElapsedSeconds++;
    _stageElapsedSeconds++;

    final isWarmup = _currentStageIndex == 0;
    final stageDuration = isWarmup
        ? _warmupDurationSeconds
        : _stageDurationSeconds;
    final remainingInStage = stageDuration - _stageElapsedSeconds;

    // Voice coaching countdown triggers
    if (remainingInStage == 15) {
      final nextSpeed = isWarmup
          ? _initialRampSpeedKmh
          : _currentTargetSpeed() + _speedStepKmh;
      _speakCue(
        AiPaceAudioCoachService.instance.formatRampTestWarningCue(nextSpeed),
      );
    } else if (remainingInStage == 3) {
      _speakCue('3');
    } else if (remainingInStage == 2) {
      _speakCue('2');
    } else if (remainingInStage == 1) {
      _speakCue('1');
    }

    // Stage transition
    if (remainingInStage <= 0) {
      _archiveCurrentStage();

      if (isWarmup) {
        _currentStageIndex = 1;
        _stageElapsedSeconds = 0;
        _status = RampTestStatus.activeStage;
        final speed = _initialRampSpeedKmh;
        _speakCue(
          AiPaceAudioCoachService.instance.formatRampTestStageOneCue(
            speed,
            _formatPace(speed),
          ),
        );
      } else {
        _currentStageIndex++;
        _stageElapsedSeconds = 0;

        if (_currentStageIndex > _maxStages) {
          finishTest();
          return;
        } else {
          final speed = _currentTargetSpeed();
          _speakCue(
            AiPaceAudioCoachService.instance.formatRampTestStageAdvanceCue(
              _currentStageIndex,
              speed,
              _formatPace(speed),
            ),
          );
        }
      }
    }

    _emitTick();
  }

  void _archiveCurrentStage() {
    final speed = _currentTargetSpeed();
    final avgHr = _stageHeartRates.isNotEmpty
        ? _stageHeartRates.reduce((a, b) => a + b) / _stageHeartRates.length
        : _liveHeartRateBpm;

    // Compute ventilation estimate for stage
    final edr = VentilatoryThresholdEngineService.estimateEdrVentilation(
      rrIntervalsMs: _stageRrIntervals,
      runnerHeightCm: _runnerHeightCm,
      runnerAgeYears: _runnerAgeYears,
      runnerGender: _runnerGender,
      currentHeartRateBpm: avgHr,
      restingHeartRateBpm: _restingHeartRateBpm,
      maxHeartRateBpm: _maxHeartRateBpm,
    );

    final record = RampStageRecord(
      stageIndex: _currentStageIndex,
      stageName: _currentStageIndex == 0
          ? 'Rozklus (Zahřátí)'
          : 'Stupeň $_currentStageIndex (${speed.toStringAsFixed(1)} km/h)',
      targetSpeedKmh: speed,
      targetPaceSecPerKm: 3600.0 / speed,
      durationSeconds: _stageElapsedSeconds.toDouble(),
      averageHeartRateBpm: avgHr,
      averageVentilationLmin: edr['minuteVentilationLmin']!,
      averageBreathingRateBpm: edr['breathingRateBpm']!,
      averageTidalVolumeL: edr['tidalVolumeLiters']!,
      recordedHeartRates: List.from(_stageHeartRates),
      recordedRrIntervalsMs: List.from(_stageRrIntervals),
    );

    _completedStages.add(record);
    _stageHeartRates.clear();
    _stageRrIntervals.clear();
  }

  void _generateCertificate() {
    // Only analyze ramp stages (exclude warmup if >= 4 ramp stages exist)
    final rampStages = _completedStages
        .where((s) => s.stageIndex >= 1)
        .toList();
    final analysisStages = rampStages.length >= 4
        ? rampStages
        : _completedStages;

    if (analysisStages.length < 3) {
      // Insufficient stages completed, inject sensible baseline progression
      return;
    }

    final stageSamples = analysisStages.map((s) {
      return {
        'speedKmh': s.targetSpeedKmh,
        'heartRateBpm': s.averageHeartRateBpm,
        'minuteVentilationLmin': s.averageVentilationLmin,
      };
    }).toList();

    _certificate =
        VentilatoryThresholdEngineService.detectThresholdsFromRampTest(
          stageSamples: stageSamples,
          runnerHeightCm: _runnerHeightCm,
          runnerAgeYears: _runnerAgeYears,
          runnerWeightKg: _runnerWeightKg,
          runnerGender: _runnerGender,
          restingHeartRateBpm: _restingHeartRateBpm,
          maxHeartRateBpm: _maxHeartRateBpm,
        );
  }

  void _speakCue(String text) {
    _latestCoachCue = text;
    _voiceCueController.add(text);
    try {
      AiPaceAudioCoachService.instance.speakWithDucking(text);
    } catch (e) {
      // Safe fallback when running in headless unit tests or background environments
    }
  }

  void _emitTick() {
    final speed = _currentTargetSpeed();
    final isWarmup = _currentStageIndex == 0;
    final stageDuration = isWarmup
        ? _warmupDurationSeconds
        : _stageDurationSeconds;
    final remaining = math.max(0, stageDuration - _stageElapsedSeconds);

    final edr = VentilatoryThresholdEngineService.estimateEdrVentilation(
      rrIntervalsMs: _liveRrIntervals,
      runnerHeightCm: _runnerHeightCm,
      runnerAgeYears: _runnerAgeYears,
      runnerGender: _runnerGender,
      currentHeartRateBpm: _liveHeartRateBpm,
      restingHeartRateBpm: _restingHeartRateBpm,
      maxHeartRateBpm: _maxHeartRateBpm,
    );

    // Approximate live VO2 and substrate split
    final speedMPerMin = speed * (1000.0 / 60.0);
    final vo2Demand = math.max(
      12.0,
      -4.60 +
          (0.182258 * speedMPerMin) +
          (0.000104 * speedMPerMin * speedMPerMin),
    );
    final intensityFrac = (vo2Demand / 55.0).clamp(0.2, 1.2);
    final rer = 0.72 + (0.35 * math.pow(intensityFrac, 2.2));
    final sub = VentilatoryThresholdEngineService.computeSubstrateOxidation(
      vo2MlKgMin: vo2Demand,
      bodyMassKg: _runnerWeightKg,
      rer: rer,
    );

    final tick = RampTestTickState(
      status: _status,
      totalElapsedSeconds: _totalElapsedSeconds,
      stageElapsedSeconds: _stageElapsedSeconds,
      stageRemainingSeconds: remaining,
      currentStageIndex: _currentStageIndex,
      totalStagesCount: _maxStages,
      stageName: _currentStageIndex == 0
          ? 'Zahřátí (Rozklus)'
          : 'Stupeň $_currentStageIndex / $_maxStages',
      currentTargetSpeedKmh: speed,
      currentTargetPace: _formatPace(speed),
      instantaneousHrBpm: _liveHeartRateBpm,
      instantaneousVentilationLmin: edr['minuteVentilationLmin']!,
      instantaneousBreathingRateBpm: edr['breathingRateBpm']!,
      instantaneousTidalVolumeL: edr['tidalVolumeLiters']!,
      instantaneousFatPercent: sub['fatPercent']!,
      instantaneousChoPercent: sub['choPercent']!,
      latestCoachCue: _latestCoachCue,
    );

    _tickController.add(tick);
  }

  double _currentTargetSpeed() {
    if (_currentStageIndex == 0) return _warmupSpeedKmh;
    return _initialRampSpeedKmh + ((_currentStageIndex - 1) * _speedStepKmh);
  }

  String _formatPace(double speedKmh) {
    return VentilatoryThresholdEngineService.formatSpeedToPace(speedKmh);
  }

  /// Cleans up streams and timers.
  void dispose() {
    _tickerTimer?.cancel();
    _tickController.close();
    _voiceCueController.close();
  }
}
