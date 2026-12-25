import 'package:flutter/foundation.dart';
import 'package:health/health.dart';
import 'package:workmanager/workmanager.dart';
import '../aws/aws_auth_service.dart';
import '../aws/aws_backup_service.dart';
import '../privacy/privacy_consent_service.dart';
import '../training/training_service.dart';
import '../../models/training_session.dart';
import '../wellness/platform_health_reader.dart';
import 'aws_sync_service.dart';

const String healthSyncTaskName = "com.runcyra.healthSyncTask";
const String healthSyncUniqueName = "com.runcyra.periodicHealthSync";

/// Executes one background health workout sync pass after enforcing active
/// authentication, account ownership stability, and `DataCategory.healthMetrics`
/// consent both before and after OS health queries.
@visibleForTesting
Future<bool> runBackgroundHealthSync({
  Future<void> Function()? ensureAuthInitialized,
  bool Function()? isSignedIn,
  String? Function()? currentUserId,
  int Function()? wipeEpochProvider,
  Future<bool> Function()? hasHealthConsent,
  Future<void> Function()? cancelPeriodicSync,
  Future<bool> Function()? hasOsPermissions,
  Future<List<HealthDataPoint>> Function(DateTime start, DateTime end)?
  fetchWorkouts,
  Future<List<TrainingSession>> Function()? loadExistingSessions,
  Future<void> Function(List<TrainingSession> sessions, int expectedWipeEpoch)?
  saveSessions,
  Future<bool> Function()? syncToCloud,
}) async {
  final authInit =
      ensureAuthInitialized ?? () => AwsAuthService.instance.init();
  final signedInCheck = isSignedIn ?? () => AwsAuthService.instance.isSignedIn;
  final userIdCheck =
      currentUserId ?? () => AwsAuthService.instance.currentUser?.id;
  final wipeEpochCheck =
      wipeEpochProvider ?? () => AwsBackupService.instance.wipeEpoch;
  final consentCheck =
      hasHealthConsent ??
      () => PrivacyConsentService.instance.hasConsented(
        DataCategory.healthMetrics,
      );
  final cancelSync =
      cancelPeriodicSync ??
      () => HealthSyncWorker.instance.cancelPeriodicSync();

  await authInit();
  final startUserId = userIdCheck();
  final startConsent = await consentCheck();
  if (!signedInCheck() || startUserId == null || startUserId.isEmpty) {
    debugPrint(
      "[HealthSyncWorker] No active signed-in session. Cancelling periodic sync.",
    );
    await cancelSync();
    return true;
  }
  if (!startConsent) {
    debugPrint(
      "[HealthSyncWorker] healthMetrics consent not granted. Cancelling periodic sync.",
    );
    await cancelSync();
    return true;
  }

  final startWipeEpoch = wipeEpochCheck();

  bool sessionStillAuthorized() {
    return signedInCheck() &&
        userIdCheck() == startUserId &&
        wipeEpochCheck() == startWipeEpoch;
  }

  final hasPermissions = hasOsPermissions != null
      ? await hasOsPermissions()
      : await (() async {
          final health = Health();
          final types = [HealthDataType.WORKOUT];
          return await PlatformHealthReader.instance
                  .hasPlatformAccess()
                  .timeout(const Duration(seconds: 20)) ||
              (await health
                      .hasPermissions(types)
                      .timeout(const Duration(seconds: 20)) ??
                  false);
        })();
  if (!hasPermissions) {
    debugPrint(
      "[HealthSyncWorker] No Health permissions granted. Background sync aborted.",
    );
    return true;
  }

  if (!sessionStillAuthorized() || !await consentCheck()) {
    debugPrint(
      "[HealthSyncWorker] Session or consent changed before health read. Aborting.",
    );
    return true;
  }

  final now = DateTime.now();
  final yesterday = now.subtract(const Duration(days: 1));
  debugPrint(
    "[HealthSyncWorker] Fetching health workouts from $yesterday to $now",
  );
  final healthData = fetchWorkouts != null
      ? await fetchWorkouts(yesterday, now)
      : await Health()
            .getHealthDataFromTypes(
              startTime: yesterday,
              endTime: now,
              types: const [HealthDataType.WORKOUT],
            )
            .timeout(const Duration(seconds: 20));

  if (!sessionStillAuthorized() || !await consentCheck()) {
    debugPrint(
      "[HealthSyncWorker] Session or consent changed during health read. Discarding workouts.",
    );
    return true;
  }

  if (healthData.isEmpty) {
    debugPrint(
      "[HealthSyncWorker] No new workout records found in the last 24h.",
    );
    return true;
  }

  final trainingService = TrainingService();
  final existingSessions = loadExistingSessions != null
      ? await loadExistingSessions()
      : await trainingService.getAllTrainingSessions();
  if (!sessionStillAuthorized() || !await consentCheck()) {
    debugPrint(
      "[HealthSyncWorker] Session or consent changed after loading local sessions. Aborting.",
    );
    return true;
  }

  final existingIds = existingSessions.map((s) => s.id).toSet();
  final existingTimestamps = existingSessions.map((s) => s.dateTime).toList();
  final newSessions = <TrainingSession>[];

  for (final data in healthData) {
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
        debugPrint("[HealthSyncWorker] Skipping duplicate workout: $workoutId");
        continue;
      }

      final double distanceKm = (workout.totalDistance ?? 0.0) / 1000.0;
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
        heartRateZone: 3,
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
    if (!sessionStillAuthorized() || !await consentCheck()) {
      debugPrint(
        "[HealthSyncWorker] Session or consent changed before persistence. Aborting.",
      );
      return true;
    }
    if (saveSessions != null) {
      await saveSessions(newSessions, startWipeEpoch);
    } else {
      await trainingService.saveTrainingSessionsBatchWithCoachSync(
        newSessions,
        refreshCoach: true,
        reason: 'Background health sync',
        expectedWipeEpoch: startWipeEpoch,
      );
    }
  }

  final importedCount = newSessions.length;
  debugPrint("[HealthSyncWorker] Imported $importedCount workouts locally.");

  if (importedCount > 0) {
    if (!sessionStillAuthorized() || !await consentCheck()) {
      debugPrint(
        "[HealthSyncWorker] Session or consent changed before cloud sync. Skipping AWS sync.",
      );
      return true;
    }
    try {
      final syncSuccess = syncToCloud != null
          ? await syncToCloud()
          : await AwsSyncService.instance.syncAthleteState();
      debugPrint("[HealthSyncWorker] AWS background sync status: $syncSuccess");
    } catch (syncError) {
      debugPrint(
        "[HealthSyncWorker] AWS background sync temporarily unavailable: $syncError. Workouts safely preserved in local encrypted storage.",
      );
    }
  }
  return true;
}

@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((taskName, inputData) async {
    debugPrint(
      "[HealthSyncWorker] Background execution triggered for task: $taskName",
    );

    try {
      if (taskName == healthSyncTaskName) {
        return await runBackgroundHealthSync();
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
      final signedIn =
          AwsAuthService.instance.isSignedIn &&
          AwsAuthService.instance.currentUser != null;
      final hasConsent = signedIn
          ? await PrivacyConsentService.instance.hasConsented(
              DataCategory.healthMetrics,
            )
          : false;
      if (!signedIn || !hasConsent) {
        await cancelPeriodicSync();
        debugPrint(
          "[HealthSyncWorker] Skipping periodic sync registration (signedIn=$signedIn, healthConsent=$hasConsent).",
        );
        return;
      }

      await Workmanager().registerPeriodicTask(
        healthSyncUniqueName,
        healthSyncTaskName,
        frequency: const Duration(hours: 1),
        existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
        constraints: Constraints(networkType: NetworkType.connected),
      );
      debugPrint("[HealthSyncWorker] Periodic sync task registered.");
    } catch (e) {
      debugPrint("[HealthSyncWorker] Failed to register task: $e");
    }
  }

  Future<void> cancelPeriodicSync() async {
    try {
      await Workmanager().cancelByUniqueName(healthSyncUniqueName);
      debugPrint("[HealthSyncWorker] Periodic sync task cancelled.");
    } catch (e) {
      debugPrint("[HealthSyncWorker] Failed to cancel task: $e");
    }
  }
}
