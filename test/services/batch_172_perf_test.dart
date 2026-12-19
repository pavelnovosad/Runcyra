import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:athletics_app/models/nutrition_models.dart';
import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/models/user_profile.dart';
import 'package:athletics_app/services/nutrition/nutrition_service.dart';
import 'package:athletics_app/services/personal_best_level_system.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';
import 'package:athletics_app/services/strava/strava_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('StravaService optimized stream expansion & Minetti GAP', () {
    test('calculateMinettiGapSpeed matches math.pow polynomial formula', () {
      for (final grade in <double>[-10, -5, 0, 3.5, 8, 12.5]) {
        final i = grade / 100.0;
        final cr =
            155.4 * math.pow(i, 5) -
            30.4 * math.pow(i, 4) -
            43.3 * math.pow(i, 3) +
            46.3 * math.pow(i, 2) +
            19.5 * i +
            3.6;
        final expected = 4.0 * (cr / 3.6);
        final actual = StravaService.calculateMinettiGapSpeed(4.0, grade);
        expect(actual, closeTo(expected, 1e-12));
      }
    });

    test('buildDetailedArraysForTest fills 1 Hz arrays with carry-forward', () {
      final result = StravaService.buildDetailedArraysForTest(
        {'elapsed_time': 4},
        {
          'time': {
            'data': [0, 2, 4],
          },
          'distance': {
            'data': [0, 8, 20],
          },
          'altitude': {
            'data': [100, 105, 101],
          },
          'heartrate': {
            'data': [140, 148, 152],
          },
          'velocity_smooth': {
            'data': [4.0, 4.0, 5.0],
          },
          'watts': {
            'data': [250, 270, 300],
          },
          'cadence': {
            'data': [88, 90, 92],
          },
          'grade_smooth': {
            'data': [0.0, 5.0, -2.0],
          },
          'latlng': {
            'data': [
              [50.08, 14.42],
              [50.081, 14.421],
            ],
          },
        },
      );

      final distance = result['distanceBySecond'] as List<double>;
      final elevation = result['elevationBySecond'] as List<double>;
      final hr = result['heartRateBySecond'] as List<double>;
      final speed = result['speedBySecond'] as List<double>;
      final pace = result['paceBySecond'] as List<double>;
      final power = result['powerBySecond'] as List<double>;

      expect(distance, [0.0, 0.0, 0.008, 0.008, 0.02]);
      expect(elevation, [100.0, 100.0, 105.0, 105.0, 101.0]);
      expect(hr, [140.0, 140.0, 148.0, 148.0, 152.0]);
      expect(speed, [14.4, 14.4, 14.4, 14.4, 18.0]);
      expect(pace, [250.0, 250.0, 250.0, 250.0, 200.0]);
      expect(power, [250.0, 250.0, 270.0, 270.0, 300.0]);

      expect(result['minElevation'], 100.0);
      expect(result['maxElevation'], 105.0);
      expect(result['totalElevationLoss'], 4.0);
      expect(result['averagePower'], closeTo((250 + 270 + 300) / 3, 1e-9));
      expect(result['maxPower'], 300.0);
      expect(result['bestPace'], 200.0);
      expect(result['averageCadence'], closeTo(90.0, 1e-9));
      expect(result['averageGapPace'], isNotNull);
      expect((result['routePoints'] as List), hasLength(2));
    });
  });

  group('NutritionService typed model caching', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      SecureStorageService.instance.setMockInitialized(healthy: true);
      NutritionService.clearCache();
    });

    tearDown(() {
      NutritionService.cancelPendingCoachRefresh();
    });

    test(
      'isolates cache from caller mutation and invalidates on batch write',
      () async {
        final prefs = await SharedPreferences.getInstance();
        final nutrition = NutritionService(prefs);
        final food = Food(
          id: 'f1',
          name: 'Oats',
          calories: 380,
          protein: 13,
          carbs: 66,
          fat: 7,
        );
        final now = DateTime.utc(2026, 12, 18, 9, 0);

        await nutrition.saveMealEntriesBatch([
          FoodEntry(
            id: 'm1',
            food: food,
            amount: 80,
            timestamp: now,
            mealType: MealType.breakfast,
          ),
        ]);

        final firstRead = await nutrition.getMealEntries();
        expect(firstRead, hasLength(1));
        firstRead.clear();

        final secondRead = await nutrition.getMealEntries();
        expect(secondRead, hasLength(1));
        expect(secondRead.first.id, 'm1');

        await nutrition.saveMealEntriesBatch([
          FoodEntry(
            id: 'm2',
            food: food,
            amount: 100,
            timestamp: now,
            mealType: MealType.lunch,
          ),
        ]);
        final thirdRead = await nutrition.getMealEntries();
        expect(thirdRead, hasLength(2));
      },
    );
  });

  group('PersonalBestLevelSystem two-pointer & cycling power', () {
    test('bestTimeForDistanceKm finds fastest interpolated window', () {
      // Total 2.0 km over 500 seconds:
      // 0..100s: 0.0 -> 0.3 km (slow)
      // 100..300s: 0.3 -> 1.3 km (1.0 km in 200s!)
      // 300..500s: 1.3 -> 2.0 km (slow)
      final distances = List<double>.generate(501, (s) {
        if (s <= 100) return s * 0.003;
        if (s <= 300) return 0.3 + (s - 100) * 0.005;
        return 1.3 + (s - 300) * 0.0035;
      });
      final session = TrainingSession(
        id: 'run-1',
        dateTime: DateTime.utc(2026, 12, 10),
        activityType: ActivityType.running,
        duration: const Duration(seconds: 500),
        distance: 2.0,
        perceivedExertion: 5,
        heartRateZone: 2,
        paceZone: 2,
        distanceBySecond: distances,
      );

      final best1k = PersonalBestLevelSystem.bestTimeForDistanceKm(
        session,
        1.0,
      );
      expect(best1k, isNotNull);
      expect(best1k!, closeTo(200.0, 0.5));
    });

    test(
      'bestTimeForDistanceKm falls back to session duration near target',
      () {
        final session = TrainingSession(
          id: 'run-5k',
          dateTime: DateTime.utc(2026, 12, 11),
          activityType: ActivityType.running,
          duration: const Duration(seconds: 1200),
          distance: 5.05,
          perceivedExertion: 7,
          heartRateZone: 4,
          paceZone: 4,
        );
        expect(
          PersonalBestLevelSystem.bestTimeForDistanceKm(session, 5.0),
          1200.0,
        );
      },
    );

    test('buildSnapshotsWithActivities extracts cycling power PBs once', () {
      final ride = TrainingSession(
        id: 'ride-1',
        dateTime: DateTime.utc(2026, 12, 12),
        activityType: ActivityType.cycling,
        duration: const Duration(seconds: 120),
        distance: 1.2,
        perceivedExertion: 6,
        heartRateZone: 3,
        paceZone: 3,
        powerBySecond: List<double>.filled(120, 320.0),
        speedBySecond: List<double>.filled(120, 36.0),
      );
      final snapshots = PersonalBestLevelSystem.buildSnapshotsWithActivities(
        UserProfile(name: 'Test', createdAt: DateTime.utc(2026, 1, 1)),
        [ride],
      );
      final power30s = snapshots.firstWhere(
        (s) => s.benchmark.discipline == 'Bike Power 30s',
      );
      expect(power30s.currentEntry?.performance, '320 W');
    });
  });
}
