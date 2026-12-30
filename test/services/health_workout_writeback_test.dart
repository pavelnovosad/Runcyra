import 'package:flutter_test/flutter_test.dart';
import 'package:health/health.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/services/privacy/privacy_consent_service.dart';
import 'package:athletics_app/services/wellness/platform_health_reader.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    PrivacyConsentService.instance.testConsentOverrides = {
      DataCategory.healthMetrics: true,
    };
  });

  tearDown(() {
    PrivacyConsentService.instance.clearTestConsentOverrides();
    PlatformHealthReader.instance.workoutWriterOverride = null;
  });

  group('PlatformHealthReader workout write-back', () {
    test('requests READ_WRITE only for WORKOUT and ACTIVE_ENERGY_BURNED', () {
      final perms = PlatformHealthReader.instance.permissionsForTypes(const [
        HealthDataType.STEPS,
        HealthDataType.HEART_RATE,
        HealthDataType.WORKOUT,
        HealthDataType.ACTIVE_ENERGY_BURNED,
      ]);

      expect(perms, const [
        HealthDataAccess.READ,
        HealthDataAccess.READ,
        HealthDataAccess.READ_WRITE,
        HealthDataAccess.READ_WRITE,
      ]);
    });

    test('maps ActivityType to platform-safe HealthWorkoutActivityType', () {
      expect(
        PlatformHealthReader.mapWorkoutActivityType(
          ActivityType.running,
          isIos: true,
        ),
        HealthWorkoutActivityType.RUNNING,
      );
      expect(
        PlatformHealthReader.mapWorkoutActivityType(
          ActivityType.trailRunning,
          isIos: true,
        ),
        HealthWorkoutActivityType.RUNNING,
      );
      expect(
        PlatformHealthReader.mapWorkoutActivityType(
          ActivityType.cycling,
          isIos: true,
        ),
        HealthWorkoutActivityType.BIKING,
      );
      expect(
        PlatformHealthReader.mapWorkoutActivityType(
          ActivityType.strengthTraining,
          isIos: true,
        ),
        HealthWorkoutActivityType.TRADITIONAL_STRENGTH_TRAINING,
      );
      expect(
        PlatformHealthReader.mapWorkoutActivityType(
          ActivityType.strengthTraining,
          isIos: false,
        ),
        HealthWorkoutActivityType.STRENGTH_TRAINING,
      );
      expect(
        PlatformHealthReader.mapWorkoutActivityType(
          ActivityType.yoga,
          isIos: true,
        ),
        HealthWorkoutActivityType.YOGA,
      );
      expect(
        PlatformHealthReader.mapWorkoutActivityType(
          ActivityType.workout,
          isIos: true,
        ),
        HealthWorkoutActivityType.HIGH_INTENSITY_INTERVAL_TRAINING,
      );
      expect(
        PlatformHealthReader.mapWorkoutActivityType(
          ActivityType.other,
          isIos: true,
        ),
        HealthWorkoutActivityType.OTHER,
      );
    });

    test('estimates realistic energy burned from distance or duration', () {
      final runSession = TrainingSession(
        id: 'run-1',
        dateTime: DateTime(2026, 5, 1, 7, 30),
        distance: 10.0,
        duration: const Duration(minutes: 45),
        movingTime: const Duration(minutes: 44),
        heartRateZone: 4,
        paceZone: 4,
        perceivedExertion: 7,
        activityType: ActivityType.running,
      );
      expect(PlatformHealthReader.estimateEnergyBurnedKcal(runSession), 650);

      final strengthSession = TrainingSession(
        id: 'str-1',
        dateTime: DateTime(2026, 5, 1, 18, 0),
        distance: 0.0,
        duration: const Duration(minutes: 40),
        movingTime: const Duration(minutes: 40),
        heartRateZone: 2,
        paceZone: 1,
        perceivedExertion: 6,
        activityType: ActivityType.strengthTraining,
      );
      expect(
        PlatformHealthReader.estimateEnergyBurnedKcal(strengthSession),
        260,
      );
    });

    test('persists auto-write workouts toggle with default true', () async {
      SharedPreferences.setMockInitialValues({});
      expect(
        await PlatformHealthReader.instance.isAutoWriteWorkoutsEnabled(),
        isTrue,
      );

      await PlatformHealthReader.instance.setAutoWriteWorkoutsEnabled(false);
      expect(
        await PlatformHealthReader.instance.isAutoWriteWorkoutsEnabled(),
        isFalse,
      );
    });

    test('skips write when disabled or unauthorized', () async {
      var calls = 0;
      PlatformHealthReader.instance.workoutWriterOverride =
          ({
            required HealthWorkoutActivityType activityType,
            required DateTime start,
            required DateTime end,
            int? totalEnergyBurned,
            HealthDataUnit totalEnergyBurnedUnit = HealthDataUnit.KILOCALORIE,
            int? totalDistance,
            HealthDataUnit totalDistanceUnit = HealthDataUnit.METER,
            String? title,
            RecordingMethod recordingMethod = RecordingMethod.automatic,
          }) async {
            calls++;
            return true;
          };

      final session = TrainingSession(
        id: 'run-2',
        dateTime: DateTime(2026, 5, 2, 8, 0),
        distance: 5.0,
        duration: const Duration(minutes: 25),
        heartRateZone: 3,
        paceZone: 3,
        perceivedExertion: 5,
        activityType: ActivityType.running,
      );

      SharedPreferences.setMockInitialValues({
        PlatformHealthReader.autoWriteWorkoutsKey: false,
      });
      final disabledResult = await PlatformHealthReader.instance
          .writeWorkoutSession(
            session,
            platformSupportedOverride: true,
            isIosOverride: true,
            hasAccessOverride: true,
          );
      expect(disabledResult, isFalse);
      expect(calls, 0);

      SharedPreferences.setMockInitialValues({
        PlatformHealthReader.autoWriteWorkoutsKey: true,
      });
      final unauthResult = await PlatformHealthReader.instance
          .writeWorkoutSession(
            session,
            platformSupportedOverride: true,
            isIosOverride: true,
            hasAccessOverride: false,
          );
      expect(unauthResult, isFalse);
      expect(calls, 0);
    });

    test(
      'writes workout payload cleanly when enabled and authorized',
      () async {
        SharedPreferences.setMockInitialValues({
          PlatformHealthReader.autoWriteWorkoutsKey: true,
        });

        HealthWorkoutActivityType? capturedType;
        int? capturedDistanceMeters;
        int? capturedEnergyKcal;
        RecordingMethod? capturedMethod;
        String? capturedTitle;

        PlatformHealthReader.instance.workoutWriterOverride =
            ({
              required HealthWorkoutActivityType activityType,
              required DateTime start,
              required DateTime end,
              int? totalEnergyBurned,
              HealthDataUnit totalEnergyBurnedUnit = HealthDataUnit.KILOCALORIE,
              int? totalDistance,
              HealthDataUnit totalDistanceUnit = HealthDataUnit.METER,
              String? title,
              RecordingMethod recordingMethod = RecordingMethod.automatic,
            }) async {
              capturedType = activityType;
              capturedDistanceMeters = totalDistance;
              capturedEnergyKcal = totalEnergyBurned;
              capturedMethod = recordingMethod;
              capturedTitle = title;
              return true;
            };

        final start = DateTime(2026, 5, 3, 6, 30);
        final session = TrainingSession(
          id: 'run-3',
          dateTime: start,
          distance: 6.25,
          duration: const Duration(minutes: 30),
          heartRateZone: 4,
          paceZone: 4,
          perceivedExertion: 7,
          notes: 'Ranní tempo na Ladronce',
          activityType: ActivityType.running,
        );

        final result = await PlatformHealthReader.instance.writeWorkoutSession(
          session,
          platformSupportedOverride: true,
          isIosOverride: true,
          hasAccessOverride: true,
        );

        expect(result, isTrue);
        expect(capturedType, HealthWorkoutActivityType.RUNNING);
        expect(capturedDistanceMeters, 6250);
        expect(capturedEnergyKcal, 406);
        expect(capturedMethod, RecordingMethod.automatic);
        expect(capturedTitle, 'Ranní tempo na Ladronce');
      },
    );

    test('returns false safely if writer throws', () async {
      SharedPreferences.setMockInitialValues({
        PlatformHealthReader.autoWriteWorkoutsKey: true,
      });

      PlatformHealthReader.instance.workoutWriterOverride =
          ({
            required HealthWorkoutActivityType activityType,
            required DateTime start,
            required DateTime end,
            int? totalEnergyBurned,
            HealthDataUnit totalEnergyBurnedUnit = HealthDataUnit.KILOCALORIE,
            int? totalDistance,
            HealthDataUnit totalDistanceUnit = HealthDataUnit.METER,
            String? title,
            RecordingMethod recordingMethod = RecordingMethod.automatic,
          }) async {
            throw StateError('Simulated HealthKit write error');
          };

      final session = TrainingSession(
        id: 'run-4',
        dateTime: DateTime(2026, 5, 4, 7, 0),
        distance: 3.0,
        duration: const Duration(minutes: 15),
        heartRateZone: 3,
        paceZone: 3,
        perceivedExertion: 5,
      );

      final result = await PlatformHealthReader.instance.writeWorkoutSession(
        session,
        platformSupportedOverride: true,
        isIosOverride: true,
        hasAccessOverride: true,
      );

      expect(result, isFalse);
    });
  });
}
