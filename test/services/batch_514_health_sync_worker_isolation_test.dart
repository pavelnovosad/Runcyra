import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/services/sync/health_sync_worker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health/health.dart';

HealthDataPoint _sampleWorkout() {
  final start = DateTime(2026, 12, 25, 8, 0);
  final end = start.add(const Duration(minutes: 40));
  return HealthDataPoint(
    uuid: 'w-1',
    value: WorkoutHealthValue(
      workoutActivityType: HealthWorkoutActivityType.RUNNING,
      totalDistance: 8000,
    ),
    type: HealthDataType.WORKOUT,
    unit: HealthDataUnit.NO_UNIT,
    dateFrom: start,
    dateTo: end,
    sourcePlatform: HealthPlatformType.appleHealth,
    sourceDeviceId: 'dev-1',
    sourceId: 'src-1',
    sourceName: 'Apple Watch',
  );
}

void main() {
  test('aborts and cancels periodic sync when signed out', () async {
    var cancelled = false;
    var fetched = false;
    var saved = false;
    var synced = false;

    final ok = await runBackgroundHealthSync(
      ensureAuthInitialized: () async {},
      isSignedIn: () => false,
      currentUserId: () => null,
      wipeEpochProvider: () => 1,
      hasHealthConsent: () async => true,
      cancelPeriodicSync: () async => cancelled = true,
      hasOsPermissions: () async => true,
      fetchWorkouts: (_, _) async {
        fetched = true;
        return [_sampleWorkout()];
      },
      loadExistingSessions: () async => const <TrainingSession>[],
      saveSessions: (_, _) async => saved = true,
      syncToCloud: () async => synced = true,
    );

    expect(ok, isTrue);
    expect(cancelled, isTrue);
    expect(fetched, isFalse);
    expect(saved, isFalse);
    expect(synced, isFalse);
  });

  test(
    'aborts and cancels periodic sync when healthMetrics consent missing',
    () async {
      var cancelled = false;
      var fetched = false;
      var saved = false;

      final ok = await runBackgroundHealthSync(
        ensureAuthInitialized: () async {},
        isSignedIn: () => true,
        currentUserId: () => 'user-1',
        wipeEpochProvider: () => 1,
        hasHealthConsent: () async => false,
        cancelPeriodicSync: () async => cancelled = true,
        hasOsPermissions: () async => true,
        fetchWorkouts: (_, _) async {
          fetched = true;
          return [_sampleWorkout()];
        },
        loadExistingSessions: () async => const <TrainingSession>[],
        saveSessions: (_, _) async => saved = true,
        syncToCloud: () async => true,
      );

      expect(ok, isTrue);
      expect(cancelled, isTrue);
      expect(fetched, isFalse);
      expect(saved, isFalse);
    },
  );

  test('discards workouts if wipeEpoch changes mid-flight', () async {
    var wipeEpoch = 3;
    var saved = false;
    var synced = false;

    final ok = await runBackgroundHealthSync(
      ensureAuthInitialized: () async {},
      isSignedIn: () => true,
      currentUserId: () => 'user-1',
      wipeEpochProvider: () => wipeEpoch,
      hasHealthConsent: () async => true,
      cancelPeriodicSync: () async {},
      hasOsPermissions: () async => true,
      fetchWorkouts: (_, _) async {
        wipeEpoch = 4;
        return [_sampleWorkout()];
      },
      loadExistingSessions: () async => const <TrainingSession>[],
      saveSessions: (_, _) async => saved = true,
      syncToCloud: () async => synced = true,
    );

    expect(ok, isTrue);
    expect(saved, isFalse);
    expect(synced, isFalse);
  });

  test(
    'persists and syncs when signed in with consent and stable epoch',
    () async {
      final savedSessions = <TrainingSession>[];
      int? capturedEpoch;
      var synced = false;

      final ok = await runBackgroundHealthSync(
        ensureAuthInitialized: () async {},
        isSignedIn: () => true,
        currentUserId: () => 'user-1',
        wipeEpochProvider: () => 5,
        hasHealthConsent: () async => true,
        cancelPeriodicSync: () async {},
        hasOsPermissions: () async => true,
        fetchWorkouts: (_, _) async => [_sampleWorkout()],
        loadExistingSessions: () async => const <TrainingSession>[],
        saveSessions: (sessions, epoch) async {
          savedSessions.addAll(sessions);
          capturedEpoch = epoch;
        },
        syncToCloud: () async {
          synced = true;
          return true;
        },
      );

      expect(ok, isTrue);
      expect(savedSessions, hasLength(1));
      expect(savedSessions.first.distance, 8.0);
      expect(capturedEpoch, 5);
      expect(synced, isTrue);
    },
  );
}
