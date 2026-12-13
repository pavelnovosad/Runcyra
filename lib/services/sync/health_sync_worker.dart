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
            await PlatformHealthReader.instance.hasPlatformAccess() ||
            (await health.hasPermissions(types) ?? false);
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
        final healthData = await health.getHealthDataFromTypes(
          startTime: yesterday,
          endTime: now,
          types: types,
        );

        if (healthData.isEmpty) {
          debugPrint(
            "[HealthSyncWorker] No new workout records found in the last 24h.",
          );
          return true;
        }

        final trainingService = TrainingService();

        int importedCount = 0;
        for (final data in healthData) {
          // Process only running and cycling workouts
          if (data.value is WorkoutHealthValue) {
            final workout = data.value as WorkoutHealthValue;
            final activityType = _mapWorkoutType(workout.workoutActivityType);

            if (activityType == null) continue;

            final workoutId = 'health_${data.dateFrom.millisecondsSinceEpoch}';

            // Map distance in kilometers (standard WorkoutHealthValue distance is in meters)
            final double distanceKm = (workout.totalDistance ?? 0.0) / 1000.0;

            // Check if workout already exists in local training history
            final existingSessions = await trainingService.getSessionsForWeek(
              data.dateFrom.subtract(const Duration(days: 7)),
            );
            final isDuplicate = existingSessions.any(
              (s) =>
                  s.id == workoutId ||
                  (s.dateTime.difference(data.dateFrom).abs().inMinutes < 5),
            );

            if (isDuplicate) {
              debugPrint(
                "[HealthSyncWorker] Skipping duplicate workout: $workoutId",
              );
              continue;
            }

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

            // Persist locally (will automatically queue for Unity and award XP)
            await trainingService.saveTrainingSession(session);
            importedCount++;
          }
        }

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
