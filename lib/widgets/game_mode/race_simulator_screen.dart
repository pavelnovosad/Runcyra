// ignore_for_file: unnecessary_brace_in_string_interps, unnecessary_string_interpolations, unused_element, unused_local_variable

import 'dart:ui' as ui;
import '../../services/crash_reporting_service.dart';
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:model_viewer_plus/model_viewer_plus.dart';

import '../../models/equipment_catalog.dart';
import '../../models/game_mode_athlete.dart';
import '../../models/user_profile.dart';
import '../../localization/app_strings.dart';
import '../../services/game_mode/shop_preferences.dart';
import '../../services/game_mode/unity_bridge.dart';
import '../../services/game_mode_service.dart';
import '../../services/ads/rewarded_ad_service.dart';
import '../../services/monetization/monetization_service.dart';
import '../effects/particle_explosion_painter.dart';
import '../premium/pro_paywall_sheet.dart';
import '../../services/haptic_service.dart';

const Color _rsNavy = Color(0xFF071428);
const Color _rsCyan = Color(0xFF3FE1FF);
const Color _rsMint = Color(0xFF28D7B9);
const Color _rsGold = Color(0xFFFFC247);
const Color _rsRed = Color(0xFFFF5D73);
const Color _rsSlate = Color(0xFF101E35);
const Color _rsTrack = Color(0xFF112742);
const Color _rsTrackAlt = Color(0xFF163253);
const String _stadiumName = 'Beijing National Stadium';
const String _stadiumGltfAsset = 'assets/models/athletics_stadium.glb';
const String _stadiumHdr =
    'https://modelviewer.dev/shared-assets/environments/spruit_sunrise_1k_HDR.hdr';

enum _RaceMode { track, hurdle, pace, jump, throwEvent }

enum _RaceStartStage { idle, traveling, ready, set, go, running }

class RaceSimulationPlan {
  final GameModeAthlete athlete;
  final String event;
  final String strategy;
  final String meetName;
  final String meetLocation;
  final String meetSpotlight;
  final double meetDifficulty;
  final int prestigeBase;
  final int fansBase;
  final DateTime timestamp;
  final Set<String>? equippedIds;
  final String atmosphereKey;

  RaceSimulationPlan({
    required this.athlete,
    required this.event,
    required this.strategy,
    required this.meetName,
    required this.meetLocation,
    required this.meetSpotlight,
    required this.meetDifficulty,
    required this.prestigeBase,
    required this.fansBase,
    DateTime? timestamp,
    this.equippedIds,
    this.atmosphereKey = 'day',
  }) : timestamp = timestamp ?? DateTime.now();
}

class RaceSimulationOutcome {
  final GameRaceResult result;
  final int placement;
  final double metricValue;
  final int energyDelta;
  final int moraleDelta;
  final int formDelta;
  final int prestigeDelta;
  final int fansDelta;
  final Map<String, int>? updatedDailyMeetCounts;
  final bool? isPro;
  final double windMps;
  final double reactionTimeSeconds;
  final double peakLactateMmol;
  final double peakSpeedMps;
  final bool isPersonalBest;
  final double? halfwaySplitSeconds;
  final double? rivalGapSeconds;
  final double? finishSpeedMps;
  final double? peakCadenceSpm;
  final double? maxStrideLengthMeters;

  const RaceSimulationOutcome({
    required this.result,
    required this.placement,
    required this.metricValue,
    required this.energyDelta,
    required this.moraleDelta,
    required this.formDelta,
    required this.prestigeDelta,
    required this.fansDelta,
    required this.winsDelta,
    required this.podiumsDelta,
    this.updatedDailyMeetCounts,
    this.isPro,
    this.windMps = 0.0,
    this.reactionTimeSeconds = 0.145,
    this.peakLactateMmol = 1.4,
    this.peakSpeedMps = 0.0,
    this.isPersonalBest = false,
    this.halfwaySplitSeconds,
    this.rivalGapSeconds,
    this.finishSpeedMps,
    this.peakCadenceSpm,
    this.maxStrideLengthMeters,
  });

  final int winsDelta;
  final int podiumsDelta;
}

class RaceSimulatorScreen extends StatefulWidget {
  final RaceSimulationPlan plan;

  const RaceSimulatorScreen({super.key, required this.plan});

  @override
  State<RaceSimulatorScreen> createState() => _RaceSimulatorScreenState();
}

class _RaceSimulatorScreenState extends State<RaceSimulatorScreen>
    with WidgetsBindingObserver {
  static const Duration _tickRate = Duration(milliseconds: 33);
  static const double _markerWindow = 0.035;

  final math.Random _random = math.Random();
  Timer? _ticker;

  late String _selectedEvent;
  late _EventSpec _spec;
  late double _energy;

  // Legacy countdown field kept for compatibility with older reset paths.
  // ignore: unused_field
  bool _countingDown = false;
  bool _running = false;
  bool _finished = false;
  bool _launching = false;
  _RaceStartStage _startStage = _RaceStartStage.idle;
  // Legacy countdown field kept for compatibility with older reset paths.
  // ignore: unused_field
  double _countdown = 0;
  double _travelProgress = 0;
  double _elapsed = 0;
  double _trackDistance = 0;
  double _trackSpeed = 0;
  double _trackTempo = 0;
  double _phaseProgress = 0;
  double _flightProgress = 0;
  double _throwCharge = 0;
  double _throwSpin = 0;
  double _runnerLift = 0;
  double _finishCarry = 0;
  double _releaseGlow = 0;
  double _arenaPulse = 0;
  double _cameraYaw = 32.0;
  double _cameraPitch = 58.0;
  double _cameraDistance = 185.0;
  double _lastTapAge = 999;
  int _taps = 0;
  int _perfectHits = 0;
  int _combo = 0;
  int _bestCombo = 0;
  bool _lastFootWasLeft = false;
  int _alternatingStreak = 0;
  int _hurdleHits = 0;
  int _hurdleClears = 0;
  int _phaseIndex = 0;
  int _phaseSuccesses = 0;
  int _phaseFails = 0;
  int _nextMarkerIndex = 0;
  List<double> _markers = <double>[];
  List<_BurstParticle> _particles = <_BurstParticle>[];
  String _commentary = '';
  RaceSimulationOutcome? _outcome;
  bool _autoStartScheduled = false;
  bool _isActive = true;
  Set<String> _equippedIds = const <String>{};
  double _windMps = 0.0;
  double _reactionTimeSeconds = 0.148;
  int _goShownAtMs = 0;
  double _lastBridgeSyncElapsed = -1.0;
  double _bloodLactateMmol = 1.4;
  double _peakLactateMmol = 1.4;
  double _peakSpeedMps = 0.0;
  double? _halfwaySplitSeconds;
  double _liveRivalGapSeconds = 0.0;
  double _peakCadenceSpm = 0.0;
  double _maxStrideLengthMeters = 0.0;

  LoadoutTotals get _loadout => LoadoutTotals.of(_equippedIds);

  double get _atmosphereWetness =>
      widget.plan.atmosphereKey.toLowerCase() == 'rain'
      ? 0.78
      : widget.plan.atmosphereKey.toLowerCase() == 'night'
      ? 0.08
      : 0.04;

  double get _atmosphereTempCelsius {
    return switch (widget.plan.atmosphereKey.toLowerCase()) {
      'rain' => 15.5,
      'night' => 18.5,
      'dusk' => 21.0,
      _ => 24.0,
    };
  }

  String get _surfaceType => widget.plan.atmosphereKey.toLowerCase() == 'rain'
      ? 'mondo_wet'
      : 'mondo_dry';

  double get _atmospherePerformanceFactor {
    return switch (widget.plan.atmosphereKey.toLowerCase()) {
      'rain' => (0.986 + _loadout.injuryProtect * 0.04).clamp(0.980, 1.005),
      'night' => 1.006,
      'dusk' => 1.004,
      _ => 1.0,
    };
  }

  double _computeWindForEvent(String event) {
    const windAffected = <String>{
      '60m',
      '100m',
      '200m',
      '110m Hurdles',
      'Long Jump',
      'Triple Jump',
    };
    if (!windAffected.contains(event)) return 0.0;
    final step = widget.plan.timestamp.millisecond % 35;
    return double.parse((-1.4 + step * 0.1).toStringAsFixed(1));
  }

  Future<void> _loadEquippedIdsFromPrefs() async {
    final ids = await ShopPreferences.loadEquippedIds();
    if (!mounted || ids.isEmpty) return;
    setState(() {
      _equippedIds = ids;
    });
  }

  String _syncActionForCurrentEvent({required bool isStart}) {
    if (isStart) {
      if (_isTrackMode) return 'Anim_SprintCycle';
      return _spec.mode == _RaceMode.jump
          ? 'Anim_LongJumpTakeoff'
          : 'Anim_JavelinRelease';
    }
    if (_selectedEvent == '110m Hurdles' || _selectedEvent == '300m Hurdles') {
      return 'Anim_HurdleClearance';
    }
    return _isTrackMode ? 'Anim_FinishLineDip' : 'Anim_PodiumSalute';
  }

  late GameModeAthlete _currentAthlete;
  GameModeAthlete get _athlete => _currentAthlete;
  void updateAthlete(GameModeAthlete updated) {
    setState(() {
      _currentAthlete = updated;
    });
  }

  Color get _runnerKitColor => Color(_athlete.runnerKitColorValue);
  bool get _isPreStart =>
      _startStage == _RaceStartStage.traveling ||
      _startStage == _RaceStartStage.ready ||
      _startStage == _RaceStartStage.set ||
      _startStage == _RaceStartStage.go;
  bool get _canOrbitCamera => !_running && !_finished && !_launching;
  bool get _isTrackMode =>
      _spec.mode == _RaceMode.track ||
      _spec.mode == _RaceMode.hurdle ||
      _spec.mode == _RaceMode.pace;

  String get _countdownLabel {
    return switch (_startStage) {
      _RaceStartStage.traveling => 'Travel',
      _RaceStartStage.ready => 'Ready',
      _RaceStartStage.set => 'Set',
      _RaceStartStage.go => 'Go!',
      _RaceStartStage.running => 'Go!',
      _RaceStartStage.idle => '',
    };
  }

  @override
  void initState() {
    super.initState();
    _currentAthlete = widget.plan.athlete;
    WidgetsBinding.instance.addObserver(this);
    _selectedEvent = widget.plan.event;
    _spec = _specFor(_selectedEvent);
    _windMps = _computeWindForEvent(_selectedEvent);
    if (widget.plan.equippedIds != null) {
      _equippedIds = Set<String>.of(widget.plan.equippedIds!);
    } else {
      unawaited(_loadEquippedIdsFromPrefs());
    }
    unawaited(RewardedAdService.instance.loadAd());
    _energy = math.max(78.0, _athlete.energy.toDouble()).clamp(78, 100);
    _commentary = _spec.intro;
    _markers = _buildMarkers(_spec);
    _startTicker();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _startStage == _RaceStartStage.idle) {
        _launchRace();
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final isResumed = state == AppLifecycleState.resumed;
    if (_isActive == isResumed) {
      return;
    }

    _isActive = isResumed;
  }

  void _startTicker() {
    _ticker?.cancel();
    var last = DateTime.now();
    _ticker = Timer.periodic(_tickRate, (_) {
      if (!mounted || !_isActive) {
        return;
      }

      final now = DateTime.now();
      final dt = now.difference(last).inMicroseconds / 1000000.0;
      last = now;
      _step(dt.clamp(0.008, 0.040));
    });
  }

  void _step(double dt) {
    final isTraveling = _startStage == _RaceStartStage.traveling;
    final isCountdownStage =
        _startStage == _RaceStartStage.ready ||
        _startStage == _RaceStartStage.set ||
        _startStage == _RaceStartStage.go;
    final hasSettlingAnimation =
        _particles.isNotEmpty || _finishCarry < 1.0 || _runnerLift > 0.0;
    final shouldAnimateFrame =
        isTraveling || _running || (_finished && hasSettlingAnimation);

    if (!shouldAnimateFrame && !isCountdownStage) {
      return;
    }

    if (_finished) {
      _updateParticles(dt);
      _finishCarry = (_finishCarry + (dt * 1.5)).clamp(0.0, 1.0).toDouble();
      _runnerLift = math.max(0.0, _runnerLift - dt * 4.0);
      if (hasSettlingAnimation) {
        _arenaPulse = (_arenaPulse + dt * 0.45) % 1.0;
        setState(() {});
      }
      return;
    }

    _arenaPulse = (_arenaPulse + dt * 0.45) % 1.0;
    _lastTapAge += dt * 1000;
    _updateParticles(dt);

    if (isTraveling) {
      _travelProgress = (_travelProgress + dt * 0.74)
          .clamp(0.0, 1.0)
          .toDouble();
      _commentary = _travelProgress < 1.0
          ? 'Camera traveling to the ${_selectedEvent} sector.'
          : 'Take your marks.';
      if (_travelProgress >= 1.0) {
        _startStage = _RaceStartStage.ready;
        _commentary = 'Ready';
        _queueAutoStartSequence();
      }
      setState(() {});
      return;
    }

    if (isCountdownStage) {
      return;
    }

    if (!_running) {
      return;
    }

    switch (_spec.mode) {
      case _RaceMode.track:
      case _RaceMode.hurdle:
      case _RaceMode.pace:
        _stepTrackMode(dt);
        break;
      case _RaceMode.jump:
        _stepJumpMode(dt);
        break;
      case _RaceMode.throwEvent:
        _stepThrowMode(dt);
        break;
    }

    if (_running &&
        (_lastBridgeSyncElapsed < 0 ||
            _elapsed - _lastBridgeSyncElapsed >= 0.25)) {
      _lastBridgeSyncElapsed = _elapsed;
      final exertion = (1.0 - (_energy / 100.0)).clamp(0.15, 1.0).toDouble();
      final bpm = (126.0 + _trackSpeed * 4.5 + exertion * 24.0)
          .clamp(90.0, 204.0)
          .toDouble();
      final cadenceSpm = (168.0 + _trackSpeed * 5.2 + _trackTempo * 14.0)
          .clamp(140.0, 275.0)
          .toDouble();
      _peakCadenceSpm = math.max(_peakCadenceSpm, cadenceSpm);
      final strideLength =
          (_trackSpeed > 0.5 ? (_trackSpeed * 60.0) / cadenceSpm : 1.45)
              .clamp(0.95, 2.75)
              .toDouble();
      _maxStrideLengthMeters = math.max(_maxStrideLengthMeters, strideLength);
      final vo2 = (38.0 + exertion * 38.0).clamp(32.0, 86.0).toDouble();
      final coreTemp = (37.1 + exertion * 1.9).clamp(36.8, 39.8).toDouble();
      unawaited(
        UnityBridge.instance.setAthleteExertionState(
          heartRateBpm: bpm,
          sweatIntensity: exertion,
          shapeKeyWeights: <String, double>{
            'Breath_Heavy': exertion,
            'Flex_Effort': (_trackSpeed / 12.0).clamp(0.2, 1.0).toDouble(),
            'Face_GrimaceLactateBurn': ((_bloodLactateMmol - 8.0) / 12.0)
                .clamp(0.0, 1.0)
                .toDouble(),
            'Flex_GastrocnemiusSplit': (_trackSpeed / 11.5)
                .clamp(0.15, 1.0)
                .toDouble(),
            'Face_SquintHeadwindGale':
                (_windMps < 0
                        ? (-_windMps / 2.0)
                        : (_surfaceType == 'mondo_wet' ? 0.55 : 0.0))
                    .clamp(0.0, 1.0)
                    .toDouble(),
            'Flex_SerratusRibExpansion': ((vo2 - 42.0) / 40.0)
                .clamp(0.0, 1.0)
                .toDouble(),
            'Flex_HipFlexorIliopsoas': (cadenceSpm / 275.0)
                .clamp(0.15, 1.0)
                .toDouble(),
            'Face_TongueOutVictory': 0.0,
            'Face_BiteLipEffort':
                (_progress > 0.72 ? exertion : exertion * 0.35)
                    .clamp(0.0, 1.0)
                    .toDouble(),
            'Flex_DeltoidPosteriorCut': (_trackSpeed / 11.8)
                .clamp(0.15, 1.0)
                .toDouble(),
            'Flex_AdductorGracilisCut': (cadenceSpm / 270.0)
                .clamp(0.15, 1.0)
                .toDouble(),
            'Face_ExhalePuffRecovery': 0.0,
            'Face_TeethGritMaxDrive':
                (_progress > 0.68 ? exertion : exertion * 0.40)
                    .clamp(0.0, 1.0)
                    .toDouble(),
            'Flex_BrachioradialisPump': (_trackSpeed / 12.2)
                .clamp(0.15, 1.0)
                .toDouble(),
          },
        ),
      );
      unawaited(
        UnityBridge.instance.updateGiantScoreboardAndLedRibbon(
          leaderName: _athlete.name,
          eventCode: _selectedEvent,
          liveClockText: _formatClock(_elapsed),
          splitSpeedKmh: _trackSpeed * 3.6,
          ribbonMode: 'LiveRace',
        ),
      );
      unawaited(
        UnityBridge.instance.updateRelayAndFieldTelemetry(
          reactionWindowMs: _reactionTimeSeconds * 1000.0,
          takeoffAngleDeg: _spec.mode == _RaceMode.jump
              ? 21.5
              : (_spec.mode == _RaceMode.throwEvent ? 36.5 : 0.0),
          releaseVelocityMps: _trackSpeed > 0
              ? _trackSpeed
              : 14.2 + _throwCharge * 12.0,
          disciplinePhase: _progress > 0.70 ? 'PeakDrive' : 'Approach',
        ),
      );
      unawaited(
        UnityBridge.instance.updateAerialBroadcastAndLasers(
          droneTrackingSpeed: _trackSpeed,
          victoryLaserIntensity: 0.0,
          activeShowMode: _progress > 0.75 ? 'FinalSprint' : 'RaceFollow',
        ),
      );
      unawaited(
        UnityBridge.instance.updateCrowdExcitementAndChants(
          excitement01: (0.28 + _progress * 0.62 + (_combo > 4 ? 0.10 : 0.0))
              .clamp(0.0, 1.0)
              .toDouble(),
          bellLapActive:
              (_selectedEvent == '800m' ||
                  _selectedEvent == '1500m' ||
                  _selectedEvent == '3000m Steeplechase') &&
              _progress >= 0.72 &&
              _progress <= 0.78,
          stadiumSection: _progress > 0.75 ? 'HomeStraight' : 'BackStraight',
        ),
      );
      unawaited(
        UnityBridge.instance.configureBiomechanicsAndAudio(
          cadenceSpm: cadenceSpm,
          strideLengthMeters: strideLength,
          surfaceType: _surfaceType,
        ),
      );
      unawaited(
        UnityBridge.instance.updateLiveBiometrics(
          bloodLactateMmol: _bloodLactateMmol,
          vo2MlKgMin: vo2,
          coreTempCelsius: coreTemp,
          strideCadenceSpm: cadenceSpm,
          strideLengthMeters: strideLength,
          isLactateThreshold: _bloodLactateMmol >= 11.0,
        ),
      );
      unawaited(
        UnityBridge.instance.updateWavelightAndPhotoFinish(
          raceTimeSeconds: _elapsed,
          targetPaceMps: math.max(4.5, _spec.baseCruise * _loadout.speedMult),
          worldRecordDeltaSeconds: (_loadout.speedMult - 1.0) * -2.5,
          wavelightActive: _isTrackMode,
        ),
      );
    }

    if (!_finished) {
      if (_isTrackMode && _trackDistance >= _spec.targetDistance) {
        _finishRace();
      }
      if (_spec.mode == _RaceMode.jump && _flightProgress >= 1.0) {
        _finishRace();
      }
      if (_spec.mode == _RaceMode.throwEvent && _flightProgress >= 1.0) {
        _finishRace();
      }
    }

    setState(() {});
  }

  void _queueAutoStartSequence() {
    if (_autoStartScheduled || !mounted) {
      return;
    }
    _autoStartScheduled = true;

    Future<void>.delayed(const Duration(milliseconds: 260), () {
      if (!mounted || _startStage != _RaceStartStage.ready) return;
      _confirmReady();
    });
    Future<void>.delayed(const Duration(milliseconds: 620), () {
      if (!mounted || _startStage != _RaceStartStage.set) return;
      _confirmSet();
    });
    Future<void>.delayed(const Duration(milliseconds: 980), () {
      if (!mounted || _startStage != _RaceStartStage.go) return;
      _confirmGo();
    });
  }

  void _updateParticles(double dt) {
    if (_particles.isEmpty) {
      return;
    }

    final next = <_BurstParticle>[];
    for (final particle in _particles) {
      final age = particle.age + dt;
      if (age >= particle.life) {
        continue;
      }
      next.add(
        particle.copyWith(
          age: age,
          position: particle.position + particle.velocity * dt,
        ),
      );
    }
    _particles = next;
  }

  void _stepTrackMode(double dt) {
    final ability = _athlete.eventScore(_selectedEvent);
    final windAssist = (_windMps * 0.08).clamp(-0.25, 0.25).toDouble();
    final lacticStiffness = _bloodLactateMmol > 13.0
        ? (1.0 -
                  math.max(
                    0.0,
                    (_bloodLactateMmol - 13.0) * 0.014 -
                        math.min(0.08, _alternatingStreak * 0.004),
                  ))
              .clamp(0.86, 1.0)
              .toDouble()
        : 1.0;
    final targetSpeed =
        ((_energy <= 0
                ? _spec.exhaustedCruise + (ability * 0.02)
                : _spec.baseCruise + (ability * 0.085) + (_trackTempo * 4.25)) *
            lacticStiffness *
            _atmospherePerformanceFactor *
            _loadout.speedMult) +
        windAssist;

    _trackSpeed += (targetSpeed - _trackSpeed) * math.min(1.0, dt * 3.3);
    _trackSpeed = _trackSpeed.clamp(0.0, 16.5).toDouble();
    _peakSpeedMps = math.max(_peakSpeedMps, _trackSpeed);
    _trackDistance += _trackSpeed * dt;
    final targetPace =
        const {'60m', '100m', '200m', '300m', '400m'}.contains(_selectedEvent)
        ? 9.9
        : 6.8;
    _liveRivalGapSeconds = ((1.0 - (_trackSpeed / targetPace)) * 0.45)
        .clamp(-1.50, 1.50)
        .toDouble();
    if (_halfwaySplitSeconds == null && _progress >= 0.50) {
      _halfwaySplitSeconds = _elapsed;
    }
    _trackTempo = math.max(0.0, _trackTempo - dt * 0.38);
    _phaseProgress = 0;
    _flightProgress = 0;
    _throwCharge = 0;
    _throwSpin = 0;
    _releaseGlow = math.max(0.0, _releaseGlow - dt * 1.8);
    _runnerLift = math.max(0.0, _runnerLift - dt * 3.4);
    _elapsed += dt;

    _bloodLactateMmol =
        (_bloodLactateMmol +
                (dt *
                    math.max(0.15, (_trackSpeed / 8.5) - 0.35) *
                    1.15 /
                    _loadout.enduranceMult))
            .clamp(1.2, 22.5)
            .toDouble();
    _peakLactateMmol = math.max(_peakLactateMmol, _bloodLactateMmol);

    final drain =
        (_spec.drainPerSecond + (_trackSpeed * 0.045)) / _loadout.enduranceMult;
    _energy = math.max(0.0, _energy - dt * drain);

    if (_spec.mode == _RaceMode.hurdle || _spec.mode == _RaceMode.pace) {
      _checkTrackMarkerProgress();
    }

    final progress = _progress;
    if (progress >= 1.0) {
      _trackDistance = _spec.targetDistance;
    }

    if (_elapsed >= _maxSessionSeconds) {
      _finishRace(timeout: true);
    }
  }

  void _checkTrackMarkerProgress() {
    if (_nextMarkerIndex >= _markers.length) {
      return;
    }

    final marker = _markers[_nextMarkerIndex];
    final progress = _progress;
    if (progress <= marker + _markerWindow) {
      return;
    }

    if (_spec.mode == _RaceMode.hurdle) {
      _hurdleHits += 1;
      _trackSpeed *= 0.70;
      _energy = math.max(0.0, _energy - 4.0);
      _commentary = 'Late on hurdle ${_nextMarkerIndex + 1}. Rebuild!';
    } else {
      _phaseFails += 1;
      _trackSpeed *= 0.84;
      _commentary =
          'Split ${_nextMarkerIndex + 1} slipped. Re-lock the rhythm.';
    }
    _nextMarkerIndex += 1;
  }

  void _stepJumpMode(double dt) {
    final ability = _athlete.eventScore(_selectedEvent);

    if (_flightProgress <= 0) {
      final phaseRate =
          (0.22 + (ability * 0.0018) + (_combo * 0.0012)) * _loadout.speedMult;
      _phaseProgress = math.min(
        1.2,
        _phaseProgress + (dt * phaseRate) + (_trackTempo * 0.14),
      );
      _trackTempo = math.max(0.0, _trackTempo - dt * 0.55);
      _elapsed += dt;
      _energy = math.max(
        0.0,
        _energy - dt * ((_spec.drainPerSecond + 0.55) / _loadout.enduranceMult),
      );

      if (_phaseProgress >= 1.0) {
        _phaseFails += 1;
        _phaseIndex += 1;
        _phaseProgress = 0;
        _commentary = _jumpCue(missed: true);
        if (_phaseIndex >= _spec.jumpPhases) {
          _flightProgress = 0.001;
          _runnerLift = 0.0;
        }
      }
      return;
    }

    final flightRate = 0.40 + (ability * 0.0025) + (_phaseSuccesses * 0.012);
    _flightProgress = math.min(1.0, _flightProgress + dt * flightRate);
    _runnerLift =
        math.sin(_flightProgress * math.pi) * (0.72 + (_phaseSuccesses * 0.03));
    _elapsed += dt;
    _energy = math.max(0.0, _energy - dt * (_spec.drainPerSecond * 0.65));
  }

  void _stepThrowMode(double dt) {
    final ability = _athlete.eventScore(_selectedEvent);

    if (_flightProgress > 0) {
      final flightRate = 0.48 + (ability * 0.003) + (_phaseSuccesses * 0.01);
      _flightProgress = math.min(1.0, _flightProgress + dt * flightRate);
      _releaseGlow = math.max(_releaseGlow, 0.2);
      _runnerLift = math.sin(_flightProgress * math.pi) * 0.52;
      _elapsed += dt;
      _energy = math.max(0.0, _energy - dt * (_spec.drainPerSecond * 0.45));
      return;
    }

    final chargeRate =
        (0.25 + (ability * 0.0017) + (_combo * 0.001)) * _loadout.strengthMult;
    _throwCharge = math.min(1.25, _throwCharge + (dt * chargeRate));
    _throwSpin = math.min(
      1.0,
      _throwSpin + (dt * (0.45 + (_phaseIndex * 0.04))),
    );
    _phaseProgress = math.min(1.0, _phaseProgress + (dt * chargeRate));
    _trackTempo = math.max(0.0, _trackTempo - dt * 0.45);
    _elapsed += dt;
    _energy = math.max(0.0, _energy - dt * (_spec.drainPerSecond + 0.4));

    if (_phaseIndex >= _spec.throwPhases && _throwCharge >= 0.84) {
      _commentary = _throwCue();
    } else if (_phaseIndex < _spec.throwPhases) {
      _commentary = _throwLoadCue();
    }
  }

  void _onStrideAction({bool? isLeft}) {
    if (_finished) return;
    if (!_running) {
      _onPrimaryAction();
      return;
    }

    if (isLeft != null) {
      final expectedLeft = !_lastFootWasLeft;
      if (isLeft == expectedLeft || _alternatingStreak == 0) {
        _alternatingStreak += 1;
        _lastFootWasLeft = isLeft;
        _trackTempo = math.min(1.45, _trackTempo + 0.04);
      } else {
        _alternatingStreak = 1;
        _lastFootWasLeft = isLeft;
      }
    }
    _onPrimaryAction();
  }

  void _onPrimaryAction() {
    if (_finished) {
      return;
    }

    if (_startStage == _RaceStartStage.idle) {
      _launchRace();
      return;
    }

    if (_startStage == _RaceStartStage.traveling) {
      return;
    }

    if (_startStage == _RaceStartStage.ready ||
        _startStage == _RaceStartStage.set ||
        _startStage == _RaceStartStage.go) {
      _advanceStartStage();
      return;
    }

    if (!_running) {
      return;
    }

    final now = DateTime.now();
    final delta = _lastTapAge;
    _lastTapAge = 0;
    _taps += 1;

    final rhythmBonus = _rhythmBonus(delta);
    final isGoodRhythm = rhythmBonus > 1.02;
    _combo = isGoodRhythm ? _combo + 1 : 0;
    _bestCombo = math.max(_bestCombo, _combo);

    if (_combo > 2 && rhythmBonus >= 1.08) {
      HapticService.medium();
    } else {
      HapticService.light();
    }

    if (_spec.mode == _RaceMode.track ||
        _spec.mode == _RaceMode.hurdle ||
        _spec.mode == _RaceMode.pace) {
      final markerSuccess = _tryResolveTrackMarker();
      if (markerSuccess) {
        _perfectHits += 1;
        _trackTempo = math.min(1.45, _trackTempo + 0.18);
        _trackSpeed += _spec.tapBoost * 1.25 * rhythmBonus;
        _energy = math.max(
          0.0,
          _energy - (_spec.energyCost * 1.20 * rhythmBonus),
        );
        _spawnBurst(_runnerPoint, _spec.accent);
        HapticService.medium();
        if (_spec.mode == _RaceMode.hurdle) {
          _hurdleClears += 1;
          _runnerLift = 0.65;
          _commentary = 'Clean hurdle ${_hurdleClears}!';
        } else {
          _commentary = 'Split locked. Push the next section!';
        }
        return;
      }

      _trackTempo = math.min(1.35, _trackTempo + (0.12 * rhythmBonus));
      _trackSpeed += _spec.tapBoost * rhythmBonus;
      _energy = math.max(0.0, _energy - (_spec.energyCost * rhythmBonus));
      _spawnBurst(_runnerPoint, _spec.accent.withValues(alpha: 0.9));
      _commentary = _spec.mode == _RaceMode.pace
          ? 'Surge!'
          : _spec.mode == _RaceMode.hurdle
          ? 'Drive!'
          : 'Tap rhythm locked.';
      if (_energy <= 0) {
        _commentary = 'Energy flatlined. Huge slowdown now.';
        HapticService.warning();
      }
      return;
    }

    if (_spec.mode == _RaceMode.jump) {
      _handleJumpTap(rhythmBonus);
      return;
    }

    if (_spec.mode == _RaceMode.throwEvent) {
      _handleThrowTap(rhythmBonus);
      return;
    }

    _launchRace();
    _commentary = 'Race launched.';
    if (now.millisecondsSinceEpoch % 2 == 0) {
      _trackTempo = math.min(1.35, _trackTempo + 0.1);
    }
  }

  bool _tryResolveTrackMarker() {
    if (_nextMarkerIndex >= _markers.length) {
      return false;
    }

    final marker = _markers[_nextMarkerIndex];
    final progress = _progress;
    if ((progress - marker).abs() <= _markerWindow * 1.1) {
      _nextMarkerIndex += 1;
      return true;
    }
    return false;
  }

  void _handleJumpTap(double rhythmBonus) {
    if (_flightProgress > 0) {
      return;
    }

    final window = _jumpWindow;
    final inWindow =
        _phaseProgress >= window.start && _phaseProgress <= window.end;
    _energy = math.max(0.0, _energy - (_spec.energyCost * 0.9 * rhythmBonus));

    if (inWindow) {
      _phaseSuccesses += 1;
      _phaseIndex += 1;
      _phaseProgress = 0;
      _trackTempo = math.min(1.1, _trackTempo + 0.18);
      _spawnBurst(_jumpLaunchPoint, _spec.accent);
      _commentary = _jumpCue();
      HapticService.heavy();
      if (_phaseIndex >= _spec.jumpPhases) {
        _flightProgress = 0.001;
        _runnerLift = 0.0;
      }
      return;
    }

    _phaseFails += 1;
    _trackTempo = math.max(0.0, _trackTempo - 0.08);
    _commentary = _jumpCue(missed: true);
    HapticService.warning();
    if (_phaseProgress > window.end + 0.12) {
      _phaseIndex += 1;
      _phaseProgress = 0;
      if (_phaseIndex >= _spec.jumpPhases) {
        _flightProgress = 0.001;
        _runnerLift = 0.0;
      }
    }
  }

  void _handleThrowTap(double rhythmBonus) {
    if (_flightProgress > 0) {
      return;
    }

    _phaseIndex += 1;
    _throwCharge = math.min(
      1.3,
      _throwCharge + (0.18 * rhythmBonus * _loadout.strengthMult),
    );
    _throwSpin = math.min(1.0, _throwSpin + 0.22);
    _trackTempo = math.min(0.95, _trackTempo + 0.08);
    _energy = math.max(
      0.0,
      _energy -
          ((_spec.energyCost * 0.75 * rhythmBonus) / _loadout.enduranceMult),
    );
    _spawnBurst(_throwReleasePoint, _spec.accent);

    if (_phaseIndex < _spec.throwPhases) {
      _commentary = _throwLoadCue();
      HapticService.light();
      return;
    }

    final window = _throwWindow;
    final canRelease = _throwCharge >= window.start;
    if (!canRelease) {
      _phaseFails += 1;
      _commentary = 'More load before release.';
      HapticService.warning();
      return;
    }

    _phaseSuccesses += 1;
    _flightProgress = 0.001;
    _releaseGlow = 1.0;
    _runnerLift = 0.0;
    _commentary = _throwCue();
    HapticService.heavy();
  }

  void _launchRace() {
    if (_launching || _running || _selectedEventLimitReached) {
      return;
    }

    setState(() {
      _launching = true;
      _startStage = _RaceStartStage.traveling;
      _travelProgress = 0.0;
      _countdown = 0.0;
      _countingDown = false;
      _finished = false;
      _running = false;
      _outcome = null;
      _commentary = 'Traveling to the start sector.';
      _lastTapAge = 0;
      _autoStartScheduled = false;
      _lastBridgeSyncElapsed = -1.0;
    });

    Future<void>.delayed(const Duration(milliseconds: 100), () {
      if (!mounted) {
        return;
      }
      setState(() {
        _launching = false;
      });
    });
  }

  void _advanceStartStage() {
    if (_selectedEventLimitReached || _finished) {
      return;
    }

    if (_startStage == _RaceStartStage.idle) {
      _launchRace();
      return;
    }
    if (_startStage == _RaceStartStage.traveling || _running) {
      return;
    }

    setState(() {
      switch (_startStage) {
        case _RaceStartStage.ready:
          _startStage = _RaceStartStage.set;
          _commentary = 'Set.';
          HapticService.light();
          if (_isTrackMode) {
            unawaited(
              UnityBridge.instance.configureStartBlockSensors(
                lane: 4,
                armed: true,
              ),
            );
          }
          break;
        case _RaceStartStage.set:
          _startStage = _RaceStartStage.go;
          _goShownAtMs = DateTime.now().millisecondsSinceEpoch;
          _commentary = 'Go!';
          HapticService.medium();
          break;
        case _RaceStartStage.go:
          final elapsedMs = _goShownAtMs > 0
              ? (DateTime.now().millisecondsSinceEpoch - _goShownAtMs)
              : 155;
          _reactionTimeSeconds = ((elapsedMs / 1000.0) + _loadout.reactionBonus)
              .clamp(0.102, 0.240)
              .toDouble();
          _startStage = _RaceStartStage.running;
          _running = true;
          _commentary = _openingCue();
          HapticService.heavy();
          unawaited(
            UnityBridge.instance.triggerElectronicGunAndRecall(
              isFalseStart: _reactionTimeSeconds < 0.100,
              reactionTimeSeconds: _reactionTimeSeconds,
              offendingLane: _reactionTimeSeconds < 0.100 ? 4 : 0,
            ),
          );
          unawaited(
            UnityBridge.instance.playAthleteAnimation(
              _syncActionForCurrentEvent(isStart: true),
            ),
          );
          unawaited(
            UnityBridge.instance.setTrackAndWeatherState(
              wetness: _atmosphereWetness,
              temperatureCelsius: _atmosphereTempCelsius,
              headwindMps: _windMps,
            ),
          );
          break;
        case _RaceStartStage.idle:
        case _RaceStartStage.traveling:
        case _RaceStartStage.running:
          break;
      }
    });
  }

  void _confirmReady() {
    if (_startStage != _RaceStartStage.ready) return;
    HapticService.light();
    unawaited(UnityBridge.instance.playAthleteAnimation('Anim_CrouchSetHold'));
    if (_isTrackMode) {
      unawaited(
        UnityBridge.instance.configureStartBlockSensors(lane: 4, armed: true),
      );
    }
    setState(() {
      _startStage = _RaceStartStage.set;
      _commentary = 'Set.';
    });
  }

  void _confirmSet() {
    if (_startStage != _RaceStartStage.set) return;
    HapticService.medium();
    _goShownAtMs = DateTime.now().millisecondsSinceEpoch;
    setState(() {
      _startStage = _RaceStartStage.go;
      _commentary = 'Go!';
    });
  }

  void _confirmGo() {
    if (_startStage != _RaceStartStage.go) return;
    HapticService.heavy();
    _reactionTimeSeconds = (0.156 + _loadout.reactionBonus)
        .clamp(0.102, 0.220)
        .toDouble();
    unawaited(
      UnityBridge.instance.triggerElectronicGunAndRecall(
        isFalseStart: _reactionTimeSeconds < 0.100,
        reactionTimeSeconds: _reactionTimeSeconds,
        offendingLane: _reactionTimeSeconds < 0.100 ? 4 : 0,
      ),
    );
    unawaited(
      UnityBridge.instance.playAthleteAnimation(
        _syncActionForCurrentEvent(isStart: true),
      ),
    );
    unawaited(
      UnityBridge.instance.setTrackAndWeatherState(
        wetness: _atmosphereWetness,
        temperatureCelsius: _atmosphereTempCelsius,
        headwindMps: _windMps,
      ),
    );
    setState(() {
      _startStage = _RaceStartStage.running;
      _running = true;
      _countdown = 0.0;
      _countingDown = false;
      _commentary = _openingCue();
    });
  }

  int get _selectedEventCount => _athlete.dailyMeetCountFor(_selectedEvent);

  bool get _selectedEventLimitReached =>
      _athlete.dailyMeetLimitReachedFor(_selectedEvent);

  void _finishRace({bool timeout = false}) {
    if (_finished) {
      return;
    }

    final outcome = _buildOutcome(timeout: timeout);
    _spawnFinishBurst(outcome.placement);
    HapticService.success();

    unawaited(
      UnityBridge.instance.playAthleteAnimation(
        outcome.placement == 1
            ? 'Anim_VictoryLap'
            : _syncActionForCurrentEvent(isStart: false),
      ),
    );
    if (outcome.placement == 1) {
      unawaited(
        UnityBridge.instance.setAthleteExertionState(
          heartRateBpm: 176.0,
          sweatIntensity: 0.75,
          shapeKeyWeights: const <String, double>{
            'Face_TongueOutVictory': 0.88,
            'Face_VictorySmile': 0.92,
          },
        ),
      );
      unawaited(
        UnityBridge.instance.updateCrowdExcitementAndChants(
          excitement01: 1.0,
          bellLapActive: false,
          stadiumSection: 'FinishLine',
        ),
      );
    } else {
      unawaited(
        UnityBridge.instance.setAthleteExertionState(
          heartRateBpm: 184.0,
          sweatIntensity: 0.85,
          shapeKeyWeights: const <String, double>{
            'Face_ExhalePuffRecovery': 0.86,
            'Breath_Heavy': 0.92,
          },
        ),
      );
    }
    unawaited(
      UnityBridge.instance.updateAerialBroadcastAndLasers(
        droneTrackingSpeed: 2.5,
        victoryLaserIntensity: outcome.placement == 1
            ? 1.0
            : (outcome.placement <= 3 ? 0.55 : 0.0),
        activeShowMode: outcome.placement == 1
            ? 'VictoryLaserShow'
            : 'CooldownOrbit',
      ),
    );
    if (_isTrackMode) {
      unawaited(
        UnityBridge.instance.triggerPhotoFinishCapture(
          laneWinner: outcome.placement,
          winningTimeSeconds: outcome.metricValue,
          thousandthsGap: 0.002,
        ),
      );
    } else {
      unawaited(
        UnityBridge.instance.setFieldEventJudgeSignal(
          discipline: _selectedEvent.toLowerCase().replaceAll(' ', '_'),
          isValidAttempt: outcome.placement <= 8,
          measuredMarkMeters: outcome.metricValue,
          windMetersPerSecond: _windMps,
        ),
      );
    }
    unawaited(
      UnityBridge.instance.syncCareerRaceOutcome(
        eventName: _selectedEvent,
        placement: outcome.placement,
        performance: outcome.result.performance,
        metricValue: outcome.metricValue,
        windMps: _windMps,
        reactionTimeSeconds: _reactionTimeSeconds,
        prestigeDelta: outcome.prestigeDelta,
        fansDelta: outcome.fansDelta,
      ),
    );
    unawaited(
      UnityBridge.instance.updateGiantScoreboardAndLedRibbon(
        leaderName: _athlete.name,
        eventCode: _selectedEvent,
        liveClockText: outcome.result.performance,
        splitSpeedKmh: (_peakSpeedMps > 0 ? _peakSpeedMps : 9.8) * 3.6,
        ribbonMode: outcome.placement == 1 ? 'GoldWinner' : 'OfficialResult',
      ),
    );

    setState(() {
      _running = false;
      _finished = true;
      _outcome = outcome;
      _commentary = _finishCommentary(outcome);
      _trackSpeed = 0;
      _trackTempo = 0;
      _phaseProgress = 0;
      _throwCharge = 0;
      _releaseGlow = 1.0;
      _finishCarry = 0;
    });

    unawaited(
      MonetizationService.instance.maybeShowInterstitialAd(
        eventName: 'race_simulation_finish',
        context: context,
      ),
    );
  }

  RaceSimulationOutcome _buildOutcome({required bool timeout}) {
    final ability = _athlete.eventScore(_selectedEvent);
    final gameplayScore = _gameplayScore();
    final equipmentBonus =
        (_loadout.speedMult - 1.0) * 90.0 +
        (_loadout.enduranceMult - 1.0) * 60.0 +
        (_loadout.strengthMult - 1.0) * 60.0 +
        _loadout.mentalBonus * 25.0;
    final delta =
        ability +
        gameplayScore +
        equipmentBonus +
        _strategyMomentumBonus(widget.plan.strategy) -
        widget.plan.meetDifficulty;
    final placement = _placementFromDelta(delta);
    final isTimed = _isTimedEvent(_selectedEvent);
    final metricValue = _metricValueForEvent(
      event: _selectedEvent,
      baseMetric: _athlete.projectedMetric(_selectedEvent),
      gameplayScore: gameplayScore + equipmentBonus * 0.45,
      timed: isTimed,
    );
    final prevBest = _athlete.bestMetricByEvent()[_selectedEvent];
    final isPersonalBest =
        !timeout &&
        (prevBest == null
            ? placement <= 8
            : (isTimed ? metricValue < prevBest : metricValue > prevBest));
    final performance = _athlete.formatPerformance(_selectedEvent, metricValue);
    final rivalGapSeconds = isTimed
        ? (placement == 1
              ? -((delta - 17.0) * 0.06 + 0.04).clamp(0.02, 1.25).toDouble()
              : ((18.0 - delta) * 0.09 + 0.05).clamp(0.03, 2.40).toDouble())
        : null;
    final summary = _buildSummary(timeout: timeout, placement: placement);
    final prestigeDelta = _prestigeDelta(placement) + (isPersonalBest ? 5 : 0);
    final fansDelta = _fansDelta(placement) + (isPersonalBest ? 35 : 0);
    final moraleDelta = _moraleDelta(placement);
    final formDelta = _formDelta(placement);
    final energyDelta = _energyDelta(placement);

    final result = GameRaceResult(
      meetName: widget.plan.meetName,
      event: _selectedEvent,
      place: placement,
      performance: performance,
      summary: summary,
      prestigeChange: prestigeDelta,
      fansChange: fansDelta,
      timestamp: widget.plan.timestamp,
    );

    return RaceSimulationOutcome(
      result: result,
      placement: placement,
      metricValue: metricValue,
      energyDelta: energyDelta,
      moraleDelta: moraleDelta,
      formDelta: formDelta,
      prestigeDelta: prestigeDelta,
      fansDelta: fansDelta,
      winsDelta: placement == 1 ? 1 : 0,
      podiumsDelta: placement <= 3 ? 1 : 0,
      updatedDailyMeetCounts: _athlete.dailyMeetCountsByEvent,
      isPro: _athlete.isPro,
      windMps: _windMps,
      reactionTimeSeconds: _reactionTimeSeconds,
      peakLactateMmol: _peakLactateMmol,
      peakSpeedMps: _peakSpeedMps,
      isPersonalBest: isPersonalBest,
      halfwaySplitSeconds: _halfwaySplitSeconds,
      rivalGapSeconds: rivalGapSeconds,
      finishSpeedMps: isTimed && _trackSpeed > 0 ? _trackSpeed : null,
      peakCadenceSpm: isTimed && _peakCadenceSpm > 0 ? _peakCadenceSpm : null,
      maxStrideLengthMeters: isTimed && _maxStrideLengthMeters > 0
          ? _maxStrideLengthMeters
          : null,
    );
  }

  double _gameplayScore() {
    switch (_spec.mode) {
      case _RaceMode.track:
      case _RaceMode.hurdle:
      case _RaceMode.pace:
        return (_progress * 42.0) +
            (_bestCombo * 1.2) +
            (_perfectHits * 1.4) +
            (_hurdleClears * 1.0) -
            (_hurdleHits * 5.0) +
            (_energy * 0.18) +
            (_trackTempo * 6.0);
      case _RaceMode.jump:
        return (_phaseSuccesses * 12.0) +
            (_bestCombo * 0.9) +
            (_flightProgress * 18.0) -
            (_phaseFails * 4.0) +
            (_energy * 0.12);
      case _RaceMode.throwEvent:
        return (_phaseSuccesses * 16.0) +
            (_phaseIndex * 2.0) +
            (_throwCharge * 20.0) -
            (_phaseFails * 4.5) +
            (_energy * 0.10);
    }
  }

  double _metricValueForEvent({
    required String event,
    required double baseMetric,
    required double gameplayScore,
    required bool timed,
  }) {
    final noise = (_random.nextDouble() - 0.5) * (timed ? 0.16 : 0.12);
    double factor;
    double minValue;
    double maxValue;

    switch (event) {
      case '60m':
        factor = 0.034;
        minValue = 6.10;
        maxValue = 12.20;
        break;
      case '100m':
        factor = 0.040;
        minValue = 9.68;
        maxValue = 17.30;
        break;
      case '200m':
        factor = 0.055;
        minValue = 19.19;
        maxValue = 36.80;
        break;
      case '300m':
        factor = 0.075;
        minValue = 30.00;
        maxValue = 60.00;
        break;
      case '400m':
        factor = 0.090;
        minValue = 43.05;
        maxValue = 91.00;
        break;
      case '800m':
        factor = 0.115;
        minValue = 101.0;
        maxValue = 185.0;
        break;
      case '1500m':
        factor = 0.165;
        minValue = 210.0;
        maxValue = 430.0;
        break;
      case '110m Hurdles':
        factor = 0.045;
        minValue = 12.60;
        maxValue = 24.00;
        break;
      case '300m Hurdles':
        factor = 0.078;
        minValue = 31.00;
        maxValue = 68.00;
        break;
      case 'Long Jump':
        factor = 0.028;
        minValue = 3.90;
        maxValue = 8.95;
        break;
      case 'Triple Jump':
        factor = 0.044;
        minValue = 5.20;
        maxValue = 17.80;
        break;
      case 'High Jump':
        factor = 0.016;
        minValue = 1.10;
        maxValue = 2.60;
        break;
      case 'Pole Vault':
        factor = 0.020;
        minValue = 1.60;
        maxValue = 6.40;
        break;
      case 'Shot Put':
        factor = 0.040;
        minValue = 5.50;
        maxValue = 23.50;
        break;
      case 'Discus':
        factor = 0.110;
        minValue = 12.0;
        maxValue = 75.0;
        break;
      case 'Hammer Throw':
        factor = 0.140;
        minValue = 18.0;
        maxValue = 86.0;
        break;
      case 'Javelin':
        factor = 0.130;
        minValue = 22.0;
        maxValue = 92.0;
        break;
      default:
        factor = timed ? 0.05 : 0.08;
        minValue = timed ? 10.0 : 1.0;
        maxValue = timed ? 100.0 : 100.0;
        break;
    }

    final windMetricEffect = timed ? (-_windMps * 0.03) : (_windMps * 0.04);
    final reactionEffect = timed ? (_reactionTimeSeconds - 0.155) : 0.0;
    final adjusted = timed
        ? baseMetric -
              (gameplayScore * factor) +
              windMetricEffect +
              reactionEffect +
              noise
        : baseMetric + (gameplayScore * factor) + windMetricEffect + noise;
    return adjusted.clamp(minValue, maxValue).toDouble();
  }

  int _placementFromDelta(double delta) {
    if (delta >= 18) {
      return 1;
    }
    if (delta >= 13) {
      return 2;
    }
    if (delta >= 9) {
      return 3;
    }
    if (delta >= 5) {
      return 4;
    }
    if (delta >= 1) {
      return 6;
    }
    if (delta >= -4) {
      return 8;
    }
    if (delta >= -9) {
      return 12;
    }
    return 16;
  }

  int _prestigeDelta(int placement) {
    if (placement == 1) {
      return widget.plan.prestigeBase + 7;
    }
    if (placement <= 3) {
      return widget.plan.prestigeBase + 4;
    }
    if (placement <= 8) {
      return widget.plan.prestigeBase + 1;
    }
    return math.max(1, widget.plan.prestigeBase - 2);
  }

  int _fansDelta(int placement) {
    if (placement == 1) {
      return widget.plan.fansBase + 140;
    }
    if (placement <= 3) {
      return widget.plan.fansBase + 70;
    }
    if (placement <= 8) {
      return widget.plan.fansBase + 22;
    }
    return widget.plan.fansBase;
  }

  int _moraleDelta(int placement) {
    if (placement <= 3) {
      return 7;
    }
    if (placement <= 8) {
      return 2;
    }
    return -4;
  }

  int _formDelta(int placement) {
    if (placement <= 3) {
      return 6;
    }
    if (placement <= 8) {
      return 2;
    }
    return -2;
  }

  int _energyDelta(int placement) {
    final base = switch (_spec.mode) {
      _RaceMode.track => 18,
      _RaceMode.hurdle => 20,
      _RaceMode.pace => 24,
      _RaceMode.jump => 15,
      _RaceMode.throwEvent => 12,
    };
    final modifier = switch (placement) {
      <= 3 => -2,
      <= 8 => 0,
      _ => 3,
    };
    final strategyTax = switch (widget.plan.strategy) {
      'Aggressive' => 4,
      'Controlled' => -2,
      _ => 0,
    };
    return -(base + modifier + strategyTax);
  }

  double _strategyMomentumBonus(String strategy) {
    switch (strategy) {
      case 'Aggressive':
        return 3.5;
      case 'Controlled':
        return 1.5;
      default:
        return 2.5;
    }
  }

  String _buildSummary({required bool timeout, required int placement}) {
    final modeLabel = switch (_spec.mode) {
      _RaceMode.track => 'burst mode',
      _RaceMode.hurdle => 'hurdle mode',
      _RaceMode.pace => 'tempo mode',
      _RaceMode.jump => 'jump mode',
      _RaceMode.throwEvent => 'throw mode',
    };

    if (timeout) {
      return 'The $modeLabel heat ran out of time, but the academy still banked useful rhythm and race data.';
    }
    if (placement == 1) {
      return 'The $modeLabel hit perfectly. You turned ${widget.plan.meetName} into a statement race.';
    }
    if (placement <= 3) {
      return 'The $modeLabel delivered a podium. The crowd felt the new arcade-style academy energy.';
    }
    if (placement <= 8) {
      return 'The $modeLabel was steady and competitive. A few cleaner taps would unlock the next jump in quality.';
    }
    return 'The $modeLabel was chaotic, but the replay data is gold. Sharpen the rhythm and try again.';
  }

  String _finishCommentary(RaceSimulationOutcome outcome) {
    if (outcome.placement == 1) {
      return 'Gold run. That was a near-perfect line.';
    }
    if (outcome.placement <= 3) {
      return 'Podium secured. Great pace and timing.';
    }
    if (outcome.placement <= 8) {
      return 'Solid race. There is speed hiding in that rhythm.';
    }
    return 'That one needs a cleaner rhythm and a smarter energy burn.';
  }

  String _openingCue() {
    switch (_spec.mode) {
      case _RaceMode.track:
        return 'Tap fast, but do not empty the tank.';
      case _RaceMode.hurdle:
        return 'Tap the barrier window clean.';
      case _RaceMode.pace:
        return 'Find the split rhythm and surge on cue.';
      case _RaceMode.jump:
        return 'Build the runway and hit the takeoff window.';
      case _RaceMode.throwEvent:
        return 'Spin, load and release on the green.';
    }
  }

  String _jumpCue({bool missed = false}) {
    final labels = _jumpPhaseLabels(_selectedEvent);
    final index = math.min(_phaseIndex, labels.length - 1);
    final label = labels[index];
    if (missed) {
      return 'Missed the $label window. Reset the rhythm.';
    }
    return '$label locked. Keep the sequence flowing.';
  }

  String _throwLoadCue() {
    final labels = _throwPhaseLabels(_selectedEvent);
    final index = math.min(_phaseIndex, labels.length - 1);
    return '${labels[index]} loading up.';
  }

  String _throwCue() {
    return 'Release window active. Let it fly.';
  }

  Rect _arenaRect(Size size) {
    final width = size.width;
    final height = size.height;
    final arenaWidth = width * 0.92;
    final arenaHeight = height * 0.75;
    return Rect.fromLTWH(
      (width - arenaWidth) / 2,
      height * 0.06,
      arenaWidth,
      arenaHeight,
    );
  }

  Offset get _runnerPoint {
    final size = _arenaKey.currentContext?.size;
    if (size == null) {
      return Offset.zero;
    }
    final rect = _arenaRect(size);
    return _trackPoint(rect, _progress, lane: 4);
  }

  final GlobalKey _arenaKey = GlobalKey();

  Offset get _jumpLaunchPoint {
    final size = _arenaKey.currentContext?.size;
    if (size == null) return Offset.zero;
    final rect = _arenaRect(size);
    return Offset(
      rect.left + rect.width * 0.28,
      rect.center.dy + rect.height * 0.08,
    );
  }

  Offset get _throwReleasePoint {
    final size = _arenaKey.currentContext?.size;
    if (size == null) return Offset.zero;
    final rect = _arenaRect(size);
    return Offset(rect.center.dx, rect.bottom - rect.height * 0.22);
  }

  Offset get _throwLandingPoint {
    final size = _arenaKey.currentContext?.size;
    if (size == null) return Offset.zero;
    final rect = _arenaRect(size);
    return Offset(
      rect.center.dx + rect.width * 0.20,
      rect.top + rect.height * 0.28,
    );
  }

  Duration get _maxSessionDuration {
    switch (_spec.mode) {
      case _RaceMode.track:
      case _RaceMode.hurdle:
        return const Duration(seconds: 34);
      case _RaceMode.pace:
        return const Duration(seconds: 40);
      case _RaceMode.jump:
        return const Duration(seconds: 16);
      case _RaceMode.throwEvent:
        return const Duration(seconds: 14);
    }
  }

  double get _maxSessionSeconds => _maxSessionDuration.inMilliseconds / 1000.0;

  double get _progress {
    if (!_isTrackMode) {
      return 0;
    }
    return (_trackDistance / math.max(1.0, _spec.targetDistance))
        .clamp(0.0, 1.0)
        .toDouble();
  }

  _Window get _jumpWindow {
    switch (_selectedEvent) {
      case 'Long Jump':
        return const _Window(0.72, 0.92);
      case 'Triple Jump':
        return const _Window(0.62, 0.86);
      case 'High Jump':
        return const _Window(0.76, 0.95);
      case 'Pole Vault':
        return const _Window(0.68, 0.90);
      default:
        return const _Window(0.70, 0.90);
    }
  }

  _Window get _throwWindow {
    switch (_selectedEvent) {
      case 'Shot Put':
        return const _Window(0.74, 1.0);
      case 'Discus':
        return const _Window(0.80, 1.0);
      case 'Hammer Throw':
        return const _Window(0.85, 1.0);
      case 'Javelin':
        return const _Window(0.70, 1.0);
      default:
        return const _Window(0.72, 1.0);
    }
  }

  List<String> _jumpPhaseLabels(String event) {
    switch (event) {
      case 'Triple Jump':
        return const <String>['Hop', 'Step', 'Jump'];
      case 'Pole Vault':
        return const <String>['Run', 'Plant'];
      case 'High Jump':
        return const <String>['Curve', 'Pop'];
      case 'Long Jump':
      default:
        return const <String>['Approach'];
    }
  }

  List<String> _throwPhaseLabels(String event) {
    switch (event) {
      case 'Hammer Throw':
        return const <String>['Wind', 'Rotate', 'Speed', 'Release'];
      case 'Discus':
        return const <String>['Set', 'Spin', 'Release'];
      case 'Shot Put':
        return const <String>['Set', 'Drive'];
      case 'Javelin':
      default:
        return const <String>['Run-up', 'Plant'];
    }
  }

  double _rhythmBonus(double ageMs) {
    if (ageMs < 160) {
      return 1.16;
    }
    if (ageMs < 260) {
      return 1.08;
    }
    if (ageMs < 420) {
      return 1.0;
    }
    if (ageMs < 650) {
      return 0.9;
    }
    return 0.8;
  }

  void _spawnBurst(Offset origin, Color color) {
    if (origin == Offset.zero) {
      return;
    }

    final count = 10 + _random.nextInt(6);
    for (var index = 0; index < count; index++) {
      final angle = _random.nextDouble() * math.pi * 2;
      final speed = 24 + _random.nextDouble() * 90;
      final velocity = Offset(math.cos(angle) * speed, math.sin(angle) * speed);
      _particles.add(
        _BurstParticle(
          position: origin,
          velocity: velocity,
          color: color,
          age: 0,
          life: 0.55 + _random.nextDouble() * 0.6,
          radius: 1.8 + _random.nextDouble() * 2.8,
        ),
      );
    }
  }

  void _spawnFinishBurst(int placement) {
    final color = placement == 1
        ? _rsGold
        : placement <= 3
        ? _rsCyan
        : _rsMint;
    final origin = _runnerPoint == Offset.zero
        ? _jumpLaunchPoint
        : _runnerPoint;
    _spawnBurst(origin, color);
    _spawnBurst(_throwLandingPoint, color.withValues(alpha: 0.85));
  }

  void _acceptResult() {
    final outcome = _outcome;
    if (outcome == null) {
      return;
    }
    Navigator.of(context).pop(outcome);
  }

  void _retryRace() {
    setState(() {
      _selectedEvent = _selectedEvent;
      _spec = _specFor(_selectedEvent);
      _energy = _athlete.energy.toDouble().clamp(8, 100);
      _startStage = _RaceStartStage.idle;
      _countingDown = false;
      _running = false;
      _finished = false;
      _launching = false;
      _countdown = 0;
      _elapsed = 0;
      _trackDistance = 0;
      _trackSpeed = 0;
      _trackTempo = 0;
      _phaseProgress = 0;
      _flightProgress = 0;
      _throwCharge = 0;
      _throwSpin = 0;
      _runnerLift = 0;
      _finishCarry = 0;
      _releaseGlow = 0;
      _taps = 0;
      _perfectHits = 0;
      _combo = 0;
      _bestCombo = 0;
      _hurdleHits = 0;
      _hurdleClears = 0;
      _phaseIndex = 0;
      _phaseSuccesses = 0;
      _phaseFails = 0;
      _nextMarkerIndex = 0;
      _markers = _buildMarkers(_spec);
      _particles = <_BurstParticle>[];
      _commentary = _spec.intro;
      _outcome = null;
      _arenaPulse = 0;
      _lastTapAge = 999;
      _lastBridgeSyncElapsed = -1.0;
      _bloodLactateMmol = 1.4;
      _peakLactateMmol = 1.4;
      _peakSpeedMps = 0.0;
      _halfwaySplitSeconds = null;
      _liveRivalGapSeconds = 0.0;
      _peakCadenceSpm = 0.0;
      _maxStrideLengthMeters = 0.0;
      _windMps = _computeWindForEvent(_selectedEvent);
    });
  }

  void _selectEvent(String event) {
    if (_isPreStart || _running) {
      return;
    }

    setState(() {
      _selectedEvent = event;
      _spec = _specFor(event);
      _energy = _athlete.energy.toDouble().clamp(8, 100);
      _startStage = _RaceStartStage.idle;
      _countdown = 0;
      _trackDistance = 0;
      _trackSpeed = 0;
      _trackTempo = 0;
      _phaseProgress = 0;
      _flightProgress = 0;
      _throwCharge = 0;
      _throwSpin = 0;
      _runnerLift = 0;
      _finishCarry = 0;
      _releaseGlow = 0;
      _taps = 0;
      _perfectHits = 0;
      _combo = 0;
      _bestCombo = 0;
      _hurdleHits = 0;
      _hurdleClears = 0;
      _phaseIndex = 0;
      _phaseSuccesses = 0;
      _phaseFails = 0;
      _nextMarkerIndex = 0;
      _markers = _buildMarkers(_spec);
      _particles = <_BurstParticle>[];
      _commentary = _spec.intro;
      _outcome = null;
      _lastBridgeSyncElapsed = -1.0;
      _bloodLactateMmol = 1.4;
      _peakLactateMmol = 1.4;
      _peakSpeedMps = 0.0;
      _halfwaySplitSeconds = null;
      _liveRivalGapSeconds = 0.0;
      _peakCadenceSpm = 0.0;
      _maxStrideLengthMeters = 0.0;
      _windMps = _computeWindForEvent(event);
    });
  }

  void _updateCameraOrbit(Offset delta) {
    setState(() {
      _cameraYaw = (_cameraYaw + delta.dx * 0.18) % 360;
      _cameraPitch = (_cameraPitch - delta.dy * 0.12).clamp(24.0, 78.0);
    });
  }

  void _updateCameraZoom(double scale) {
    if (scale <= 0) {
      return;
    }
    setState(() {
      _cameraDistance = (_cameraDistance / scale)
          .clamp(112.0, 245.0)
          .toDouble();
    });
  }

  List<double> _buildMarkers(_EventSpec spec) {
    final count = spec.mode == _RaceMode.hurdle
        ? spec.hurdleCount
        : spec.mode == _RaceMode.pace
        ? spec.splitCount
        : 0;
    if (count <= 0) {
      return <double>[];
    }

    return List<double>.generate(count, (index) {
      final start = 0.12;
      final end = 0.90;
      final span = end - start;
      return start + (span * (index + 1) / (count + 1));
    });
  }

  _EventSpec _specFor(String event) {
    switch (event) {
      case '60m':
        return _buildSpec(
          mode: _RaceMode.track,
          event: event,
          accent: const Color(0xFF6AD7FF),
          intro: 'Explode out of the blocks. This is a pure burst race.',
          actionLabel: 'Burst',
          controlHint: 'Tap fast, but do not blow the tank before the finish.',
          arenaSubtitle: '8 lanes, short fuse, pure acceleration.',
          targetDistance: 96,
          baseCruise: 8.4,
          tapBoost: 1.40,
          energyCost: 4.2,
          exhaustedCruise: 2.6,
          drainPerSecond: 1.0,
          splitCount: 0,
          hurdleCount: 0,
          jumpPhases: 0,
          throwPhases: 0,
          throwTargetCharge: 0,
        );
      case '100m':
        return _buildSpec(
          mode: _RaceMode.track,
          event: event,
          accent: const Color(0xFF2ED6FF),
          intro: 'Classic sprint heat. Tap to build speed and keep it tidy.',
          actionLabel: 'Sprint',
          controlHint:
              'Fast taps = faster line, but the energy bar burns hard.',
          arenaSubtitle: '8 lanes, full power, sharp rhythm.',
          targetDistance: 118,
          baseCruise: 8.0,
          tapBoost: 1.30,
          energyCost: 4.6,
          exhaustedCruise: 2.4,
          drainPerSecond: 1.1,
          splitCount: 0,
          hurdleCount: 0,
          jumpPhases: 0,
          throwPhases: 0,
          throwTargetCharge: 0,
        );
      case '200m':
        return _buildSpec(
          mode: _RaceMode.track,
          event: event,
          accent: const Color(0xFF4F8DFF),
          intro: 'Curve sprint heat. Control the rhythm and stay relaxed.',
          actionLabel: 'Drive',
          controlHint: 'Push the bend, then lift again on the straight.',
          arenaSubtitle: 'The curve matters. Rhythm matters more.',
          targetDistance: 166,
          baseCruise: 7.8,
          tapBoost: 1.24,
          energyCost: 4.5,
          exhaustedCruise: 2.5,
          drainPerSecond: 1.2,
          splitCount: 0,
          hurdleCount: 0,
          jumpPhases: 0,
          throwPhases: 0,
          throwTargetCharge: 0,
        );
      case '300m':
        return _buildSpec(
          mode: _RaceMode.track,
          event: event,
          accent: const Color(0xFF3FE1FF),
          intro: 'Speed endurance burst. A brutal mid-length click battle.',
          actionLabel: 'Push',
          controlHint:
              'Keep the taps crisp and avoid turning the race into noise.',
          arenaSubtitle: 'Mid-range sprint with a very angry finish.',
          targetDistance: 210,
          baseCruise: 7.4,
          tapBoost: 1.18,
          energyCost: 4.8,
          exhaustedCruise: 2.3,
          drainPerSecond: 1.3,
          splitCount: 0,
          hurdleCount: 0,
          jumpPhases: 0,
          throwPhases: 0,
          throwTargetCharge: 0,
        );
      case '400m':
        return _buildSpec(
          mode: _RaceMode.track,
          event: event,
          accent: const Color(0xFF6BD4FF),
          intro: 'One lap of suffering. Tap hard, then survive the last curve.',
          actionLabel: 'Push',
          controlHint: 'If energy dies, the runner drops into a huge slowdown.',
          arenaSubtitle:
              'The lap that separates sprinters from speed-endurance engines.',
          targetDistance: 248,
          baseCruise: 7.1,
          tapBoost: 1.10,
          energyCost: 5.0,
          exhaustedCruise: 2.1,
          drainPerSecond: 1.4,
          splitCount: 0,
          hurdleCount: 0,
          jumpPhases: 0,
          throwPhases: 0,
          throwTargetCharge: 0,
        );
      case '800m':
        return _buildSpec(
          mode: _RaceMode.pace,
          event: event,
          accent: const Color(0xFF28D7B9),
          intro:
              'Split-game mode. Tap on the rhythm gates and keep the tempo alive.',
          actionLabel: 'Surge',
          controlHint:
              'The race is shorter in playtime, but the split windows matter.',
          arenaSubtitle: 'Pace mode with gates instead of raw spam.',
          targetDistance: 316,
          baseCruise: 6.2,
          tapBoost: 1.02,
          energyCost: 4.2,
          exhaustedCruise: 2.0,
          drainPerSecond: 1.1,
          splitCount: 4,
          hurdleCount: 0,
          jumpPhases: 0,
          throwPhases: 0,
          throwTargetCharge: 0,
        );
      case '1500m':
        return _buildSpec(
          mode: _RaceMode.pace,
          event: event,
          accent: const Color(0xFFFFC247),
          intro:
              'Longer pacing mode. Four clean surges beat frantic clicking here.',
          actionLabel: 'Surge',
          controlHint:
              'Stay on the split gates and use the energy bar like a metronome.',
          arenaSubtitle: 'Long run, compact playtime, smart split windows.',
          targetDistance: 392,
          baseCruise: 5.6,
          tapBoost: 0.98,
          energyCost: 4.0,
          exhaustedCruise: 1.9,
          drainPerSecond: 1.0,
          splitCount: 6,
          hurdleCount: 0,
          jumpPhases: 0,
          throwPhases: 0,
          throwTargetCharge: 0,
        );
      case '110m Hurdles':
        return _buildSpec(
          mode: _RaceMode.hurdle,
          event: event,
          accent: const Color(0xFFFF5D73),
          intro:
              'Hurdle sprint. Tap the jump window or the runner clips the barrier.',
          actionLabel: 'Jump',
          controlHint: 'The glow matters. Tap just as the hurdle window opens.',
          arenaSubtitle: 'Ten barriers, one rhythm, zero wasted taps.',
          targetDistance: 132,
          baseCruise: 7.6,
          tapBoost: 1.18,
          energyCost: 4.7,
          exhaustedCruise: 2.2,
          drainPerSecond: 1.2,
          splitCount: 0,
          hurdleCount: 10,
          jumpPhases: 0,
          throwPhases: 0,
          throwTargetCharge: 0,
        );
      case '300m Hurdles':
        return _buildSpec(
          mode: _RaceMode.hurdle,
          event: event,
          accent: const Color(0xFF8B5CF6),
          intro:
              'Long hurdle chaos. Keep the cadence and hop every barrier clean.',
          actionLabel: 'Jump',
          controlHint: 'This one rewards timing and punishes panic taps.',
          arenaSubtitle: 'Eight barriers with a brutal endurance finish.',
          targetDistance: 214,
          baseCruise: 6.9,
          tapBoost: 1.08,
          energyCost: 4.9,
          exhaustedCruise: 2.0,
          drainPerSecond: 1.3,
          splitCount: 0,
          hurdleCount: 8,
          jumpPhases: 0,
          throwPhases: 0,
          throwTargetCharge: 0,
        );
      case '3000m Steeplechase':
        return _buildSpec(
          mode: _RaceMode.hurdle,
          event: event,
          accent: const Color(0xFF4CD6D0),
          intro:
              'Steeplechase rhythm. Float the barriers and respect the water pit.',
          actionLabel: 'Clear',
          controlHint:
              'The water jump is real. Keep cadence smooth and conserve energy.',
          arenaSubtitle:
              'Barriers, water pit and a relentless long-race rhythm.',
          targetDistance: 452,
          baseCruise: 5.8,
          tapBoost: 1.05,
          energyCost: 4.4,
          exhaustedCruise: 1.9,
          drainPerSecond: 1.05,
          splitCount: 0,
          hurdleCount: 28,
          jumpPhases: 0,
          throwPhases: 0,
          throwTargetCharge: 0,
        );
      case 'Long Jump':
        return _buildSpec(
          mode: _RaceMode.jump,
          event: event,
          accent: const Color(0xFFFFC247),
          intro:
              'Long jump runway. Build the approach, then hit the board clean.',
          actionLabel: 'Jump',
          controlHint:
              'Tap inside the green takeoff window and ride the flight arc.',
          arenaSubtitle: 'Approach, board, sand and a clean landing.',
          targetDistance: 1,
          baseCruise: 0,
          tapBoost: 0,
          energyCost: 3.6,
          exhaustedCruise: 0,
          drainPerSecond: 0.8,
          splitCount: 0,
          hurdleCount: 0,
          jumpPhases: 1,
          throwPhases: 0,
          throwTargetCharge: 0,
        );
      case 'Triple Jump':
        return _buildSpec(
          mode: _RaceMode.jump,
          event: event,
          accent: const Color(0xFF3FE1FF),
          intro: 'Triple jump. Hop, step and jump in three separate windows.',
          actionLabel: 'Hop',
          controlHint: 'Three clean timings beat one giant panic swing.',
          arenaSubtitle: 'Runway rhythm with three landing beats.',
          targetDistance: 1,
          baseCruise: 0,
          tapBoost: 0,
          energyCost: 4.0,
          exhaustedCruise: 0,
          drainPerSecond: 0.85,
          splitCount: 0,
          hurdleCount: 0,
          jumpPhases: 3,
          throwPhases: 0,
          throwTargetCharge: 0,
        );
      case 'High Jump':
        return _buildSpec(
          mode: _RaceMode.jump,
          event: event,
          accent: const Color(0xFF2ED6FF),
          intro: 'High jump. Curve in, pop up and float over the bar.',
          actionLabel: 'Take off',
          controlHint:
              'The right tap keeps the bar standing and the crowd loud.',
          arenaSubtitle: 'A curved approach with a vertical finish.',
          targetDistance: 1,
          baseCruise: 0,
          tapBoost: 0,
          energyCost: 3.7,
          exhaustedCruise: 0,
          drainPerSecond: 0.8,
          splitCount: 0,
          hurdleCount: 0,
          jumpPhases: 2,
          throwPhases: 0,
          throwTargetCharge: 0,
        );
      case 'Pole Vault':
        return _buildSpec(
          mode: _RaceMode.jump,
          event: event,
          accent: const Color(0xFF28D7B9),
          intro:
              'Pole vault. Plant the pole, load the bend and flip the body over.',
          actionLabel: 'Plant',
          controlHint: 'Two clean taps: plant and clear. Timing is everything.',
          arenaSubtitle: 'Run, plant, bend and vault the bar.',
          targetDistance: 1,
          baseCruise: 0,
          tapBoost: 0,
          energyCost: 4.3,
          exhaustedCruise: 0,
          drainPerSecond: 0.9,
          splitCount: 0,
          hurdleCount: 0,
          jumpPhases: 2,
          throwPhases: 0,
          throwTargetCharge: 0,
        );
      case 'Shot Put':
        return _buildSpec(
          mode: _RaceMode.throwEvent,
          event: event,
          accent: const Color(0xFFFF5D73),
          intro:
              'Shot put. Load the ring and fire inside the green release zone.',
          actionLabel: 'Release',
          controlHint: 'Tap to build power. Release once the band turns green.',
          arenaSubtitle: 'Heavy power, short arc and a loud landing mark.',
          targetDistance: 1,
          baseCruise: 0,
          tapBoost: 0,
          energyCost: 3.2,
          exhaustedCruise: 0,
          drainPerSecond: 0.7,
          splitCount: 0,
          hurdleCount: 0,
          jumpPhases: 0,
          throwPhases: 2,
          throwTargetCharge: 0.82,
        );
      case 'Discus':
        return _buildSpec(
          mode: _RaceMode.throwEvent,
          event: event,
          accent: const Color(0xFF8B5CF6),
          intro: 'Discus spin. Keep the release tidy and let the disc fly.',
          actionLabel: 'Release',
          controlHint: 'Three turns of power before the clean release.',
          arenaSubtitle: 'Spin, sweep and launch into the sector.',
          targetDistance: 1,
          baseCruise: 0,
          tapBoost: 0,
          energyCost: 3.6,
          exhaustedCruise: 0,
          drainPerSecond: 0.8,
          splitCount: 0,
          hurdleCount: 0,
          jumpPhases: 0,
          throwPhases: 3,
          throwTargetCharge: 0.88,
        );
      case 'Hammer Throw':
        return _buildSpec(
          mode: _RaceMode.throwEvent,
          event: event,
          accent: const Color(0xFFFFC247),
          intro:
              'Hammer throw. More spins, more risk, more chaos, more reward.',
          actionLabel: 'Release',
          controlHint: 'Four clean turns, then send it on the green pulse.',
          arenaSubtitle: 'Rotation heavy, accuracy hungry, huge upside.',
          targetDistance: 1,
          baseCruise: 0,
          tapBoost: 0,
          energyCost: 4.0,
          exhaustedCruise: 0,
          drainPerSecond: 0.9,
          splitCount: 0,
          hurdleCount: 0,
          jumpPhases: 0,
          throwPhases: 4,
          throwTargetCharge: 0.95,
        );
      case 'Javelin':
      default:
        return _buildSpec(
          mode: _RaceMode.throwEvent,
          event: event,
          accent: const Color(0xFF2ED6FF),
          intro:
              'Javelin run-up. Keep the spear stable and release into the sector.',
          actionLabel: 'Release',
          controlHint: 'Two taps: plant the block and launch on the green cue.',
          arenaSubtitle: 'Run-up, plant, launch and chase the angle.',
          targetDistance: 1,
          baseCruise: 0,
          tapBoost: 0,
          energyCost: 3.5,
          exhaustedCruise: 0,
          drainPerSecond: 0.75,
          splitCount: 0,
          hurdleCount: 0,
          jumpPhases: 0,
          throwPhases: 2,
          throwTargetCharge: 0.86,
        );
    }
  }

  _EventSpec _buildSpec({
    required _RaceMode mode,
    required String event,
    required Color accent,
    required String intro,
    required String actionLabel,
    required String controlHint,
    required String arenaSubtitle,
    required double targetDistance,
    required double baseCruise,
    required double tapBoost,
    required double energyCost,
    required double exhaustedCruise,
    required double drainPerSecond,
    required int splitCount,
    required int hurdleCount,
    required int jumpPhases,
    required int throwPhases,
    required double throwTargetCharge,
  }) {
    return _EventSpec(
      mode: mode,
      event: event,
      accent: accent,
      intro: intro,
      actionLabel: actionLabel,
      controlHint: controlHint,
      arenaSubtitle: arenaSubtitle,
      targetDistance: targetDistance,
      baseCruise: baseCruise,
      tapBoost: tapBoost,
      energyCost: energyCost,
      exhaustedCruise: exhaustedCruise,
      drainPerSecond: drainPerSecond,
      splitCount: splitCount,
      hurdleCount: hurdleCount,
      jumpPhases: jumpPhases,
      throwPhases: throwPhases,
      throwTargetCharge: throwTargetCharge,
    );
  }

  @override
  Widget build(BuildContext context) {
    final progress = _progress;
    final displayMetric =
        _outcome?.metricValue ?? _athlete.projectedMetric(_selectedEvent);
    final topMetric = _athlete.formatPerformance(_selectedEvent, displayMetric);
    final countdownText = _countdownLabel;

    return PopScope(
      canPop: _finished,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          Navigator.of(context).pop(null);
        }
      },
      child: Scaffold(
        backgroundColor: _rsNavy,
        body: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: <Color>[_rsNavy, Color(0xFF0D1E3A), Color(0xFF09101D)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= 1120;
                return Column(
                  children: <Widget>[
                    _buildHeader(topMetric),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
                        child: wide
                            ? Row(
                                children: <Widget>[
                                  SizedBox(
                                    width: 218,
                                    child: _buildDisciplineRail(),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: _buildArenaPanel(
                                      progress,
                                      countdownText,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  SizedBox(
                                    width: 262,
                                    child: _buildRecordsRail(),
                                  ),
                                ],
                              )
                            : Column(
                                children: <Widget>[
                                  SizedBox(
                                    height: 56,
                                    child: _buildDisciplineRail(
                                      horizontal: true,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Expanded(
                                    child: _buildArenaPanel(
                                      progress,
                                      countdownText,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  SizedBox(
                                    height: 182,
                                    child: _buildRecordsRail(horizontal: true),
                                  ),
                                ],
                              ),
                      ),
                    ),
                    _buildHudRow(),
                    _buildControlBar(countdownText),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(String projectedMetric) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Row(
        children: <Widget>[
          Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
              color: Colors.white.withValues(alpha: 0.06),
            ),
            child: IconButton(
              tooltip: 'Close'.tr(),
              onPressed: () => Navigator.of(context).pop(null),
              icon: const Icon(Icons.close, color: Colors.white),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  widget.plan.meetName,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: 20,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${widget.plan.meetLocation} • $_stadiumName',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontWeight: FontWeight.w600,
                    height: 1.25,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              color: Colors.white.withValues(alpha: 0.08),
              border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                Text(
                  _selectedEvent,
                  style: TextStyle(
                    color: _spec.accent,
                    fontWeight: FontWeight.w900,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  projectedMetric,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: 18,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDisciplineRail({bool horizontal = false}) {
    final best = _athlete.bestMetricByEvent();
    final railPadding = horizontal
        ? const EdgeInsets.fromLTRB(0, 0, 0, 0)
        : const EdgeInsets.fromLTRB(0, 0, 0, 0);

    final content = horizontal
        ? ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: railPadding,
            itemCount: GameModeAthlete.supportedEvents.length,
            separatorBuilder: (context, index) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final event = GameModeAthlete.supportedEvents[index];
              final selected = event == _selectedEvent;
              return _disciplineButton(
                event,
                selected,
                best[event],
                compact: true,
              );
            },
          )
        : ListView.separated(
            padding: railPadding,
            itemCount: GameModeAthlete.supportedEvents.length,
            separatorBuilder: (context, index) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final event = GameModeAthlete.supportedEvents[index];
              final selected = event == _selectedEvent;
              return _disciplineButton(event, selected, best[event]);
            },
          );

    if (horizontal) {
      return SizedBox(height: 54, child: content);
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        color: Colors.white.withValues(alpha: 0.04),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.28),
            blurRadius: 26,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.terrain, color: _spec.accent, size: 18),
              const SizedBox(width: 8),
              Text(
                'Disciplines'.tr(),
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: 15,
                ),
              ),
              const Spacer(),
              Text(
                _startStage == _RaceStartStage.running
                    ? 'Running'
                    : _startStage == _RaceStartStage.traveling
                    ? 'Travel'
                    : _selectedEventLimitReached
                    ? 'Limit'
                    : 'Ready',
                style: TextStyle(
                  color: _spec.accent,
                  fontWeight: FontWeight.w800,
                  fontSize: 11,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Expanded(child: content),
        ],
      ),
    );
  }

  Widget _disciplineButton(
    String event,
    bool selected,
    double? bestMetric, {
    bool compact = false,
  }) {
    final performance = bestMetric == null
        ? 'PB --'
        : _athlete.formatPerformance(event, bestMetric);

    return InkWell(
      onTap: _isPreStart || _running ? null : () => _selectEvent(event),
      borderRadius: BorderRadius.circular(20),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 12 : 14,
          vertical: compact ? 6 : 13,
        ),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: LinearGradient(
            colors: <Color>[
              selected
                  ? _spec.accent.withValues(alpha: 0.26)
                  : Colors.white.withValues(alpha: 0.05),
              selected
                  ? _spec.accent.withValues(alpha: 0.12)
                  : Colors.white.withValues(alpha: 0.02),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          border: Border.all(
            color: selected
                ? _spec.accent.withValues(alpha: 0.45)
                : Colors.white.withValues(alpha: 0.08),
          ),
        ),
        child: compact
            ? Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    event,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: selected ? Colors.white : Colors.white70,
                      fontWeight: FontWeight.w900,
                      fontSize: 11,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    performance,
                    style: TextStyle(
                      color: selected ? _spec.accent : Colors.white54,
                      fontWeight: FontWeight.w800,
                      fontSize: 10,
                    ),
                  ),
                ],
              )
            : Row(
                children: <Widget>[
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: selected ? _spec.accent : Colors.white24,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          event,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: selected ? Colors.white : Colors.white70,
                            fontWeight: FontWeight.w900,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          performance,
                          style: TextStyle(
                            color: selected ? _spec.accent : Colors.white54,
                            fontWeight: FontWeight.w700,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildRecordsRail({bool horizontal = false}) {
    final best = _athlete.bestMetricByEvent();
    final entries = GameModeAthlete.supportedEvents.map((event) {
      final metric = best[event];
      return _recordEntry(
        event,
        metric == null ? '--' : _athlete.formatPerformance(event, metric),
        event == _selectedEvent,
      );
    }).toList();

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        color: Colors.white.withValues(alpha: 0.04),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.28),
            blurRadius: 26,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.verified, color: _spec.accent, size: 18),
              const SizedBox(width: 8),
              Text(
                'Rekordy'.tr(),
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: 15,
                ),
              ),
              const Spacer(),
              Text(
                _selectedEvent,
                style: TextStyle(
                  color: _spec.accent,
                  fontWeight: FontWeight.w800,
                  fontSize: 11,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Expanded(
            child: horizontal
                ? ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: entries.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(width: 8),
                    itemBuilder: (context, index) =>
                        SizedBox(width: 150, child: entries[index]),
                  )
                : ListView.separated(
                    itemCount: entries.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(height: 8),
                    itemBuilder: (context, index) => entries[index],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _recordEntry(String event, String value, bool selected) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        color: selected
            ? _spec.accent.withValues(alpha: 0.16)
            : Colors.white.withValues(alpha: 0.04),
        border: Border.all(
          color: selected
              ? _spec.accent.withValues(alpha: 0.42)
              : Colors.white.withValues(alpha: 0.07),
        ),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  event,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  selected ? 'Current focus' : 'Personal best',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.56),
                    fontWeight: FontWeight.w700,
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Text(
            value,
            style: TextStyle(
              color: selected ? _spec.accent : Colors.white70,
              fontWeight: FontWeight.w900,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEventStrip() {
    return SizedBox(
      height: 48,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        scrollDirection: Axis.horizontal,
        itemBuilder: (context, index) {
          final event = GameModeAthlete.supportedEvents[index];
          final selected = event == _selectedEvent;
          return ChoiceChip(
            label: Text(event),
            selected: selected,
            onSelected: _isPreStart || _running
                ? null
                : (_) => _selectEvent(event),
            labelStyle: TextStyle(
              color: selected ? _rsNavy : Colors.white,
              fontWeight: FontWeight.w800,
              fontSize: 12,
            ),
            selectedColor: _spec.accent,
            backgroundColor: Colors.white.withValues(alpha: 0.08),
            side: BorderSide(
              color: selected
                  ? _spec.accent
                  : Colors.white.withValues(alpha: 0.08),
            ),
          );
        },
        separatorBuilder: (context, index) => const SizedBox(width: 8),
        itemCount: GameModeAthlete.supportedEvents.length,
      ),
    );
  }

  Widget _buildArenaPanel(double progress, String countdownText) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30),
        gradient: LinearGradient(
          colors: <Color>[
            _spec.mode == _RaceMode.throwEvent
                ? _rsSlate
                : const Color(0xFF07192F),
            _spec.accent.withValues(alpha: 0.12),
            _spec.mode == _RaceMode.throwEvent
                ? _rsSlate
                : const Color(0xFF0B1730),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: _spec.accent.withValues(alpha: 0.18),
            blurRadius: 24,
            offset: const Offset(0, 16),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(30),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onScaleUpdate: _canOrbitCamera
              ? (details) {
                  if (details.scale != 1.0) {
                    _updateCameraZoom(details.scale);
                  } else {
                    _updateCameraOrbit(details.focalPointDelta);
                  }
                }
              : null,
          onTapDown: (details) {
            if (_running) {
              final box =
                  _arenaKey.currentContext?.findRenderObject() as RenderBox?;
              final width =
                  box?.size.width ?? MediaQuery.of(context).size.width;
              final isLeft = details.localPosition.dx < (width * 0.5);
              _onStrideAction(isLeft: isLeft);
            }
          },
          onTap: () {
            if (!_running) {
              _onPrimaryAction();
            }
          },
          child: Stack(
            key: _arenaKey,
            children: <Widget>[
              Positioned.fill(
                child: Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    if (_supportsNativeStadiumModel)
                      _buildStadiumModelBackdrop(),
                    CustomPaint(
                      painter: _GameArenaPainter(
                        spec: _spec,
                        progress: progress,
                        energy: _energy,
                        speed: _trackSpeed,
                        elapsed: _elapsed,
                        trackTempo: _trackTempo,
                        phaseProgress: _phaseProgress,
                        flightProgress: _flightProgress,
                        throwCharge: _throwCharge,
                        throwSpin: _throwSpin,
                        runnerLift: _runnerLift,
                        releaseGlow: _releaseGlow,
                        markers: _markers,
                        nextMarkerIndex: _nextMarkerIndex,
                        particles: _particles,
                        arenaPulse: _arenaPulse,
                        phaseIndex: _phaseIndex,
                        phaseSuccesses: _phaseSuccesses,
                        phaseFails: _phaseFails,
                        hurdleClears: _hurdleClears,
                        hurdleHits: _hurdleHits,
                        cameraYaw: _cameraYaw,
                        cameraPitch: _cameraPitch,
                        cameraDistance: _cameraDistance,
                        travelProgress: _travelProgress,
                        followRunner: _running,
                        event: _selectedEvent,
                        startStage: _startStage,
                        runnerColor: _runnerKitColor,
                        runnerGender: _athlete.runnerGender,
                        finishCarry: _finishCarry,
                        finished: _finished,
                      ),
                    ),
                  ],
                ),
              ),
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _AmbientArenaOverlayPainter(
                      event: _selectedEvent,
                      mode: _spec.mode,
                      accent: _spec.accent,
                      pulse: _arenaPulse,
                    ),
                  ),
                ),
              ),
              Positioned(left: 16, top: 16, child: _buildCueChip()),
              Positioned(
                right: 16,
                top: 16,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    _buildPill('Lane 4', _spec.accent, Icons.lens),
                    if (_windMps != 0.0) ...[
                      const SizedBox(height: 6),
                      _buildPill(
                        '${_windMps > 0 ? '+' : ''}${_windMps.toStringAsFixed(1)} m/s',
                        const Color(0xFF38BDF8),
                        Icons.air,
                      ),
                    ],
                    if (_equippedIds.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      _buildPill(
                        _loadout.activeSets.isNotEmpty
                            ? 'Set ${_loadout.activeSets.first.name}'
                            : 'Kit ${_equippedIds.length}',
                        const Color(0xFFFFD122),
                        Icons.checkroom,
                      ),
                    ],
                    if (_running && _isTrackMode) ...[
                      const SizedBox(height: 6),
                      _buildPill(
                        '${_bloodLactateMmol.toStringAsFixed(1)} mmol',
                        _bloodLactateMmol >= 11.0
                            ? const Color(0xFFFB923C)
                            : const Color(0xFF2ED6FF),
                        Icons.water_drop_outlined,
                      ),
                    ],
                    if (_running && _halfwaySplitSeconds != null) ...[
                      const SizedBox(height: 6),
                      _buildPill(
                        '50% ${_halfwaySplitSeconds!.toStringAsFixed(2)}s',
                        const Color(0xFFA7F3D0),
                        Icons.timer_outlined,
                      ),
                    ],
                    if (_running && _progress > 0.15) ...[
                      const SizedBox(height: 6),
                      _buildPill(
                        'Gap ${_liveRivalGapSeconds >= 0 ? '+' : ''}${_liveRivalGapSeconds.toStringAsFixed(2)}s',
                        _liveRivalGapSeconds <= 0
                            ? const Color(0xFF6EE7B7)
                            : const Color(0xFFFDE047),
                        Icons.compare_arrows_rounded,
                      ),
                    ],
                    if (widget.plan.atmosphereKey.toLowerCase() == 'rain') ...[
                      const SizedBox(height: 6),
                      _buildPill(
                        'WET TRACK',
                        const Color(0xFF38BDF8),
                        Icons.umbrella_rounded,
                      ),
                    ],
                  ],
                ),
              ),
              Positioned.fill(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 260),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: (child, animation) {
                    return FadeTransition(
                      opacity: animation,
                      child: ScaleTransition(
                        scale: Tween<double>(
                          begin: 0.96,
                          end: 1.0,
                        ).animate(animation),
                        child: child,
                      ),
                    );
                  },
                  child: _startStage == _RaceStartStage.traveling
                      ? _buildArenaOverlay(
                          key: const ValueKey<String>('traveling'),
                          child: Container(
                            alignment: Alignment.center,
                            color: Colors.black.withValues(alpha: 0.26),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 24,
                                vertical: 20,
                              ),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(24),
                                color: Colors.black.withValues(alpha: 0.22),
                                border: Border.all(
                                  color: _spec.accent.withValues(alpha: 0.18),
                                ),
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  SizedBox(
                                    width: 54,
                                    height: 54,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 4,
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                        _spec.accent,
                                      ),
                                      value: _travelProgress.clamp(0.0, 1.0),
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  Text(
                                    'Traveling to start'.tr(),
                                    style: TextStyle(
                                      color: _spec.accent,
                                      fontSize: 24,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    _selectedEvent,
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        )
                      : !_running && !_finished
                      ? _buildArenaOverlay(
                          key: const ValueKey<String>('start'),
                          child: Container(
                            alignment: Alignment.center,
                            color: Colors.black.withValues(alpha: 0.10),
                            child: _buildStartCard(),
                          ),
                        )
                      : _finished && _outcome != null
                      ? _buildArenaOverlay(
                          key: ValueKey<String>(
                            'result-${_outcome!.placement}-${_outcome!.result.performance}',
                          ),
                          child: Container(
                            color: Colors.black.withValues(alpha: 0.42),
                            alignment: Alignment.center,
                            child: _buildResultCard(),
                          ),
                        )
                      : const SizedBox.shrink(key: ValueKey<String>('empty')),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  bool get _supportsNativeStadiumModel {
    if (kIsWeb) {
      return true;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
      case TargetPlatform.iOS:
        return false;
      case TargetPlatform.fuchsia:
      case TargetPlatform.linux:
      case TargetPlatform.macOS:
      case TargetPlatform.windows:
        return false;
    }
  }

  Widget _buildStadiumModelBackdrop() {
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        const ColoredBox(color: Color(0xFF08111F)),
        IgnorePointer(
          child: ModelViewer(
            src: _stadiumGltfAsset,
            alt: _stadiumName,
            ar: false,
            autoRotate: true,
            autoRotateDelay: 1200,
            cameraControls: false,
            backgroundColor: Colors.transparent,
            skyboxImage: _stadiumHdr,
            environmentImage: _stadiumHdr,
            shadowIntensity: 1.0,
            shadowSoftness: 0.58,
            exposure: 1.28,
            cameraOrbit: '22deg 66deg 148%',
            cameraTarget: '0m 8m 0m',
            fieldOfView: '23deg',
            maxCameraOrbit: '62deg 82deg 190%',
            minCameraOrbit: '-62deg 36deg 110%',
            rotationPerSecond: '6deg',
            reveal: Reveal.auto,
            loading: Loading.auto,
          ),
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: <Color>[
                Color(0x66030A14),
                Color(0x14030A14),
                Color(0xB2030A14),
              ],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildModelLoadingState() {
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.34),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _spec.accent.withValues(alpha: 0.18)),
        ),
        child: Text(
          'Loading {stadium}'.trWith({'stadium': _stadiumName}),
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.88),
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  Widget _buildArenaOverlay({required Key key, required Widget child}) {
    return ClipRect(
      key: key,
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 2.5, sigmaY: 2.5),
        child: child,
      ),
    );
  }

  Widget _buildCueChip() {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      child: Container(
        key: ValueKey<String>(_commentary),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          color: Colors.black.withValues(alpha: 0.28),
          border: Border.all(color: _spec.accent.withValues(alpha: 0.22)),
        ),
        child: Text(
          _commentary,
          style: TextStyle(
            color: _spec.accent,
            fontWeight: FontWeight.w800,
            fontSize: 12,
          ),
        ),
      ),
    );
  }

  Widget _buildPill(String label, Color color, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        color: Colors.black.withValues(alpha: 0.24),
        border: Border.all(color: color.withValues(alpha: 0.20)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w800,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStartCard() {
    final title = switch (_startStage) {
      _RaceStartStage.traveling => 'Traveling to start',
      _RaceStartStage.ready => 'Ready',
      _RaceStartStage.set => 'Set',
      _RaceStartStage.go => 'Go',
      _RaceStartStage.running => 'Race in progress',
      _RaceStartStage.idle => 'Select discipline',
    };
    final helper = switch (_startStage) {
      _RaceStartStage.traveling =>
        'The camera is moving to the selected sector.',
      _RaceStartStage.ready => 'Press Ready to crouch into the blocks.',
      _RaceStartStage.set => 'Press Set to rise into the start position.',
      _RaceStartStage.go => 'Press Go and then start tapping for speed.',
      _RaceStartStage.running =>
        'The race is on. Keep the rhythm and finish strong.',
      _RaceStartStage.idle =>
        'Pick a discipline first, then enter the stadium.',
    };
    final buttonLabel = switch (_startStage) {
      _RaceStartStage.traveling => 'Traveling...',
      _RaceStartStage.ready => 'Ready',
      _RaceStartStage.set => 'Set',
      _RaceStartStage.go => 'Go',
      _RaceStartStage.running => 'Running',
      _RaceStartStage.idle => 'Start race',
    };

    return Container(
      width: math.min(MediaQuery.of(context).size.width * 0.78, 420),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        color: Colors.black.withValues(alpha: 0.46),
        border: Border.all(color: _spec.accent.withValues(alpha: 0.18)),
      ),
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0.96, end: 1.0),
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
        builder: (context, scale, child) {
          return Transform.scale(scale: scale, child: child);
        },
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              title,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w900,
                fontSize: 24,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _selectedEvent,
              style: TextStyle(
                color: _spec.accent.withValues(alpha: 0.95),
                fontWeight: FontWeight.w800,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              helper,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white70,
                fontWeight: FontWeight.w600,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              _spec.controlHint,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white60,
                height: 1.35,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              _athlete.isPro
                  ? 'Dnes: ${_selectedEventCount} / ∞ (PRO)'.tr()
                  : 'Today: ${_selectedEventCount.clamp(0, GameModeAthlete.dailyMeetSimulationLimit)}/${GameModeAthlete.dailyMeetSimulationLimit}'
                        .tr(),
              textAlign: TextAlign.center,
              style: TextStyle(
                color: _athlete.isPro
                    ? const Color(0xFFFFD700)
                    : Colors.white70,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 8),
            if (_selectedEventLimitReached) ...[
              _buildLimitReachedButtonsPanel(),
            ] else ...[
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _startStage == _RaceStartStage.idle
                      ? _launchRace
                      : _startStage == _RaceStartStage.ready
                      ? _confirmReady
                      : _startStage == _RaceStartStage.set
                      ? _confirmSet
                      : _startStage == _RaceStartStage.go
                      ? _confirmGo
                      : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _spec.accent,
                    foregroundColor: _rsNavy,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  child: Text(
                    buttonLabel,
                    style: const TextStyle(fontWeight: FontWeight.w900),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildResultCard() {
    final outcome = _outcome!;
    final metricText = outcome.result.performance;
    final placementText = '#${outcome.placement}';

    return Container(
      width: math.min(MediaQuery.of(context).size.width * 0.88, 470),
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: LinearGradient(
          colors: <Color>[
            _spec.accent.withValues(alpha: 0.96),
            _spec.accent.withValues(alpha: 0.72),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: _spec.accent.withValues(alpha: 0.24),
            blurRadius: 30,
            offset: const Offset(0, 18),
          ),
        ],
      ),
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0.96, end: 1.0),
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
        builder: (context, scale, child) {
          return Transform.scale(scale: scale, child: child);
        },
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.16),
                border: Border.all(color: Colors.white.withValues(alpha: 0.24)),
              ),
              child: Icon(
                outcome.placement <= 3 ? Icons.emoji_events : Icons.flag,
                color: Colors.white,
                size: 40,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              _selectedEvent,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w900,
                fontSize: 28,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '${widget.plan.meetName} • $placementText',
              style: const TextStyle(
                color: Colors.white70,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              metricText,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w900,
                fontSize: 32,
              ),
            ),
            if (outcome.isPersonalBest) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: _rsGold,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Text(
                  'NEW PB!',
                  style: TextStyle(
                    color: _rsNavy,
                    fontWeight: FontWeight.w900,
                    fontSize: 11,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 10),
            Text(
              outcome.result.summary,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70, height: 1.4),
            ),
            const SizedBox(height: 16),
            _buildResultStats(outcome),
            const SizedBox(height: 18),
            Row(
              children: <Widget>[
                Expanded(
                  child: OutlinedButton(
                    onPressed: _retryRace,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: BorderSide(
                        color: Colors.white.withValues(alpha: 0.22),
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: Text(
                      'Retry'.tr(),
                      style: TextStyle(fontWeight: FontWeight.w900),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: _acceptResult,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: _rsNavy,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: Text(
                      'Accept Result'.tr(),
                      style: TextStyle(fontWeight: FontWeight.w900),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResultStats(RaceSimulationOutcome outcome) {
    final labels = <Widget>[
      _resultStat('Prestige', '+${outcome.prestigeDelta}'),
      _resultStat('Fans', '+${outcome.fansDelta}'),
      _resultStat('Energy', '${outcome.energyDelta}'),
      _resultStat(
        'Reaction',
        '${outcome.reactionTimeSeconds.toStringAsFixed(3)}s',
      ),
      if (outcome.windMps != 0.0)
        _resultStat(
          'Wind',
          '${outcome.windMps > 0 ? '+' : ''}${outcome.windMps.toStringAsFixed(1)}',
        ),
      _resultStat(
        'Lactate',
        '${outcome.peakLactateMmol.toStringAsFixed(1)} mmol',
      ),
      if (outcome.peakSpeedMps > 0)
        _resultStat('Peak', '${outcome.peakSpeedMps.toStringAsFixed(1)} m/s'),
      if (outcome.halfwaySplitSeconds != null)
        _resultStat(
          '50% Split',
          '${outcome.halfwaySplitSeconds!.toStringAsFixed(2)}s',
        ),
      if (outcome.rivalGapSeconds != null)
        _resultStat(
          'Gap',
          '${outcome.rivalGapSeconds! >= 0 ? '+' : ''}${outcome.rivalGapSeconds!.toStringAsFixed(2)}s',
        ),
      if (outcome.finishSpeedMps != null)
        _resultStat(
          'Finish',
          '${outcome.finishSpeedMps!.toStringAsFixed(1)} m/s',
        ),
      if (outcome.peakCadenceSpm != null)
        _resultStat('Cadence', '${outcome.peakCadenceSpm!.round()} spm'),
      if (outcome.maxStrideLengthMeters != null)
        _resultStat(
          'Stride',
          '${outcome.maxStrideLengthMeters!.toStringAsFixed(2)} m',
        ),
      _resultStat('Taps', '$_taps'),
      _resultStat('Combo', '${_bestCombo}x'),
    ];

    return Wrap(spacing: 10, runSpacing: 10, children: labels);
  }

  Widget _resultStat(String label, String value) {
    return Container(
      width: 94,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: Colors.white.withValues(alpha: 0.14),
      ),
      child: Column(
        children: <Widget>[
          Text(
            label,
            style: const TextStyle(
              color: Colors.white70,
              fontWeight: FontWeight.w700,
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w900,
              fontSize: 15,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHudRow() {
    final markerLabel = _spec.mode == _RaceMode.jump
        ? 'Phase ${math.min(_phaseIndex + 1, _spec.jumpPhases)}/${_spec.jumpPhases}'
        : _spec.mode == _RaceMode.throwEvent
        ? 'Spin ${math.min(_phaseIndex, _spec.throwPhases)}/${_spec.throwPhases}'
        : _spec.mode == _RaceMode.pace
        ? 'Split ${math.min(_nextMarkerIndex + 1, _markers.length)}/${_markers.length}'
        : _spec.mode == _RaceMode.hurdle
        ? 'Hurdle ${math.min(_nextMarkerIndex + 1, _markers.length)}/${_markers.length}'
        : 'Drive';

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
      child: Row(
        children: <Widget>[
          Expanded(child: _hudTile('Time', _formatClock(_elapsed), _rsCyan)),
          const SizedBox(width: 10),
          Expanded(
            child: _hudTile('Energy', '${_energy.round()}', _energyColor),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _hudTile(
              'Speed',
              '${_trackSpeed.toStringAsFixed(1)}',
              _rsMint,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(child: _hudTile('Cue', markerLabel, _spec.accent)),
        ],
      ),
    );
  }

  Widget _hudTile(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        color: Colors.white.withValues(alpha: 0.07),
        border: Border.all(color: color.withValues(alpha: 0.16)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: TextStyle(
              color: color.withValues(alpha: 0.9),
              fontWeight: FontWeight.w800,
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w900,
              fontSize: 15,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildControlBar(String countdownText) {
    if (_running) {
      final nextIsLeft = !_lastFootWasLeft;
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        child: Column(
          children: <Widget>[
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                color: Colors.black.withValues(alpha: 0.35),
                border: Border.all(color: _spec.accent.withValues(alpha: 0.25)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.speed_rounded, size: 14, color: _spec.accent),
                  const SizedBox(width: 6),
                  Text(
                    _combo > 1 ? 'COMBO x$_combo' : 'RHYTHM STRIDE',
                    style: TextStyle(
                      color: _combo > 3
                          ? const Color(0xFFFFD700)
                          : _spec.accent,
                      fontWeight: FontWeight.w900,
                      fontSize: 11,
                      letterSpacing: 0.5,
                    ),
                  ),
                  if (_spec.mode == _RaceMode.jump) ...[
                    const SizedBox(width: 8),
                    Container(
                      width: 4,
                      height: 4,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white38,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'PHASE ${_phaseIndex + 1}/${_spec.jumpPhases}',
                      style: const TextStyle(
                        color: Color(0xFF2ED6FF),
                        fontWeight: FontWeight.w800,
                        fontSize: 11,
                      ),
                    ),
                  ] else if (_spec.mode == _RaceMode.throwEvent) ...[
                    const SizedBox(width: 8),
                    Container(
                      width: 4,
                      height: 4,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white38,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'LOAD ${(_throwCharge * 100).toInt()}%',
                      style: const TextStyle(
                        color: Color(0xFF2ED6FF),
                        fontWeight: FontWeight.w800,
                        fontSize: 11,
                      ),
                    ),
                  ] else if (_alternatingStreak > 1) ...[
                    const SizedBox(width: 8),
                    Container(
                      width: 4,
                      height: 4,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white38,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'CADENCE x$_alternatingStreak',
                      style: const TextStyle(
                        color: Color(0xFF2ED6FF),
                        fontWeight: FontWeight.w800,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (_spec.mode == _RaceMode.jump) ...[
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _flightProgress > 0 ? null : _onPrimaryAction,
                  icon: Icon(
                    _flightProgress > 0
                        ? Icons.flight_takeoff
                        : Icons.arrow_upward_rounded,
                    color: _flightProgress > 0 ? Colors.white38 : _rsNavy,
                  ),
                  label: Text(
                    _flightProgress > 0
                        ? 'IN THE AIR...'.tr()
                        : (_phaseProgress >= _jumpWindow.start &&
                                  _phaseProgress <= _jumpWindow.end
                              ? '${_spec.actionLabel.toUpperCase()} NOW!'.tr()
                              : _spec.actionLabel.toUpperCase().tr()),
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      color: _flightProgress > 0 ? Colors.white38 : _rsNavy,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _flightProgress > 0
                        ? const Color(0xFF162942)
                        : (_phaseProgress >= _jumpWindow.start &&
                                  _phaseProgress <= _jumpWindow.end
                              ? _rsMint
                              : _spec.accent),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                ),
              ),
            ] else if (_spec.mode == _RaceMode.throwEvent) ...[
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _flightProgress > 0 ? null : _onPrimaryAction,
                  icon: Icon(
                    _flightProgress > 0
                        ? Icons.sports
                        : Icons.rotate_right_rounded,
                    color: _flightProgress > 0 ? Colors.white38 : _rsNavy,
                  ),
                  label: Text(
                    _flightProgress > 0
                        ? 'IMPLEMENT IN FLIGHT'.tr()
                        : (_throwCharge >= _throwWindow.start
                              ? 'RELEASE NOW!'.tr()
                              : (_phaseIndex < _spec.throwPhases
                                    ? 'LOAD POWER (${_phaseIndex + 1}/${_spec.throwPhases})'
                                          .tr()
                                    : 'RELEASE'.tr())),
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      color: _flightProgress > 0 ? Colors.white38 : _rsNavy,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _flightProgress > 0
                        ? const Color(0xFF162942)
                        : (_throwCharge >= _throwWindow.start
                              ? _rsMint
                              : _spec.accent),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                ),
              ),
            ] else ...[
              Row(
                children: <Widget>[
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () => _onStrideAction(isLeft: true),
                      icon: Icon(
                        Icons.directions_walk,
                        color: nextIsLeft ? _rsNavy : Colors.white70,
                      ),
                      label: Text(
                        'L  LEFT'.tr(),
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          color: nextIsLeft ? _rsNavy : Colors.white,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: nextIsLeft
                            ? _spec.accent
                            : const Color(0xFF162942),
                        foregroundColor: nextIsLeft ? _rsNavy : Colors.white,
                        elevation: nextIsLeft ? 4 : 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                          side: BorderSide(
                            color: nextIsLeft
                                ? _spec.accent
                                : Colors.white.withValues(alpha: 0.12),
                            width: nextIsLeft ? 2 : 1,
                          ),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () => _onStrideAction(isLeft: false),
                      icon: Icon(
                        Icons.directions_run,
                        color: !nextIsLeft ? _rsNavy : Colors.white70,
                      ),
                      label: Text(
                        'RIGHT  R'.tr(),
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          color: !nextIsLeft ? _rsNavy : Colors.white,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: !nextIsLeft
                            ? _spec.accent
                            : const Color(0xFF162942),
                        foregroundColor: !nextIsLeft ? _rsNavy : Colors.white,
                        elevation: !nextIsLeft ? 4 : 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                          side: BorderSide(
                            color: !nextIsLeft
                                ? _spec.accent
                                : Colors.white.withValues(alpha: 0.12),
                            width: !nextIsLeft ? 2 : 1,
                          ),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 6),
            Text(
              _spec.controlHint,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white54,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );
    }

    final label = _finished
        ? 'Race complete'
        : _selectedEventLimitReached
        ? 'Choose another event'
        : _startStage == _RaceStartStage.traveling
        ? countdownText.isEmpty
              ? 'Traveling'
              : countdownText
        : _startStage == _RaceStartStage.ready
        ? 'Ready'
        : _startStage == _RaceStartStage.set
        ? 'Set'
        : _startStage == _RaceStartStage.go
        ? 'Go'
        : !_running
        ? 'Start race'
        : _spec.actionLabel;

    final subLabel = _finished
        ? 'Replay or accept the result to update Game Mode.'
        : _selectedEventLimitReached
        ? 'Daily meet limit reached for this discipline.'
        : _startStage == _RaceStartStage.traveling
        ? 'The camera is moving to the selected sector.'
        : _startStage == _RaceStartStage.ready
        ? 'Press Ready or tap the arena to crouch into the blocks.'
        : _startStage == _RaceStartStage.set
        ? 'Press Set for the upright start position.'
        : _startStage == _RaceStartStage.go
        ? 'Press Go, then start clicking for speed.'
        : _spec.controlHint;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _finished
                      ? _acceptResult
                      : _selectedEventLimitReached
                      ? null
                      : _startStage == _RaceStartStage.idle
                      ? _launchRace
                      : _startStage == _RaceStartStage.traveling
                      ? null
                      : _running
                      ? _onPrimaryAction
                      : _onPrimaryAction,
                  icon: Icon(
                    _finished
                        ? Icons.check_circle
                        : _startStage == _RaceStartStage.traveling
                        ? Icons.timelapse
                        : _startStage == _RaceStartStage.ready
                        ? Icons.how_to_reg
                        : _startStage == _RaceStartStage.set
                        ? Icons.accessibility_new
                        : _startStage == _RaceStartStage.go
                        ? Icons.rocket_launch
                        : _running
                        ? Icons.bolt
                        : Icons.play_arrow,
                  ),
                  label: Text(label),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _spec.accent,
                    foregroundColor: _rsNavy,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _finished
                      ? _retryRace
                      : (_selectedEventLimitReached
                            ? null
                            : (_running || _isPreStart
                                  ? _onPrimaryAction
                                  : _launchRace)),
                  icon: Icon(
                    _finished ? Icons.refresh : Icons.touch_app,
                    color: Colors.white,
                  ),
                  label: Text(
                    _finished ? 'Retry' : 'Tap Arena',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(
                      color: Colors.white.withValues(alpha: 0.18),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            subLabel,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white70,
              height: 1.3,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  String _formatClock(double elapsedSeconds) {
    final totalMs = (elapsedSeconds * 1000).round();
    final minutes = totalMs ~/ 60000;
    final seconds = (totalMs % 60000) ~/ 1000;
    final hundredths = (totalMs % 1000) ~/ 10;
    final minutePart = minutes.toString().padLeft(2, '0');
    final secondPart = seconds.toString().padLeft(2, '0');
    final hundredthPart = hundredths.toString().padLeft(2, '0');
    return '$minutePart:$secondPart.$hundredthPart';
  }

  Color get _energyColor {
    if (_energy <= 10) {
      return _rsRed;
    }
    if (_energy <= 35) {
      return _rsGold;
    }
    return _rsMint;
  }
}

class _GameArenaPainter extends CustomPainter {
  final _EventSpec spec;
  final double progress;
  final double energy;
  final double speed;
  final double elapsed;
  final double trackTempo;
  final double phaseProgress;
  final double flightProgress;
  final double throwCharge;
  final double throwSpin;
  final double runnerLift;
  final double releaseGlow;
  final List<double> markers;
  final int nextMarkerIndex;
  final List<_BurstParticle> particles;
  final double arenaPulse;
  final int phaseIndex;
  final int phaseSuccesses;
  final int phaseFails;
  final int hurdleClears;
  final int hurdleHits;
  final double cameraYaw;
  final double cameraPitch;
  final double cameraDistance;
  final double travelProgress;
  final bool followRunner;
  final String event;
  final _RaceStartStage startStage;
  final Color runnerColor;
  final String runnerGender;
  final double finishCarry;
  final bool finished;

  _GameArenaPainter({
    required this.spec,
    required this.progress,
    required this.energy,
    required this.speed,
    required this.elapsed,
    required this.trackTempo,
    required this.phaseProgress,
    required this.flightProgress,
    required this.throwCharge,
    required this.throwSpin,
    required this.runnerLift,
    required this.releaseGlow,
    required this.markers,
    required this.nextMarkerIndex,
    required this.particles,
    required this.arenaPulse,
    required this.phaseIndex,
    required this.phaseSuccesses,
    required this.phaseFails,
    required this.hurdleClears,
    required this.hurdleHits,
    required this.cameraYaw,
    required this.cameraPitch,
    required this.cameraDistance,
    required this.travelProgress,
    required this.followRunner,
    required this.event,
    required this.startStage,
    required this.runnerColor,
    required this.runnerGender,
    required this.finishCarry,
    required this.finished,
  });

  @override
  void paint(Canvas canvas, Size size) {
    _paintArena3D(canvas, size);
    _paintParticles(canvas);
  }

  void _paintArena3D(Canvas canvas, Size size) {
    final camera = _buildCamera(size);

    final skyRect = Offset.zero & size;
    final sky = const LinearGradient(
      colors: <Color>[Color(0xFF07111E), Color(0xFF0A1A33), Color(0xFF050C18)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ).createShader(skyRect);
    canvas.drawRect(skyRect, Paint()..shader = sky);

    final glow = Paint()
      ..shader =
          RadialGradient(
            colors: <Color>[
              spec.accent.withValues(alpha: 0.18),
              spec.accent.withValues(alpha: 0.03),
              Colors.transparent,
            ],
            stops: const <double>[0.0, 0.42, 1.0],
          ).createShader(
            Rect.fromCircle(
              center: Offset(size.width * 0.72, size.height * 0.18),
              radius: size.shortestSide * 0.58,
            ),
          );
    canvas.drawCircle(
      Offset(size.width * 0.72, size.height * 0.18),
      size.shortestSide * 0.55,
      glow,
    );

    final scene = _buildBirdNestScene(camera);
    _drawSceneFaces(canvas, scene.faces, camera, size);
    _drawSceneLines(canvas, scene.lines, camera, size);
    _drawSceneDots(canvas, scene.dots, camera, size);

    _drawProjectedMarkers(canvas, camera, size);
    _drawProjectedRunner(canvas, camera, size);
    if (spec.mode == _RaceMode.hurdle) {
      _drawProjectedHurdles(canvas, camera, size);
    } else if (spec.mode == _RaceMode.jump) {
      _drawProjectedJumpSetup(canvas, camera, size);
    } else if (spec.mode == _RaceMode.throwEvent) {
      _drawProjectedThrowSetup(canvas, camera, size);
    }

    final atmosphere = Rect.fromLTWH(
      0,
      size.height * 0.30,
      size.width,
      size.height * 0.70,
    );
    canvas.drawRect(
      atmosphere,
      Paint()
        ..shader = LinearGradient(
          colors: <Color>[
            Colors.transparent,
            Colors.black.withValues(alpha: 0.10),
            Colors.black.withValues(alpha: 0.28),
          ],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(atmosphere),
    );

    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = RadialGradient(
          colors: <Color>[
            Colors.transparent,
            Colors.black.withValues(alpha: 0.18),
            Colors.black.withValues(alpha: 0.42),
          ],
          stops: const <double>[0.55, 0.82, 1.0],
        ).createShader(Offset.zero & size),
    );

    _drawSceneOverlayText(canvas, size, camera);
  }

  _Camera3D _buildCamera(Size size) {
    final target = _cameraTarget();
    final yaw = (cameraYaw * math.pi) / 180.0;
    final pitch = (cameraPitch * math.pi) / 180.0;
    final horizontal = cameraDistance * math.cos(pitch);
    final position = _Vec3(
      target.x - (math.sin(yaw) * horizontal),
      target.y + (math.sin(pitch) * cameraDistance),
      target.z - (math.cos(yaw) * horizontal),
    );
    return _Camera3D(
      position: position,
      target: target,
      up: const _Vec3(0, 1, 0),
      focalLength: size.shortestSide * 1.32,
    );
  }

  _Vec3 _cameraTarget() {
    if (followRunner && startStage == _RaceStartStage.running) {
      return _cameraFollowPoint();
    }

    if (startStage == _RaceStartStage.traveling ||
        startStage == _RaceStartStage.ready ||
        startStage == _RaceStartStage.set ||
        startStage == _RaceStartStage.go) {
      final startPoint = _stadiumPathPoint(
        0.02,
        offset: _runnerTrackOffset,
        y: 4.0,
      );
      final centerPoint = const _Vec3(0, 24, 0);
      return _lerpVec3(centerPoint, startPoint, travelProgress.clamp(0.0, 1.0));
    }

    return switch (spec.mode) {
      _RaceMode.track => const _Vec3(0, 24, 0),
      _RaceMode.hurdle => const _Vec3(4, 22, -6),
      _RaceMode.pace => const _Vec3(-2, 22, 4),
      _RaceMode.jump => _jumpFocusPoint(),
      _RaceMode.throwEvent => _throwFocusPoint(),
    };
  }

  _Vec3 _cameraFollowPoint() {
    return switch (spec.mode) {
      _RaceMode.track ||
      _RaceMode.hurdle ||
      _RaceMode.pace => _runnerWorldPoint().copyWith(y: 10.0),
      _RaceMode.jump => _jumpFocusPoint(),
      _RaceMode.throwEvent => _throwFocusPoint(),
    };
  }

  _Vec3 _runnerWorldPoint() {
    return _stadiumPathPoint(
      progress,
      offset: _runnerTrackOffset,
      y: 2.8 + (runnerLift * 0.7),
    );
  }

  _Vec3 _jumpFocusPoint() {
    final runwayX = switch (event) {
      'High Jump' => 34.0,
      'Pole Vault' => 38.0,
      'Triple Jump' => 22.0,
      _ => 26.0,
    };
    return _Vec3(runwayX, 9.0, 0.0);
  }

  _Vec3 _throwFocusPoint() {
    final z = switch (event) {
      'Discus' => -22.0,
      'Hammer Throw' => -20.0,
      'Shot Put' => -14.0,
      _ => -18.0,
    };
    return _Vec3(-26.0, 8.0, z);
  }

  _Vec3 _lerpVec3(_Vec3 a, _Vec3 b, double t) {
    return _Vec3(
      lerpDouble(a.x, b.x, t)!,
      lerpDouble(a.y, b.y, t)!,
      lerpDouble(a.z, b.z, t)!,
    );
  }

  void _paintBackground(Canvas canvas, Size size) {
    final bgRect = Offset.zero & size;
    final pulse = (math.sin(arenaPulse * math.pi * 2) + 1) * 0.5;
    final shader = const LinearGradient(
      colors: <Color>[Color(0xFF06121F), Color(0xFF071B34), Color(0xFF050D18)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ).createShader(bgRect);
    canvas.drawRect(bgRect, Paint()..shader = shader);

    final orbPaint = Paint()
      ..shader =
          RadialGradient(
            colors: <Color>[
              spec.accent.withValues(alpha: 0.18 + pulse * 0.10),
              spec.accent.withValues(alpha: 0.02),
            ],
          ).createShader(
            Rect.fromCircle(
              center: Offset(size.width * 0.72, size.height * 0.16),
              radius: size.shortestSide * 0.65,
            ),
          );
    canvas.drawCircle(
      Offset(size.width * 0.72, size.height * 0.16),
      size.shortestSide * 0.60,
      orbPaint,
    );
  }

  _BirdNestScene _buildBirdNestScene(_Camera3D camera) {
    final faces = <_SceneFace>[];
    final lines = <_SceneLine>[];
    final dots = <_SceneDot>[];
    const segments = 96;
    const lanes = 8;
    const laneWidth = 4.2;
    const trackOuter = 1.0;
    const trackInner = trackOuter - (lanes * laneWidth);
    const trackThickness = 1.7;
    const tierCount = 6;
    const shellCount = 8;
    const standColors = <Color>[
      Color(0xFF2C1111),
      Color(0xFF3A1717),
      Color(0xFF4A1F1A),
      Color(0xFF5A2821),
      Color(0xFF69615B),
      Color(0xFF3A3F48),
    ];

    List<_Vec3> pathPoints(double offset, double y) {
      return List<_Vec3>.generate(segments, (index) {
        final t = index / segments;
        return _stadiumPathPoint(t, offset: offset, y: y);
      });
    }

    faces.add(
      _SceneFace(
        vertices: pathPoints(trackInner - 7.0, 0.0),
        color: const Color(0xFF0F5F3B),
        shade: 1.0,
      ),
    );

    for (var lane = 0; lane < lanes; lane++) {
      final outer = trackOuter + (lane * laneWidth);
      final inner = outer + laneWidth;
      final topFaces = _buildStripFaces(
        pathPoints(outer, trackThickness),
        pathPoints(inner, trackThickness),
        Color.lerp(const Color(0xFFCC542C), const Color(0xFFD56E40), lane / 7)!,
        camera,
      );
      faces.addAll(topFaces);

      final sideColor = lane == 0
          ? const Color(0xFF7A2E1A)
          : const Color(0xFF5A2819);
      faces.addAll(
        _buildVerticalRibbon(
          pathPoints(outer, 0.0),
          pathPoints(outer, trackThickness),
          sideColor,
          camera,
        ),
      );
      if (lane == lanes - 1) {
        faces.addAll(
          _buildVerticalRibbon(
            pathPoints(inner, 0.0),
            pathPoints(inner, trackThickness),
            const Color(0xFF6A3221),
            camera,
          ),
        );
      }
    }

    for (var tier = 0; tier < tierCount; tier++) {
      final t = tier / (tierCount - 1);
      final lowerOffset = 22.0 + (tier * 17.0);
      final upperOffset = lowerOffset + 14.0;
      final lowerHeight = 6.0 + (tier * 7.5);
      final upperHeight = lowerHeight + 9.5;
      final tierFaces = _buildStripFaces(
        pathPoints(upperOffset, lowerHeight),
        pathPoints(lowerOffset, upperHeight),
        standColors[tier % standColors.length],
        camera,
        shade: 0.75 + (t * 0.25),
      );
      faces.addAll(tierFaces);

      final density = 42 + (tier * 12);
      for (var i = 0; i < density; i++) {
        final seed = (i + 1) * (tier + 3);
        final seatT = ((seed * 0.137) % 1.0);
        final angleShift = ((seed * 0.271) % 1.0) * 0.02;
        final seatPoint = _stadiumPathPoint(
          (seatT + angleShift) % 1.0,
          offset: lowerOffset + 3.5 + ((seed % 5) * 0.42),
          y: lowerHeight + 3.5 + ((seed % 3) * 1.2),
        );
        final brightness = 0.40 + ((seed % 11) * 0.03);
        final redBias = (tier % 2 == 0) ? 0.78 : 0.52;
        dots.add(
          _SceneDot(
            position: seatPoint,
            color: Color.lerp(
              const Color(0xFF8B1E1E),
              const Color(0xFFE3B5AD),
              redBias,
            )!.withValues(alpha: brightness.clamp(0.35, 0.82)),
            radius: 1.2 + ((seed % 4) * 0.2),
          ),
        );
      }
    }

    for (var shell = 0; shell < shellCount; shell++) {
      final shellOffset = 130.0 + (shell * 8.0);
      final shellHeight = 50.0 + (shell * 7.0);
      for (var i = 0; i < segments; i += 3) {
        final next = (i + 1) % segments;
        final p1 = _stadiumPathPoint(
          i / segments,
          offset: shellOffset,
          y: shellHeight,
        );
        final p2 = _stadiumPathPoint(
          next / segments,
          offset: shellOffset + 6.0,
          y: shellHeight + 8.0,
        );
        final p3 = _stadiumPathPoint(
          next / segments,
          offset: shellOffset + 16.0,
          y: shellHeight - 5.0,
        );
        final p4 = _stadiumPathPoint(
          i / segments,
          offset: shellOffset + 10.0,
          y: shellHeight + 4.0,
        );
        faces.add(
          _SceneFace(
            vertices: <_Vec3>[p1, p2, p3, p4],
            color: Color.lerp(
              const Color(0xFF8E98A4),
              const Color(0xFFD2D8E0),
              shell / (shellCount - 1),
            )!,
            shade: 0.78,
          ),
        );
      }
    }

    for (var beam = 0; beam < 44; beam++) {
      final t = beam / 44;
      final a = _stadiumPathPoint(t, offset: 146.0, y: 116.0);
      final b = _stadiumPathPoint((t + 0.035) % 1.0, offset: 150.0, y: 76.0);
      final c = _stadiumPathPoint((t + 0.52) % 1.0, offset: 158.0, y: 108.0);
      final d = _stadiumPathPoint((t + 0.56) % 1.0, offset: 162.0, y: 66.0);
      lines.add(
        _SceneLine(
          a: a,
          b: b,
          color: Colors.white.withValues(alpha: 0.14),
          width: 2.0,
        ),
      );
      lines.add(
        _SceneLine(
          a: c,
          b: d,
          color: Colors.white.withValues(alpha: 0.12),
          width: 2.2,
        ),
      );
    }

    for (var i = 0; i < 12; i++) {
      final t = i / 12;
      final pTop = _stadiumPathPoint(t, offset: 174.0, y: 120.0);
      final pBottom = _stadiumPathPoint(t, offset: 174.0, y: 20.0);
      lines.add(
        _SceneLine(
          a: pBottom,
          b: pTop,
          color: Colors.white.withValues(alpha: 0.05),
          width: 1.0,
        ),
      );
    }

    return _BirdNestScene(
      faces: faces,
      lines: lines,
      dots: dots,
      camera: camera,
    );
  }

  List<_SceneFace> _buildStripFaces(
    List<_Vec3> outer,
    List<_Vec3> inner,
    Color color,
    _Camera3D camera, {
    double shade = 1.0,
  }) {
    final faces = <_SceneFace>[];
    for (var i = 0; i < outer.length; i++) {
      final next = (i + 1) % outer.length;
      faces.add(
        _SceneFace(
          vertices: <_Vec3>[outer[i], outer[next], inner[next], inner[i]],
          color: color,
          shade: shade,
        ),
      );
    }
    return faces;
  }

  List<_SceneFace> _buildVerticalRibbon(
    List<_Vec3> base,
    List<_Vec3> top,
    Color color,
    _Camera3D camera,
  ) {
    final faces = <_SceneFace>[];
    for (var i = 0; i < base.length; i++) {
      final next = (i + 1) % base.length;
      faces.add(
        _SceneFace(
          vertices: <_Vec3>[base[i], base[next], top[next], top[i]],
          color: color,
          shade: 0.88,
        ),
      );
    }
    return faces;
  }

  void _drawSceneFaces(
    Canvas canvas,
    List<_SceneFace> faces,
    _Camera3D camera,
    Size size,
  ) {
    final projected = <_ProjectedFace>[];
    for (final face in faces) {
      final pts = <_ProjectedVertex>[];
      var avgDepth = 0.0;
      var valid = true;
      for (final vertex in face.vertices) {
        final projectedVertex = camera.project(vertex, size);
        if (projectedVertex == null) {
          valid = false;
          break;
        }
        pts.add(projectedVertex);
        avgDepth += projectedVertex.depth;
      }
      if (!valid || pts.length < 3) {
        continue;
      }
      avgDepth /= pts.length;
      projected.add(_ProjectedFace(points: pts, face: face, depth: avgDepth));
    }

    projected.sort((a, b) => b.depth.compareTo(a.depth));

    for (final item in projected) {
      final path = Path()
        ..moveTo(item.points.first.point.dx, item.points.first.point.dy);
      for (var i = 1; i < item.points.length; i++) {
        path.lineTo(item.points[i].point.dx, item.points[i].point.dy);
      }
      path.close();
      final normal = _faceNormal(item.face.vertices);
      final light = normal
          .dot(const _Vec3(-0.35, 0.78, -0.42))
          .clamp(-1.0, 1.0);
      final shade = (item.face.shade + (light * 0.12)).clamp(0.45, 1.08);
      final fillColor = _shadeColor(item.face.color, shade);
      canvas.drawPath(path, Paint()..color = fillColor);
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0
          ..color = Colors.white.withValues(alpha: 0.06),
      );
    }
  }

  void _drawSceneLines(
    Canvas canvas,
    List<_SceneLine> lines,
    _Camera3D camera,
    Size size,
  ) {
    final projected = <_ProjectedLine>[];
    for (final line in lines) {
      final a = camera.project(line.a, size);
      final b = camera.project(line.b, size);
      if (a == null || b == null) {
        continue;
      }
      projected.add(
        _ProjectedLine(a: a, b: b, line: line, depth: (a.depth + b.depth) / 2),
      );
    }
    projected.sort((a, b) => b.depth.compareTo(a.depth));
    for (final item in projected) {
      canvas.drawLine(
        item.a.point,
        item.b.point,
        Paint()
          ..color = item.line.color
          ..strokeWidth =
              item.line.width * (0.7 + (1 / (1 + item.depth * 0.001)))
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  void _drawSceneDots(
    Canvas canvas,
    List<_SceneDot> dots,
    _Camera3D camera,
    Size size,
  ) {
    final projected = <_ProjectedDot>[];
    for (final dot in dots) {
      final p = camera.project(dot.position, size);
      if (p == null) {
        continue;
      }
      projected.add(_ProjectedDot(point: p, dot: dot, depth: p.depth));
    }
    projected.sort((a, b) => b.depth.compareTo(a.depth));
    for (final item in projected) {
      final factor = 0.65 + (1 / (1 + item.depth * 0.002));
      canvas.drawCircle(
        item.point.point,
        item.dot.radius * factor,
        Paint()..color = item.dot.color,
      );
    }
  }

  void _drawProjectedMarkers(Canvas canvas, _Camera3D camera, Size size) {
    if (!(spec.mode == _RaceMode.track ||
        spec.mode == _RaceMode.hurdle ||
        spec.mode == _RaceMode.pace)) {
      return;
    }
    for (var index = 0; index < markers.length; index++) {
      final marker = markers[index];
      final pos = _stadiumPathPoint(
        marker,
        offset: trackLaneOffsetForMarker,
        y: 2.0,
      );
      final projected = camera.project(pos, size);
      if (projected == null) continue;
      final active = index == nextMarkerIndex;
      final done = index < nextMarkerIndex;
      final radius = active ? 7.8 : 5.2;
      canvas.drawCircle(
        projected.point,
        radius,
        Paint()
          ..color = active
              ? spec.accent
              : done
              ? Colors.white.withValues(alpha: 0.42)
              : Colors.white.withValues(alpha: 0.16),
      );
      if (spec.mode == _RaceMode.hurdle) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: projected.point, width: 16, height: 5),
            const Radius.circular(2),
          ),
          Paint()..color = active ? spec.accent : Colors.white54,
        );
      }
    }
  }

  void _drawProjectedRunner(Canvas canvas, _Camera3D camera, Size size) {
    final base = switch (spec.mode) {
      _RaceMode.track ||
      _RaceMode.hurdle ||
      _RaceMode.pace => _runnerWorldPoint(),
      _RaceMode.jump => _jumpFocusPoint().copyWith(y: 4.0 + (runnerLift * 8)),
      _RaceMode.throwEvent => _throwFocusPoint().copyWith(y: 4.0),
    };
    final projected = camera.project(base, size);
    if (projected == null) {
      return;
    }
    final isFemale = runnerGender == 'female';
    final settle = finished ? finishCarry.clamp(0.0, 1.0) : 0.0;
    final runnerCenter = projected.point.translate(
      settle * 16.0,
      -settle * 2.0,
    );
    final phase = (elapsed * 10.0) + (progress * 24.0);
    final swing = math.sin(phase);
    final counterSwing = math.sin(phase + math.pi);
    final lean = 0.18 + (speed * 0.0018) + (settle * 0.10);
    final bodyWidth = isFemale ? 16.0 : 18.0;
    final bodyHeight = isFemale ? 26.0 : 28.0;
    final torsoCenter = runnerCenter.translate(0, -16 - (runnerLift * 3.0));
    final headCenter = runnerCenter.translate(0, -30 - (runnerLift * 2.0));
    final shoulderLeft = runnerCenter.translate(-bodyWidth * 0.52, -12);
    final shoulderRight = runnerCenter.translate(bodyWidth * 0.52, -12);
    final hipLeft = runnerCenter.translate(-bodyWidth * 0.34, 3);
    final hipRight = runnerCenter.translate(bodyWidth * 0.34, 3);

    canvas.drawOval(
      Rect.fromCenter(
        center: runnerCenter.translate(4, 12),
        width: 26 + (speed * 0.18),
        height: 10,
      ),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.30)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );

    final skinPaint = Paint()..color = const Color(0xFFF1C4A7);
    final hairPaint = Paint()
      ..color = isFemale ? const Color(0xFF3A1F34) : const Color(0xFF1A2435);
    final torsoPaint = Paint()
      ..color = runnerColor.withValues(alpha: 0.98)
      ..style = PaintingStyle.fill;
    final shortPaint = Paint()
      ..color = isFemale ? const Color(0xFFE45A9A) : const Color(0xFF16325A)
      ..style = PaintingStyle.fill;
    final shoePaint = Paint()..color = Colors.white.withValues(alpha: 0.96);
    final bandPaint = Paint()
      ..color = spec.accent.withValues(alpha: 0.92)
      ..style = PaintingStyle.fill;

    canvas.save();
    canvas.translate(runnerCenter.dx, runnerCenter.dy);
    canvas.rotate((isFemale ? 0.08 : 0.12) + (lean * 0.30));

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(0, -14),
          width: bodyWidth,
          height: bodyHeight,
        ),
        const Radius.circular(12),
      ),
      torsoPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: const Offset(0, -1),
          width: bodyWidth + 2,
          height: 10,
        ),
        const Radius.circular(999),
      ),
      bandPaint,
    );

    final headRadius = isFemale ? 10.0 : 9.2;
    canvas.drawCircle(const Offset(0, -31), headRadius + 0.8, hairPaint);
    canvas.drawCircle(const Offset(0, -30), headRadius - 1.2, skinPaint);

    if (isFemale) {
      canvas.drawOval(
        Rect.fromCenter(
          center: const Offset(-6.4, -29.0),
          width: 4.0,
          height: 12.0,
        ),
        hairPaint,
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: const Offset(6.2, -29.0),
          width: 4.0,
          height: 12.0,
        ),
        hairPaint,
      );
      final ponyTail = Paint()
        ..color = hairPaint.color
        ..strokeWidth = 4.0
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(
        const Offset(0, -22),
        Offset(7 + (swing * 1.5), -10 + (counterSwing * 1.6)),
        ponyTail,
      );
      canvas.drawCircle(
        Offset(7 + (swing * 1.5), -10 + (counterSwing * 1.6)),
        3.4,
        hairPaint,
      );
    } else {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(0, -35), width: 10, height: 6),
          const Radius.circular(999),
        ),
        hairPaint,
      );
    }

    void drawLimb(Offset from, Offset to, Color color, {double width = 4.0}) {
      canvas.drawLine(
        from,
        to,
        Paint()
          ..color = color
          ..strokeCap = StrokeCap.round
          ..strokeWidth = width,
      );
    }

    final frontArm = swing >= 0 ? shoulderRight : shoulderLeft;
    final backArm = swing >= 0 ? shoulderLeft : shoulderRight;
    final frontLeg = swing >= 0 ? hipLeft : hipRight;
    final backLeg = swing >= 0 ? hipRight : hipLeft;

    drawLimb(
      frontArm - runnerCenter,
      frontArm -
          runnerCenter +
          Offset(8 + (swing * 4.8), 13 + (counterSwing * 4.0)),
      isFemale ? shortPaint.color : bandPaint.color,
      width: 3.6,
    );
    drawLimb(
      backArm - runnerCenter,
      backArm -
          runnerCenter +
          Offset(-8 - (swing * 3.8), 12 - (counterSwing * 3.0)),
      torsoPaint.color,
      width: 3.6,
    );
    drawLimb(
      frontLeg - runnerCenter,
      frontLeg -
          runnerCenter +
          Offset(7 - (swing * 5.0), 18 + (counterSwing * 8.0)),
      shortPaint.color,
      width: 4.0,
    );
    drawLimb(
      backLeg - runnerCenter,
      backLeg -
          runnerCenter +
          Offset(-7 + (swing * 5.2), 16 - (counterSwing * 6.0)),
      bandPaint.color,
      width: 4.0,
    );
    drawLimb(
      frontLeg -
          runnerCenter +
          Offset(7 - (swing * 5.0), 18 + (counterSwing * 8.0)),
      frontLeg -
          runnerCenter +
          Offset(12 - (swing * 3.8), 22 + (counterSwing * 9.0)),
      shoePaint.color,
      width: 3.2,
    );
    drawLimb(
      backLeg -
          runnerCenter +
          Offset(-7 + (swing * 5.2), 16 - (counterSwing * 6.0)),
      backLeg -
          runnerCenter +
          Offset(-12 + (swing * 3.2), 20 - (counterSwing * 7.0)),
      shoePaint.color,
      width: 3.2,
    );

    canvas.restore();

    canvas.drawCircle(
      runnerCenter.translate(0, -24),
      2.4,
      Paint()..color = Colors.white.withValues(alpha: 0.92),
    );
  }

  void _drawProjectedHurdles(Canvas canvas, _Camera3D camera, Size size) {
    if (markers.isEmpty) return;
    final marker = markers[math.min(nextMarkerIndex, markers.length - 1)];
    final hurdleBase = _stadiumPathPoint(
      marker,
      offset: _runnerTrackOffset + 3.8,
      y: 0.5,
    );
    final hurdleTop = hurdleBase.copyWith(y: 12.0);
    final left = hurdleBase.copyWith(x: hurdleBase.x - 4.5);
    final right = hurdleBase.copyWith(x: hurdleBase.x + 4.5);
    _drawProjectedLine(canvas, camera, size, left, right, Colors.white70, 2.2);
    _drawProjectedLine(
      canvas,
      camera,
      size,
      hurdleBase,
      hurdleTop,
      spec.accent,
      2.0,
    );
  }

  void _drawProjectedJumpSetup(Canvas canvas, _Camera3D camera, Size size) {
    final runwayStart = _stadiumPathPoint(
      0.18,
      offset: _runnerTrackOffset + 24.0,
      y: 0.6,
    );
    final runwayEnd = _stadiumPathPoint(
      0.12,
      offset: _runnerTrackOffset + 3.0,
      y: 0.6,
    );
    _drawProjectedLine(
      canvas,
      camera,
      size,
      runwayStart,
      runwayEnd,
      Colors.white70,
      4.0,
    );
  }

  void _drawProjectedThrowSetup(Canvas canvas, _Camera3D camera, Size size) {
    final center = _stadiumPathPoint(
      0.72,
      offset: _runnerTrackOffset + 22.0,
      y: 0.8,
    );
    final ring = _stadiumPathPoint(
      0.72,
      offset: _runnerTrackOffset + 18.0,
      y: 0.8,
    );
    final projected = camera.project(center, size);
    final projectedRing = camera.project(ring, size);
    if (projected == null || projectedRing == null) return;
    canvas.drawCircle(
      projected.point,
      18,
      Paint()..color = Colors.white.withValues(alpha: 0.09),
    );
    canvas.drawCircle(
      projected.point,
      14,
      Paint()
        ..shader = RadialGradient(
          colors: <Color>[
            spec.accent.withValues(alpha: 0.5),
            const Color(0xFF1B1F31),
          ],
        ).createShader(Rect.fromCircle(center: projected.point, radius: 18)),
    );
    _drawProjectedLine(canvas, camera, size, center, ring, Colors.white70, 3.0);
  }

  void _drawSceneOverlayText(Canvas canvas, Size size, _Camera3D camera) {
    final title = TextPainter(
      text: TextSpan(
        text: _stadiumName,
        style: TextStyle(
          color: spec.accent,
          fontSize: 13,
          fontWeight: FontWeight.w900,
          letterSpacing: 1.8,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    title.paint(canvas, Offset(size.width * 0.06, size.height * 0.05));

    final sub = TextPainter(
      text: TextSpan(
        text: spec.mode == _RaceMode.throwEvent
            ? 'Throw sector and oval track'
            : spec.mode == _RaceMode.jump
            ? 'Runway and jump field'
            : '8-lane Olympic track',
        style: const TextStyle(
          color: Colors.white70,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    sub.paint(canvas, Offset(size.width * 0.06, size.height * 0.05 + 18));
  }

  void _drawProjectedLine(
    Canvas canvas,
    _Camera3D camera,
    Size size,
    _Vec3 a,
    _Vec3 b,
    Color color,
    double width,
  ) {
    final pa = camera.project(a, size);
    final pb = camera.project(b, size);
    if (pa == null || pb == null) return;
    canvas.drawLine(
      pa.point,
      pb.point,
      Paint()
        ..color = color
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round,
    );
  }

  double get trackLaneOffsetForMarker => _runnerTrackOffset + 4.2;
  double get _runnerTrackOffset =>
      spec.mode == _RaceMode.track ||
          spec.mode == _RaceMode.hurdle ||
          spec.mode == _RaceMode.pace
      ? 14.0
      : 14.0;

  _Vec3 _stadiumPathPoint(
    double t, {
    required double offset,
    required double y,
  }) {
    const straightHalf = 128.0;
    const radius = 88.0;
    final perimeter = (straightHalf * 2) + (math.pi * 2 * radius);
    var distance = (t % 1.0) * perimeter;
    final r = radius + offset;
    final s = straightHalf + offset;
    if (distance < s * 2) {
      if (distance < s) {
        return _Vec3(-s / 2 + distance, y, -r);
      }
      distance -= s;
      if (distance < math.pi * r) {
        final angle = -math.pi / 2 + (distance / r);
        return _Vec3(s / 2 + math.cos(angle) * r, y, math.sin(angle) * r);
      }
      distance -= math.pi * r;
      return _Vec3(s / 2 - distance, y, r);
    }
    distance -= s * 2 + math.pi * r;
    final angle = math.pi / 2 + (distance / r);
    return _Vec3(-s / 2 + math.cos(angle) * r, y, math.sin(angle) * r);
  }

  _Vec3 _faceNormal(List<_Vec3> vertices) {
    if (vertices.length < 3) return const _Vec3(0, 1, 0);
    final a = vertices[1] - vertices[0];
    final b = vertices[2] - vertices[0];
    return a.cross(b).normalized();
  }

  Color _shadeColor(Color color, double shade) {
    final hsl = HSLColor.fromColor(color);
    final light = (hsl.lightness * shade).clamp(0.0, 1.0);
    return hsl.withLightness(light).toColor();
  }

  void _paintTrackArena(Canvas canvas, Rect rect, Size size) {
    final trackRect = Rect.fromLTWH(
      rect.left + rect.width * 0.04,
      rect.top + rect.height * 0.28,
      rect.width * 0.92,
      rect.height * 0.42,
    );
    final bowlRect = trackRect.inflate(rect.height * 0.18);
    final stadiumRect = bowlRect.inflate(rect.height * 0.06);
    final laneGap = trackRect.height / 8.95;

    _paintStadiumBowl(canvas, trackRect, bowlRect, stadiumRect);
    _paintInfield(canvas, trackRect);
    _paintTrackBands(canvas, trackRect, laneGap);
    _paintTrackNumbering(canvas, trackRect);
    _paintTrackRim(canvas, trackRect);

    final finishPaint = Paint()
      ..color = spec.accent.withValues(alpha: 0.92)
      ..strokeWidth = 5;
    final startPoint = _trackPoint(trackRect, 0.01, lane: 4);
    canvas.drawLine(
      Offset(startPoint.dx - 4, startPoint.dy - laneGap * 0.36),
      Offset(startPoint.dx - 4, startPoint.dy + laneGap * 0.36),
      finishPaint,
    );

    for (var index = 0; index < 6; index++) {
      final progress = (index + 1) / 7;
      final point = _trackPoint(trackRect, progress, lane: 4);
      final dashPaint = Paint()
        ..color = Colors.white.withValues(alpha: 0.16 + (arenaPulse * 0.14))
        ..strokeWidth = 2;
      canvas.drawCircle(point, 1.7 + (arenaPulse * 1.2), dashPaint);
    }

    _paintMarkers(canvas, trackRect, laneGap);
    _paintRunner(canvas, trackRect, laneGap);

    final labelPaint = TextPainter(
      text: TextSpan(
        text: spec.event == '3000m Steeplechase'
            ? 'STEEPLE'
            : spec.mode == _RaceMode.hurdle
            ? 'HURDLES'
            : spec.mode == _RaceMode.pace
            ? 'PACE'
            : 'TRACK',
        style: TextStyle(
          color: spec.accent,
          fontWeight: FontWeight.w900,
          letterSpacing: 2,
          fontSize: 12,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    labelPaint.paint(
      canvas,
      Offset(trackRect.center.dx - labelPaint.width / 2, trackRect.top + 10),
    );

    if (spec.event == '3000m Steeplechase') {
      final pitRect = Rect.fromLTWH(
        trackRect.right - trackRect.width * 0.24,
        trackRect.bottom - trackRect.height * 0.40,
        trackRect.width * 0.16,
        trackRect.height * 0.16,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(pitRect, const Radius.circular(8)),
        Paint()
          ..shader = LinearGradient(
            colors: <Color>[
              const Color(0xFF1D544F).withValues(alpha: 0.94),
              const Color(0xFF4ABBEA).withValues(alpha: 0.84),
              const Color(0xFF102236).withValues(alpha: 0.98),
            ],
          ).createShader(pitRect),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(pitRect.deflate(4), const Radius.circular(6)),
        Paint()..color = Colors.white.withValues(alpha: 0.08),
      );
      canvas.drawLine(
        pitRect.topLeft,
        pitRect.bottomRight,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.18)
          ..strokeWidth = 2,
      );
    }

    _paintTrackEnergyBar(canvas, rect);
  }

  RRect _roundedTrack(Rect rect) {
    return RRect.fromRectAndRadius(rect, Radius.circular(rect.height / 2));
  }

  Path _roundedTrackPath(Rect rect) {
    return Path()..addRRect(_roundedTrack(rect));
  }

  void _paintStadiumBowl(
    Canvas canvas,
    Rect trackRect,
    Rect bowlRect,
    Rect stadiumRect,
  ) {
    final outerShadowPath = _roundedTrackPath(stadiumRect);
    canvas.drawShadow(
      outerShadowPath,
      Colors.black.withValues(alpha: 0.45),
      30,
      true,
    );

    final tierCount = 5;
    final tierStep = (stadiumRect.width - trackRect.width) / (tierCount * 2.25);
    for (var tier = tierCount; tier >= 1; tier--) {
      final inset = tierStep * tier;
      final outer = stadiumRect.deflate(inset * 0.18);
      final inner = bowlRect.inflate(inset * 0.22);
      if (inner.width <= 0 || inner.height <= 0) {
        continue;
      }
      final band = Path.combine(
        PathOperation.difference,
        _roundedTrackPath(outer),
        _roundedTrackPath(inner),
      );
      final tone = Color.lerp(
        const Color(0xFF09111D),
        const Color(0xFF1F3657),
        tier / tierCount,
      )!;
      canvas.drawPath(
        band,
        Paint()
          ..shader = LinearGradient(
            colors: <Color>[
              tone.withValues(alpha: 0.96),
              tone.withValues(alpha: 0.78),
              tone.withValues(alpha: 0.60),
            ],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ).createShader(outer),
      );

      final railingPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = Colors.white.withValues(alpha: 0.03 + tier * 0.01);
      canvas.drawRRect(_roundedTrack(outer), railingPaint);
    }

    final shellOuter = stadiumRect.inflate(stadiumRect.height * 0.02);
    final shellInner = bowlRect.inflate(stadiumRect.height * 0.04);
    final shellPath = Path.combine(
      PathOperation.difference,
      _roundedTrackPath(shellOuter),
      _roundedTrackPath(shellInner),
    );
    canvas.save();
    canvas.clipPath(shellPath);
    final beamPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 3.2;
    for (var beam = 0; beam < 24; beam++) {
      final t = beam / 23;
      final left = lerpDouble(
        shellOuter.left - shellOuter.width * 0.15,
        shellOuter.left + shellOuter.width * 0.10,
        t,
      )!;
      final right = lerpDouble(
        shellOuter.right - shellOuter.width * 0.10,
        shellOuter.right + shellOuter.width * 0.15,
        t,
      )!;
      final top =
          shellOuter.top + shellOuter.height * (0.02 + (beam % 4) * 0.02);
      final bottom =
          shellOuter.bottom -
          shellOuter.height * (0.04 + ((beam + 1) % 4) * 0.02);
      final isSlash = beam.isEven;
      beamPaint
        ..color = Colors.white.withValues(alpha: 0.12 + (beam % 5) * 0.02)
        ..strokeWidth = beam % 3 == 0 ? 4.0 : 2.4;
      canvas.drawLine(
        isSlash ? Offset(left, top) : Offset(left, bottom),
        isSlash ? Offset(right, bottom) : Offset(right, top),
        beamPaint,
      );
    }
    for (var beam = 0; beam < 12; beam++) {
      final t = beam / 11;
      final x = lerpDouble(
        shellOuter.left + shellOuter.width * 0.05,
        shellOuter.right - shellOuter.width * 0.05,
        t,
      )!;
      canvas.drawLine(
        Offset(x, shellOuter.top + shellOuter.height * 0.06),
        Offset(x, shellOuter.bottom - shellOuter.height * 0.06),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = Colors.white.withValues(alpha: 0.05),
      );
    }
    canvas.restore();

    final sunGlow = Paint()
      ..shader =
          RadialGradient(
            colors: <Color>[
              spec.accent.withValues(alpha: 0.18),
              spec.accent.withValues(alpha: 0.02),
            ],
          ).createShader(
            Rect.fromCircle(
              center: Offset(
                stadiumRect.right * 0.66,
                stadiumRect.top + stadiumRect.height * 0.12,
              ),
              radius: stadiumRect.width * 0.5,
            ),
          );
    canvas.drawCircle(
      Offset(
        stadiumRect.right * 0.66,
        stadiumRect.top + stadiumRect.height * 0.12,
      ),
      stadiumRect.width * 0.46,
      sunGlow,
    );

    final outerGlow = Paint()
      ..shader = RadialGradient(
        colors: <Color>[
          Colors.white.withValues(alpha: 0.08),
          Colors.transparent,
        ],
      ).createShader(stadiumRect.inflate(stadiumRect.height * 0.15));
    canvas.drawRRect(_roundedTrack(stadiumRect.inflate(8)), outerGlow);

    final floodlightPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.92)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
    final polePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.16)
      ..strokeWidth = 4;
    final lightPoints = <Offset>[
      Offset(
        stadiumRect.left + stadiumRect.width * 0.06,
        stadiumRect.top + stadiumRect.height * 0.08,
      ),
      Offset(
        stadiumRect.right - stadiumRect.width * 0.06,
        stadiumRect.top + stadiumRect.height * 0.08,
      ),
      Offset(
        stadiumRect.left + stadiumRect.width * 0.10,
        stadiumRect.bottom - stadiumRect.height * 0.06,
      ),
      Offset(
        stadiumRect.right - stadiumRect.width * 0.10,
        stadiumRect.bottom - stadiumRect.height * 0.06,
      ),
    ];
    for (final point in lightPoints) {
      canvas.drawLine(
        point.translate(-18, 30),
        point.translate(0, -2),
        polePaint,
      );
      canvas.drawCircle(point, 4.2, floodlightPaint);
      canvas.drawCircle(
        point,
        9.0,
        Paint()..color = spec.accent.withValues(alpha: 0.06),
      );
    }
  }

  void _paintInfield(Canvas canvas, Rect trackRect) {
    final innerRect = trackRect.deflate(trackRect.height * 0.22);
    canvas.drawRRect(
      _roundedTrack(innerRect),
      Paint()
        ..shader = LinearGradient(
          colors: <Color>[
            const Color(0xFF116B42).withValues(alpha: 0.95),
            const Color(0xFF0A452E).withValues(alpha: 0.98),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(innerRect),
    );

    for (var stripe = 0; stripe < 7; stripe++) {
      final t = stripe / 6;
      final left = lerpDouble(
        innerRect.left + innerRect.width * 0.06,
        innerRect.left + innerRect.width * 0.18,
        t,
      )!;
      final right = lerpDouble(
        innerRect.right - innerRect.width * 0.06,
        innerRect.right - innerRect.width * 0.18,
        t,
      )!;
      final y = innerRect.top + innerRect.height * (0.10 + t * 0.78);
      canvas.drawLine(
        Offset(left, y),
        Offset(right, y),
        Paint()
          ..color = Colors.white.withValues(
            alpha: 0.03 + (stripe.isEven ? 0.02 : 0.0),
          )
          ..strokeWidth = 2,
      );
    }

    final centerMark = Offset(innerRect.center.dx, innerRect.center.dy);
    canvas.drawCircle(
      centerMark,
      innerRect.height * 0.045,
      Paint()..color = Colors.white.withValues(alpha: 0.10),
    );
    canvas.drawCircle(
      centerMark,
      innerRect.height * 0.030,
      Paint()
        ..shader =
            RadialGradient(
              colors: <Color>[
                spec.accent.withValues(alpha: 0.48),
                Colors.white.withValues(alpha: 0.14),
              ],
            ).createShader(
              Rect.fromCircle(
                center: centerMark,
                radius: innerRect.height * 0.08,
              ),
            ),
    );
  }

  void _paintTrackBands(Canvas canvas, Rect trackRect, double laneGap) {
    final lanePaintBase = const Color(0xFFCB542F);
    final lanePaintAlt = const Color(0xFFD36135);

    for (var lane = 0; lane < 8; lane++) {
      final outer = trackRect.deflate(lane * laneGap * 0.94);
      final inner = trackRect.deflate((lane + 1) * laneGap * 0.94);
      if (inner.width <= 0 || inner.height <= 0) {
        continue;
      }
      final band = Path.combine(
        PathOperation.difference,
        _roundedTrackPath(outer),
        _roundedTrackPath(inner),
      );
      final laneTone = Color.lerp(lanePaintBase, lanePaintAlt, lane / 7)!;
      canvas.drawPath(
        band,
        Paint()
          ..shader = LinearGradient(
            colors: <Color>[
              laneTone.withValues(alpha: 0.98),
              laneTone.withValues(alpha: 0.80),
              laneTone.withValues(alpha: 0.62),
            ],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ).createShader(outer),
      );

      canvas.drawRRect(
        _roundedTrack(outer),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 10
          ..color = _rsTrack.withValues(alpha: 0.028 + lane * 0.004),
      );
      canvas.drawRRect(
        _roundedTrack(inner),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6
          ..color = _rsTrackAlt.withValues(alpha: 0.02 + lane * 0.003),
      );

      final divider = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = lane == 0 ? 2.4 : 1.1
        ..color = lane == 0
            ? Colors.white.withValues(alpha: 0.52)
            : Colors.white.withValues(alpha: 0.26);
      canvas.drawRRect(_roundedTrack(inner), divider);
    }
  }

  void _paintTrackRim(Canvas canvas, Rect trackRect) {
    final rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..color = Colors.white.withValues(alpha: 0.18);
    canvas.drawRRect(_roundedTrack(trackRect), rimPaint);

    final innerGlow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8
      ..color = spec.accent.withValues(alpha: 0.08);
    canvas.drawRRect(_roundedTrack(trackRect.deflate(4)), innerGlow);
  }

  void _paintTrackNumbering(Canvas canvas, Rect trackRect) {
    final baselineY = trackRect.bottom - trackRect.height * 0.14;
    for (var lane = 0; lane < 8; lane++) {
      final x = trackRect.left + trackRect.width * ((lane + 0.5) / 8.0);
      final painter = TextPainter(
        text: TextSpan(
          text: '${lane + 1}'.tr(),
          style: TextStyle(
            color: lane == 0 ? Colors.white : Colors.white70,
            fontSize: 11,
            fontWeight: FontWeight.w900,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      painter.paint(canvas, Offset(x - painter.width / 2, baselineY));
    }
  }

  void _paintMarkers(Canvas canvas, Rect trackRect, double laneGap) {
    if (markers.isEmpty) {
      return;
    }

    final laneRect = trackRect.deflate(laneGap * 3.0);
    final trackPath = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          laneRect,
          Radius.circular(math.max(1.0, laneRect.height / 2)),
        ),
      );
    final trackMetrics = trackPath.computeMetrics().toList();
    if (trackMetrics.isEmpty) return;
    final metric = trackMetrics.first;

    for (var index = 0; index < markers.length; index++) {
      final marker = markers[index];
      final tang = metric.getTangentForOffset(metric.length * marker);
      if (tang == null) {
        continue;
      }

      final active = index == nextMarkerIndex;
      final done = index < nextMarkerIndex;
      final paint = Paint()
        ..color = active
            ? spec.accent
            : done
            ? Colors.white.withValues(alpha: 0.28)
            : Colors.white.withValues(alpha: 0.12)
        ..strokeWidth = active ? 5 : 3;
      final scale = active
          ? 1.12 + (math.sin(arenaPulse * math.pi * 2) * 0.08)
          : 1.0;
      final angle = tang.angle;
      canvas.save();
      canvas.translate(tang.position.dx, tang.position.dy);
      canvas.rotate(angle);
      canvas.scale(scale);
      if (spec.mode == _RaceMode.hurdle) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset.zero, width: 18, height: 8),
            const Radius.circular(3),
          ),
          Paint()..color = paint.color,
        );
        canvas.drawLine(
          const Offset(-8, -4),
          const Offset(-8, 8),
          paint..strokeWidth = 2.2,
        );
        canvas.drawLine(
          const Offset(8, -4),
          const Offset(8, 8),
          paint..strokeWidth = 2.2,
        );
      } else {
        canvas.drawCircle(Offset.zero, 6, Paint()..color = paint.color);
      }
      canvas.restore();
    }
  }

  void _paintRunner(Canvas canvas, Rect trackRect, double laneGap) {
    final runnerRect = trackRect.deflate(laneGap * 4.2);
    final point = _trackPoint(runnerRect, progress, lane: 4);
    final shadow = Paint()
      ..color = Colors.black.withValues(alpha: 0.34)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
    final runnerPaint = Paint()
      ..shader = RadialGradient(
        colors: <Color>[runnerColor.withValues(alpha: 0.98), Colors.white],
      ).createShader(Rect.fromCircle(center: point, radius: 12));

    final lift = runnerLift * 14;
    final liftedPoint = point.translate(0, -lift);
    canvas.drawCircle(point.translate(3, 4), 9.5 + (speed * 0.03), shadow);
    canvas.drawCircle(liftedPoint, 10.0 + (speed * 0.03), runnerPaint);
    canvas.drawCircle(liftedPoint, 4.0, Paint()..color = Colors.white);

    if (spec.mode == _RaceMode.hurdle && nextMarkerIndex < markers.length) {
      final gate = markers[nextMarkerIndex];
      final startPath = Path()
        ..addRRect(
          RRect.fromRectAndRadius(
            runnerRect,
            Radius.circular(math.max(1.0, runnerRect.height / 2)),
          ),
        );
      final startMetrics = startPath.computeMetrics().toList();
      if (startMetrics.isEmpty) return;
      final metric = startMetrics.first;
      final tang = metric.getTangentForOffset(metric.length * gate);
      if (tang != null) {
        final arcPaint = Paint()
          ..color = spec.accent.withValues(alpha: 0.52)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2;
        final path = Path()
          ..moveTo(tang.position.dx - 18, tang.position.dy + 2)
          ..quadraticBezierTo(
            tang.position.dx,
            tang.position.dy - 20 - (math.sin(arenaPulse * math.pi * 2) * 4),
            tang.position.dx + 18,
            tang.position.dy + 2,
          );
        canvas.drawPath(path, arcPaint);
      }
    }
  }

  void _paintTrackEnergyBar(Canvas canvas, Rect rect) {
    final barRect = Rect.fromLTWH(rect.left, rect.bottom + 14, rect.width, 14);
    canvas.drawRRect(
      RRect.fromRectAndRadius(barRect, const Radius.circular(999)),
      Paint()..color = Colors.white.withValues(alpha: 0.06),
    );
    final fillWidth = barRect.width * (energy / 100).clamp(0.0, 1.0).toDouble();
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(barRect.left, barRect.top, fillWidth, barRect.height),
        const Radius.circular(999),
      ),
      Paint()
        ..shader = LinearGradient(
          colors: <Color>[
            energy <= 10
                ? _rsRed
                : energy <= 35
                ? _rsGold
                : _rsMint,
            spec.accent,
          ],
        ).createShader(barRect),
    );
  }

  void _paintJumpArena(Canvas canvas, Rect rect, Size size) {
    final skyRect = Rect.fromLTWH(
      rect.left,
      rect.top,
      rect.width,
      rect.height * 0.52,
    );
    final groundRect = Rect.fromLTWH(
      rect.left,
      rect.top + rect.height * 0.43,
      rect.width,
      rect.height * 0.40,
    );

    canvas.drawRRect(
      RRect.fromRectAndRadius(skyRect, const Radius.circular(28)),
      Paint()
        ..shader = LinearGradient(
          colors: <Color>[
            const Color(0xFF173A72).withValues(alpha: 0.95),
            spec.accent.withValues(alpha: 0.28),
            const Color(0xFF0A1326).withValues(alpha: 0.96),
          ],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(skyRect),
    );

    canvas.drawRRect(
      RRect.fromRectAndRadius(groundRect, const Radius.circular(28)),
      Paint()
        ..shader = LinearGradient(
          colors: <Color>[
            const Color(0xFF0F5136).withValues(alpha: 0.96),
            const Color(0xFF0A3A28).withValues(alpha: 0.98),
          ],
        ).createShader(groundRect),
    );

    final runwayRect = Rect.fromLTWH(
      rect.left + rect.width * 0.08,
      rect.bottom - rect.height * 0.31,
      rect.width * 0.52,
      rect.height * 0.10,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(runwayRect, const Radius.circular(999)),
      Paint()
        ..shader = LinearGradient(
          colors: <Color>[const Color(0xFF1B2E49), const Color(0xFF0B1729)],
        ).createShader(runwayRect),
    );

    final approachT = phaseProgress.clamp(0.0, 1.0).toDouble();
    final approachPoint = Offset(
      runwayRect.left + runwayRect.width * approachT,
      runwayRect.center.dy,
    );
    canvas.drawCircle(
      approachPoint.translate(0, -8 - (runnerLift * 18)),
      10.5,
      Paint()..color = spec.accent.withValues(alpha: 0.95),
    );

    final barY = rect.top + rect.height * 0.34;
    if (spec.event == 'High Jump') {
      final standLeft = rect.left + rect.width * 0.70;
      final standRight = rect.left + rect.width * 0.90;
      final barPaint = Paint()
        ..color = phaseIndex >= spec.jumpPhases
            ? _rsMint
            : spec.accent.withValues(alpha: 0.88)
        ..strokeWidth = 4;
      canvas.drawLine(
        Offset(standLeft, barY),
        Offset(standRight, barY),
        barPaint,
      );
      canvas.drawLine(
        Offset(standLeft, barY - 32),
        Offset(standLeft, barY + 20),
        barPaint..strokeWidth = 3,
      );
      canvas.drawLine(
        Offset(standRight, barY - 32),
        Offset(standRight, barY + 20),
        barPaint..strokeWidth = 3,
      );
    } else if (spec.event == 'Pole Vault') {
      final box = Rect.fromLTWH(
        rect.left + rect.width * 0.73,
        rect.bottom - rect.height * 0.30,
        rect.width * 0.15,
        rect.height * 0.10,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(box, const Radius.circular(8)),
        Paint()..color = Colors.white.withValues(alpha: 0.12),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(box.deflate(4), const Radius.circular(6)),
        Paint()
          ..shader = LinearGradient(
            colors: <Color>[
              const Color(0xFF232C40).withValues(alpha: 0.96),
              const Color(0xFF0E1627).withValues(alpha: 0.96),
            ],
          ).createShader(box),
      );
      canvas.drawLine(
        Offset(box.left + 6, box.top + 6),
        Offset(box.right - 6, box.top + 6),
        Paint()
          ..color = spec.accent.withValues(alpha: 0.88)
          ..strokeWidth = 3,
      );
      final standards = Paint()
        ..color = Colors.white.withValues(alpha: 0.72)
        ..strokeWidth = 2.5;
      canvas.drawLine(
        Offset(box.left + 14, box.top - 26),
        Offset(box.left + 14, box.bottom + 10),
        standards,
      );
      canvas.drawLine(
        Offset(box.right - 14, box.top - 26),
        Offset(box.right - 14, box.bottom + 10),
        standards,
      );
    } else {
      final barLeft = rect.left + rect.width * 0.70;
      final barRight = rect.left + rect.width * 0.92;
      final barPaint = Paint()
        ..color = phaseIndex >= spec.jumpPhases
            ? _rsMint
            : spec.accent.withValues(alpha: 0.88)
        ..strokeWidth = 4;
      canvas.drawLine(Offset(barLeft, barY), Offset(barRight, barY), barPaint);
      canvas.drawLine(
        Offset(barLeft, barY - 32),
        Offset(barLeft, barY + 20),
        barPaint..strokeWidth = 3,
      );
      canvas.drawLine(
        Offset(barRight, barY - 32),
        Offset(barRight, barY + 20),
        barPaint..strokeWidth = 3,
      );
    }

    final flightArc = Path()
      ..moveTo(approachPoint.dx, runwayRect.center.dy)
      ..quadraticBezierTo(
        rect.left + rect.width * 0.42,
        rect.top + rect.height * 0.05 - (flightProgress * rect.height * 0.18),
        rect.left + rect.width * 0.78,
        rect.bottom - rect.height * 0.26,
      );
    if (flightProgress > 0) {
      canvas.drawPath(
        flightArc,
        Paint()
          ..color = spec.accent.withValues(alpha: 0.64)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
    }

    if (flightProgress > 0) {
      final runner = Offset(
        lerpDouble(
          approachPoint.dx,
          rect.left + rect.width * 0.78,
          flightProgress,
        )!,
        lerpDouble(
              runwayRect.center.dy,
              rect.bottom - rect.height * 0.26,
              flightProgress,
            )! -
            math.sin(flightProgress * math.pi) * (rect.height * 0.20),
      );
      canvas.drawCircle(
        runner,
        11,
        Paint()..color = runnerColor.withValues(alpha: 0.98),
      );
      canvas.drawCircle(runner, 4, Paint()..color = Colors.white);
    }

    _paintJumpMarkers(canvas, runwayRect, barY);
    if (spec.event == 'Triple Jump') {
      final pitStart = rect.left + rect.width * 0.70;
      final pitTop = rect.top + rect.height * 0.50;
      for (var i = 0; i < 3; i++) {
        final markX = pitStart + (i * rect.width * 0.05);
        canvas.drawLine(
          Offset(markX, pitTop),
          Offset(markX + 14, pitTop + 10),
          Paint()
            ..color = Colors.white.withValues(alpha: 0.22)
            ..strokeWidth = 2,
        );
      }
    }
    _paintResultMeter(canvas, rect);
  }

  void _paintJumpMarkers(Canvas canvas, Rect runwayRect, double barY) {
    final labels = _jumpPhaseLabelsForEvent(spec.event);
    final slots = math.max(1, labels.length);
    for (var index = 0; index < labels.length; index++) {
      final x =
          runwayRect.left + runwayRect.width * ((index + 1) / (slots + 1));
      final active = index == phaseIndex;
      final done = index < phaseIndex;
      canvas.drawCircle(
        Offset(x, runwayRect.center.dy),
        active ? 10 : 7,
        Paint()
          ..color = active
              ? spec.accent
              : done
              ? Colors.white54
              : Colors.white24,
      );
      final text = TextPainter(
        text: TextSpan(
          text: labels[index],
          style: TextStyle(
            color: active ? spec.accent : Colors.white70,
            fontSize: 11,
            fontWeight: FontWeight.w800,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      text.paint(canvas, Offset(x - text.width / 2, runwayRect.center.dy + 16));
    }

    if (phaseIndex < labels.length) {
      final window = _jumpWindowForEvent(spec.event);
      final x = runwayRect.left + runwayRect.width * phaseProgress;
      final highlight = Paint()
        ..color = spec.accent.withValues(
          alpha: 0.42 + (math.sin(arenaPulse * math.pi * 2) * 0.12),
        )
        ..strokeWidth = 4;
      canvas.drawLine(
        Offset(x, runwayRect.top - 12),
        Offset(x, barY - 12),
        highlight,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            runwayRect.left + runwayRect.width * window.start,
            runwayRect.top - 22,
            runwayRect.width * (window.end - window.start),
            10,
          ),
          const Radius.circular(999),
        ),
        Paint()..color = spec.accent.withValues(alpha: 0.28),
      );
    }
  }

  void _paintThrowArena(Canvas canvas, Rect rect, Size size) {
    final sectorRect = Rect.fromLTWH(
      rect.left,
      rect.top,
      rect.width,
      rect.height * 0.82,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(sectorRect, const Radius.circular(30)),
      Paint()
        ..shader = LinearGradient(
          colors: <Color>[
            const Color(0xFF2A1221).withValues(alpha: 0.96),
            spec.accent.withValues(alpha: 0.16),
            const Color(0xFF0B0B14).withValues(alpha: 0.98),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(sectorRect),
    );

    final isShot = spec.event == 'Shot Put';
    final isDiscus = spec.event == 'Discus';
    final isHammer = spec.event == 'Hammer Throw';
    final ringRect = Rect.fromCircle(
      center: Offset(
        rect.left + rect.width * 0.28,
        rect.bottom - rect.height * 0.20,
      ),
      radius: isHammer ? rect.height * 0.20 : rect.height * 0.18,
    );
    canvas.drawCircle(
      ringRect.center,
      ringRect.width / 2,
      Paint()..color = Colors.white.withValues(alpha: 0.08),
    );
    canvas.drawCircle(
      ringRect.center,
      ringRect.width / 2 - 8,
      Paint()
        ..shader = RadialGradient(
          colors: <Color>[
            spec.accent.withValues(alpha: 0.46),
            const Color(0xFF1A1F31).withValues(alpha: 0.94),
          ],
        ).createShader(ringRect),
    );

    final athlete = Offset(
      rect.left + rect.width * 0.28,
      rect.bottom - rect.height * 0.20,
    );
    canvas.drawCircle(
      athlete,
      10 + (throwSpin * 4),
      Paint()..color = spec.accent.withValues(alpha: 0.96),
    );
    canvas.drawCircle(athlete, 4.0, Paint()..color = Colors.white);

    if (isShot) {
      final stopBoard = Rect.fromLTWH(
        rect.left + rect.width * 0.34,
        rect.bottom - rect.height * 0.25,
        rect.width * 0.08,
        rect.height * 0.015,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(stopBoard, const Radius.circular(999)),
        Paint()..color = Colors.white.withValues(alpha: 0.72),
      );
    } else if (isDiscus) {
      final cageRect = Rect.fromLTWH(
        rect.left + rect.width * 0.20,
        rect.bottom - rect.height * 0.38,
        rect.width * 0.26,
        rect.height * 0.18,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(cageRect, const Radius.circular(18)),
        Paint()..color = Colors.white.withValues(alpha: 0.08),
      );
      canvas.drawArc(
        cageRect,
        math.pi * 0.05,
        math.pi * 0.9,
        false,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.18)
          ..strokeWidth = 2.4,
      );
    } else if (isHammer) {
      final cageRect = Rect.fromLTWH(
        rect.left + rect.width * 0.18,
        rect.bottom - rect.height * 0.40,
        rect.width * 0.30,
        rect.height * 0.20,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(cageRect, const Radius.circular(18)),
        Paint()..color = Colors.white.withValues(alpha: 0.10),
      );
      canvas.drawArc(
        cageRect.inflate(-6),
        math.pi * 0.08,
        math.pi * 0.84,
        false,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.16)
          ..strokeWidth = 2.2,
      );
    }

    final chargeWidth = rect.width * 0.36;
    final chargeRect = Rect.fromLTWH(
      rect.left + rect.width * 0.12,
      rect.bottom - rect.height * 0.10,
      chargeWidth,
      14,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(chargeRect, const Radius.circular(999)),
      Paint()..color = Colors.white.withValues(alpha: 0.08),
    );
    final throwWindow = _throwWindowForEvent(spec.event);
    final chargeColor = throwCharge < throwWindow.start ? spec.accent : _rsMint;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          chargeRect.left,
          chargeRect.top,
          chargeRect.width * throwCharge.clamp(0.0, 1.25).toDouble() / 1.25,
          chargeRect.height,
        ),
        const Radius.circular(999),
      ),
      Paint()
        ..shader = LinearGradient(
          colors: <Color>[chargeColor, _rsGold],
        ).createShader(chargeRect),
    );

    final releasePoint = Offset(
      rect.left + rect.width * 0.58,
      rect.top + rect.height * 0.20,
    );
    final endPoint = Offset(
      rect.left + rect.width * 0.84,
      rect.top + rect.height * 0.34,
    );
    final arc = Path()
      ..moveTo(releasePoint.dx, releasePoint.dy)
      ..quadraticBezierTo(
        rect.left + rect.width * 0.68,
        rect.top + rect.height * 0.02 - (releaseGlow * 14),
        endPoint.dx,
        endPoint.dy,
      );
    canvas.drawPath(
      arc,
      Paint()
        ..color = spec.accent.withValues(alpha: 0.72)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );

    if (spec.event == 'Javelin') {
      canvas.drawLine(
        Offset(rect.left + rect.width * 0.56, rect.top + rect.height * 0.28),
        Offset(rect.left + rect.width * 0.90, rect.top + rect.height * 0.14),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.24)
          ..strokeWidth = 2,
      );
      canvas.drawLine(
        Offset(rect.left + rect.width * 0.56, rect.top + rect.height * 0.28),
        Offset(rect.left + rect.width * 0.90, rect.top + rect.height * 0.40),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.24)
          ..strokeWidth = 2,
      );
    }

    if (flightProgress > 0) {
      final shot = Offset(
        lerpDouble(releasePoint.dx, endPoint.dx, flightProgress)!,
        lerpDouble(releasePoint.dy, endPoint.dy, flightProgress)! -
            math.sin(flightProgress * math.pi) * (rect.height * 0.18),
      );
      canvas.drawCircle(shot, 7.5, Paint()..color = _rsGold);
      canvas.drawCircle(shot, 3.2, Paint()..color = Colors.white);
    }

    _paintThrowSector(canvas, sectorRect);
    _paintResultMeter(canvas, rect);
  }

  void _paintThrowSector(Canvas canvas, Rect rect) {
    final center = Offset(
      rect.left + rect.width * 0.84,
      rect.bottom - rect.height * 0.24,
    );
    final sectorPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.16)
      ..strokeWidth = 2.0;
    canvas.drawLine(
      center,
      Offset(rect.left + rect.width * 0.98, rect.top + rect.height * 0.04),
      sectorPaint,
    );
    canvas.drawLine(
      center,
      Offset(rect.left + rect.width * 0.70, rect.top + rect.height * 0.04),
      sectorPaint,
    );
    for (var index = 0; index < 6; index++) {
      final t = (index + 1) / 7;
      final y = lerpDouble(center.dy, rect.top + rect.height * 0.18, t)!;
      final x = lerpDouble(center.dx, rect.left + rect.width * 0.93, t)!;
      canvas.drawCircle(
        Offset(x, y),
        1.8 + (index % 2 == 0 ? 0.8 : 0.0),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.18 + (arenaPulse * 0.10)),
      );
    }
  }

  void _paintResultMeter(Canvas canvas, Rect rect) {
    final meterRect = Rect.fromLTWH(
      rect.left,
      rect.bottom - rect.height * 0.02,
      rect.width,
      12,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(meterRect, const Radius.circular(999)),
      Paint()..color = Colors.white.withValues(alpha: 0.05),
    );
    final factor = spec.mode == _RaceMode.throwEvent
        ? throwCharge.clamp(0.0, 1.25).toDouble() / 1.25
        : progress;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          meterRect.left,
          meterRect.top,
          meterRect.width * factor.clamp(0.0, 1.0).toDouble(),
          meterRect.height,
        ),
        const Radius.circular(999),
      ),
      Paint()
        ..shader = LinearGradient(
          colors: <Color>[spec.accent, _rsCyan],
        ).createShader(meterRect),
    );
  }

  void _paintParticles(Canvas canvas) {
    for (final particle in particles) {
      final opacity = (1.0 - (particle.age / particle.life))
          .clamp(0.0, 1.0)
          .toDouble();
      final paint = Paint()
        ..color = particle.color.withValues(alpha: opacity)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.4);
      canvas.drawCircle(
        particle.position,
        particle.radius * (0.7 + opacity * 0.9),
        paint,
      );
    }
  }

  Offset _trackPoint(Rect rect, double progress, {required int lane}) {
    final laneCount = 8;
    final laneGap = rect.height / (laneCount * 1.1);
    final maxDeflate = math.min(rect.width * 0.45, rect.height * 0.45);
    final deflateAmount = math.min(laneGap * (lane - 1.2), maxDeflate);
    final laneRect = rect.deflate(deflateAmount);
    if (laneRect.width <= 0 || laneRect.height <= 0) {
      return rect.center;
    }
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          laneRect,
          Radius.circular(math.max(1.0, laneRect.height / 2)),
        ),
      );
    final metrics = path.computeMetrics().toList();
    if (metrics.isEmpty) {
      return rect.center;
    }
    final metric = metrics.first;
    final tangent = metric.getTangentForOffset(
      metric.length * progress.clamp(0.0, 1.0).toDouble(),
    );
    return tangent?.position ?? rect.center;
  }

  @override
  bool shouldRepaint(covariant _GameArenaPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.energy != energy ||
        oldDelegate.speed != speed ||
        oldDelegate.elapsed != elapsed ||
        oldDelegate.trackTempo != trackTempo ||
        oldDelegate.phaseProgress != phaseProgress ||
        oldDelegate.flightProgress != flightProgress ||
        oldDelegate.throwCharge != throwCharge ||
        oldDelegate.throwSpin != throwSpin ||
        oldDelegate.runnerLift != runnerLift ||
        oldDelegate.releaseGlow != releaseGlow ||
        oldDelegate.nextMarkerIndex != nextMarkerIndex ||
        oldDelegate.particles.length != particles.length ||
        oldDelegate.phaseIndex != phaseIndex ||
        oldDelegate.phaseSuccesses != phaseSuccesses ||
        oldDelegate.phaseFails != phaseFails ||
        oldDelegate.hurdleClears != hurdleClears ||
        oldDelegate.hurdleHits != hurdleHits ||
        oldDelegate.arenaPulse != arenaPulse ||
        oldDelegate.spec.event != spec.event ||
        oldDelegate.cameraYaw != cameraYaw ||
        oldDelegate.cameraPitch != cameraPitch ||
        oldDelegate.cameraDistance != cameraDistance ||
        oldDelegate.travelProgress != travelProgress ||
        oldDelegate.followRunner != followRunner ||
        oldDelegate.event != event ||
        oldDelegate.startStage != startStage ||
        oldDelegate.runnerColor != runnerColor ||
        oldDelegate.runnerGender != runnerGender ||
        oldDelegate.finishCarry != finishCarry ||
        oldDelegate.finished != finished;
  }
}

class _EventSpec {
  final _RaceMode mode;
  final String event;
  final Color accent;
  final String intro;
  final String actionLabel;
  final String controlHint;
  final String arenaSubtitle;
  final double targetDistance;
  final double baseCruise;
  final double tapBoost;
  final double energyCost;
  final double exhaustedCruise;
  final double drainPerSecond;
  final int splitCount;
  final int hurdleCount;
  final int jumpPhases;
  final int throwPhases;
  final double throwTargetCharge;

  const _EventSpec({
    required this.mode,
    required this.event,
    required this.accent,
    required this.intro,
    required this.actionLabel,
    required this.controlHint,
    required this.arenaSubtitle,
    required this.targetDistance,
    required this.baseCruise,
    required this.tapBoost,
    required this.energyCost,
    required this.exhaustedCruise,
    required this.drainPerSecond,
    required this.splitCount,
    required this.hurdleCount,
    required this.jumpPhases,
    required this.throwPhases,
    required this.throwTargetCharge,
  });
}

class _Window {
  final double start;
  final double end;

  const _Window(this.start, this.end);
}

class _BurstParticle {
  final Offset position;
  final Offset velocity;
  final Color color;
  final double age;
  final double life;
  final double radius;

  const _BurstParticle({
    required this.position,
    required this.velocity,
    required this.color,
    required this.age,
    required this.life,
    required this.radius,
  });

  _BurstParticle copyWith({
    Offset? position,
    Offset? velocity,
    Color? color,
    double? age,
    double? life,
    double? radius,
  }) {
    return _BurstParticle(
      position: position ?? this.position,
      velocity: velocity ?? this.velocity,
      color: color ?? this.color,
      age: age ?? this.age,
      life: life ?? this.life,
      radius: radius ?? this.radius,
    );
  }
}

class _AmbientArenaOverlayPainter extends CustomPainter {
  final String event;
  final _RaceMode mode;
  final Color accent;
  final double pulse;

  const _AmbientArenaOverlayPainter({
    required this.event,
    required this.mode,
    required this.accent,
    required this.pulse,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final center = size.center(Offset.zero);
    final glowPaint = Paint()
      ..shader = RadialGradient(
        colors: <Color>[
          accent.withValues(alpha: 0.12 + pulse * 0.04),
          Colors.transparent,
        ],
        stops: const <double>[0.0, 1.0],
      ).createShader(rect);
    canvas.drawRect(rect, glowPaint);

    final vignettePaint = Paint()
      ..shader = RadialGradient(
        colors: <Color>[
          Colors.transparent,
          Colors.black.withValues(alpha: 0.34),
        ],
        stops: const <double>[0.62, 1.0],
      ).createShader(rect);
    canvas.drawRect(rect, vignettePaint);

    final linePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.04 + pulse * 0.02)
      ..strokeWidth = 1.0;
    for (int i = 0; i < 8; i++) {
      final y = size.height * (0.14 + i * 0.1);
      canvas.drawLine(
        Offset(size.width * 0.08, y),
        Offset(size.width * 0.92, y),
        linePaint,
      );
    }

    final haloPaint = Paint()
      ..color = accent.withValues(alpha: 0.08)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 14;
    canvas.drawCircle(
      center.translate(0, size.height * 0.12),
      size.shortestSide * 0.22,
      haloPaint,
    );

    _paintModeEquipment(canvas, size);
  }

  void _paintModeEquipment(Canvas canvas, Size size) {
    switch (mode) {
      case _RaceMode.hurdle:
        _paintHurdleOverlay(canvas, size);
        break;
      case _RaceMode.jump:
        _paintJumpOverlay(canvas, size);
        break;
      case _RaceMode.throwEvent:
        _paintThrowOverlay(canvas, size);
        break;
      case _RaceMode.track:
      case _RaceMode.pace:
        _paintTrackOverlay(canvas, size);
        break;
    }
  }

  void _paintTrackOverlay(Canvas canvas, Size size) {
    final railPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.06)
      ..strokeWidth = 2.0;
    final baseY = size.height * 0.73;
    for (var i = 0; i < 8; i++) {
      final x = size.width * (0.10 + i * 0.11);
      canvas.drawLine(
        Offset(x, baseY - 18),
        Offset(x + 22, baseY - 4),
        railPaint,
      );
    }
  }

  void _paintHurdleOverlay(Canvas canvas, Size size) {
    final baseY = size.height * 0.71;
    final spacing = size.width * 0.09;
    final count = event == '3000m Steeplechase' ? 6 : 8;
    for (var i = 0; i < count; i++) {
      final x = size.width * 0.12 + (i * spacing);
      final active = i == 3;
      final bar = Paint()
        ..color = active
            ? accent.withValues(alpha: 0.92)
            : Colors.white.withValues(alpha: 0.52)
        ..strokeWidth = 4.0;
      final leg = Paint()
        ..color = Colors.white.withValues(alpha: 0.75)
        ..strokeWidth = 2.4;
      canvas.drawLine(
        Offset(x - 10, baseY + 16),
        Offset(x - 10, baseY - 14),
        leg,
      );
      canvas.drawLine(
        Offset(x + 10, baseY + 16),
        Offset(x + 10, baseY - 14),
        leg,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(x, baseY - 14), width: 24, height: 6),
          const Radius.circular(3),
        ),
        Paint()
          ..color = active
              ? accent.withValues(alpha: 0.86)
              : Colors.white.withValues(alpha: 0.42),
      );
      canvas.drawLine(
        Offset(x - 10, baseY - 14),
        Offset(x + 10, baseY - 14),
        bar,
      );
      canvas.drawLine(
        Offset(x - 10, baseY - 3),
        Offset(x + 10, baseY - 3),
        bar..strokeWidth = 2.2,
      );
    }

    if (event == '3000m Steeplechase') {
      final pit = Rect.fromLTWH(
        size.width * 0.68,
        size.height * 0.66,
        size.width * 0.18,
        size.height * 0.08,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(pit, const Radius.circular(12)),
        Paint()
          ..shader = LinearGradient(
            colors: <Color>[
              const Color(0xFF1A4B48).withValues(alpha: 0.92),
              const Color(0xFF3EA7D8).withValues(alpha: 0.84),
              const Color(0xFF0B2538).withValues(alpha: 0.96),
            ],
          ).createShader(pit),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(pit.deflate(6), const Radius.circular(10)),
        Paint()..color = Colors.white.withValues(alpha: 0.10),
      );
      canvas.drawLine(
        Offset(pit.left, pit.bottom),
        Offset(pit.right, pit.bottom - 12),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.42)
          ..strokeWidth = 2.2,
      );
    }
  }

  void _paintJumpOverlay(Canvas canvas, Size size) {
    final runway = Rect.fromLTWH(
      size.width * 0.10,
      size.height * 0.70,
      size.width * 0.52,
      size.height * 0.07,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(runway, const Radius.circular(999)),
      Paint()..color = Colors.white.withValues(alpha: 0.08),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(runway.left, runway.top + 4, runway.width * 0.76, 6),
        const Radius.circular(999),
      ),
      Paint()
        ..shader = LinearGradient(
          colors: <Color>[
            accent.withValues(alpha: 0.9),
            Colors.white.withValues(alpha: 0.24),
          ],
        ).createShader(runway),
    );
    if (event == 'High Jump') {
      final stand = Rect.fromLTWH(
        size.width * 0.72,
        size.height * 0.60,
        size.width * 0.16,
        size.height * 0.14,
      );
      canvas.drawLine(
        stand.topLeft,
        stand.bottomLeft,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.70)
          ..strokeWidth = 3,
      );
      canvas.drawLine(
        stand.topRight,
        stand.bottomRight,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.70)
          ..strokeWidth = 3,
      );
      canvas.drawLine(
        Offset(stand.left, stand.center.dy),
        Offset(stand.right, stand.center.dy),
        Paint()
          ..color = accent.withValues(alpha: 0.85)
          ..strokeWidth = 4,
      );
    } else if (event == 'Pole Vault') {
      final box = Rect.fromLTWH(
        size.width * 0.71,
        size.height * 0.66,
        size.width * 0.17,
        size.height * 0.08,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(box, const Radius.circular(8)),
        Paint()..color = Colors.white.withValues(alpha: 0.14),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(box.deflate(4), const Radius.circular(6)),
        Paint()..color = Colors.black.withValues(alpha: 0.38),
      );
      canvas.drawLine(
        Offset(box.left + 8, box.top + 8),
        Offset(box.right - 8, box.top + 8),
        Paint()
          ..color = accent.withValues(alpha: 0.82)
          ..strokeWidth = 3,
      );
    } else {
      final pit = Rect.fromLTWH(
        size.width * 0.66,
        size.height * 0.68,
        size.width * 0.20,
        size.height * 0.10,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(pit, const Radius.circular(14)),
        Paint()
          ..shader = LinearGradient(
            colors: <Color>[
              const Color(0xFFBCA16A).withValues(alpha: 0.92),
              const Color(0xFFD5C08C).withValues(alpha: 0.92),
            ],
          ).createShader(pit),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(pit.deflate(8), const Radius.circular(10)),
        Paint()..color = const Color(0xFF6E5733).withValues(alpha: 0.42),
      );
    }
  }

  void _paintThrowOverlay(Canvas canvas, Size size) {
    final circle = Offset(size.width * 0.28, size.height * 0.72);
    canvas.drawCircle(
      circle,
      size.shortestSide * 0.065,
      Paint()..color = Colors.white.withValues(alpha: 0.08),
    );
    canvas.drawCircle(
      circle,
      size.shortestSide * 0.052,
      Paint()
        ..shader =
            RadialGradient(
              colors: <Color>[
                accent.withValues(alpha: 0.58),
                const Color(0xFF1A2231).withValues(alpha: 0.92),
              ],
            ).createShader(
              Rect.fromCircle(center: circle, radius: size.shortestSide * 0.08),
            ),
    );
    if (event == 'Shot Put') {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            size.width * 0.34,
            size.height * 0.71,
            size.width * 0.09,
            4,
          ),
          const Radius.circular(999),
        ),
        Paint()..color = Colors.white.withValues(alpha: 0.72),
      );
    } else if (event == 'Discus') {
      final cage = Rect.fromLTWH(
        size.width * 0.16,
        size.height * 0.57,
        size.width * 0.22,
        size.height * 0.12,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(cage, const Radius.circular(16)),
        Paint()..color = Colors.white.withValues(alpha: 0.08),
      );
      canvas.drawArc(
        cage,
        math.pi * 0.04,
        math.pi * 0.92,
        false,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.22)
          ..strokeWidth = 2,
      );
    } else if (event == 'Hammer Throw') {
      final cage = Rect.fromLTWH(
        size.width * 0.14,
        size.height * 0.55,
        size.width * 0.26,
        size.height * 0.14,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(cage, const Radius.circular(16)),
        Paint()..color = Colors.white.withValues(alpha: 0.10),
      );
      canvas.drawArc(
        cage,
        math.pi * 0.05,
        math.pi * 0.88,
        false,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.18)
          ..strokeWidth = 2,
      );
    } else {
      final sector = Path()
        ..moveTo(circle.dx, circle.dy)
        ..lineTo(size.width * 0.88, size.height * 0.26)
        ..lineTo(size.width * 0.84, size.height * 0.24)
        ..close();
      canvas.drawPath(
        sector,
        Paint()..color = Colors.white.withValues(alpha: 0.05),
      );
      canvas.drawLine(
        circle,
        Offset(size.width * 0.92, size.height * 0.22),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.28)
          ..strokeWidth = 2,
      );
      canvas.drawLine(
        circle,
        Offset(size.width * 0.70, size.height * 0.18),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.28)
          ..strokeWidth = 2,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _AmbientArenaOverlayPainter oldDelegate) {
    return oldDelegate.event != event ||
        oldDelegate.mode != mode ||
        oldDelegate.accent != accent ||
        oldDelegate.pulse != pulse;
  }
}

class _Vec3 {
  final double x;
  final double y;
  final double z;

  const _Vec3(this.x, this.y, this.z);

  _Vec3 operator +(_Vec3 other) => _Vec3(x + other.x, y + other.y, z + other.z);
  _Vec3 operator -(_Vec3 other) => _Vec3(x - other.x, y - other.y, z - other.z);
  _Vec3 operator *(double factor) => _Vec3(x * factor, y * factor, z * factor);

  _Vec3 copyWith({double? x, double? y, double? z}) {
    return _Vec3(x ?? this.x, y ?? this.y, z ?? this.z);
  }

  double dot(_Vec3 other) => x * other.x + y * other.y + z * other.z;

  _Vec3 cross(_Vec3 other) {
    return _Vec3(
      (y * other.z) - (z * other.y),
      (z * other.x) - (x * other.z),
      (x * other.y) - (y * other.x),
    );
  }

  double get length => math.sqrt((x * x) + (y * y) + (z * z));

  _Vec3 normalized() {
    final len = length;
    if (len == 0) {
      return const _Vec3(0, 0, 0);
    }
    return _Vec3(x / len, y / len, z / len);
  }
}

class _ProjectedVertex {
  final Offset point;
  final double depth;

  const _ProjectedVertex(this.point, this.depth);
}

class _SceneFace {
  final List<_Vec3> vertices;
  final Color color;
  final double shade;

  const _SceneFace({
    required this.vertices,
    required this.color,
    required this.shade,
  });
}

class _SceneLine {
  final _Vec3 a;
  final _Vec3 b;
  final Color color;
  final double width;

  const _SceneLine({
    required this.a,
    required this.b,
    required this.color,
    required this.width,
  });
}

class _ProjectedFace {
  final List<_ProjectedVertex> points;
  final _SceneFace face;
  final double depth;

  const _ProjectedFace({
    required this.points,
    required this.face,
    required this.depth,
  });
}

class _ProjectedLine {
  final _ProjectedVertex a;
  final _ProjectedVertex b;
  final _SceneLine line;
  final double depth;

  const _ProjectedLine({
    required this.a,
    required this.b,
    required this.line,
    required this.depth,
  });
}

class _SceneDot {
  final _Vec3 position;
  final Color color;
  final double radius;

  const _SceneDot({
    required this.position,
    required this.color,
    required this.radius,
  });
}

class _ProjectedDot {
  final _ProjectedVertex point;
  final _SceneDot dot;
  final double depth;

  const _ProjectedDot({
    required this.point,
    required this.dot,
    required this.depth,
  });
}

class _Camera3D {
  final _Vec3 position;
  final _Vec3 target;
  final _Vec3 up;
  final double focalLength;
  late final _Vec3 _forward;
  late final _Vec3 _right;
  late final _Vec3 _trueUp;

  _Camera3D({
    required this.position,
    required this.target,
    required this.up,
    required this.focalLength,
  }) {
    _forward = (target - position).normalized();
    _right = _forward.cross(up).normalized();
    _trueUp = _right.cross(_forward).normalized();
  }

  _ProjectedVertex? project(_Vec3 point, Size size) {
    final rel = point - position;
    final cx = rel.dot(_right);
    final cy = rel.dot(_trueUp);
    final cz = rel.dot(_forward);
    if (cz <= 1.0) {
      return null;
    }
    final sx = (size.width / 2) + ((cx / cz) * focalLength);
    final sy = (size.height * 0.60) - ((cy / cz) * focalLength);
    return _ProjectedVertex(Offset(sx, sy), cz);
  }
}

class _BirdNestScene {
  final List<_SceneFace> faces;
  final List<_SceneLine> lines;
  final List<_SceneDot> dots;
  final _Camera3D camera;

  const _BirdNestScene({
    required this.faces,
    required this.lines,
    required this.dots,
    required this.camera,
  });
}

double? lerpDouble(double a, double b, double t) {
  return a + ((b - a) * t);
}

bool _isTimedEvent(String event) {
  return event == '60m' ||
      event == '100m' ||
      event == '200m' ||
      event == '300m' ||
      event == '400m' ||
      event == '800m' ||
      event == '1500m' ||
      event == '110m Hurdles' ||
      event == '300m Hurdles' ||
      event == '3000m Steeplechase';
}

List<String> _jumpPhaseLabelsForEvent(String event) {
  switch (event) {
    case 'Triple Jump':
      return const <String>['Hop', 'Step', 'Jump'];
    case 'Pole Vault':
      return const <String>['Run', 'Plant'];
    case 'High Jump':
      return const <String>['Curve', 'Pop'];
    case 'Long Jump':
    default:
      return const <String>['Approach'];
  }
}

_Window _jumpWindowForEvent(String event) {
  switch (event) {
    case 'Long Jump':
      return const _Window(0.72, 0.92);
    case 'Triple Jump':
      return const _Window(0.62, 0.86);
    case 'High Jump':
      return const _Window(0.76, 0.95);
    case 'Pole Vault':
      return const _Window(0.68, 0.90);
    default:
      return const _Window(0.70, 0.90);
  }
}

_Window _throwWindowForEvent(String event) {
  switch (event) {
    case 'Shot Put':
      return const _Window(0.74, 1.0);
    case 'Discus':
      return const _Window(0.80, 1.0);
    case 'Hammer Throw':
      return const _Window(0.85, 1.0);
    case 'Javelin':
    default:
      return const _Window(0.70, 1.0);
  }
}

Offset _trackPoint(Rect rect, double progress, {required int lane}) {
  final laneCount = 8;
  final laneGap = rect.height / (laneCount * 1.1);
  final maxDeflate = math.min(rect.width * 0.45, rect.height * 0.45);
  final deflateAmount = math.min(laneGap * (lane - 1.2), maxDeflate);
  final laneRect = rect.deflate(deflateAmount);
  if (laneRect.width <= 0 || laneRect.height <= 0) {
    return rect.center;
  }
  final path = Path()
    ..addRRect(
      RRect.fromRectAndRadius(
        laneRect,
        Radius.circular(math.max(1.0, laneRect.height / 2)),
      ),
    );
  final metrics = path.computeMetrics().toList();
  if (metrics.isEmpty) {
    return rect.center;
  }
  final metric = metrics.first;
  final tangent = metric.getTangentForOffset(
    metric.length * progress.clamp(0.0, 1.0).toDouble(),
  );
  return tangent?.position ?? rect.center;
}

// --- MONETIZATION HELPER METHODS & WIDGETS ---

extension _RaceStateMonetization on _RaceSimulatorScreenState {
  Widget _buildLimitReachedButtonsPanel() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.redAccent.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.redAccent.withValues(alpha: 0.3)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Icon(
                Icons.warning_amber_rounded,
                color: Colors.redAccent,
                size: 16,
              ),
              const SizedBox(width: 6),
              Text(
                'Denní limit startů dosažen!',
                style: const TextStyle(
                  color: Colors.redAccent,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: _handleShowAd,
            icon: const Icon(Icons.play_circle_outline, color: Colors.white),
            label: Text('Sledovat reklamu (+3 starty)'.tr()),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF1E88E5),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: Container(
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: <Color>[Color(0xFFFFD700), Color(0xFFFFA500)],
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: ElevatedButton.icon(
              onPressed: _showProPaywall,
              icon: const Icon(Icons.star, color: Color(0xFF07182F)),
              label: Text(
                'Aktivovat Runcyra PRO (Bez limitů)',
                style: const TextStyle(
                  color: Color(0xFF07182F),
                  fontWeight: FontWeight.w900,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.transparent,
                shadowColor: Colors.transparent,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          ),
        ),
      ],
    );
  }

  void _triggerParticleExplosion() {
    late OverlayEntry entry;
    entry = OverlayEntry(
      builder: (context) => ParticleExplosionOverlay(
        onFinished: () {
          entry.remove();
        },
      ),
    );
    Overlay.of(context).insert(entry);
  }

  Future<void> _handleShowAd() async {
    final success = await RewardedAdService.instance.showRewardedAd(
      onRewardEarned: () async {
        final updated = _athlete.grantExtraDailyPlays(_selectedEvent, 3);
        updateAthlete(updated);
        await GameModeService().saveAthlete(updated);
        _triggerParticleExplosion();
      },
    );

    if (!success && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Video reklama není momentálně k dispozici. Zkus to prosím za chvíli.',
          ),
        ),
      );
    }
  }

  void _showProPaywall() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return ProPaywallSheet(
          onPurchaseCompleted: () async {
            try {
              final profileService = UserProfileService();
              final profile = await profileService.getProfile();
              final isProUser =
                  profile.isPro; // Evaluates if tier == SubscriptionTier.pro

              final updatedAthlete = _athlete.copyWith(isPro: isProUser);
              updateAthlete(updatedAthlete);
              await GameModeService().saveAthlete(updatedAthlete);
            } catch (e, st) {
              unawaited(
                CrashReportingService.instance.recordError(
                  e,
                  st,
                  reason: 'race_simulator_screen_error',
                ),
              );
            }
          },
        );
      },
    );
  }
}
