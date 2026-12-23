import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../models/training_plan.dart';
import '../../utils/formatters.dart';

enum IntervalPhase { warmup, work, recovery, cooldown, completed }

@immutable
class IntervalWorkoutPreset {
  const IntervalWorkoutPreset({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.repetitions,
    this.workDistanceMeters,
    this.workDuration,
    required this.recoveryDuration,
    this.warmupDuration = Duration.zero,
    this.cooldownDuration = Duration.zero,
    this.targetPaceLabel,
  }) : assert(
         (workDistanceMeters != null && workDistanceMeters > 0) ||
             workDuration != null,
         'Interval preset must define workDistanceMeters or workDuration',
       );

  final String id;
  final String name;
  final String subtitle;
  final int repetitions;
  final int? workDistanceMeters;
  final Duration? workDuration;
  final Duration recoveryDuration;
  final Duration warmupDuration;
  final Duration cooldownDuration;
  final String? targetPaceLabel;

  bool get isDistanceBased =>
      workDistanceMeters != null && workDistanceMeters! > 0;

  static const List<IntervalWorkoutPreset> builtInPresets = [
    IntervalWorkoutPreset(
      id: '8x400',
      name: '8 × 400 m',
      subtitle: 'Rychlost • 90 s meziklus',
      repetitions: 8,
      workDistanceMeters: 400,
      recoveryDuration: Duration(seconds: 90),
      targetPaceLabel: '3:35–3:50 /km',
    ),
    IntervalWorkoutPreset(
      id: '5x1000',
      name: '5 × 1 km',
      subtitle: 'VO2 Max • 2 min meziklus',
      repetitions: 5,
      workDistanceMeters: 1000,
      recoveryDuration: Duration(minutes: 2),
      targetPaceLabel: '3:55–4:10 /km',
    ),
    IntervalWorkoutPreset(
      id: '10x1min',
      name: '10 × 1 min',
      subtitle: 'Fartlek • 1 min volně',
      repetitions: 10,
      workDuration: Duration(minutes: 1),
      recoveryDuration: Duration(minutes: 1),
      targetPaceLabel: 'Rychle / Volně',
    ),
    IntervalWorkoutPreset(
      id: '4x4min',
      name: '4 × 4 min',
      subtitle: 'Norské 4×4 • 3 min meziklus',
      repetitions: 4,
      workDuration: Duration(minutes: 4),
      recoveryDuration: Duration(minutes: 3),
      targetPaceLabel: '85–95 % TF max',
    ),
  ];

  /// Builds an [IntervalWorkoutPreset] from a [PlannedWorkout], preferring its
  /// structured [PlannedWorkout.intervals] and falling back to parsing `RxD`
  /// interval patterns (e.g. `8x400m`, `5×1 km`, `4x4 min`) from title/description.
  static IntervalWorkoutPreset? fromPlannedWorkout(PlannedWorkout workout) {
    final segments = workout.intervals;
    if (segments != null && segments.isNotEmpty) {
      final first = segments.first;
      final workMeters = (first.distance * 1000).round();
      if (workMeters > 0) {
        final paceLabel = first.paceSeconds > 0
            ? '${RunCyraFormatters.formatPaceSeconds(first.paceSeconds.toDouble(), respectUnitPreference: false)} /km'
            : null;
        return IntervalWorkoutPreset(
          id: 'planned_${workout.id}',
          name: workout.title,
          subtitle:
              '${segments.length} × $workMeters m • ${first.restSeconds} s',
          repetitions: segments.length,
          workDistanceMeters: workMeters,
          recoveryDuration: Duration(
            seconds: first.restSeconds > 0 ? first.restSeconds : 60,
          ),
          targetPaceLabel: paceLabel,
        );
      }
    }
    if (workout.type != TrainingType.intervals) return null;
    return _parseFromText(
      id: 'planned_${workout.id}',
      title: workout.title,
      details: workout.description ?? '',
      targetPaceLabel: workout.targetPaceSeconds != null
          ? '${RunCyraFormatters.formatPaceSeconds(workout.targetPaceSeconds, respectUnitPreference: false)} /km'
          : null,
    );
  }

  /// Builds an [IntervalWorkoutPreset] from a [CoachWorkout] by parsing
  /// structured `RxD` distance or duration expressions in [CoachWorkout.structure]
  /// or [CoachWorkout.title].
  static IntervalWorkoutPreset? fromCoachWorkout(CoachWorkout workout) {
    if (workout.type != TrainingType.intervals) return null;
    return _parseFromText(
      id: 'coach_${workout.id}',
      title: workout.title,
      details: workout.structure,
      targetPaceLabel: workout.intensityLabel.isNotEmpty
          ? workout.intensityLabel
          : null,
    );
  }

  static IntervalWorkoutPreset? _parseFromText({
    required String id,
    required String title,
    required String details,
    String? targetPaceLabel,
  }) {
    final combined = '$details $title';
    final pattern = RegExp(
      r'(\d{1,2})\s*[x×X]\s*(\d+(?:[.,]\d+)?)\s*(km|m|min|sec|sek|s)\b',
      caseSensitive: false,
    );
    final match = pattern.firstMatch(combined);
    if (match == null) return null;

    final reps = int.tryParse(match.group(1) ?? '');
    final valueRaw = (match.group(2) ?? '').replaceAll(',', '.');
    final value = double.tryParse(valueRaw);
    final unit = (match.group(3) ?? '').toLowerCase();
    if (reps == null || reps <= 0 || value == null || value <= 0) {
      return null;
    }

    // Parse warm-up and cool-down explicitly so cool-down durations are never
    // mistaken for per-rep recovery.
    Duration parsePhaseDuration(String phasePattern) {
      final before = RegExp(
        r'(\d{1,3})\s*(min|m|s|sec|sek)\b[^.;,]{0,20}(?:' + phasePattern + r')',
        caseSensitive: false,
      ).firstMatch(combined);
      final after = RegExp(
        r'(?:' +
            phasePattern +
            r')[^.;,\d]{0,16}(\d{1,3})\s*(min|m|s|sec|sek)\b',
        caseSensitive: false,
      ).firstMatch(combined);
      final hit = before ?? after;
      if (hit == null) return Duration.zero;
      final amount = int.tryParse(hit.group(1) ?? '');
      final hitUnit = (hit.group(2) ?? '').toLowerCase();
      if (amount == null || amount <= 0) return Duration.zero;
      return hitUnit.startsWith('min') || hitUnit == 'm'
          ? Duration(minutes: amount)
          : Duration(seconds: amount);
    }

    final warmup = parsePhaseDuration(r'warm[\s-]?up|warmup|rozklus|zahřátí');
    final cooldown = parsePhaseDuration(
      r'cool[\s-]?down|cooldown|výklus|vyklus|zklidnění',
    );

    // Strip any cool-down clause from the trailing text before looking for recovery.
    var tail = combined.substring(match.end);
    tail = tail.replaceAll(
      RegExp(
        r'(?:cool[\s-]?down|cooldown|výklus|vyklus|zklidnění)[^.;,]{0,28}',
        caseSensitive: false,
      ),
      ' ',
    );
    tail = tail.replaceAll(
      RegExp(
        r'\d{1,3}\s*(?:min|m|s|sec|sek)\b[^.;,]{0,20}(?:cool[\s-]?down|cooldown|výklus|vyklus|zklidnění)',
        caseSensitive: false,
      ),
      ' ',
    );

    // Only accept recovery durations paired with explicit recovery keywords.
    var recovery = const Duration(seconds: 90);
    final restBefore = RegExp(
      r'(\d{1,3})\s*(s|sec|sek|min)\b[^.;,]{0,20}(?:rest|recovery|rec|jog|easy|meziklus|pauza|volně|odpočinek)',
      caseSensitive: false,
    ).firstMatch(tail);
    final restAfter = RegExp(
      r'(?:rest|recovery|rec|jog|easy|meziklus|pauza|volně|odpočinek)[^.;,\d]{0,16}(\d{1,3})\s*(s|sec|sek|min)\b',
      caseSensitive: false,
    ).firstMatch(tail);
    final restMatch = restBefore ?? restAfter;
    if (restMatch != null) {
      final restVal = int.tryParse(restMatch.group(1) ?? '');
      final restUnit = (restMatch.group(2) ?? '').toLowerCase();
      if (restVal != null && restVal > 0) {
        recovery = restUnit.startsWith('min')
            ? Duration(minutes: restVal)
            : Duration(seconds: restVal);
      }
    }

    if (unit == 'km' || unit == 'm') {
      final meters = (unit == 'km' ? value * 1000 : value).round();
      if (meters <= 0) return null;
      return IntervalWorkoutPreset(
        id: id,
        name: title,
        subtitle: '$reps × $meters m',
        repetitions: reps,
        workDistanceMeters: meters,
        recoveryDuration: recovery,
        warmupDuration: warmup,
        cooldownDuration: cooldown,
        targetPaceLabel: targetPaceLabel,
      );
    }

    final workDuration = unit == 'min'
        ? Duration(seconds: (value * 60).round())
        : Duration(seconds: value.round());
    if (workDuration.inSeconds <= 0) return null;
    return IntervalWorkoutPreset(
      id: id,
      name: title,
      subtitle: '$reps × $valueRaw $unit',
      repetitions: reps,
      workDuration: workDuration,
      recoveryDuration: recovery,
      warmupDuration: warmup,
      cooldownDuration: cooldown,
      targetPaceLabel: targetPaceLabel,
    );
  }
}

@immutable
class IntervalTransitionEvent {
  const IntervalTransitionEvent({
    required this.previousPhase,
    required this.newPhase,
    required this.repetitionIndex,
    required this.totalRepetitions,
    required this.announcementText,
    this.shouldMarkLap = false,
  });

  final IntervalPhase previousPhase;
  final IntervalPhase newPhase;
  final int repetitionIndex;
  final int totalRepetitions;
  final String announcementText;
  final bool shouldMarkLap;
}

class LiveIntervalController extends ChangeNotifier {
  IntervalWorkoutPreset? _selectedPreset;
  IntervalPhase _phase = IntervalPhase.work;
  int _currentRepetition = 1;
  bool _isStarted = false;

  double _phaseDistanceDoneMeters = 0.0;
  Duration _phaseElapsed = Duration.zero;
  double? _lastDistanceKm;
  Duration? _lastMovingElapsed;
  int? _lastCountdownSecondEmitted;
  bool _distanceWarningEmitted = false;

  void Function(int secondsRemaining, IntervalPhase upcomingPhase)?
  onCountdownTick;
  void Function(int metersRemaining)? onDistanceWarning;

  IntervalWorkoutPreset? get selectedPreset => _selectedPreset;
  IntervalPhase get phase => _phase;
  int get currentRepetition => _currentRepetition;
  bool get isStarted => _isStarted;
  bool get hasPreset => _selectedPreset != null;
  bool get isActive =>
      _selectedPreset != null &&
      _isStarted &&
      _phase != IntervalPhase.completed;
  bool get isCompleted =>
      _selectedPreset != null &&
      _isStarted &&
      _phase == IntervalPhase.completed;

  double get phaseDistanceDoneMeters => _phaseDistanceDoneMeters;
  Duration get phaseElapsed => _phaseElapsed;

  String get phaseTitle {
    switch (_phase) {
      case IntervalPhase.warmup:
        return 'ROZKLUS';
      case IntervalPhase.work:
        return 'ÚSEK';
      case IntervalPhase.recovery:
        return 'MEZIKLUS';
      case IntervalPhase.cooldown:
        return 'VÝKLUS';
      case IntervalPhase.completed:
        return 'HOTOVO';
    }
  }

  Color get phaseAccentColor {
    switch (_phase) {
      case IntervalPhase.warmup:
        return const Color(0xFF38BDF8);
      case IntervalPhase.work:
        return const Color(0xFFFF5E3A);
      case IntervalPhase.recovery:
        return const Color(0xFF30D158);
      case IntervalPhase.cooldown:
        return const Color(0xFF5AC8FA);
      case IntervalPhase.completed:
        return const Color(0xFF34C759);
    }
  }

  String get phaseCounterLabel {
    final preset = _selectedPreset;
    if (preset == null) return '';
    if (_phase == IntervalPhase.completed) {
      return '${preset.repetitions} / ${preset.repetitions} úseků';
    }
    return '$_currentRepetition / ${preset.repetitions}';
  }

  double get phaseProgress {
    final preset = _selectedPreset;
    if (preset == null) return 0.0;
    if (!_isStarted) return 0.0;
    if (_phase == IntervalPhase.completed) return 1.0;

    if (_phase == IntervalPhase.work && preset.isDistanceBased) {
      final target = preset.workDistanceMeters!.toDouble();
      return (_phaseDistanceDoneMeters / target).clamp(0.0, 1.0);
    }

    final targetDuration = _currentTargetDuration(preset);
    if (targetDuration == null || targetDuration.inMilliseconds <= 0) {
      return 0.0;
    }
    return (_phaseElapsed.inMilliseconds / targetDuration.inMilliseconds).clamp(
      0.0,
      1.0,
    );
  }

  String get remainingLabel {
    final preset = _selectedPreset;
    if (preset == null) return '--';
    if (_phase == IntervalPhase.completed) return '00:00';

    if (_phase == IntervalPhase.work && preset.isDistanceBased) {
      final target = preset.workDistanceMeters!;
      final remaining = math.max(
        0,
        (target - _phaseDistanceDoneMeters).round(),
      );
      return '$remaining m';
    }

    final targetDuration = _currentTargetDuration(preset) ?? Duration.zero;
    final remainingSeconds = math.max(
      0,
      targetDuration.inSeconds - _phaseElapsed.inSeconds,
    );
    return _formatDurationSeconds(remainingSeconds);
  }

  void selectPreset(IntervalWorkoutPreset? preset) {
    _selectedPreset = preset;
    _resetInternal();
    notifyListeners();
  }

  void start({
    double initialDistanceKm = 0.0,
    Duration initialElapsed = Duration.zero,
  }) {
    final preset = _selectedPreset;
    if (preset == null) return;
    _isStarted = true;
    _currentRepetition = 1;
    _phase = preset.warmupDuration > Duration.zero
        ? IntervalPhase.warmup
        : IntervalPhase.work;
    _phaseDistanceDoneMeters = 0.0;
    _phaseElapsed = Duration.zero;
    _lastDistanceKm = initialDistanceKm;
    _lastMovingElapsed = initialElapsed;
    _lastCountdownSecondEmitted = null;
    _distanceWarningEmitted = false;
    notifyListeners();
  }

  void reset() {
    _resetInternal();
    notifyListeners();
  }

  IntervalTransitionEvent? updateProgress({
    required double totalDistanceKm,
    required Duration movingElapsed,
    required bool isPaused,
  }) {
    final preset = _selectedPreset;
    if (preset == null || !_isStarted || _phase == IntervalPhase.completed) {
      _lastDistanceKm = totalDistanceKm;
      _lastMovingElapsed = movingElapsed;
      return null;
    }

    if (isPaused) {
      _lastDistanceKm = totalDistanceKm;
      _lastMovingElapsed = movingElapsed;
      return null;
    }

    final prevDistKm = _lastDistanceKm ?? totalDistanceKm;
    final prevElapsed = _lastMovingElapsed ?? movingElapsed;
    final deltaMeters = math.max(0.0, (totalDistanceKm - prevDistKm) * 1000.0);
    final deltaDuration = movingElapsed > prevElapsed
        ? movingElapsed - prevElapsed
        : Duration.zero;

    _lastDistanceKm = totalDistanceKm;
    _lastMovingElapsed = movingElapsed;

    _phaseDistanceDoneMeters += deltaMeters;
    _phaseElapsed += deltaDuration;

    final bool phaseDone;
    if (_phase == IntervalPhase.work && preset.isDistanceBased) {
      phaseDone = _phaseDistanceDoneMeters >= preset.workDistanceMeters!;
    } else {
      final targetDuration = _currentTargetDuration(preset);
      phaseDone = targetDuration != null && _phaseElapsed >= targetDuration;
    }

    if (!phaseDone) {
      if (_phase == IntervalPhase.work && preset.isDistanceBased) {
        final targetMeters = preset.workDistanceMeters!;
        final remainingMeters = targetMeters - _phaseDistanceDoneMeters;
        if (targetMeters >= 100 &&
            remainingMeters <= 50.0 &&
            remainingMeters > 0.0 &&
            !_distanceWarningEmitted) {
          _distanceWarningEmitted = true;
          onDistanceWarning?.call(math.max(1, remainingMeters.round()));
        }
      } else {
        final targetDuration = _currentTargetDuration(preset);
        if (targetDuration != null) {
          final remainingSec = math.max(
            0,
            targetDuration.inSeconds - _phaseElapsed.inSeconds,
          );
          if (remainingSec >= 1 &&
              remainingSec <= 3 &&
              remainingSec != _lastCountdownSecondEmitted) {
            _lastCountdownSecondEmitted = remainingSec;
            onCountdownTick?.call(remainingSec, _nextPhaseAfter(preset));
          }
        }
      }
      notifyListeners();
      return null;
    }

    return _advancePhase(preset);
  }

  IntervalTransitionEvent? skipToNextPhase({
    required double totalDistanceKm,
    required Duration movingElapsed,
  }) {
    final preset = _selectedPreset;
    if (preset == null || !_isStarted || _phase == IntervalPhase.completed) {
      return null;
    }
    _lastDistanceKm = totalDistanceKm;
    _lastMovingElapsed = movingElapsed;
    return _advancePhase(preset);
  }

  IntervalTransitionEvent _advancePhase(IntervalWorkoutPreset preset) {
    final prev = _phase;
    var shouldMarkLap = false;

    if (prev == IntervalPhase.warmup) {
      _phase = IntervalPhase.work;
      _currentRepetition = 1;
    } else if (prev == IntervalPhase.work) {
      shouldMarkLap = true;
      if (_currentRepetition < preset.repetitions) {
        if (preset.recoveryDuration > Duration.zero) {
          _phase = IntervalPhase.recovery;
        } else {
          _currentRepetition += 1;
          _phase = IntervalPhase.work;
        }
      } else {
        if (preset.cooldownDuration > Duration.zero) {
          _phase = IntervalPhase.cooldown;
        } else {
          _phase = IntervalPhase.completed;
        }
      }
    } else if (prev == IntervalPhase.recovery) {
      _currentRepetition += 1;
      _phase = IntervalPhase.work;
    } else if (prev == IntervalPhase.cooldown) {
      _phase = IntervalPhase.completed;
    }

    _phaseDistanceDoneMeters = 0.0;
    _phaseElapsed = Duration.zero;
    _lastCountdownSecondEmitted = null;
    _distanceWarningEmitted = false;

    final event = IntervalTransitionEvent(
      previousPhase: prev,
      newPhase: _phase,
      repetitionIndex: _currentRepetition,
      totalRepetitions: preset.repetitions,
      announcementText: _buildTransitionCue(preset, _phase),
      shouldMarkLap: shouldMarkLap,
    );
    notifyListeners();
    return event;
  }

  Duration? _currentTargetDuration(IntervalWorkoutPreset preset) {
    switch (_phase) {
      case IntervalPhase.warmup:
        return preset.warmupDuration;
      case IntervalPhase.work:
        return preset.workDuration;
      case IntervalPhase.recovery:
        return preset.recoveryDuration;
      case IntervalPhase.cooldown:
        return preset.cooldownDuration;
      case IntervalPhase.completed:
        return Duration.zero;
    }
  }

  String _buildTransitionCue(IntervalWorkoutPreset preset, IntervalPhase next) {
    switch (next) {
      case IntervalPhase.warmup:
        return 'Rozklus ${_formatDurationText(preset.warmupDuration)}.';
      case IntervalPhase.work:
        final workLabel = preset.isDistanceBased
            ? '${preset.workDistanceMeters} metrů'
            : _formatDurationText(preset.workDuration!);
        return 'Úsek $_currentRepetition z ${preset.repetitions} ($workLabel). Jdeme!';
      case IntervalPhase.recovery:
        return 'Meziklus ${_formatDurationText(preset.recoveryDuration)}. Zvolni.';
      case IntervalPhase.cooldown:
        return 'Výklus ${_formatDurationText(preset.cooldownDuration)}.';
      case IntervalPhase.completed:
        return 'Intervalový trénink ${preset.name} dokončen! Skvělá práce.';
    }
  }

  String _formatDurationText(Duration duration) {
    final secs = duration.inSeconds;
    if (secs >= 60 && secs % 60 == 0) {
      final mins = secs ~/ 60;
      return '$mins min';
    }
    return '$secs s';
  }

  String _formatDurationSeconds(int totalSeconds) {
    final mins = totalSeconds ~/ 60;
    final secs = totalSeconds % 60;
    return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  void _resetInternal() {
    _isStarted = false;
    _currentRepetition = 1;
    _phase =
        _selectedPreset?.warmupDuration != null &&
            _selectedPreset!.warmupDuration > Duration.zero
        ? IntervalPhase.warmup
        : IntervalPhase.work;
    _phaseDistanceDoneMeters = 0.0;
    _phaseElapsed = Duration.zero;
    _lastDistanceKm = null;
    _lastMovingElapsed = null;
    _lastCountdownSecondEmitted = null;
    _distanceWarningEmitted = false;
  }

  IntervalPhase _nextPhaseAfter(IntervalWorkoutPreset preset) {
    switch (_phase) {
      case IntervalPhase.warmup:
        return IntervalPhase.work;
      case IntervalPhase.work:
        if (_currentRepetition < preset.repetitions) {
          return preset.recoveryDuration > Duration.zero
              ? IntervalPhase.recovery
              : IntervalPhase.work;
        }
        return preset.cooldownDuration > Duration.zero
            ? IntervalPhase.cooldown
            : IntervalPhase.completed;
      case IntervalPhase.recovery:
        return IntervalPhase.work;
      case IntervalPhase.cooldown:
      case IntervalPhase.completed:
        return IntervalPhase.completed;
    }
  }
}
