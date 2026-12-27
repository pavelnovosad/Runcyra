import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'package:athletics_app/models/training_plan.dart';
import 'package:athletics_app/models/training/structured_interval_models.dart';
import 'package:athletics_app/services/garmin/garmin_fit_encoder.dart';
import 'package:athletics_app/services/native/watch_connectivity_service.dart';
import 'package:athletics_app/services/sync/wearable_workout_sync_service.dart';

/// Result of attempting a direct or fallback watch workout push.
@immutable
class WatchPushResult {
  final bool pushedDirectly;
  final String message;
  final String? exportedFilePath;

  const WatchPushResult({
    required this.pushedDirectly,
    required this.message,
    this.exportedFilePath,
  });
}

/// Target sports watch ecosystem for export.
enum WatchEcosystem {
  garmin,
  appleWatch,
  coros,
  polar,
  suunto;

  String get displayName {
    switch (this) {
      case WatchEcosystem.garmin:
        return 'Garmin (.FIT Workout)';
      case WatchEcosystem.appleWatch:
        return 'Apple Watch (WorkoutKit)';
      case WatchEcosystem.coros:
        return 'COROS (.FIT Workout)';
      case WatchEcosystem.polar:
        return 'Polar Flow';
      case WatchEcosystem.suunto:
        return 'Suunto App';
    }
  }

  String get fileExtension {
    switch (this) {
      case WatchEcosystem.garmin:
      case WatchEcosystem.coros:
      case WatchEcosystem.polar:
      case WatchEcosystem.suunto:
        return 'fit';
      case WatchEcosystem.appleWatch:
        return 'json';
    }
  }
}

/// Bridge service for exporting structured workouts to Garmin, Coros, and Apple Watch.
class WatchExportBridge {
  const WatchExportBridge();

  /// Converts a [StructuredIntervalWorkout] into Runcyra's [WearableStructuredWorkout].
  WearableStructuredWorkout toWearableWorkout(
    StructuredIntervalWorkout workout, {
    DateTime? scheduledDate,
  }) {
    final steps = <StructuredWorkoutStep>[];

    // 1. Warmup
    if (workout.warmup != null) {
      steps.add(_convertStep(workout.warmup!, WorkoutStepType.warmup));
    }

    // 2. Repeat blocks
    for (final block in workout.repeatBlocks) {
      for (final step in block.steps) {
        final stepType = step.stepType == IntervalStepType.work
            ? WorkoutStepType.interval
            : (step.stepType == IntervalStepType.recovery
                  ? WorkoutStepType.recovery
                  : WorkoutStepType.rest);

        steps.add(_convertStep(step, stepType, repeatCount: block.repeatCount));
      }
    }

    // 3. Standalone steps
    for (final step in workout.standaloneSteps) {
      steps.add(_convertStep(step, WorkoutStepType.interval));
    }

    // 4. Cooldown
    if (workout.cooldown != null) {
      steps.add(_convertStep(workout.cooldown!, WorkoutStepType.cooldown));
    }

    return WearableStructuredWorkout(
      id: workout.id,
      title: workout.name,
      description: workout.description.isNotEmpty
          ? workout.description
          : workout.compactSummary,
      sportType: TrainingType.intervals,
      scheduledDate: scheduledDate ?? workout.scheduledDate ?? DateTime.now(),
      steps: steps,
    );
  }

  /// Converts an [IntervalStep] to [StructuredWorkoutStep].
  StructuredWorkoutStep _convertStep(
    IntervalStep step,
    WorkoutStepType stepType, {
    int repeatCount = 1,
  }) {
    TargetType targetType = TargetType.open;
    double? targetLow;
    double? targetHigh;

    if (step.target.type == StepTargetType.pace) {
      targetType = TargetType.pace;
      targetLow = step.target.lowValue ?? 240.0;
      targetHigh = step.target.highValue ?? 300.0;
    } else if (step.target.type == StepTargetType.heartRateBpm) {
      targetType = TargetType.heartRateZone;
      targetLow = step.target.lowValue ?? 130.0;
      targetHigh = step.target.highValue ?? 160.0;
    }

    return StructuredWorkoutStep(
      id: step.id,
      stepType: stepType,
      name: step.name,
      distanceMeters: step.distanceMeters,
      durationSeconds: step.durationSeconds,
      targetType: targetType,
      targetLow: targetLow,
      targetHigh: targetHigh,
      repeatCount: repeatCount,
    );
  }

  /// Generates binary `.FIT` workout file bytes compatible with Garmin & Coros watches.
  Uint8List generateFitWorkoutBytes(
    StructuredIntervalWorkout workout, {
    bool unrollRepeats = true,
  }) {
    final wearable = toWearableWorkout(workout);
    return GarminFitEncoder.encode(wearable, unrollRepeats: unrollRepeats);
  }

  /// Generates Apple Watch WorkoutKit (iOS 17+ / watchOS 10+) payload JSON.
  Map<String, dynamic> generateAppleWorkoutKitPayload(
    StructuredIntervalWorkout workout,
  ) {
    return workout.toAppleWorkoutKitPayload();
  }

  /// Saves the workout to a temporary file on device and triggers the OS share sheet.
  /// Users can share the `.fit` file directly to Garmin Connect, Coros app, or save to files.
  static final Set<String> _exportedTempPaths = <String>{};

  Future<String> exportAndShareWorkout(
    StructuredIntervalWorkout workout, {
    WatchEcosystem ecosystem = WatchEcosystem.garmin,
  }) async {
    final tempDir = await getTemporaryDirectory();
    final sanitizedTitle = workout.name
        .replaceAll(RegExp(r'[^\w\s\-]'), '')
        .replaceAll(RegExp(r'\s+'), '_');

    final filename =
        'runcyra_watch_${sanitizedTitle}_${DateTime.now().millisecondsSinceEpoch}.${ecosystem.fileExtension}';
    final file = File('${tempDir.path}/$filename');
    _exportedTempPaths.add(file.path);

    if (ecosystem == WatchEcosystem.appleWatch) {
      final jsonPayload = generateAppleWorkoutKitPayload(workout);
      final jsonString = const JsonEncoder.withIndent(
        '  ',
      ).convert(jsonPayload);
      await file.writeAsString(jsonString);
    } else {
      // Garmin / COROS .FIT binary
      final fitBytes = generateFitWorkoutBytes(workout);
      await file.writeAsBytes(fitBytes);
    }

    try {
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path)],
          text: 'Runcyra strukturovaný trénink: ${workout.name}',
          subject: workout.name,
        ),
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[WatchExportBridge] Share failed: $e');
      }
    }

    return file.path;
  }

  /// Sends a structured workout directly to Apple Watch via WorkoutKit when supported,
  /// seamlessly falling back to file export/share for Garmin, COROS, Polar, Suunto, or simulators.
  Future<WatchPushResult> sendWorkoutToWatch(
    StructuredIntervalWorkout workout, {
    WatchEcosystem ecosystem = WatchEcosystem.appleWatch,
  }) async {
    if (ecosystem == WatchEcosystem.appleWatch) {
      final payload = generateAppleWorkoutKitPayload(workout);
      final pushed = await WatchConnectivityService.instance
          .pushStructuredWorkout(payload);
      if (pushed) {
        return const WatchPushResult(
          pushedDirectly: true,
          message: 'Odesláno přímo do Apple Watch (WorkoutKit)',
        );
      }
    }

    final path = await exportAndShareWorkout(workout, ecosystem: ecosystem);
    return WatchPushResult(
      pushedDirectly: false,
      message: 'Exportováno pro ${ecosystem.displayName}',
      exportedFilePath: path,
    );
  }

  /// Deletes all temporary Apple Watch / FIT workout exports on sign-out.
  static Future<void> clearExportedFiles() async {
    final trackedPaths = Set<String>.from(_exportedTempPaths);
    _exportedTempPaths.clear();
    for (final path in trackedPaths) {
      try {
        final file = File(path);
        if (await file.exists()) {
          await file.delete();
        }
      } catch (e) {
        debugPrint(
          '[WatchExportBridge] Failed to delete temp export $path: $e',
        );
      }
    }
    try {
      final tempDir = await getTemporaryDirectory();
      if (await tempDir.exists()) {
        await for (final entity in tempDir.list(followLinks: false)) {
          if (entity is File) {
            final name = entity.uri.pathSegments.last;
            if (name.startsWith('runcyra_watch_') ||
                name.endsWith('.workoutkit.json')) {
              await entity.delete();
            }
          }
        }
      }
    } catch (e) {
      debugPrint('[WatchExportBridge] Temp export sweep failed: $e');
    }
  }
}
