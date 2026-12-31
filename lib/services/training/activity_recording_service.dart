import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart' hide ActivityType;
import 'package:geolocator/geolocator.dart' as geo show ActivityType;

import '../../models/split_data.dart';
import '../../models/training_session.dart';
import '../crash_reporting_service.dart';
import '../live/live_activity_service.dart';
import '../live/live_beacon_service.dart';
import '../native/watch_connectivity_service.dart';
import '../preferences/unit_preferences_service.dart';
import '../../utils/formatters.dart';
import 'recording_checkpoint_store.dart';
import 'split_derivation_service.dart';

class ActivityRecordingService extends ChangeNotifier {
  static final ActivityRecordingService shared = ActivityRecordingService();

  ActivityType _activityType = ActivityType.running;
  bool _isRecording = false;
  bool _isPaused = false;
  bool _hasPermission = false;
  String? _errorMessage;

  DateTime? _startedAt;
  DateTime? _lastResumeAt;
  Timer? _ticker;
  Timer? _notifyTimer;
  StreamSubscription<Position>? _positionSubscription;
  Position? _lastPosition;

  final List<LatLng> _route = [];
  final List<int> _routePointOffsetsSeconds = [];
  final List<int> _routeSegmentBreakIndices = [];
  bool _pendingRouteSegmentBreak = false;
  final List<double> _distanceBySecond = [];
  final List<double> _speedBySecond = [];
  final List<double> _paceBySecond = [];
  final List<double> _elevationBySecond = [];
  final List<double> _powerBySecond = [];
  final List<double> _cadenceBySecond = [];
  final List<double> _gapBySecond = [];

  // Grade Adjusted Pace (GAP - Minetti 2002 physiological model)
  double _currentGradePercent = 0.0;
  double? _currentGapSecondsPerKm;

  // Automated 1-km splits & manual laps
  final List<Split> _splits = [];
  Duration _lastSplitElapsed = Duration.zero;
  double _lastSplitDistance = 0.0;
  double _lastSplitElevation = 0.0;
  int _lastSplitStreamIndex = 0;
  double get _autoSplitIntervalKm => UnitPreferencesService.instance.isImperial
      ? UnitPreferencesService.milesToKm
      : 1.0;

  double _nextAutoSplitKm = 1.0;
  int _manualLapCount = 0;

  // Auto-Pause state
  bool _autoPauseEnabled = true;
  bool _isAutoPaused = false;
  DateTime? _lowSpeedSince;
  DateTime? _lastMovementAt;

  // Indoor treadmill state (pure Dart, zero GPS permissions required)
  double _treadmillSpeedKmh = 0.0;
  double _treadmillInclinePercent = 0.0;

  bool get isIndoorMode => _activityType.isIndoor;
  double get treadmillSpeedKmh => _treadmillSpeedKmh;
  double get treadmillInclinePercent => _treadmillInclinePercent;

  void setTreadmillSpeedKmh(double kmh) {
    final clamped = kmh.isFinite ? kmh.clamp(0.0, 30.0) : 0.0;
    _treadmillSpeedKmh = clamped;
    if (isIndoorMode && _isRecording && !_isPaused) {
      _currentSpeedKmh = clamped;
      if (clamped > _maxSpeedKmh) _maxSpeedKmh = clamped;
    }
    _notifyNow();
  }

  void adjustTreadmillSpeed(double deltaKmh) {
    setTreadmillSpeedKmh(_treadmillSpeedKmh + deltaKmh);
  }

  void setTreadmillInclinePercent(double pct) {
    final clamped = pct.isFinite ? pct.clamp(0.0, 20.0) : 0.0;
    _treadmillInclinePercent = clamped;
    if (isIndoorMode) {
      _currentGradePercent = clamped;
    }
    _notifyNow();
  }

  void adjustTreadmillIncline(double deltaPct) {
    setTreadmillInclinePercent(_treadmillInclinePercent + deltaPct);
  }

  /// Proportionally calibrates a finished indoor treadmill session to the
  /// exact console distance, updating per-second streams, average pace/speed,
  /// and rebuilding splits while keeping `route` null.
  static TrainingSession calibrateIndoorSession(
    TrainingSession session, {
    required double calibratedDistanceKm,
    double? averageInclinePercent,
    bool? isImperial,
  }) {
    final safeDistanceKm =
        (calibratedDistanceKm.isFinite && calibratedDistanceKm > 0)
        ? calibratedDistanceKm
        : session.distance;
    final scale = (session.distance > 0 && safeDistanceKm > 0)
        ? safeDistanceKm / session.distance
        : 1.0;

    final nextDistanceStream = session.distanceBySecond
        ?.map((d) => d * scale)
        .toList(growable: false);
    final nextSpeedStream = session.speedBySecond
        ?.map((s) => s * scale)
        .toList(growable: false);
    final nextPaceStream = session.paceBySecond
        ?.map((p) => (p > 0 && scale > 0) ? p / scale : p)
        .toList(growable: false);

    final movingSec = session.movingTime.inSeconds > 0
        ? session.movingTime.inSeconds
        : session.duration.inSeconds;
    final nextAvgPace = (safeDistanceKm > 0 && movingSec > 0)
        ? (movingSec / 60.0) / safeDistanceKm
        : session.averagePace;
    final nextAvgSpeed = (safeDistanceKm > 0 && movingSec > 0)
        ? (safeDistanceKm / (movingSec / 3600.0))
        : session.avgSpeed;

    final calibrated = session.copyWith(
      distance: safeDistanceKm,
      averagePace: nextAvgPace,
      avgSpeed: nextAvgSpeed,
      distanceBySecond: nextDistanceStream,
      speedBySecond: nextSpeedStream,
      paceBySecond: nextPaceStream,
      clearRoute: true,
      clearSplitsData: true,
    );

    return const SplitDerivationService().enrich(
      calibrated,
      isImperial: isImperial,
      force: true,
    );
  }

  void Function(bool isAutoPaused)? onAutoPauseStateChanged;
  String? _activeIntervalLabel;

  String? get activeIntervalLabel => _activeIntervalLabel;

  void setActiveIntervalLabel(String? label) {
    final trimmed = label?.trim();
    _activeIntervalLabel = (trimmed == null || trimmed.isEmpty)
        ? null
        : trimmed;
  }

  // Crash-recovery checkpoints
  final RecordingCheckpointStore _checkpointStore =
      const RecordingCheckpointStore();
  int _sessionEpoch = 0;
  int _secondsSinceLastCheckpoint = 0;
  bool _isSavingCheckpoint = false;
  int _lastCheckpointRouteLen = -1;
  double _lastCheckpointDistanceKm = -1.0;
  int _lastCheckpointSplitsLen = -1;
  int _lastCheckpointElapsedSec = -1;

  int get sessionEpoch => _sessionEpoch;

  /// Incremented only when [_route] points change (avoids 1 Hz map rebuilds).
  final ValueNotifier<int> routeVersionNotifier = ValueNotifier<int>(0);

  /// Incremented only when [_splits] change (avoids 1 Hz split-card rebuilds).
  final ValueNotifier<int> splitsVersionNotifier = ValueNotifier<int>(0);

  /// Updated only when pacer visibility or rounded delta seconds change.
  final ValueNotifier<int> pacerStateNotifier = ValueNotifier<int>(0);

  void _bumpRouteVersion() {
    routeVersionNotifier.value = routeVersionNotifier.value + 1;
  }

  void _bumpSplitsVersion() {
    splitsVersionNotifier.value = splitsVersionNotifier.value + 1;
  }

  void _syncPacerNotifier() {
    final key = hasGhostRunner ? (ghostDeltaSeconds.round() * 2 + 1) : 0;
    if (pacerStateNotifier.value != key) {
      pacerStateNotifier.value = key;
    }
  }

  void _clearRouteAndTelemetry() {
    _route.clear();
    _routePointOffsetsSeconds.clear();
    _routeSegmentBreakIndices.clear();
    _pendingRouteSegmentBreak = false;
    _bumpRouteVersion();
    _distanceBySecond.clear();
    _speedBySecond.clear();
    _paceBySecond.clear();
    _elevationBySecond.clear();
    _powerBySecond.clear();
    _cadenceBySecond.clear();
    _gapBySecond.clear();
    _splits.clear();
    _bumpSplitsVersion();
    _distanceKm = 0.0;
    _elevationGain = 0;
    _elevationLoss = 0;
    _minElevation = null;
    _maxElevation = null;
    _maxSpeedKmh = 0.0;
    _activeElapsed = Duration.zero;
    _errorMessage = null;
    _pendingUiNotification = false;
  }

  /// Synchronously invalidates any in-flight recording/checkpoint state on sign-out.
  void clearCache() {
    _sessionEpoch++;
    _ticker?.cancel();
    _ticker = null;
    _notifyTimer?.cancel();
    _notifyTimer = null;
    _isRecording = false;
    _isPaused = false;
    _isAutoPaused = false;
    _resetLiveTelemetryThrottle();
    _lowSpeedSince = null;
    _lastMovementAt = null;
    _startedAt = null;
    _lastResumeAt = null;
    _lastPosition = null;
    _currentSpeedKmh = 0;
    _currentPowerWatts = 0;
    _maxPowerWatts = 0;
    _currentCadence = 0;
    _currentHeartRate = 0;
    _currentGradePercent = 0.0;
    _currentGapSecondsPerKm = null;
    _clearRouteAndTelemetry();
    _lastSplitElapsed = Duration.zero;
    _lastSplitDistance = 0.0;
    _lastSplitElevation = 0.0;
    _lastSplitStreamIndex = 0;
    _nextAutoSplitKm = _autoSplitIntervalKm;
    _manualLapCount = 0;
    _resetCheckpointTracking();
    _activeIntervalLabel = null;
  }

  /// Full async teardown for sign-out / account deletion.
  Future<void> resetForSignOut() async {
    clearCache();
    await _positionSubscription?.cancel();
    _positionSubscription = null;
    await LiveActivityService.instance.resetForSignOut();
    await WatchConnectivityService.instance.clearLiveWorkoutTelemetry();
    await _checkpointStore.clear();
    _notifyNow();
  }

  void _resetCheckpointTracking() {
    _secondsSinceLastCheckpoint = 0;
    _lastCheckpointRouteLen = -1;
    _lastCheckpointDistanceKm = -1.0;
    _lastCheckpointSplitsLen = -1;
    _lastCheckpointElapsedSec = -1;
  }

  // Biometrics and runner configuration
  double _runnerWeightKg = 70.0;
  double _currentPowerWatts = 0;
  double _maxPowerWatts = 0;
  double _currentCadence = 0;
  double _currentHeartRate = 0;

  // Ghost Runner (Virtual Pacer)
  double? _ghostTargetPaceSecondsPerKm;

  // Pacing Target Zone
  int? _targetZone;

  double _distanceKm = 0.0;
  double _currentSpeedKmh = 0.0;
  double _maxSpeedKmh = 0.0;

  double _elevationGain = 0;
  double _elevationLoss = 0;
  double? _minElevation;
  double? _maxElevation;
  Duration _activeElapsed = Duration.zero;
  bool _pendingUiNotification = false;

  ActivityType get activityType => _activityType;
  bool get isRecording => _isRecording;
  bool get isPaused => _isPaused;
  bool get autoPauseEnabled => _autoPauseEnabled;
  bool get isAutoPaused => _isAutoPaused;
  bool get hasPermission => _hasPermission;
  String? get errorMessage => _errorMessage;

  double get _autoPauseThresholdKmh => _activityType.isCyclingLike ? 3.5 : 1.8;
  double get _autoResumeThresholdKmh => _activityType.isCyclingLike ? 5.0 : 2.5;
  static const Duration _autoPauseTriggerDelay = Duration(seconds: 4);

  void setAutoPauseEnabled(bool enabled) {
    if (_autoPauseEnabled == enabled) return;
    _autoPauseEnabled = enabled;
    _lowSpeedSince = null;
    if (!enabled && _isAutoPaused) {
      _exitAutoPause(now: DateTime.now());
      return;
    }
    _notifyNow();
  }

  DateTime? get startedAt => _startedAt;
  double get distanceKm => _distanceKm;
  double get currentSpeedKmh => _currentSpeedKmh;
  double get maxSpeedKmh => _maxSpeedKmh;
  double get elevationGain => _elevationGain;
  double get elevationLoss => _elevationLoss;
  double? get minElevation => _minElevation;
  double? get maxElevation => _maxElevation;
  List<LatLng> get route => List.unmodifiable(_route);
  List<double> get distanceBySecond => List.unmodifiable(_distanceBySecond);
  List<double> get speedBySecond => List.unmodifiable(_speedBySecond);
  List<double> get paceBySecond => List.unmodifiable(_paceBySecond);
  List<double> get elevationBySecond => List.unmodifiable(_elevationBySecond);
  List<double> get powerBySecond => List.unmodifiable(_powerBySecond);
  List<double> get cadenceBySecond => List.unmodifiable(_cadenceBySecond);
  List<double> get gapBySecond => List.unmodifiable(_gapBySecond);

  // Grade Adjusted Pace (GAP) getters
  double get currentGradePercent => _currentGradePercent;
  double? get currentGapSecondsPerKm => _currentGapSecondsPerKm;

  String get formattedGapPace {
    if (_currentGapSecondsPerKm == null || _currentGapSecondsPerKm! <= 0) {
      return '--:--';
    }
    final totalSec = _currentGapSecondsPerKm!.round();
    final mins = totalSec ~/ 60;
    final secs = totalSec % 60;
    return '$mins:${secs.toString().padLeft(2, '0')}';
  }

  double? get averageGapSecondsPerKm {
    final validGaps = _gapBySecond.where((g) => g > 0).toList();
    if (validGaps.isEmpty) return null;
    return validGaps.reduce((a, b) => a + b) / validGaps.length;
  }

  /// Calculates the Minetti (2002) physiological energetic cost ratio for running
  /// at gradient [grade] (vertical rise / horizontal run).
  ///
  /// Reference: Minetti, A. E., et al. (2002). Energy cost of walking and running
  /// at extreme uphill and downhill slopes. J Appl Physiol 93(3): 1039-1046.
  /// Normalized to C(0) = 3.6 J/(kg*m).
  static double calculateGradeCostFactor(double grade) {
    final i = grade.clamp(-0.40, 0.40);
    final costRatio =
        43.167 * math.pow(i, 5) -
        8.444 * math.pow(i, 4) -
        9.111 * math.pow(i, 3) +
        12.139 * math.pow(i, 2) +
        16.222 * i +
        1.0;
    return costRatio.clamp(0.55, 2.50).toDouble();
  }

  List<Split> get splits => List.unmodifiable(_splits);
  Split? get latestSplit => _splits.isNotEmpty ? _splits.last : null;

  double get runnerWeightKg => _runnerWeightKg;
  void setRunnerWeightKg(double weightKg) {
    _runnerWeightKg = weightKg.clamp(35.0, 150.0);
  }

  int get currentPowerWatts => _currentPowerWatts.round();
  int? get maxPowerWatts => _maxPowerWatts > 0 ? _maxPowerWatts.round() : null;

  int? get averagePowerWatts {
    final valid = _powerBySecond.where((p) => p > 0).toList();
    if (valid.isEmpty) {
      return _currentPowerWatts > 0 ? _currentPowerWatts.round() : null;
    }
    return (valid.reduce((a, b) => a + b) / valid.length).round();
  }

  int get currentCadence => _currentCadence.round();

  void setCurrentHeartRate(double hr) {
    _currentHeartRate = hr;
  }

  int? get currentHeartRate => _currentHeartRate > 0
      ? _currentHeartRate.round()
      : (_isRecording && _currentSpeedKmh > 0
            ? (120 + (_currentSpeedKmh * 4.5)).clamp(70, 195).round()
            : null);

  int? get averageCadence {
    final valid = _cadenceBySecond.where((c) => c > 0).toList();
    if (valid.isEmpty) {
      return _currentCadence > 0 ? _currentCadence.round() : null;
    }
    return (valid.reduce((a, b) => a + b) / valid.length).round();
  }

  // Ghost Runner (Virtual Pacer)
  void setGhostTargetPace(double? paceSecondsPerKm) {
    _ghostTargetPaceSecondsPerKm = paceSecondsPerKm;
    _notifyNow();
  }

  double? get ghostTargetPaceSecondsPerKm => _ghostTargetPaceSecondsPerKm;

  bool get hasGhostRunner =>
      _ghostTargetPaceSecondsPerKm != null && _ghostTargetPaceSecondsPerKm! > 0;

  double get ghostTargetDistanceMeters {
    if (!hasGhostRunner || movingTime.inSeconds <= 0) return 0.0;
    return (movingTime.inSeconds / _ghostTargetPaceSecondsPerKm!) * 1000.0;
  }

  double get ghostDeltaMeters {
    if (!hasGhostRunner) return 0.0;
    final actualMeters = _distanceKm * 1000.0;
    return actualMeters - ghostTargetDistanceMeters;
  }

  double get ghostDeltaSeconds {
    if (!hasGhostRunner) return 0.0;
    final targetTimeSec = _distanceKm * _ghostTargetPaceSecondsPerKm!;
    return targetTimeSec - movingTime.inSeconds;
  }

  String get ghostPacingFeedback {
    if (!hasGhostRunner) return '';
    final deltaSec = ghostDeltaSeconds;
    final deltaM = ghostDeltaMeters;
    if (deltaSec.abs() <= 2.5) {
      return 'On target pace (±${deltaSec.abs().toStringAsFixed(0)}s)';
    }
    if (deltaSec > 0) {
      return '+${deltaM.abs().toStringAsFixed(0)}m ahead (+${deltaSec.toStringAsFixed(0)}s)';
    } else {
      return '-${deltaM.abs().toStringAsFixed(0)}m behind (${deltaSec.toStringAsFixed(0)}s)';
    }
  }

  // Target Zone
  void setTargetZone(int? zone) {
    _targetZone = zone;
    _notifyNow();
  }

  int? get targetZone => _targetZone;
  int get currentPaceZone => _estimatePaceZone();
  bool? get isInTargetZone =>
      _targetZone == null ? null : currentPaceZone == _targetZone;

  Duration get elapsed {
    if (!_isRecording || _startedAt == null) {
      return Duration.zero;
    }
    return DateTime.now().difference(_startedAt!);
  }

  Duration get movingTime {
    if (!_isRecording) {
      return _activeElapsed;
    }
    if (_isPaused || _lastResumeAt == null) {
      return _activeElapsed;
    }
    return _activeElapsed + DateTime.now().difference(_lastResumeAt!);
  }

  double? get averagePaceSecondsPerKm {
    if (_distanceKm <= 0 || movingTime.inSeconds <= 0) return null;
    return movingTime.inSeconds / _distanceKm;
  }

  double? get averageSpeedKmh {
    if (movingTime.inSeconds <= 0 || _distanceKm <= 0) return null;
    return _distanceKm / (movingTime.inSeconds / 3600);
  }

  Future<bool> requestPermissions() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        _errorMessage = 'Location services are turned off.';
        _hasPermission = false;
        _notifyNow();
        return false;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        _errorMessage = permission == LocationPermission.deniedForever
            ? 'Location permission is permanently denied.'
            : 'Location permission was denied.';
        _hasPermission = false;
        _notifyNow();
        return false;
      }

      _errorMessage = null;
      _hasPermission = true;
      _notifyNow();
      return true;
    } catch (e, st) {
      _errorMessage = 'Chyba při zjišťování polohy: $e';
      _hasPermission = false;
      _notifyNow();
      CrashReportingService.instance.recordError(
        e,
        st,
        reason: 'Geolocator requestPermissions failed',
      );
      return false;
    }
  }

  Future<bool> start(ActivityType activityType) async {
    final indoor = activityType.isIndoor;
    if (!indoor && !await requestPermissions()) {
      return false;
    }

    await _positionSubscription?.cancel();
    _positionSubscription = null;
    _ticker?.cancel();

    _activityType = activityType;
    _isRecording = true;
    _isPaused = false;
    if (indoor) {
      _errorMessage = null;
      _hasPermission = true;
      _currentGradePercent = _treadmillInclinePercent;
    }
    _resetLiveTelemetryThrottle();
    _startedAt = DateTime.now();
    _lastResumeAt = _startedAt;
    _lastPosition = null;
    _route.clear();
    _routePointOffsetsSeconds.clear();
    _routeSegmentBreakIndices.clear();
    _pendingRouteSegmentBreak = false;
    _bumpRouteVersion();
    _distanceBySecond.clear();
    _speedBySecond.clear();
    _paceBySecond.clear();
    _elevationBySecond.clear();
    _powerBySecond.clear();
    _cadenceBySecond.clear();
    _gapBySecond.clear();
    _currentGradePercent = 0.0;
    _currentGapSecondsPerKm = null;
    _splits.clear();
    _bumpSplitsVersion();
    _lastSplitElapsed = Duration.zero;
    _lastSplitDistance = 0.0;
    _lastSplitElevation = 0.0;
    _lastSplitStreamIndex = 0;
    _nextAutoSplitKm = _autoSplitIntervalKm;
    _manualLapCount = 0;
    _isAutoPaused = false;
    _lowSpeedSince = null;
    _lastMovementAt = _startedAt;
    _resetCheckpointTracking();
    _currentPowerWatts = 0;
    _maxPowerWatts = 0;
    _currentCadence = 0;
    _distanceKm = 0;
    _elevationGain = 0;
    _elevationLoss = 0;
    _minElevation = null;
    _maxElevation = null;
    _currentSpeedKmh = 0;
    _maxSpeedKmh = 0;
    _activeElapsed = Duration.zero;
    _errorMessage = null;

    if (!indoor) {
      _startPositionStream();
    } else if (_treadmillSpeedKmh > 0) {
      _currentSpeedKmh = _treadmillSpeedKmh;
      _maxSpeedKmh = _treadmillSpeedKmh;
    }

    // Sample at t=0 so a stream index is exactly the elapsed second.
    _appendStreamSample();

    unawaited(
      LiveActivityService.instance.startRunningActivity(
        activityType: _activityType.displayName,
        distanceKm: 0.0,
        pace: '--:--',
        heartRateZone: 1,
        heartRate: currentHeartRate ?? 0,
        startTime: _startedAt!,
        targetPaceSeconds: _ghostTargetPaceSecondsPerKm,
      ),
    );

    // The ticker runs through pauses as well. It used to skip them, which put
    // the recorder's streams on a moving-time clock while `duration` stayed on
    // the wall clock — so anything that pairs a stream index with a second
    // (splits, per-split heart rate, VO2max windows, decoupling) read the
    // wrong part of the run after the first stop.
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!_isRecording) return;
      if (isIndoorMode && !_isPaused && !_isAutoPaused) {
        if (_treadmillSpeedKmh > 0) {
          _distanceKm += _treadmillSpeedKmh / 3600.0;
          _currentSpeedKmh = _treadmillSpeedKmh;
          if (_treadmillSpeedKmh > _maxSpeedKmh) {
            _maxSpeedKmh = _treadmillSpeedKmh;
          }
          _currentGradePercent = _treadmillInclinePercent;
          final paceSec = 3600.0 / _treadmillSpeedKmh;
          final gradeFactor = 1.0 + (_treadmillInclinePercent * 0.03);
          _currentGapSecondsPerKm = gradeFactor > 0
              ? paceSec / gradeFactor
              : paceSec;
        } else {
          _currentSpeedKmh = 0.0;
        }
      }
      _appendStreamSample();
      _secondsSinceLastCheckpoint += 1;
      if (_secondsSinceLastCheckpoint >= 15 &&
          (_route.isNotEmpty || movingTime.inSeconds >= 10)) {
        _secondsSinceLastCheckpoint = 0;
        unawaited(saveCheckpointNow());
      }
      _syncLiveActivityTelemetry();
      _notifyNow();
    });

    _notifyNow();
    return true;
  }

  void pause() {
    if (!_isRecording || _isPaused) return;
    _activeElapsed = movingTime;
    _isPaused = true;
    _isAutoPaused = false;
    _lowSpeedSince = null;
    _lastResumeAt = null;
    _currentSpeedKmh = 0;
    _stopPositionStream();
    _syncLiveActivityTelemetry();
    unawaited(saveCheckpointNow());
    _notifyNow();
  }

  void resume() {
    if (!_isRecording || !_isPaused) return;
    final wasAutoPaused = _isAutoPaused;
    _isPaused = false;
    _isAutoPaused = false;
    _lowSpeedSince = null;
    _lastResumeAt = DateTime.now();
    _lastMovementAt = _lastResumeAt;
    _lastPosition = null;
    if (_route.isNotEmpty) {
      _pendingRouteSegmentBreak = true;
    }
    if (_positionSubscription == null) {
      _startPositionStream();
    }
    _syncLiveActivityTelemetry();
    if (wasAutoPaused) {
      onAutoPauseStateChanged?.call(false);
    }
    _notifyNow();
  }

  void _enterAutoPause({DateTime? now}) {
    if (!_isRecording || _isPaused) return;
    final pauseAt = now ?? DateTime.now();
    if (_lastResumeAt != null && !pauseAt.isBefore(_lastResumeAt!)) {
      _activeElapsed += pauseAt.difference(_lastResumeAt!);
    }
    _isPaused = true;
    _isAutoPaused = true;
    _lastResumeAt = null;
    _currentSpeedKmh = 0;
    _currentPowerWatts = 0;
    _currentCadence = 0;
    _lowSpeedSince = null;
    // Keep _positionSubscription active so movement resume can be detected.
    _syncLiveActivityTelemetry();
    onAutoPauseStateChanged?.call(true);
    unawaited(saveCheckpointNow());
    _notifyNow();
  }

  void _exitAutoPause({DateTime? now}) {
    if (!_isRecording || !_isAutoPaused) return;
    final resumeAt = now ?? DateTime.now();
    _isAutoPaused = false;
    _isPaused = false;
    _lastResumeAt = resumeAt;
    _lastMovementAt = resumeAt;
    _lowSpeedSince = null;
    if (_route.isNotEmpty) {
      _pendingRouteSegmentBreak = true;
    }
    _syncLiveActivityTelemetry();
    onAutoPauseStateChanged?.call(false);
    _notifyNow();
  }

  void _evaluateAutoPause({
    required double speedKmh,
    required DateTime timestamp,
  }) {
    if (isIndoorMode || !_autoPauseEnabled || !_isRecording) return;

    if (_isAutoPaused) {
      if (speedKmh >= _autoResumeThresholdKmh) {
        _exitAutoPause(now: timestamp);
      }
      return;
    }

    if (_isPaused) {
      return;
    }

    if (speedKmh < _autoPauseThresholdKmh) {
      _lowSpeedSince ??= timestamp;
      if (timestamp.difference(_lowSpeedSince!) >= _autoPauseTriggerDelay) {
        _enterAutoPause(now: timestamp);
      }
    } else {
      _lowSpeedSince = null;
      _lastMovementAt = timestamp;
    }
  }

  Future<TrainingSession?> finish() async {
    if (!_isRecording || _startedAt == null) return null;

    _activeElapsed = movingTime;

    // Check for remaining partial km lap
    final remainingDistance = _distanceKm - _lastSplitDistance;
    final allSplits = List<Split>.from(_splits);
    if (remainingDistance >= 0.1) {
      final splitNumber = allSplits.length + 1;
      final currentElapsed = _activeElapsed;
      final splitDuration = currentElapsed - _lastSplitElapsed;
      final currentElevation = _lastPosition?.altitude ?? 0.0;
      final elevationDelta = currentElevation - _lastSplitElevation;
      final splitDurationSec = math.max(1, splitDuration.inSeconds);
      final splitPaceSec = splitDurationSec / remainingDistance;

      allSplits.add(
        Split(
          number: splitNumber,
          time: splitDuration,
          distance: remainingDistance,
          paceSecondsPerKm: splitPaceSec,
          elevationChange: elevationDelta,
          cadence: _currentCadence > 0 ? _currentCadence : null,
          avgPower: _currentPowerWatts > 0 ? _currentPowerWatts.round() : null,
          avgSpeed: (remainingDistance / splitDurationSec) * 3600.0,
          activeTime: splitDuration,
          label: '${_distanceKm.toStringAsFixed(2)} km',
        ),
      );
    }

    final session = TrainingSession(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      dateTime: _startedAt!,
      distance: _distanceKm,
      duration: elapsed,
      movingTime: _activeElapsed,
      heartRateZone: _estimateHeartRateZone(),
      paceZone: _estimatePaceZone(),
      perceivedExertion: _estimatePerceivedExertion(),
      notes: _buildAutoNote(),
      route: _route.isEmpty ? null : List<LatLng>.from(_route),
      routePointOffsetsSeconds: _routePointOffsetsSeconds.isEmpty
          ? null
          : List<int>.from(_routePointOffsetsSeconds),
      routeSegmentBreakIndices: _routeSegmentBreakIndices.isEmpty
          ? null
          : List<int>.from(_routeSegmentBreakIndices),
      averagePace: averagePaceSecondsPerKm != null
          ? averagePaceSecondsPerKm! / 60.0
          : null,
      bestPace: _bestPace(),
      averageGapPace: averageGapSecondsPerKm != null
          ? averageGapSecondsPerKm! / 60.0
          : null,
      elevationGain: _elevationGain > 0 ? _elevationGain : null,
      minElevation: _minElevation,
      maxElevation: _maxElevation,
      totalElevationLoss: _elevationLoss > 0 ? _elevationLoss : null,
      activityType: _activityType,
      splitsData: allSplits.isNotEmpty
          ? SplitsData.create(
              splits: allSplits,
              unit: UnitPreferencesService.instance.isImperial
                  ? SplitUnit.mile
                  : SplitUnit.km,
              totalTime: elapsed,
              totalDistance: UnitPreferencesService.instance.isImperial
                  ? _distanceKm * UnitPreferencesService.kmToMiles
                  : _distanceKm,
            )
          : null,
      powerBySecond: _powerBySecond.isEmpty
          ? null
          : List<double>.from(_powerBySecond),
      avgPower: averagePowerWatts,
      maxPower: _maxPowerWatts > 0 ? _maxPowerWatts.round() : null,
      paceBySecond: _paceBySecond.isEmpty
          ? null
          : List<double>.from(_paceBySecond),
      speedBySecond: _speedBySecond.isEmpty
          ? null
          : List<double>.from(_speedBySecond),
      elevationBySecond: _elevationBySecond.isEmpty
          ? null
          : List<double>.from(_elevationBySecond),
      distanceBySecond: _distanceBySecond.isEmpty
          ? null
          : List<double>.from(_distanceBySecond),
      avgSpeed: averageSpeedKmh,
      maxSpeed: _maxSpeedKmh > 0 ? _maxSpeedKmh : null,
    );

    unawaited(
      LiveActivityService.instance.stopRunningActivity(
        dismissalPolicy: 'default',
        finalDistanceKm: _distanceKm,
        finalDuration: _formatDuration(_activeElapsed),
        finalAveragePace: _formatCurrentPace(),
      ),
    );
    unawaited(WatchConnectivityService.instance.clearLiveWorkoutTelemetry());

    await discard();
    await _checkpointStore.clear();
    return session;
  }

  Future<void> discard() async {
    _sessionEpoch++;
    unawaited(
      LiveActivityService.instance.stopRunningActivity(
        dismissalPolicy: 'immediate',
      ),
    );
    unawaited(WatchConnectivityService.instance.clearLiveWorkoutTelemetry());
    _ticker?.cancel();
    _ticker = null;
    _notifyTimer?.cancel();
    _notifyTimer = null;
    await _positionSubscription?.cancel();
    _positionSubscription = null;
    _isRecording = false;
    _isPaused = false;
    _isAutoPaused = false;
    _resetLiveTelemetryThrottle();
    _lowSpeedSince = null;
    _lastMovementAt = null;
    _startedAt = null;
    _lastResumeAt = null;
    _lastPosition = null;
    _currentSpeedKmh = 0;
    _currentPowerWatts = 0;
    _maxPowerWatts = 0;
    _currentCadence = 0;
    _currentHeartRate = 0;
    _currentGradePercent = 0.0;
    _currentGapSecondsPerKm = null;
    _clearRouteAndTelemetry();
    _lastSplitElapsed = Duration.zero;
    _lastSplitDistance = 0.0;
    _lastSplitElevation = 0.0;
    _lastSplitStreamIndex = 0;
    _nextAutoSplitKm = _autoSplitIntervalKm;
    _manualLapCount = 0;
    _resetCheckpointTracking();
    _activeIntervalLabel = null;
    unawaited(_checkpointStore.clear());
    _notifyNow();
  }

  /// Appends one sample per elapsed second to every stream.
  ///
  /// While paused the distance is frozen and speed/pace are written as zero,
  /// which the zone calculations treat as "not moving" and skip, so a stop
  /// does not get counted as time in an easy zone.
  void _appendStreamSample() {
    if (_autoPauseEnabled &&
        _isRecording &&
        !_isPaused &&
        _route.length >= 2 &&
        _lastMovementAt != null &&
        DateTime.now().difference(_lastMovementAt!) >=
            const Duration(seconds: 6) &&
        _currentSpeedKmh < _autoPauseThresholdKmh) {
      _enterAutoPause();
    }

    final isMoving = !_isPaused;
    _distanceBySecond.add(_distanceKm);
    _speedBySecond.add(isMoving ? _currentSpeedKmh : 0);
    _paceBySecond.add(
      isMoving && _currentSpeedKmh > 0.1 ? 3600 / _currentSpeedKmh : 0,
    );
    _elevationBySecond.add(_lastPosition?.altitude ?? _minElevation ?? 0);
    _powerBySecond.add(isMoving ? _currentPowerWatts : 0.0);
    _cadenceBySecond.add(isMoving ? _currentCadence : 0.0);
    _gapBySecond.add(
      isMoving && (_currentGapSecondsPerKm ?? 0) > 0
          ? _currentGapSecondsPerKm!
          : 0.0,
    );
  }

  /// Location settings that keep the GPS stream alive with the screen locked.
  ///
  /// A plain [LocationSettings] stops delivering positions as soon as the app
  /// leaves the foreground, so locking the phone mid-run silently truncated
  /// the recording. Android needs a foreground service, iOS needs background
  /// location updates plus the system location indicator.
  LocationSettings _buildLocationSettings() {
    final distanceFilter = _activityType.isCyclingLike ? 12 : 6;

    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return AndroidSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: distanceFilter,
        forceLocationManager: false,
        foregroundNotificationConfig: ForegroundNotificationConfig(
          notificationTitle: 'Recording ${_activityType.displayName}',
          notificationText: 'Tracking route, distance and pace.',
          notificationChannelName: 'Activity recording',
          enableWakeLock: true,
          setOngoing: true,
        ),
      );
    }

    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      return AppleSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: distanceFilter,
        activityType: geo.ActivityType.fitness,
        // Letting iOS pause updates would end the recording on its own.
        pauseLocationUpdatesAutomatically: false,
        allowBackgroundLocationUpdates: true,
        showBackgroundLocationIndicator: true,
      );
    }

    return LocationSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: distanceFilter,
    );
  }

  void _startPositionStream() {
    _stopPositionStream();

    _positionSubscription =
        Geolocator.getPositionStream(
          locationSettings: _buildLocationSettings(),
        ).listen(
          _handlePosition,
          onError: (Object error) {
            _errorMessage = error.toString();
            _notifyNow();
            CrashReportingService.instance.recordError(
              error,
              null,
              reason: 'GPS position stream error',
            );
          },
        );
  }

  void _stopPositionStream() {
    final subscription = _positionSubscription;
    _positionSubscription = null;
    unawaited(subscription?.cancel() ?? Future<void>.value());
  }

  /// Rejects implausible GPS spikes/teleports before mutating distance or route.
  static bool isPlausibleGpsSegment({
    required double segmentMeters,
    required double dtSeconds,
    required bool isCyclingLike,
  }) {
    if (!segmentMeters.isFinite ||
        !dtSeconds.isFinite ||
        segmentMeters < 0 ||
        dtSeconds <= 0) {
      return false;
    }
    if (segmentMeters > 500.0 && dtSeconds < 5.0) {
      return false;
    }
    final speedKmh = (segmentMeters / dtSeconds) * 3.6;
    final maxSpeedKmh = isCyclingLike ? 120.0 : 48.0;
    return speedKmh <= maxSpeedKmh;
  }

  void _handlePosition(Position position) {
    if (!_isRecording || (_isPaused && !_isAutoPaused)) return;

    if (_route.isNotEmpty && position.accuracy > 60) {
      return;
    }

    final altitude = position.altitude;
    _minElevation = _minElevation == null
        ? altitude
        : math.min(_minElevation!, altitude);
    _maxElevation = _maxElevation == null
        ? altitude
        : math.max(_maxElevation!, altitude);

    if (_route.isEmpty) {
      _route.add(
        LatLng(latitude: position.latitude, longitude: position.longitude),
      );
      _routePointOffsetsSeconds.add(elapsed.inSeconds.clamp(0, 864000));
      _pendingRouteSegmentBreak = false;
      _bumpRouteVersion();
      _lastPosition = position;
      _lastSplitElevation = position.altitude;
      _lastMovementAt = position.timestamp;
      _scheduleUiNotification();
      return;
    }

    final previous = _lastPosition;
    if (previous == null) {
      _lastPosition = position;
      return;
    }

    // Standard athletic GPS segment calculation
    final segmentMeters = Geolocator.distanceBetween(
      previous.latitude,
      previous.longitude,
      position.latitude,
      position.longitude,
    );
    final dtSeconds =
        (position.timestamp.difference(previous.timestamp).inMilliseconds) /
        1000.0;
    final computedSpeedKmh = dtSeconds > 0
        ? (segmentMeters / dtSeconds) * 3.6
        : 0.0;
    final effectiveSpeedKmh = position.speed >= 0
        ? position.speed * 3.6
        : computedSpeedKmh;

    _evaluateAutoPause(
      speedKmh: effectiveSpeedKmh,
      timestamp: position.timestamp,
    );

    final minMovementThreshold = _activityType.isCyclingLike ? 5.0 : 3.0;
    if (_isAutoPaused) {
      if (segmentMeters >= minMovementThreshold) {
        _lastPosition = position;
      }
      return;
    }

    // Adaptive filtering: discard sub-step micro-jitter (standing still/GPS wobble)
    if (segmentMeters < minMovementThreshold) {
      _lastPosition = position;
      return;
    }

    // Discard implausible GPS spikes/teleports without advancing _lastPosition
    if (!isPlausibleGpsSegment(
      segmentMeters: segmentMeters,
      dtSeconds: dtSeconds,
      isCyclingLike: _activityType.isCyclingLike,
    )) {
      return;
    }

    if (_pendingRouteSegmentBreak && _route.isNotEmpty) {
      if (_routeSegmentBreakIndices.isEmpty ||
          _routeSegmentBreakIndices.last != _route.length) {
        _routeSegmentBreakIndices.add(_route.length);
      }
      _pendingRouteSegmentBreak = false;
    }
    _route.add(
      LatLng(latitude: position.latitude, longitude: position.longitude),
    );
    _routePointOffsetsSeconds.add(elapsed.inSeconds.clamp(0, 864000));
    _bumpRouteVersion();
    _distanceKm += segmentMeters / 1000;

    final elevationDelta = position.altitude - previous.altitude;
    // Discard absurd vertical barometric glitches (> 25m in a fraction of a second)
    if (elevationDelta.abs() <= 25.0) {
      if (elevationDelta > 0) {
        _elevationGain += elevationDelta;
      } else {
        _elevationLoss += elevationDelta.abs();
      }
    }

    final sensorSpeedKmh = position.speed > 0
        ? position.speed * 3.6
        : computedSpeedKmh;
    final maxPhysiologicalSpeedKmh = _activityType.isCyclingLike ? 120.0 : 50.0;
    final cappedSpeedKmh = math.min(sensorSpeedKmh, maxPhysiologicalSpeedKmh);
    _currentSpeedKmh = cappedSpeedKmh;
    _maxSpeedKmh = math.max(_maxSpeedKmh, cappedSpeedKmh);

    final grade = segmentMeters > 0 ? (elevationDelta / segmentMeters) : 0.0;
    _currentGradePercent = grade * 100.0;
    final costFactor = calculateGradeCostFactor(grade);
    if (cappedSpeedKmh > 0.2) {
      final equivalentFlatSpeedKmh = (cappedSpeedKmh * costFactor).clamp(
        0.5,
        60.0,
      );
      _currentGapSecondsPerKm = 3600.0 / equivalentFlatSpeedKmh;
    } else {
      _currentGapSecondsPerKm = null;
    }
    _updatePowerAndCadence(cappedSpeedKmh, grade);
    _lastPosition = position;
    _checkAutomatedLapSplits();

    _scheduleUiNotification();
  }

  void _updatePowerAndCadence(double speedKmh, double grade) {
    if (speedKmh <= 0.2) {
      _currentPowerWatts = 0.0;
      _currentCadence = 0.0;
      return;
    }

    final v = speedKmh / 3.6; // m/s
    if (_activityType.isCyclingLike) {
      // Cycling biomechanical model: Aerodynamics + Rolling resistance + Gravity climb
      final pAero = 0.5 * 1.225 * 0.40 * math.pow(v, 3);
      final pRoll = 0.005 * (_runnerWeightKg + 10.0) * 9.81 * v;
      final pClimb = (_runnerWeightKg + 10.0) * 9.81 * v * grade;
      final totalWatts = math.max(0.0, pAero + pRoll + pClimb);
      _currentPowerWatts = totalWatts.clamp(0.0, 1600.0);

      // Cycling cadence (rpm)
      _currentCadence = (72.0 + ((speedKmh - 15.0) * 1.4)).clamp(45.0, 125.0);
    } else {
      // Running biomechanical model: Flat energy cost + Grade resistance
      // GOVSS / Stryd mechanical power: ~1.04 W / (kg * m/s)
      final pFlat = 1.04 * _runnerWeightKg * v;
      final pGrade = _runnerWeightKg * 9.81 * v * grade;
      final effectiveGradeWatts = grade >= 0 ? pGrade : (pGrade * 0.45);
      final totalWatts = math.max(0.0, pFlat + effectiveGradeWatts);
      _currentPowerWatts = totalWatts.clamp(0.0, 1200.0);

      // Running cadence (steps per minute)
      _currentCadence = (152.0 + ((speedKmh - 8.0) * 3.2)).clamp(120.0, 210.0);
    }

    _maxPowerWatts = math.max(_maxPowerWatts, _currentPowerWatts);
  }

  void _checkAutomatedLapSplits() {
    final bool isImperial = UnitPreferencesService.instance.isImperial;
    final double splitDistance = _autoSplitIntervalKm;
    while (_distanceKm >= _nextAutoSplitKm) {
      final splitNumber = _splits.length + 1;
      final splitIndex = (_nextAutoSplitKm / splitDistance).round();
      final currentElapsed = movingTime;
      final splitDuration = currentElapsed - _lastSplitElapsed;
      final currentElevation = _lastPosition?.altitude ?? 0.0;
      final elevationDelta = currentElevation - _lastSplitElevation;

      // Extract window for cadence and power averages
      final startIndex = _lastSplitStreamIndex;
      final endIndex = _distanceBySecond.length;
      double? avgCadence;
      int? avgPower;

      if (startIndex < endIndex && endIndex <= _cadenceBySecond.length) {
        final cadences = _cadenceBySecond
            .sublist(startIndex, endIndex)
            .where((c) => c > 0)
            .toList();
        if (cadences.isNotEmpty) {
          avgCadence = cadences.reduce((a, b) => a + b) / cadences.length;
        }
      }
      if (startIndex < endIndex && endIndex <= _powerBySecond.length) {
        final powers = _powerBySecond
            .sublist(startIndex, endIndex)
            .where((p) => p > 0)
            .toList();
        if (powers.isNotEmpty) {
          avgPower = (powers.reduce((a, b) => a + b) / powers.length).round();
        }
      }

      final splitDurationSec = math.max(1, splitDuration.inSeconds);
      final splitPaceSec = splitDurationSec / splitDistance;
      final splitSpeedKmh = (splitDistance / splitDurationSec) * 3600.0;

      final split = Split(
        number: splitNumber,
        time: splitDuration,
        distance: splitDistance,
        paceSecondsPerKm: splitPaceSec,
        elevationChange: elevationDelta,
        cadence: avgCadence ?? (_currentCadence > 0 ? _currentCadence : null),
        avgPower:
            avgPower ??
            (_currentPowerWatts > 0 ? _currentPowerWatts.round() : null),
        avgSpeed: splitSpeedKmh,
        activeTime: splitDuration,
        label: isImperial ? '$splitIndex mi' : '$splitIndex km',
      );

      _splits.add(split);
      _bumpSplitsVersion();
      _nextAutoSplitKm += splitDistance;
      _lastSplitElapsed = currentElapsed;
      _lastSplitDistance = splitIndex * splitDistance;
      _lastSplitElevation = currentElevation;
      _lastSplitStreamIndex = _distanceBySecond.length;
    }
  }

  /// Records a manual or interval lap split immediately without breaking
  /// automated 1-km split thresholds ([_nextAutoSplitKm]).
  Split? recordManualLap({String? label, DateTime? timestamp}) {
    if (!_isRecording) return null;

    Duration currentElapsed = movingTime;
    if (timestamp != null &&
        !_isPaused &&
        _lastResumeAt != null &&
        !timestamp.isBefore(_lastResumeAt!)) {
      currentElapsed = _activeElapsed + timestamp.difference(_lastResumeAt!);
    }
    final lapDuration = currentElapsed > _lastSplitElapsed
        ? currentElapsed - _lastSplitElapsed
        : Duration.zero;
    final lapDistance = math.max(0.0, _distanceKm - _lastSplitDistance);
    final currentElevation = _lastPosition?.altitude ?? 0.0;
    final elevationDelta = currentElevation - _lastSplitElevation;

    final startIndex = _lastSplitStreamIndex;
    final endIndex = _distanceBySecond.length;
    double? avgCadence;
    int? avgPower;

    if (startIndex < endIndex && endIndex <= _cadenceBySecond.length) {
      final cadences = _cadenceBySecond
          .sublist(startIndex, endIndex)
          .where((c) => c > 0)
          .toList();
      if (cadences.isNotEmpty) {
        avgCadence = cadences.reduce((a, b) => a + b) / cadences.length;
      }
    }
    if (startIndex < endIndex && endIndex <= _powerBySecond.length) {
      final powers = _powerBySecond
          .sublist(startIndex, endIndex)
          .where((p) => p > 0)
          .toList();
      if (powers.isNotEmpty) {
        avgPower = (powers.reduce((a, b) => a + b) / powers.length).round();
      }
    }

    _manualLapCount += 1;
    final splitNumber = _splits.length + 1;
    final lapDurationSec = math.max(1, lapDuration.inSeconds);
    final lapPaceSec = lapDistance > 0.005 ? lapDurationSec / lapDistance : 0.0;
    final lapSpeedKmh = lapDistance > 0.005
        ? (lapDistance / lapDurationSec) * 3600.0
        : 0.0;

    final split = Split(
      number: splitNumber,
      time: lapDuration,
      distance: lapDistance,
      paceSecondsPerKm: lapPaceSec,
      elevationChange: elevationDelta,
      cadence: avgCadence ?? (_currentCadence > 0 ? _currentCadence : null),
      avgPower:
          avgPower ??
          (_currentPowerWatts > 0 ? _currentPowerWatts.round() : null),
      avgSpeed: lapSpeedKmh,
      activeTime: lapDuration,
      label: label ?? 'Kolo $_manualLapCount',
    );

    _splits.add(split);
    _bumpSplitsVersion();
    _lastSplitElapsed = currentElapsed;
    _lastSplitDistance = _distanceKm;
    _lastSplitElevation = currentElevation;
    _lastSplitStreamIndex = _distanceBySecond.length;
    unawaited(saveCheckpointNow());
    _notifyNow();
    return split;
  }

  RecordingCheckpoint? buildCheckpoint({DateTime? savedAt}) {
    if (!_isRecording || _startedAt == null) return null;
    return RecordingCheckpoint(
      activityType: _activityType,
      startedAt: _startedAt!,
      savedAt: savedAt ?? DateTime.now(),
      activeElapsedSeconds: movingTime.inSeconds,
      distanceKm: _distanceKm,
      elevationGain: _elevationGain,
      elevationLoss: _elevationLoss,
      minElevation: _minElevation,
      maxElevation: _maxElevation,
      maxSpeedKmh: _maxSpeedKmh,
      maxPowerWatts: _maxPowerWatts,
      nextAutoSplitKm: _nextAutoSplitKm,
      manualLapCount: _manualLapCount,
      lastSplitElapsedSeconds: _lastSplitElapsed.inSeconds,
      lastSplitDistance: _lastSplitDistance,
      lastSplitElevation: _lastSplitElevation,
      route: List<LatLng>.from(_route),
      splits: List<Split>.from(_splits),
    );
  }

  Future<void> saveCheckpointNow({bool force = false}) async {
    if (_isSavingCheckpoint) return;
    final checkpoint = buildCheckpoint();
    if (checkpoint == null) return;
    if (!force &&
        checkpoint.route.length == _lastCheckpointRouteLen &&
        checkpoint.distanceKm == _lastCheckpointDistanceKm &&
        checkpoint.splits.length == _lastCheckpointSplitsLen &&
        checkpoint.activeElapsedSeconds == _lastCheckpointElapsedSec) {
      return;
    }
    _isSavingCheckpoint = true;
    final epoch = _sessionEpoch;
    try {
      await _checkpointStore.save(
        checkpoint,
        shouldAbort: () => epoch != _sessionEpoch,
      );
      if (epoch != _sessionEpoch) return;
      _lastCheckpointRouteLen = checkpoint.route.length;
      _lastCheckpointDistanceKm = checkpoint.distanceKm;
      _lastCheckpointSplitsLen = checkpoint.splits.length;
      _lastCheckpointElapsedSec = checkpoint.activeElapsedSeconds;
    } finally {
      _isSavingCheckpoint = false;
    }
  }

  Future<bool> restoreFromCheckpoint(
    RecordingCheckpoint checkpoint, {
    bool startPaused = true,
  }) async {
    await _positionSubscription?.cancel();
    _positionSubscription = null;
    _ticker?.cancel();
    _ticker = null;

    _activityType = checkpoint.activityType;
    _isRecording = true;
    _isPaused = startPaused;
    _isAutoPaused = false;
    _resetLiveTelemetryThrottle();
    _lowSpeedSince = null;
    _startedAt = checkpoint.startedAt;
    _activeElapsed = Duration(seconds: checkpoint.activeElapsedSeconds);
    _lastResumeAt = startPaused ? null : DateTime.now();
    _lastMovementAt = DateTime.now();
    _lastPosition = null;
    _route
      ..clear()
      ..addAll(checkpoint.route);
    _distanceBySecond.clear();
    _speedBySecond.clear();
    _paceBySecond.clear();
    _elevationBySecond.clear();
    _powerBySecond.clear();
    _cadenceBySecond.clear();
    _gapBySecond.clear();
    _splits
      ..clear()
      ..addAll(checkpoint.splits);
    _lastSplitElapsed = Duration(seconds: checkpoint.lastSplitElapsedSeconds);
    _lastSplitDistance = checkpoint.lastSplitDistance;
    _lastSplitElevation = checkpoint.lastSplitElevation;
    _lastSplitStreamIndex = 0;
    _nextAutoSplitKm = checkpoint.nextAutoSplitKm;
    _manualLapCount = checkpoint.manualLapCount;
    _distanceKm = checkpoint.distanceKm;
    _elevationGain = checkpoint.elevationGain;
    _elevationLoss = checkpoint.elevationLoss;
    _minElevation = checkpoint.minElevation;
    _maxElevation = checkpoint.maxElevation;
    _maxSpeedKmh = checkpoint.maxSpeedKmh;
    _maxPowerWatts = checkpoint.maxPowerWatts;
    _currentSpeedKmh = 0;
    _currentPowerWatts = 0;
    _currentCadence = 0;
    _currentGradePercent = 0.0;
    _currentGapSecondsPerKm = null;
    _resetCheckpointTracking();
    _errorMessage = null;

    if (!startPaused && await requestPermissions()) {
      _startPositionStream();
    }

    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!_isRecording) return;
      if (isIndoorMode && !_isPaused && !_isAutoPaused) {
        if (_treadmillSpeedKmh > 0) {
          _distanceKm += _treadmillSpeedKmh / 3600.0;
          _currentSpeedKmh = _treadmillSpeedKmh;
          if (_treadmillSpeedKmh > _maxSpeedKmh) {
            _maxSpeedKmh = _treadmillSpeedKmh;
          }
          _currentGradePercent = _treadmillInclinePercent;
          final paceSec = 3600.0 / _treadmillSpeedKmh;
          final gradeFactor = 1.0 + (_treadmillInclinePercent * 0.03);
          _currentGapSecondsPerKm = gradeFactor > 0
              ? paceSec / gradeFactor
              : paceSec;
        } else {
          _currentSpeedKmh = 0.0;
        }
      }
      _appendStreamSample();
      _secondsSinceLastCheckpoint += 1;
      if (_secondsSinceLastCheckpoint >= 15 &&
          (_route.isNotEmpty || movingTime.inSeconds >= 10)) {
        _secondsSinceLastCheckpoint = 0;
        unawaited(saveCheckpointNow());
      }
      _syncLiveActivityTelemetry();
      _notifyNow();
    });

    _notifyNow();
    return true;
  }

  @visibleForTesting
  void evaluateAutoPauseForTesting({
    required double speedKmh,
    required DateTime timestamp,
  }) => _evaluateAutoPause(speedKmh: speedKmh, timestamp: timestamp);

  @visibleForTesting
  void handlePositionForTesting(Position position) => _handlePosition(position);

  @visibleForTesting
  void appendStreamSampleForTesting() => _appendStreamSample();

  @visibleForTesting
  void startForTesting(ActivityType activityType, {DateTime? customStart}) {
    _activityType = activityType;
    _isRecording = true;
    _isPaused = false;
    _isAutoPaused = false;
    _resetLiveTelemetryThrottle();
    _lowSpeedSince = null;
    _startedAt = customStart ?? DateTime.now();
    _lastResumeAt = _startedAt;
    _lastMovementAt = _startedAt;
    _lastPosition = null;
    _route.clear();
    _routePointOffsetsSeconds.clear();
    _routeSegmentBreakIndices.clear();
    _pendingRouteSegmentBreak = false;
    _bumpRouteVersion();
    _distanceBySecond.clear();
    _speedBySecond.clear();
    _paceBySecond.clear();
    _elevationBySecond.clear();
    _powerBySecond.clear();
    _cadenceBySecond.clear();
    _gapBySecond.clear();
    _currentGradePercent = 0.0;
    _currentGapSecondsPerKm = null;
    _splits.clear();
    _bumpSplitsVersion();
    _lastSplitElapsed = Duration.zero;
    _lastSplitDistance = 0.0;
    _lastSplitElevation = 0.0;
    _lastSplitStreamIndex = 0;
    _nextAutoSplitKm = _autoSplitIntervalKm;
    _manualLapCount = 0;
    _isAutoPaused = false;
    _lowSpeedSince = null;
    _lastMovementAt = _startedAt;
    _resetCheckpointTracking();
    _currentPowerWatts = 0;
    _maxPowerWatts = 0;
    _currentCadence = 0;
    _distanceKm = 0;
    _elevationGain = 0;
    _elevationLoss = 0;
    _minElevation = null;
    _maxElevation = null;
    _currentSpeedKmh = 0;
    _maxSpeedKmh = 0;
    _activeElapsed = Duration.zero;
    _errorMessage = null;
    _appendStreamSample();
  }

  void _scheduleUiNotification() {
    if (_pendingUiNotification) {
      return;
    }
    _pendingUiNotification = true;
    _notifyTimer ??= Timer(const Duration(milliseconds: 250), () {
      _notifyTimer = null;
      _notifyNow();
    });
  }

  void _notifyNow() {
    _notifyTimer?.cancel();
    _notifyTimer = null;
    _pendingUiNotification = false;
    _syncPacerNotifier();
    notifyListeners();
  }

  String _formatCurrentPace() {
    double? paceSec;
    if (_paceBySecond.isNotEmpty && _paceBySecond.last > 0) {
      paceSec = _paceBySecond.last;
    } else if (_currentSpeedKmh > 0) {
      paceSec = 3600.0 / _currentSpeedKmh;
    } else if (averagePaceSecondsPerKm != null) {
      paceSec = averagePaceSecondsPerKm;
    }
    if (paceSec == null || paceSec <= 0 || paceSec > 1200) {
      return '--:--';
    }
    final minutes = (paceSec / 60).floor();
    final seconds = (paceSec % 60).round();
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  String _formatDuration(Duration d) => RunCyraFormatters.formatDuration(d);

  static const Duration _liveTelemetryMinInterval = Duration(seconds: 5);
  String? _lastLiveTelemetrySignature;
  String? _lastUrgentTelemetrySignature;
  DateTime? _lastLiveTelemetrySentAt;

  void _resetLiveTelemetryThrottle() {
    _lastLiveTelemetrySignature = null;
    _lastUrgentTelemetrySignature = null;
    _lastLiveTelemetrySentAt = null;
  }

  void _syncLiveActivityTelemetry() {
    if (!_isRecording) return;
    final pace = _formatCurrentPace();
    final duration = _formatDuration(movingTime);
    final hr = currentHeartRate ?? 0;
    final zone = _estimateHeartRateZone();

    final cheers = LiveBeaconService.instance.receivedCheers.value;
    String? latestCheer;
    if (cheers.isNotEmpty) {
      final last = cheers.last;
      if (DateTime.now().difference(last.createdAt).inSeconds.abs() <= 30) {
        latestCheer = '${last.senderName}: ${last.message}';
      }
    }

    final signature =
        '${_distanceKm.toStringAsFixed(3)}|$pace|$duration|$hr|$zone|$_isPaused|${_activeIntervalLabel ?? ''}|${latestCheer ?? ''}';
    if (signature == _lastLiveTelemetrySignature) return;

    final now = DateTime.now();
    final urgentSignature =
        '$_isPaused|$zone|${_activeIntervalLabel ?? ''}|${latestCheer ?? ''}';
    if (urgentSignature == _lastUrgentTelemetrySignature &&
        _lastLiveTelemetrySentAt != null &&
        now.difference(_lastLiveTelemetrySentAt!) < _liveTelemetryMinInterval) {
      return;
    }

    _lastLiveTelemetrySignature = signature;
    _lastUrgentTelemetrySignature = urgentSignature;
    _lastLiveTelemetrySentAt = now;

    unawaited(
      LiveActivityService.instance.updateRunningActivity(
        distanceKm: _distanceKm,
        pace: pace,
        heartRateZone: zone,
        heartRate: hr,
        formattedDuration: duration,
        isPaused: _isPaused,
        targetPaceSeconds: _ghostTargetPaceSecondsPerKm,
        currentIntervalLabel: _activeIntervalLabel,
        latestCheer: latestCheer,
      ),
    );
    unawaited(
      WatchConnectivityService.instance.sendLiveWorkoutTelemetry(
        distanceKm: _distanceKm,
        pace: pace,
        formattedDuration: duration,
        heartRate: hr,
        heartRateZone: zone,
        isPaused: _isPaused,
        activityType: _activityType.displayName,
        currentIntervalLabel: _activeIntervalLabel,
      ),
    );
  }

  int _estimateHeartRateZone() {
    final avgSpeed = averageSpeedKmh ?? 0;
    if (_activityType.isCyclingLike) {
      if (avgSpeed >= 34) return 5;
      if (avgSpeed >= 28) return 4;
      if (avgSpeed >= 23) return 3;
      if (avgSpeed >= 18) return 2;
      return 1;
    }
    final pace = averagePaceSecondsPerKm ?? 0;
    if (pace <= 240 && pace > 0) return 5;
    if (pace <= 285 && pace > 0) return 4;
    if (pace <= 340 && pace > 0) return 3;
    if (pace <= 430 && pace > 0) return 2;
    return 1;
  }

  int _estimatePaceZone() {
    final avgSpeed = averageSpeedKmh ?? 0;
    if (_activityType.isCyclingLike) {
      if (avgSpeed >= 34) return 5;
      if (avgSpeed >= 29) return 4;
      if (avgSpeed >= 24) return 3;
      if (avgSpeed >= 19) return 2;
      return 1;
    }
    final pace = averagePaceSecondsPerKm ?? 0;
    if (pace <= 240 && pace > 0) return 5;
    if (pace <= 300 && pace > 0) return 4;
    if (pace <= 360 && pace > 0) return 3;
    if (pace <= 450 && pace > 0) return 2;
    return 1;
  }

  int _estimatePerceivedExertion() {
    final avgSpeed = averageSpeedKmh ?? 0;
    final movingMinutes = movingTime.inMinutes;
    int base = _activityType.isCyclingLike
        ? (avgSpeed / 4).round()
        : ((600 - (averagePaceSecondsPerKm ?? 600)) / 40).round();
    if (movingMinutes >= 90) {
      base += 2;
    } else if (movingMinutes >= 45) {
      base += 1;
    }
    return base.clamp(3, 9);
  }

  double? _bestPace() {
    final valid = _paceBySecond.where((value) => value > 0).toList();
    if (valid.isEmpty) return null;
    return valid.reduce(math.min);
  }

  String _buildAutoNote() {
    final label = _activityType.displayName;
    final now = _startedAt ?? DateTime.now();
    final hour = now.hour;
    final partOfDay = hour < 11
        ? 'Morning'
        : hour < 17
        ? 'Afternoon'
        : 'Evening';
    return '$partOfDay $label';
  }

  @override
  Future<void> dispose() async {
    _notifyTimer?.cancel();
    await discard();
    super.dispose();
  }
}
