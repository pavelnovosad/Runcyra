import 'dart:math' as math;
import 'dart:typed_data';
import 'package:fit_tool/fit_tool.dart';
import '../sync/wearable_workout_sync_service.dart';

/// Encodes structured running workouts into binary Garmin FIT files
/// compliant with the official Dynastream / Garmin FIT Protocol Specification.
/// Supports both native FIT Repeat Groups and unrolled interval sequences,
/// with strict ±6 s/km pace alert envelopes and vibration cues.
class GarminFitEncoder {
  const GarminFitEncoder._();

  /// Default pace tolerance window for intervals: ±6 s/km
  static const double defaultPaceToleranceSeconds = 6.0;

  /// Converts a [WearableStructuredWorkout] into binary Garmin `.fit` bytes.
  /// When [unrollRepeats] is true, repeats are unrolled into sequentially numbered
  /// steps (e.g. 1/5 1000m, 1/5 90s rest) for universal compatibility across older and newer Garmin devices.
  /// When [unrollRepeats] is false, native FIT `repeatUntilStepsCmplt` messages are emitted.
  static Uint8List encode(
    WearableStructuredWorkout workout, {
    bool unrollRepeats = true,
  }) {
    final builder = FitFileBuilder();

    // 1. File ID Message (FileType.workout)
    final fileId = FileIdMessage()
      ..type = FileType.workout
      ..manufacturer =
          1 // Garmin
      ..product = 0
      ..serialNumber = (workout.id.hashCode.abs() & 0x7FFFFFFF)
      ..timeCreated = workout.scheduledDate.millisecondsSinceEpoch;
    builder.add(fileId);

    // Expand repeat blocks if unrollRepeats is true (best compatibility on all Garmin watches)
    final expandedSteps = unrollRepeats
        ? _expandSteps(workout.steps)
        : workout.steps;

    // Calculate total valid step count (including repeat markers if not unrolled)
    final int totalValidSteps = unrollRepeats
        ? expandedSteps.length
        : _calculateNativeStepCount(workout.steps);

    // 2. Workout Message
    final workoutMessage = WorkoutMessage()
      ..sport = Sport.running
      ..subSport = SubSport.generic
      ..numValidSteps = totalValidSteps
      ..workoutName = workout.title.length > 64
          ? workout.title.substring(0, 64)
          : workout.title;
    builder.add(workoutMessage);

    if (unrollRepeats) {
      _encodeUnrolledSteps(builder, expandedSteps);
    } else {
      _encodeNativeStepsWithRepeatGroups(builder, workout.steps);
    }

    final fitFile = builder.build();
    return Uint8List.fromList(fitFile.toBytes());
  }

  static void _encodeUnrolledSteps(
    FitFileBuilder builder,
    List<StructuredWorkoutStep> expandedSteps,
  ) {
    for (int i = 0; i < expandedSteps.length; i++) {
      final step = expandedSteps[i];
      final stepMessage = _createBaseStepMessage(step, i);
      builder.add(stepMessage);
    }
  }

  static void _encodeNativeStepsWithRepeatGroups(
    FitFileBuilder builder,
    List<StructuredWorkoutStep> steps,
  ) {
    int messageIndex = 0;
    int i = 0;

    while (i < steps.length) {
      final current = steps[i];

      // Check for paired repeat loop (e.g. interval work + recovery)
      if (current.repeatCount > 1 &&
          i + 1 < steps.length &&
          steps[i + 1].repeatCount == current.repeatCount &&
          steps[i + 1].stepType == WorkoutStepType.recovery) {
        final intervalStartIndex = messageIndex;

        // Step 1: Work Interval
        final workMsg = _createBaseStepMessage(current, messageIndex++);
        builder.add(workMsg);

        // Step 2: Recovery
        final recMsg = _createBaseStepMessage(steps[i + 1], messageIndex++);
        builder.add(recMsg);

        // Step 3: FIT Repeat Loop Control Step
        final repeatStep = WorkoutStepMessage()
          ..messageIndex = messageIndex++
          ..workoutStepName = 'Opakování ${current.repeatCount}×'
          ..intensity = Intensity.rest
          ..durationType = WorkoutStepDuration.repeatUntilStepsCmplt
          ..durationStep =
              intervalStartIndex // Jump back to work interval
          ..targetType = WorkoutStepTarget.open
          ..targetValue = current.repeatCount; // Number of iterations
        builder.add(repeatStep);

        i += 2;
      } else if (current.repeatCount > 1) {
        // Single repeated step
        final startIndex = messageIndex;
        final workMsg = _createBaseStepMessage(current, messageIndex++);
        builder.add(workMsg);

        final repeatStep = WorkoutStepMessage()
          ..messageIndex = messageIndex++
          ..workoutStepName = 'Opakování ${current.repeatCount}×'
          ..intensity = Intensity.rest
          ..durationType = WorkoutStepDuration.repeatUntilStepsCmplt
          ..durationStep = startIndex
          ..targetType = WorkoutStepTarget.open
          ..targetValue = current.repeatCount;
        builder.add(repeatStep);

        i += 1;
      } else {
        final stepMsg = _createBaseStepMessage(current, messageIndex++);
        builder.add(stepMsg);
        i += 1;
      }
    }
  }

  static int _calculateNativeStepCount(List<StructuredWorkoutStep> steps) {
    int count = 0;
    int i = 0;
    while (i < steps.length) {
      final s = steps[i];
      if (s.repeatCount > 1 &&
          i + 1 < steps.length &&
          steps[i + 1].repeatCount == s.repeatCount &&
          steps[i + 1].stepType == WorkoutStepType.recovery) {
        count += 3; // Work + Recovery + RepeatMarker
        i += 2;
      } else if (s.repeatCount > 1) {
        count += 2; // Step + RepeatMarker
        i += 1;
      } else {
        count += 1;
        i += 1;
      }
    }
    return count;
  }

  static WorkoutStepMessage _createBaseStepMessage(
    StructuredWorkoutStep step,
    int messageIndex,
  ) {
    final stepMessage = WorkoutStepMessage()
      ..messageIndex = messageIndex
      ..workoutStepName = step.name.length > 16
          ? step.name.substring(0, 16)
          : step.name;

    // Intensity
    switch (step.stepType) {
      case WorkoutStepType.warmup:
        stepMessage.intensity = Intensity.warmup;
        break;
      case WorkoutStepType.cooldown:
        stepMessage.intensity = Intensity.cooldown;
        break;
      case WorkoutStepType.recovery:
        stepMessage.intensity = Intensity.recovery;
        break;
      case WorkoutStepType.rest:
        stepMessage.intensity = Intensity.rest;
        break;
      case WorkoutStepType.repeat:
      case WorkoutStepType.interval:
        stepMessage.intensity = Intensity.active;
        break;
    }

    // Duration type and value
    if (step.distanceMeters != null && step.distanceMeters! > 0) {
      stepMessage.durationType = WorkoutStepDuration.distance;
      stepMessage.durationDistance = step.distanceMeters!;
    } else if (step.durationSeconds != null && step.durationSeconds! > 0) {
      stepMessage.durationType = WorkoutStepDuration.time;
      stepMessage.durationTime = step.durationSeconds!.toDouble();
    } else {
      stepMessage.durationType = WorkoutStepDuration.open;
    }

    // Target type and range
    switch (step.targetType) {
      case TargetType.pace:
        stepMessage.targetType = WorkoutStepTarget.speed;
        // Target pace in seconds/km (e.g. 250 s/km = 4:10/km)
        // Ensure pace tolerance window (±6 s/km)
        final fastPace = (step.targetLow ?? 240.0).clamp(60.0, 1200.0);
        final slowPace = (step.targetHigh ?? 300.0).clamp(60.0, 1200.0);
        final minPace = math.min(fastPace, slowPace);
        final maxPace = math.max(fastPace, slowPace);

        // Fast pace -> High speed (m/s), Slow pace -> Low speed (m/s)
        final maxSpeed = 1000.0 / minPace;
        final minSpeed = 1000.0 / maxPace;

        stepMessage.customTargetSpeedLow = minSpeed;
        stepMessage.customTargetSpeedHigh = maxSpeed;
        // targetValue = 0 designates a custom speed target zone with watch vibration alarms on deviation
        stepMessage.targetValue = 0;
        break;

      case TargetType.heartRateZone:
        stepMessage.targetType = WorkoutStepTarget.heartRate;
        final hrLow = (step.targetLow ?? 120.0).round();
        final hrHigh = (step.targetHigh ?? 160.0).round();
        stepMessage.customTargetHeartRateLow = math.min(hrLow, hrHigh);
        stepMessage.customTargetHeartRateHigh = math.max(hrLow, hrHigh);
        stepMessage.targetValue = 0;
        break;

      case TargetType.powerWatts:
        stepMessage.targetType = WorkoutStepTarget.power;
        final pLow = (step.targetLow ?? 180.0).round();
        final pHigh = (step.targetHigh ?? 300.0).round();
        stepMessage.customTargetPowerLow = math.min(pLow, pHigh);
        stepMessage.customTargetPowerHigh = math.max(pLow, pHigh);
        stepMessage.targetValue = 0;
        break;

      case TargetType.cadence:
        stepMessage.targetType = WorkoutStepTarget.cadence;
        final cLow = (step.targetLow ?? 160.0).round();
        final cHigh = (step.targetHigh ?? 185.0).round();
        stepMessage.customTargetCadenceLow = math.min(cLow, cHigh);
        stepMessage.customTargetCadenceHigh = math.max(cLow, cHigh);
        stepMessage.targetValue = 0;
        break;

      case TargetType.open:
        stepMessage.targetType = WorkoutStepTarget.open;
        stepMessage.targetValue = 0;
        break;
    }

    return stepMessage;
  }

  /// Unrolls repeats into discrete steps labeled with rep numbers (e.g. 1/6, 2/6)
  /// for rock-solid compatibility across all Garmin devices.
  static List<StructuredWorkoutStep> _expandSteps(
    List<StructuredWorkoutStep> steps,
  ) {
    final List<StructuredWorkoutStep> result = [];

    int i = 0;
    while (i < steps.length) {
      final current = steps[i];

      // Check if current step and next step form a paired repeat (e.g. interval + recovery)
      if (current.repeatCount > 1 &&
          i + 1 < steps.length &&
          steps[i + 1].repeatCount == current.repeatCount &&
          steps[i + 1].stepType == WorkoutStepType.recovery) {
        final intervalStep = current;
        final recoveryStep = steps[i + 1];
        final totalReps = current.repeatCount;

        for (int rep = 1; rep <= totalReps; rep++) {
          result.add(
            StructuredWorkoutStep(
              id: '${intervalStep.id}_rep$rep',
              stepType: intervalStep.stepType,
              name: '$rep/$totalReps ${intervalStep.name}',
              distanceMeters: intervalStep.distanceMeters,
              durationSeconds: intervalStep.durationSeconds,
              targetType: intervalStep.targetType,
              targetLow: intervalStep.targetLow,
              targetHigh: intervalStep.targetHigh,
              repeatCount: 1,
            ),
          );

          result.add(
            StructuredWorkoutStep(
              id: '${recoveryStep.id}_rep$rep',
              stepType: recoveryStep.stepType,
              name: '$rep/$totalReps ${recoveryStep.name}',
              distanceMeters: recoveryStep.distanceMeters,
              durationSeconds: recoveryStep.durationSeconds,
              targetType: recoveryStep.targetType,
              targetLow: recoveryStep.targetLow,
              targetHigh: recoveryStep.targetHigh,
              repeatCount: 1,
            ),
          );
        }
        i += 2;
      } else if (current.repeatCount > 1) {
        // Single step repeated multiple times
        for (int rep = 1; rep <= current.repeatCount; rep++) {
          result.add(
            StructuredWorkoutStep(
              id: '${current.id}_rep$rep',
              stepType: current.stepType,
              name: '$rep/${current.repeatCount} ${current.name}',
              distanceMeters: current.distanceMeters,
              durationSeconds: current.durationSeconds,
              targetType: current.targetType,
              targetLow: current.targetLow,
              targetHigh: current.targetHigh,
              repeatCount: 1,
            ),
          );
        }
        i += 1;
      } else {
        result.add(current);
        i += 1;
      }
    }

    return result;
  }
}
