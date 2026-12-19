import 'package:flutter/foundation.dart';
import 'package:health/health.dart';
import 'package:workmanager/workmanager.dart';
import '../training/training_service.dart';
import '../../models/training_session.dart';
import '../wellness/platform_health_reader.dart';
import 'aws_sync_service.dart';

const String healthSyncTaskName = "com.runcyra.healthSyncTask";

@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((taskName, inputData) async {
    debugPrint(
      "[HealthSyncWorker] Background execution triggered for task: $taskName",
    );

    try {
      if (taskName == healthSyncTaskName) {
        // Initialize Health
        final health = Health();

        // Define types to fetch
        final types = [HealthDataType.WORKOUT];

        // Check permissions dynamically via platform reader or health instance
        final hasPermissions =
            await PlatformHealthReader.instance.hasPlatformAccess().timeout(
              const Duration(seconds: 20),
            ) ||
            (await health
                    .hasPermissions(types)
                    .timeout(const Duration(seconds: 20)) ??
                false);
        if (!hasPermissions) {
          debugPrint(
            "[HealthSyncWorker] No Health permissions granted. Background sync aborted.",
          );
          return true;
        }

        final now = DateTime.now();
        final yesterday = now.subtract(const Duration(days: 1));

        debugPrint(
          "[HealthSyncWorker] Fetching health workouts from $yesterday to $now",
        );
        final healthData = await health
            .getHealthDataFromTypes(
              startTime: yesterday,
              endTime: now,
              types: types,
            )
            .timeout(const Duration(seconds: 20));

        if (healthData.isEmpty) {
          debugPrint(
            "[HealthSyncWorker] No new workout records found in the last 24h.",
          );
          return true;
        }

        final trainingService = TrainingService();
        // Load existing sessions once before scanning imported workouts.
        final existingSessions = await trainingService.getAllTrainingSessions();
        final existingIds = existingSessions.map((s) => s.id).toSet();
        final existingTimestamps = existingSessions
            .map((s) => s.dateTime)
            .toList();
        final newSessions = <TrainingSession>[];

        for (final data in healthData) {
          // Process only running and cycling workouts
          if (data.value is WorkoutHealthValue) {
            final workout = data.value as WorkoutHealthValue;
            final activityType = _mapWorkoutType(workout.workoutActivityType);

            if (activityType == null) continue;

            final workoutId = 'health_${data.dateFrom.millisecondsSinceEpoch}';

            final isDuplicate =
                existingIds.contains(workoutId) ||
                existingTimestamps.any(
                  (dt) => dt.difference(data.dateFrom).abs().inMinutes < 5,
                );

            if (isDuplicate) {
              debugPrint(
                "[HealthSyncWorker] Skipping duplicate workout: $workoutId",
              );
              continue;
            }

            // Map distance in kilometers (standard WorkoutHealthValue distance is in meters)
            final double distanceKm = (workout.totalDistance ?? 0.0) / 1000.0;

            // Create TrainingSession
            final duration = data.dateTo.difference(data.dateFrom);
            final session = TrainingSession(
              id: workoutId,
              dateTime: data.dateFrom,
              distance: distanceKm,
              duration: duration.inSeconds > 0
                  ? duration
                  : const Duration(minutes: 30),
              movingTime: duration.inSeconds > 0
                  ? duration
                  : const Duration(minutes: 30),
              heartRateZone: 3, // default zone
              paceZone: 3,
              perceivedExertion: 6,
              activityType: activityType,
              isRace: false,
              notes: "Imported via background health sync worker.",
            );

            existingIds.add(workoutId);
            existingTimestamps.add(data.dateFrom);
            newSessions.add(session);
          }
        }

        if (newSessions.isNotEmpty) {
          // Persist all new workouts in one batch (single JSON encode, write, and coach refresh).
          await trainingService.saveTrainingSessionsBatchWithCoachSync(
            newSessions,
            refreshCoach: true,
            reason: 'Background health sync',
          );
        }

        final importedCount = newSessions.length;
        debugPrint(
          "[HealthSyncWorker] Imported $importedCount workouts locally.",
        );

        if (importedCount > 0) {
          // Trigger background sync to AWS with graceful offline resilience
          try {
            final syncSuccess = await AwsSyncService.instance
                .syncAthleteState();
            debugPrint(
              "[HealthSyncWorker] AWS background sync status: $syncSuccess",
            );
          } catch (syncError) {
            debugPrint(
              "[HealthSyncWorker] AWS background sync temporarily unavailable: $syncError. Workouts safely preserved in local encrypted storage.",
            );
          }
        }
      }
    } catch (e) {
      debugPrint(
        "[HealthSyncWorker] Background sync failed with exception: $e",
      );
      return false;
    }
    return true;
  });
}

ActivityType? _mapWorkoutType(HealthWorkoutActivityType type) {
  switch (type) {
    case HealthWorkoutActivityType.RUNNING:
      return ActivityType.running;
    case HealthWorkoutActivityType.WALKING:
      return ActivityType.walking;
    case HealthWorkoutActivityType.BIKING:
      return ActivityType.cycling;
    default:
      return null;
  }
}

class HealthSyncWorker {
  HealthSyncWorker._();
  static final HealthSyncWorker instance = HealthSyncWorker._();

  Future<void> initialize() async {
    try {
      await Workmanager().initialize(callbackDispatcher);
      debugPrint("[HealthSyncWorker] Background workmanager initialized.");
    } catch (e) {
      debugPrint("[HealthSyncWorker] Failed to initialize Workmanager: $e");
    }
  }

  Future<void> registerPeriodicSync() async {
    try {
      await Workmanager().registerPeriodicTask(
        "com.runcyra.periodicHealthSync",
        healthSyncTaskName,
        frequency: const Duration(hours: 1), // Minimum periodic interval
        existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
        constraints: Constraints(networkType: NetworkType.connected),
      );
      debugPrint("[HealthSyncWorker] Periodic sync task registered.");
    } catch (e) {
      debugPrint("[HealthSyncWorker] Failed to register task: $e");
    }
  }
}
