import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../models/training_plan.dart';
import '../../models/training_session.dart';
import '../crash_reporting_service.dart';
import '../garmin/garmin_fit_encoder.dart';
import '../garmin/garmin_service.dart';
import '../native/watch_connectivity_service.dart';
import '../../utils/formatters.dart';

enum WearableDeviceType {
  garminConnect,
  appleWatch,
  polarFlow,
  corosApp,
  suuntoCloud,
}

enum WorkoutStepType { warmup, interval, recovery, cooldown, rest, repeat }

enum TargetType { pace, heartRateZone, powerWatts, cadence, open }

class StructuredWorkoutStep {
  final String id;
  final WorkoutStepType stepType;
  final String name;
  final double? distanceMeters;
  final int? durationSeconds;
  final TargetType targetType;
  final double? targetLow;
  final double? targetHigh;
  final int repeatCount;

  const StructuredWorkoutStep({
    required this.id,
    required this.stepType,
    required this.name,
    this.distanceMeters,
    this.durationSeconds,
    this.targetType = TargetType.pace,
    this.targetLow,
    this.targetHigh,
    this.repeatCount = 1,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'stepType': stepType.name,
    'name': name,
    'distanceMeters': distanceMeters,
    'durationSeconds': durationSeconds,
    'targetType': targetType.name,
    'targetLow': targetLow,
    'targetHigh': targetHigh,
    'repeatCount': repeatCount,
  };

  factory StructuredWorkoutStep.fromJson(Map<String, dynamic> json) {
    return StructuredWorkoutStep(
      id:
          json['id'] as String? ??
          'step_${DateTime.now().microsecondsSinceEpoch}',
      stepType: WorkoutStepType.values.firstWhere(
        (e) => e.name == json['stepType'],
        orElse: () => WorkoutStepType.interval,
      ),
      name: json['name'] as String? ?? 'Běh',
      distanceMeters: (json['distanceMeters'] as num?)?.toDouble(),
      durationSeconds: (json['durationSeconds'] as num?)?.toInt(),
      targetType: TargetType.values.firstWhere(
        (e) => e.name == json['targetType'],
        orElse: () => TargetType.open,
      ),
      targetLow: (json['targetLow'] as num?)?.toDouble(),
      targetHigh: (json['targetHigh'] as num?)?.toDouble(),
      repeatCount: (json['repeatCount'] as num?)?.toInt() ?? 1,
    );
  }

  /// Human readable target description (e.g. "4:00 - 4:20 min/km" or "140 - 160 bpm")
  String get targetDescription {
    switch (targetType) {
      case TargetType.pace:
        if (targetLow == null && targetHigh == null) return 'Volné tempo';
        final lowSec = (targetLow ?? 240.0).round();
        final highSec = (targetHigh ?? 300.0).round();
        final fastSec = math.min(lowSec, highSec);
        final slowSec = math.max(lowSec, highSec);
        return '${_formatPace(fastSec)} - ${_formatPace(slowSec)} /km';
      case TargetType.heartRateZone:
        if (targetLow == null && targetHigh == null) return 'Zóna 2';
        return '${targetLow?.round() ?? 120} - ${targetHigh?.round() ?? 160} bpm';
      case TargetType.powerWatts:
        return '${targetLow?.round() ?? 200} - ${targetHigh?.round() ?? 320} W';
      case TargetType.cadence:
        return '${targetLow?.round() ?? 165} - ${targetHigh?.round() ?? 185} spm';
      case TargetType.open:
        return 'Bez limitu (pocit)';
    }
  }

  String _formatPace(int totalSeconds) {
    return RunCyraFormatters.formatPaceSeconds(
      totalSeconds.toDouble(),
      fallback: '0:00',
      respectUnitPreference: false,
    );
  }
}

class WearableStructuredWorkout {
  final String id;
  final String title;
  final String description;
  final TrainingType sportType;
  final DateTime scheduledDate;
  final List<StructuredWorkoutStep> steps;

  const WearableStructuredWorkout({
    required this.id,
    required this.title,
    required this.description,
    required this.sportType,
    required this.scheduledDate,
    required this.steps,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'description': description,
    'sportType': sportType.name,
    'scheduledDate': scheduledDate.toIso8601String(),
    'steps': steps.map((s) => s.toJson()).toList(),
  };

  factory WearableStructuredWorkout.fromJson(Map<String, dynamic> json) {
    return WearableStructuredWorkout(
      id:
          json['id'] as String? ??
          'wkt_${DateTime.now().millisecondsSinceEpoch}',
      title: json['title'] as String? ?? 'Běžecký trénink',
      description: json['description'] as String? ?? '',
      sportType: TrainingType.values.firstWhere(
        (e) => e.name == json['sportType'],
        orElse: () => TrainingType.easyRun,
      ),
      scheduledDate: json['scheduledDate'] != null
          ? DateTime.tryParse(json['scheduledDate'] as String) ?? DateTime.now()
          : DateTime.now(),
      steps: (json['steps'] as List<dynamic>? ?? const [])
          .map((s) => StructuredWorkoutStep.fromJson(s as Map<String, dynamic>))
          .toList(),
    );
  }

  /// Total calculated distance in kilometers
  double get totalDistanceKm {
    double totalMeters = 0.0;
    for (final s in steps) {
      final stepDistance =
          s.distanceMeters ??
          ((s.durationSeconds ?? 0) *
              (s.targetLow != null ? (1000.0 / s.targetLow!) : 2.8));
      totalMeters += stepDistance * s.repeatCount;
    }
    return (totalMeters / 1000.0);
  }

  /// Total estimated duration
  Duration get totalEstimatedDuration {
    int totalSeconds = 0;
    for (final s in steps) {
      if (s.durationSeconds != null) {
        totalSeconds += s.durationSeconds! * s.repeatCount;
      } else if (s.distanceMeters != null) {
        final pace = s.targetLow ?? 300.0; // 5:00/km default
        final stepSeconds = (s.distanceMeters! / 1000.0) * pace;
        totalSeconds += (stepSeconds * s.repeatCount).round();
      } else {
        totalSeconds += 300 * s.repeatCount;
      }
    }
    return Duration(seconds: totalSeconds);
  }

  /// Generates the official Garmin Connect Training API Workout JSON Schema
  /// Exactly matches Garmin's WorkoutDTO, ExecutableStepDTO, and RepeatGroupDTO.
  Map<String, dynamic> toGarminConnectPayload() {
    final List<Map<String, dynamic>> workoutSteps = [];
    int stepIdCounter = 1;

    int i = 0;
    while (i < steps.length) {
      final s = steps[i];

      // Check for paired repeat loop (e.g. interval work + recovery)
      if (s.repeatCount > 1 &&
          i + 1 < steps.length &&
          steps[i + 1].repeatCount == s.repeatCount &&
          steps[i + 1].stepType == WorkoutStepType.recovery) {
        final intervalStep = s;
        final recoveryStep = steps[i + 1];

        workoutSteps.add({
          'type': 'RepeatGroupDTO',
          'stepId': stepIdCounter++,
          'stepOrder': workoutSteps.length + 1,
          'stepType': {'stepTypeId': 6, 'stepTypeKey': 'repeat'},
          'numberOfIterations': s.repeatCount,
          'smartRepeat': false,
          'workoutSteps': [
            _buildGarminExecutableStep(intervalStep, stepIdCounter++),
            _buildGarminExecutableStep(recoveryStep, stepIdCounter++),
          ],
        });
        i += 2;
      } else if (s.repeatCount > 1) {
        // Single repeated step
        workoutSteps.add({
          'type': 'RepeatGroupDTO',
          'stepId': stepIdCounter++,
          'stepOrder': workoutSteps.length + 1,
          'stepType': {'stepTypeId': 6, 'stepTypeKey': 'repeat'},
          'numberOfIterations': s.repeatCount,
          'smartRepeat': false,
          'workoutSteps': [_buildGarminExecutableStep(s, stepIdCounter++)],
        });
        i += 1;
      } else {
        workoutSteps.add(_buildGarminExecutableStep(s, stepIdCounter++));
        i += 1;
      }
    }

    return {
      'workoutId': null,
      'workoutName': title,
      'description': description.isNotEmpty
          ? description
          : 'Runcyra strukturovaný běžecký trénink',
      'sportType': {'sportTypeId': 1, 'sportTypeKey': 'running'},
      'subSportType': {'subSportTypeId': 1, 'subSportTypeKey': 'generic'},
      'workoutSegments': [
        {
          'segmentOrder': 1,
          'sportType': {'sportTypeId': 1, 'sportTypeKey': 'running'},
          'workoutSteps': workoutSteps,
        },
      ],
    };
  }

  Map<String, dynamic> _buildGarminExecutableStep(
    StructuredWorkoutStep step,
    int stepId,
  ) {
    // 1. Step Type
    final Map<String, dynamic> stepTypeObj;
    switch (step.stepType) {
      case WorkoutStepType.warmup:
        stepTypeObj = {'stepTypeId': 1, 'stepTypeKey': 'warmup'};
        break;
      case WorkoutStepType.cooldown:
        stepTypeObj = {'stepTypeId': 2, 'stepTypeKey': 'cooldown'};
        break;
      case WorkoutStepType.recovery:
        stepTypeObj = {'stepTypeId': 4, 'stepTypeKey': 'recovery'};
        break;
      case WorkoutStepType.rest:
        stepTypeObj = {'stepTypeId': 5, 'stepTypeKey': 'rest'};
        break;
      case WorkoutStepType.repeat:
      case WorkoutStepType.interval:
        stepTypeObj = {'stepTypeId': 3, 'stepTypeKey': 'interval'};
        break;
    }

    // 2. End Condition
    final Map<String, dynamic> conditionObj;
    final double? conditionVal;
    if (step.distanceMeters != null && step.distanceMeters! > 0) {
      conditionObj = {'conditionTypeId': 3, 'conditionTypeKey': 'distance'};
      conditionVal = step.distanceMeters;
    } else if (step.durationSeconds != null && step.durationSeconds! > 0) {
      conditionObj = {'conditionTypeId': 2, 'conditionTypeKey': 'time'};
      conditionVal = step.durationSeconds!.toDouble();
    } else {
      conditionObj = {'conditionTypeId': 1, 'conditionTypeKey': 'lap.button'};
      conditionVal = null;
    }

    // 3. Target Type and Values
    final Map<String, dynamic> targetObj;
    double? lowVal;
    double? highVal;

    switch (step.targetType) {
      case TargetType.pace:
        targetObj = {'targetTypeId': 1, 'targetTypeKey': 'speed'};
        final fastPace = (step.targetLow ?? 240.0).clamp(60.0, 1200.0);
        final slowPace = (step.targetHigh ?? 300.0).clamp(60.0, 1200.0);
        final minP = math.min(fastPace, slowPace);
        final maxP = math.max(fastPace, slowPace);
        // In Garmin, targetValueLow is the slower speed (m/s), high is faster speed (m/s)
        lowVal = double.parse((1000.0 / maxP).toStringAsFixed(3));
        highVal = double.parse((1000.0 / minP).toStringAsFixed(3));
        break;

      case TargetType.heartRateZone:
        targetObj = {'targetTypeId': 4, 'targetTypeKey': 'heart.rate'};
        final hrL = (step.targetLow ?? 120.0).roundToDouble();
        final hrH = (step.targetHigh ?? 160.0).roundToDouble();
        lowVal = math.min(hrL, hrH);
        highVal = math.max(hrL, hrH);
        break;

      case TargetType.cadence:
        targetObj = {'targetTypeId': 2, 'targetTypeKey': 'cadence'};
        final cL = (step.targetLow ?? 160.0).roundToDouble();
        final cH = (step.targetHigh ?? 185.0).roundToDouble();
        lowVal = math.min(cL, cH);
        highVal = math.max(cL, cH);
        break;

      case TargetType.powerWatts:
        targetObj = {'targetTypeId': 6, 'targetTypeKey': 'power'};
        final pL = (step.targetLow ?? 200.0).roundToDouble();
        final pH = (step.targetHigh ?? 320.0).roundToDouble();
        lowVal = math.min(pL, pH);
        highVal = math.max(pL, pH);
        break;

      case TargetType.open:
        targetObj = {'targetTypeId': 7, 'targetTypeKey': 'no.target'};
        lowVal = null;
        highVal = null;
        break;
    }

    return {
      'type': 'ExecutableStepDTO',
      'stepId': stepId,
      'stepOrder': stepId,
      'description': step.name,
      'stepType': stepTypeObj,
      'childStepId': null,
      'endCondition': conditionObj,
      'endConditionValue': conditionVal,
      'endConditionCompare': null,
      'endConditionZone': null,
      'targetType': targetObj,
      'targetValueLow': lowVal,
      'targetValueHigh': highVal,
      'zoneNumber': null,
      'secondaryTargetType': null,
    };
  }

  /// Encodes workout into standard binary Garmin FIT format (.fit)
  Uint8List toGarminFitBytes({bool unrollRepeats = true}) {
    return GarminFitEncoder.encode(this, unrollRepeats: unrollRepeats);
  }

  /// Generates Garmin Training Center XML (TCX) Workout schema
  String toGarminTcxXml() {
    final buffer = StringBuffer();
    buffer.writeln('<?xml version="1.0" encoding="UTF-8"?>');
    buffer.writeln(
      '<TrainingCenterDatabase xmlns="http://www.garmin.com/xmlschemas/TrainingCenterDatabase/v2" '
      'xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" '
      'xsi:schemaLocation="http://www.garmin.com/xmlschemas/TrainingCenterDatabase/v2 '
      'http://www.garmin.com/xmlschemas/TrainingCenterDatabasev2.xsd">',
    );
    buffer.writeln('  <Workouts>');
    buffer.writeln('    <Workout Sport="Running">');
    buffer.writeln('      <Name>${_xmlEscape(title)}</Name>');

    int stepId = 1;
    for (final s in steps) {
      for (int rep = 1; rep <= s.repeatCount; rep++) {
        final stepName = s.repeatCount > 1
            ? '${s.name} ($rep/${s.repeatCount})'
            : s.name;
        buffer.writeln('      <Step xsi:type="Step_t">');
        buffer.writeln('        <StepId>$stepId</StepId>');
        buffer.writeln('        <Name>${_xmlEscape(stepName)}</Name>');

        // Duration
        if (s.distanceMeters != null && s.distanceMeters! > 0) {
          buffer.writeln('        <Duration xsi:type="Distance_t">');
          buffer.writeln(
            '          <Meters>${s.distanceMeters!.round()}</Meters>',
          );
          buffer.writeln('        </Duration>');
        } else if (s.durationSeconds != null && s.durationSeconds! > 0) {
          buffer.writeln('        <Duration xsi:type="Time_t">');
          buffer.writeln('          <Seconds>${s.durationSeconds}</Seconds>');
          buffer.writeln('        </Duration>');
        } else {
          buffer.writeln('        <Duration xsi:type="UserDefined_t"/>');
        }

        // Intensity
        final intensity = s.stepType == WorkoutStepType.warmup
            ? 'Active'
            : s.stepType == WorkoutStepType.cooldown
            ? 'Active'
            : s.stepType == WorkoutStepType.recovery
            ? 'Resting'
            : 'Active';
        buffer.writeln('        <Intensity>$intensity</Intensity>');

        // Target
        if (s.targetType == TargetType.pace &&
            s.targetLow != null &&
            s.targetHigh != null) {
          final fastP = math.min(s.targetLow!, s.targetHigh!);
          final slowP = math.max(s.targetLow!, s.targetHigh!);
          final maxSpeed = (1000.0 / fastP).toStringAsFixed(2);
          final minSpeed = (1000.0 / slowP).toStringAsFixed(2);
          buffer.writeln('        <Target xsi:type="Speed_t">');
          buffer.writeln('          <SpeedZone xsi:type="CustomSpeed_t">');
          buffer.writeln(
            '            <LowInMetersPerSecond>$minSpeed</LowInMetersPerSecond>',
          );
          buffer.writeln(
            '            <HighInMetersPerSecond>$maxSpeed</HighInMetersPerSecond>',
          );
          buffer.writeln('          </SpeedZone>');
          buffer.writeln('        </Target>');
        } else if (s.targetType == TargetType.heartRateZone &&
            s.targetLow != null &&
            s.targetHigh != null) {
          buffer.writeln('        <Target xsi:type="HeartRate_t">');
          buffer.writeln(
            '          <HeartRateZone xsi:type="CustomHeartRate_t">',
          );
          buffer.writeln('            <Low>${s.targetLow!.round()}</Low>');
          buffer.writeln('            <High>${s.targetHigh!.round()}</High>');
          buffer.writeln('          </HeartRateZone>');
          buffer.writeln('        </Target>');
        } else {
          buffer.writeln('        <Target xsi:type="None_t"/>');
        }

        buffer.writeln('      </Step>');
        stepId++;
      }
    }

    buffer.writeln('    </Workout>');
    buffer.writeln('  </Workouts>');
    buffer.writeln('</TrainingCenterDatabase>');
    return buffer.toString();
  }

  String _xmlEscape(String input) {
    return input
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&apos;');
  }

  /// Generates Apple Watch WorkoutKit (Swift iOS 17+) format.
  Map<String, dynamic> toAppleWorkoutKitPayload() {
    return {
      'activityType': 'running',
      'location': 'outdoor',
      'displayName': title,
      'blocks': steps.map((s) {
        return {
          'purpose': s.stepType == WorkoutStepType.warmup
              ? 'warmUp'
              : s.stepType == WorkoutStepType.cooldown
              ? 'coolDown'
              : s.stepType == WorkoutStepType.recovery
              ? 'recovery'
              : 'work',
          'step': {
            'goal': s.distanceMeters != null
                ? {
                    'type': 'distance',
                    'value': s.distanceMeters,
                    'unit': 'meters',
                  }
                : {
                    'type': 'time',
                    'value': s.durationSeconds ?? 300,
                    'unit': 'seconds',
                  },
            'alert': s.targetType == TargetType.heartRateZone
                ? {
                    'type': 'heartRateZone',
                    'min': s.targetLow ?? 130,
                    'max': s.targetHigh ?? 160,
                  }
                : s.targetType == TargetType.pace
                ? {
                    'type': 'pace',
                    'minSecondsPerKm': s.targetLow ?? 240,
                    'maxSecondsPerKm': s.targetHigh ?? 300,
                  }
                : {'type': 'open'},
          },
          'iterations': s.repeatCount,
        };
      }).toList(),
    };
  }

  /// Compatibility alias
  Map<String, dynamic> toGarminFitPayload() => toGarminConnectPayload();
}

class WearableWorkoutSyncService {
  WearableWorkoutSyncService._internal();
  static final WearableWorkoutSyncService instance =
      WearableWorkoutSyncService._internal();

  factory WearableWorkoutSyncService() => instance;

  /// Builds a [WearableStructuredWorkout] from a PlannedWorkout model
  WearableStructuredWorkout buildFromPlannedWorkout(
    PlannedWorkout workout, {
    DateTime? date,
  }) {
    final workoutDate = date ?? DateTime.now();
    final List<StructuredWorkoutStep> steps = [];

    // Check if workout has explicit intervals
    if (workout.intervals != null && workout.intervals!.isNotEmpty) {
      // 1. Warm-up (1500m)
      steps.add(
        const StructuredWorkoutStep(
          id: 'step_warmup',
          stepType: WorkoutStepType.warmup,
          name: 'Rozklus zahřátí',
          distanceMeters: 1500,
          targetType: TargetType.heartRateZone,
          targetLow: 120,
          targetHigh: 145,
        ),
      );

      // 2. Intervals
      for (int idx = 0; idx < workout.intervals!.length; idx++) {
        final seg = workout.intervals![idx];
        final distM = seg.distance * 1000;
        final pace = seg.paceSeconds.toDouble();

        steps.add(
          StructuredWorkoutStep(
            id: 'step_interval_$idx',
            stepType: WorkoutStepType.interval,
            name: 'Interval ${distM.round()}m',
            distanceMeters: distM,
            targetType: TargetType.pace,
            targetLow: pace - 6,
            targetHigh: pace + 6,
            repeatCount: 1,
          ),
        );

        if (seg.restSeconds > 0) {
          steps.add(
            StructuredWorkoutStep(
              id: 'step_rest_$idx',
              stepType: WorkoutStepType.recovery,
              name: 'Meziklus regenerace',
              durationSeconds: seg.restSeconds,
              targetType: TargetType.heartRateZone,
              targetLow: 110,
              targetHigh: 135,
              repeatCount: 1,
            ),
          );
        }
      }

      // 3. Cool-down (1200m)
      steps.add(
        const StructuredWorkoutStep(
          id: 'step_cooldown',
          stepType: WorkoutStepType.cooldown,
          name: 'Závěrečný výklus',
          distanceMeters: 1200,
          targetType: TargetType.heartRateZone,
          targetLow: 115,
          targetHigh: 135,
        ),
      );
    } else {
      // Use general builder logic based on workout type
      return buildFromPlannedSession(
        title: workout.title,
        type: workout.type,
        date: workoutDate,
        distanceKm: workout.plannedDistance ?? 5.0,
        targetPaceSecondsPerKm: workout.targetPaceSeconds ?? 270.0,
      );
    }

    return WearableStructuredWorkout(
      id: workout.id,
      title: workout.title,
      description: workout.description ?? 'Runcyra AI plánovaný trénink',
      sportType: workout.type,
      scheduledDate: workoutDate,
      steps: steps,
    );
  }

  /// Creates a Runna-grade structured interval workout with strict ±6 s/km pace envelope:
  /// Warmup -> RepeatGroup (reps × [work @ targetPace ±6 s/km + recovery]) -> Cooldown
  WearableStructuredWorkout createRunnaIntervalWorkout({
    required String title,
    required int reps,
    required double workDistanceMeters,
    required double targetPaceSecondsPerKm,
    required int recoverySeconds,
    double warmupDistanceMeters = 1500,
    double cooldownDistanceMeters = 1200,
    DateTime? date,
    double paceToleranceSeconds = 6.0,
    String? description,
  }) {
    final workoutDate = date ?? DateTime.now();
    final List<StructuredWorkoutStep> steps = [];

    // 1. Warmup step (Rozklus v Zóně 2)
    steps.add(
      StructuredWorkoutStep(
        id: 'step_warmup_${DateTime.now().millisecondsSinceEpoch}',
        stepType: WorkoutStepType.warmup,
        name: 'Rozklus zahřátí',
        distanceMeters: warmupDistanceMeters,
        targetType: TargetType.heartRateZone,
        targetLow: 120,
        targetHigh: 145,
      ),
    );

    // 2. Interval repeat group (work + recovery)
    final fastPace = targetPaceSecondsPerKm - paceToleranceSeconds;
    final slowPace = targetPaceSecondsPerKm + paceToleranceSeconds;
    final distLabel = workDistanceMeters >= 1000
        ? '${(workDistanceMeters / 1000).toStringAsFixed(1)} km'
        : '${workDistanceMeters.round()}m';

    steps.add(
      StructuredWorkoutStep(
        id: 'step_interval_work_${DateTime.now().millisecondsSinceEpoch}',
        stepType: WorkoutStepType.interval,
        name:
            '$distLabel @ ${_formatPaceStatic(targetPaceSecondsPerKm.round())}',
        distanceMeters: workDistanceMeters,
        targetType: TargetType.pace,
        targetLow: fastPace,
        targetHigh: slowPace,
        repeatCount: reps,
      ),
    );

    steps.add(
      StructuredWorkoutStep(
        id: 'step_interval_rec_${DateTime.now().millisecondsSinceEpoch}',
        stepType: WorkoutStepType.recovery,
        name: 'Meziklus regenerace',
        durationSeconds: recoverySeconds,
        targetType: TargetType.heartRateZone,
        targetLow: 110,
        targetHigh: 135,
        repeatCount: reps,
      ),
    );

    // 3. Cooldown step (Výklus v Zóně 1-2)
    steps.add(
      StructuredWorkoutStep(
        id: 'step_cooldown_${DateTime.now().millisecondsSinceEpoch}',
        stepType: WorkoutStepType.cooldown,
        name: 'Závěrečný výklus',
        distanceMeters: cooldownDistanceMeters,
        targetType: TargetType.heartRateZone,
        targetLow: 115,
        targetHigh: 135,
      ),
    );

    return WearableStructuredWorkout(
      id: 'runna_wkt_${DateTime.now().millisecondsSinceEpoch}',
      title: title,
      description:
          description ??
          '$reps× $distLabel v cílovém tempu ${_formatPaceStatic(targetPaceSecondsPerKm.round())}/km s ${recoverySeconds}s meziklusem.',
      sportType: TrainingType.intervals,
      scheduledDate: workoutDate,
      steps: steps,
    );
  }

  static String _formatPaceStatic(int totalSeconds) =>
      RunCyraFormatters.formatPaceSeconds(
        totalSeconds.toDouble(),
        fallback: '0:00',
        respectUnitPreference: false,
      );

  /// Builds a [WearableStructuredWorkout] from a CoachWorkout model
  WearableStructuredWorkout buildFromCoachWorkout(
    CoachWorkout workout, {
    DateTime? date,
  }) {
    final workoutDate = date ?? DateTime.now();
    final structureText = workout.structure;
    final parsed = _parseStructureString(
      structureText,
      workout.distanceKm ?? 5.0,
    );

    if (parsed.isNotEmpty) {
      return WearableStructuredWorkout(
        id: workout.id,
        title: workout.title,
        description: '${workout.objective}. ${workout.executionCue}',
        sportType: workout.type,
        scheduledDate: workoutDate,
        steps: parsed,
      );
    }

    return buildFromPlannedSession(
      title: workout.title,
      type: workout.type,
      date: workoutDate,
      distanceKm: workout.distanceKm ?? 5.0,
      targetPaceSecondsPerKm: 270.0,
    );
  }

  /// Builds a [WearableStructuredWorkout] from an existing TrainingSession
  WearableStructuredWorkout buildFromTrainingSession(TrainingSession session) {
    final speed = session.avgSpeed ?? 0.0;
    final targetPace = speed > 0 ? (3600.0 / speed) : 300.0; // seconds/km

    final notes = session.notes;
    final title = (notes != null && notes.isNotEmpty)
        ? notes
        : 'Běžecký trénink';
    final dist = session.distance;

    return buildFromPlannedSession(
      title: title,
      type: TrainingType.easyRun,
      date: session.dateTime,
      distanceKm: dist > 0 ? dist : 5.0,
      targetPaceSecondsPerKm: targetPace,
    );
  }

  /// Converts any [TrainingPlanDay] or planned session into a standardized structured wearable workout
  WearableStructuredWorkout buildFromPlannedSession({
    required String title,
    required TrainingType type,
    required DateTime date,
    double distanceKm = 5.0,
    double targetPaceSecondsPerKm = 270.0, // 4:30 /km default
  }) {
    final List<StructuredWorkoutStep> steps = [];

    if (type == TrainingType.intervals) {
      // 1. Warm-up 1.5 km
      steps.add(
        const StructuredWorkoutStep(
          id: 'step_warmup',
          stepType: WorkoutStepType.warmup,
          name: 'Rozklus & Warm-up',
          distanceMeters: 1500,
          targetType: TargetType.heartRateZone,
          targetLow: 120,
          targetHigh: 145,
        ),
      );

      // 2. 6x 400m intervals with 200m recovery
      steps.add(
        StructuredWorkoutStep(
          id: 'step_interval_work',
          stepType: WorkoutStepType.interval,
          name: 'Sprint Interval (400m)',
          distanceMeters: 400,
          targetType: TargetType.pace,
          targetLow: targetPaceSecondsPerKm - 25,
          targetHigh: targetPaceSecondsPerKm - 10,
          repeatCount: 6,
        ),
      );

      steps.add(
        const StructuredWorkoutStep(
          id: 'step_interval_rec',
          stepType: WorkoutStepType.recovery,
          name: 'Meziklus regenerace',
          distanceMeters: 200,
          targetType: TargetType.heartRateZone,
          targetLow: 110,
          targetHigh: 135,
          repeatCount: 6,
        ),
      );

      // 3. Cool-down 1.5 km
      steps.add(
        const StructuredWorkoutStep(
          id: 'step_cooldown',
          stepType: WorkoutStepType.cooldown,
          name: 'Výklus & Cool-down',
          distanceMeters: 1500,
          targetType: TargetType.heartRateZone,
          targetLow: 115,
          targetHigh: 135,
        ),
      );
    } else if (type == TrainingType.tempoRun) {
      // 1. Warm-up 1.5 km
      steps.add(
        const StructuredWorkoutStep(
          id: 'step_warmup',
          stepType: WorkoutStepType.warmup,
          name: 'Zahřátí (Zone 2)',
          distanceMeters: 1500,
          targetType: TargetType.heartRateZone,
          targetLow: 125,
          targetHigh: 142,
        ),
      );

      // 2. Main Tempo Block
      final tempoDistanceKm = (distanceKm - 3.0).clamp(1.0, 35.0);
      steps.add(
        StructuredWorkoutStep(
          id: 'step_tempo_block',
          stepType: WorkoutStepType.interval,
          name: 'Tempový blok (${tempoDistanceKm.toStringAsFixed(1)} km)',
          distanceMeters: tempoDistanceKm * 1000,
          targetType: TargetType.pace,
          targetLow: targetPaceSecondsPerKm - 5,
          targetHigh: targetPaceSecondsPerKm + 5,
        ),
      );

      // 3. Cool-down 1.5 km
      steps.add(
        const StructuredWorkoutStep(
          id: 'step_cooldown',
          stepType: WorkoutStepType.cooldown,
          name: 'Závěrečný výklus',
          distanceMeters: 1500,
          targetType: TargetType.heartRateZone,
          targetLow: 115,
          targetHigh: 135,
        ),
      );
    } else if (type == TrainingType.longRun) {
      // Long run with easy warmup, main steady block, and cooldown
      final mainDist = (distanceKm - 2.0).clamp(1.0, 50.0);
      steps.add(
        const StructuredWorkoutStep(
          id: 'step_warmup',
          stepType: WorkoutStepType.warmup,
          name: 'Rozklus 1 km',
          distanceMeters: 1000,
          targetType: TargetType.heartRateZone,
          targetLow: 120,
          targetHigh: 140,
        ),
      );

      steps.add(
        StructuredWorkoutStep(
          id: 'step_long_block',
          stepType: WorkoutStepType.interval,
          name: 'Dlouhý běh (Zone 2)',
          distanceMeters: mainDist * 1000,
          targetType: TargetType.pace,
          targetLow: targetPaceSecondsPerKm - 5,
          targetHigh: targetPaceSecondsPerKm + 20,
        ),
      );

      steps.add(
        const StructuredWorkoutStep(
          id: 'step_cooldown',
          stepType: WorkoutStepType.cooldown,
          name: 'Výklus 1 km',
          distanceMeters: 1000,
          targetType: TargetType.heartRateZone,
          targetLow: 115,
          targetHigh: 135,
        ),
      );
    } else {
      // Standard Continuous Easy Run / Recovery
      final mainDist = distanceKm.clamp(1.0, 45.0);
      steps.add(
        StructuredWorkoutStep(
          id: 'step_continuous_run',
          stepType: WorkoutStepType.interval,
          name: title,
          distanceMeters: mainDist * 1000,
          targetType: TargetType.pace,
          targetLow: targetPaceSecondsPerKm - 10,
          targetHigh: targetPaceSecondsPerKm + 20,
        ),
      );
    }

    return WearableStructuredWorkout(
      id: 'workout_${date.millisecondsSinceEpoch}',
      title: title,
      description:
          'Runcyra AI Optimalizovaný trénink pro ${date.day}.${date.month}.${date.year}',
      sportType: type,
      scheduledDate: date,
      steps: steps,
    );
  }

  /// Attempts to parse structured instructions from text (e.g. "6x 400m @ 3:45 meziklus 200m")
  List<StructuredWorkoutStep> _parseStructureString(
    String structure,
    double defaultTotalKm,
  ) {
    final lower = structure.toLowerCase();
    final List<StructuredWorkoutStep> parsedSteps = [];

    // Regex for repeat patterns: e.g. "6x 400m" or "5x1000m" or "8 x 200 m"
    final repeatRegex = RegExp(
      r'(\d+)\s*[x×]\s*(\d+)\s*(m|km)?(?:\s*@\s*(\d+:\d{2}))?',
      caseSensitive: false,
    );

    final match = repeatRegex.firstMatch(lower);
    if (match != null) {
      final reps = int.tryParse(match.group(1) ?? '') ?? 6;
      final distRaw = double.tryParse(match.group(2) ?? '') ?? 400.0;
      final unit = match.group(3) ?? 'm';
      final distanceM = unit == 'km' ? distRaw * 1000 : distRaw;

      double targetPace = 240.0;
      final paceStr = match.group(4);
      if (paceStr != null && paceStr.contains(':')) {
        final parts = paceStr.split(':');
        final m = int.tryParse(parts[0]) ?? 4;
        final s = int.tryParse(parts[1]) ?? 0;
        targetPace = (m * 60 + s).toDouble();
      }

      // Warm-up
      parsedSteps.add(
        const StructuredWorkoutStep(
          id: 'step_warmup',
          stepType: WorkoutStepType.warmup,
          name: 'Rozklus',
          distanceMeters: 1500,
          targetType: TargetType.heartRateZone,
          targetLow: 120,
          targetHigh: 145,
        ),
      );

      // Work step
      parsedSteps.add(
        StructuredWorkoutStep(
          id: 'step_interval_work',
          stepType: WorkoutStepType.interval,
          name: 'Rychlý úsek (${distanceM.round()}m)',
          distanceMeters: distanceM,
          targetType: TargetType.pace,
          targetLow: targetPace - 6,
          targetHigh: targetPace + 6,
          repeatCount: reps,
        ),
      );

      // Recovery step
      parsedSteps.add(
        const StructuredWorkoutStep(
          id: 'step_interval_rec',
          stepType: WorkoutStepType.recovery,
          name: 'Meziklus regenerace',
          distanceMeters: 200,
          targetType: TargetType.heartRateZone,
          targetLow: 110,
          targetHigh: 135,
          repeatCount: 1,
        ),
      );

      // Cool-down
      parsedSteps.add(
        const StructuredWorkoutStep(
          id: 'step_cooldown',
          stepType: WorkoutStepType.cooldown,
          name: 'Výklus',
          distanceMeters: 1500,
          targetType: TargetType.heartRateZone,
          targetLow: 115,
          targetHigh: 135,
        ),
      );
    }

    return parsedSteps;
  }

  /// Exports the workout as a binary Garmin `.fit` file to the device's temporary folder
  Future<File> exportFitFile(WearableStructuredWorkout workout) async {
    final tempDir = await getTemporaryDirectory();
    final sanitizedTitle = _sanitizeFileName(workout.title);
    final filePath = '${tempDir.path}/$sanitizedTitle.fit';

    final bytes = workout.toGarminFitBytes();
    final file = File(filePath);
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  /// Shares the binary Garmin `.fit` file directly via system share sheet
  /// (User can tap Garmin Connect to import directly to their watch)
  Future<void> shareFitFile(
    WearableStructuredWorkout workout, {
    Rect? sharePositionOrigin,
  }) async {
    final file = await exportFitFile(workout);
    final fileName = '${_sanitizeFileName(workout.title)}.fit';

    try {
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile(
              file.path,
              mimeType: 'application/vnd.garmin.fit',
              name: fileName,
            ),
          ],
          subject: workout.title,
          text: 'Běžecký trénink pro Garmin hodinky: ${workout.title}',
          sharePositionOrigin: sharePositionOrigin,
        ),
      );
    } finally {
      try {
        if (await file.exists()) {
          await file.delete();
        }
      } catch (e, st) {
        unawaited(
          CrashReportingService.instance.recordError(
            e,
            st,
            reason: 'wearable_export_temp_file_delete',
          ),
        );
      }
    }
  }

  /// Exports the workout as a Garmin Training Center XML (.tcx) file
  Future<File> exportTcxFile(WearableStructuredWorkout workout) async {
    final tempDir = await getTemporaryDirectory();
    final sanitizedTitle = _sanitizeFileName(workout.title);
    final filePath = '${tempDir.path}/$sanitizedTitle.tcx';

    final xmlContent = workout.toGarminTcxXml();
    final file = File(filePath);
    await file.writeAsString(xmlContent, flush: true);
    return file;
  }

  /// Shares the TCX file via system share sheet
  Future<void> shareTcxFile(
    WearableStructuredWorkout workout, {
    Rect? sharePositionOrigin,
  }) async {
    final file = await exportTcxFile(workout);
    final fileName = '${_sanitizeFileName(workout.title)}.tcx';

    try {
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile(
              file.path,
              mimeType: 'application/vnd.garmin.tcx+xml',
              name: fileName,
            ),
          ],
          subject: workout.title,
          text: 'Běžecký trénink (TCX): ${workout.title}',
          sharePositionOrigin: sharePositionOrigin,
        ),
      );
    } finally {
      try {
        if (await file.exists()) {
          await file.delete();
        }
      } catch (e, st) {
        unawaited(
          CrashReportingService.instance.recordError(
            e,
            st,
            reason: 'wearable_export_temp_file_delete',
          ),
        );
      }
    }
  }

  /// Dispatches structured workout to Garmin Connect cloud API or Apple Watch
  Future<bool> pushWorkoutToDevice({
    required WearableStructuredWorkout workout,
    required WearableDeviceType deviceType,
  }) async {
    try {
      if (kDebugMode) {
        debugPrint(
          '[WearableSync] Pushing "${workout.title}" to ${deviceType.name}...',
        );
      }

      if (deviceType == WearableDeviceType.garminConnect) {
        // Direct cloud sync to Garmin Connect
        return await GarminService.instance.uploadWorkout(workout);
      } else if (deviceType == WearableDeviceType.appleWatch) {
        // Registered native Apple Watch / WorkoutKit bridge; returns false if unimplemented on host.
        return await WatchConnectivityService.instance.pushStructuredWorkout(
          workout.toAppleWorkoutKitPayload(),
        );
      }

      // Direct cloud push for Polar/COROS/Suunto is not configured; callers use .FIT/.TCX export.
      return false;
    } on MissingPluginException {
      return false;
    } on PlatformException catch (e) {
      debugPrint('[WearableSync] Native push failed: ${e.message}');
      return false;
    } catch (e) {
      debugPrint('[WearableSync] Push failed: $e');
      return false;
    }
  }

  String _sanitizeFileName(String title) {
    return title
        .replaceAll(RegExp(r'[^\w\s\-]'), '')
        .trim()
        .replaceAll(RegExp(r'\s+'), '_')
        .toLowerCase();
  }
}
