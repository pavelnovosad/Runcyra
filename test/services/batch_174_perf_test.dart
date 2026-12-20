import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health/health.dart';

import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/models/user_profile.dart';
import 'package:athletics_app/screens/wellness/gym_anatomy/realistic_muscle_model_painter.dart';
import 'package:athletics_app/services/native/widgetkit_sync_service.dart';
import 'package:athletics_app/services/wellness/wellness_score_calculator.dart';

HealthDataPoint _numPoint(
  HealthDataType type,
  num val,
  DateTime from,
  DateTime to,
  String uuid,
) {
  return HealthDataPoint(
    uuid: uuid,
    value: NumericHealthValue(numericValue: val),
    type: type,
    unit: HealthDataUnit.COUNT,
    dateFrom: from,
    dateTo: to,
    sourcePlatform: HealthPlatformType.appleHealth,
    sourceDeviceId: 'dev1',
    sourceId: 'src1',
    sourceName: 'TestWatch',
  );
}

dynamic _computeWellnessTestIsolate(
  ({List<HealthDataPoint> points, DateTime now, UserProfile profile}) args,
) {
  return WellnessScoreCalculator.instance.buildSnapshotFromData(
    points: args.points,
    detectedSources: const ['Apple Health'],
    now: args.now,
    profile: args.profile,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ActiveMuscleRevealClipper.shouldReclip', () {
    test('skips reclip when only animationValue changes', () {
      const fatigue = <String, double>{'quadriceps': 50.0};
      final p1 = RealisticMuscleModelPainter(
        viewSide: MuscleViewSide.anterior,
        selectedMuscleKey: 'quadriceps',
        muscleFatigue: fatigue,
        animationValue: 0.1,
      );
      final p2 = RealisticMuscleModelPainter(
        viewSide: MuscleViewSide.anterior,
        selectedMuscleKey: 'quadriceps',
        muscleFatigue: Map<String, double>.from(fatigue),
        animationValue: 0.8,
      );
      final c1 = ActiveMuscleRevealClipper(painter: p1);
      final c2 = ActiveMuscleRevealClipper(painter: p2);
      expect(c2.shouldReclip(c1), isFalse);
    });

    test('reclips when selectedMuscleKey or fatigue value changes', () {
      final p1 = RealisticMuscleModelPainter(
        viewSide: MuscleViewSide.anterior,
        selectedMuscleKey: 'quadriceps',
        muscleFatigue: const {'quadriceps': 50.0},
        animationValue: 0.1,
      );
      final p2 = RealisticMuscleModelPainter(
        viewSide: MuscleViewSide.anterior,
        selectedMuscleKey: 'chest',
        muscleFatigue: const {'quadriceps': 50.0},
        animationValue: 0.1,
      );
      final p3 = RealisticMuscleModelPainter(
        viewSide: MuscleViewSide.anterior,
        selectedMuscleKey: 'quadriceps',
        muscleFatigue: const {'quadriceps': 80.0},
        animationValue: 0.1,
      );
      final c1 = ActiveMuscleRevealClipper(painter: p1);
      expect(ActiveMuscleRevealClipper(painter: p2).shouldReclip(c1), isTrue);
      expect(ActiveMuscleRevealClipper(painter: p3).shouldReclip(c1), isTrue);
    });
  });

  group('WidgetKitSyncService.buildSnapshot O(N) latest scan', () {
    test('picks latest session without mutating input order', () {
      final older = TrainingSession(
        id: 'old',
        dateTime: DateTime(2026, 12, 15, 8, 0),
        activityType: ActivityType.running,
        duration: const Duration(minutes: 30),
        distance: 5.0,
        perceivedExertion: 5,
        heartRateZone: 2,
        paceZone: 2,
      );
      final newest = TrainingSession(
        id: 'new',
        dateTime: DateTime(2026, 12, 18, 9, 0),
        activityType: ActivityType.running,
        duration: const Duration(minutes: 50),
        distance: 10.0,
        perceivedExertion: 6,
        heartRateZone: 3,
        paceZone: 3,
      );
      final sessions = [older, newest];
      final snapshot = WidgetKitSyncService.buildSnapshot(
        profile: UserProfile(name: 'Runner', createdAt: DateTime.utc(2026)),
        sessions: sessions,
        recoveryScore: 78,
        weeklyGoalKm: 30.0,
        now: DateTime(2026, 12, 18, 12, 0),
      );
      expect(sessions.first.id, 'old');
      expect(snapshot.weeklyDistanceKm, 15.0);
      expect(snapshot.presets.first.summary, contains('15.0 / 30 km'));
    });
  });

  group('WellnessScoreCalculator single-pass O(N) bucketing', () {
    test('aggregates sleep, steps, HRV, RHR, resp, and workout minutes', () {
      final now = DateTime(2026, 12, 19, 12, 0);
      final today = DateTime(2026, 12, 19);
      final yesterday = DateTime(2026, 12, 18);

      final points = <HealthDataPoint>[
        // Cross-midnight sleep ending today (7h 30m = 450 min)
        _numPoint(
          HealthDataType.SLEEP_SESSION,
          450,
          DateTime(2026, 12, 18, 23, 0),
          DateTime(2026, 12, 19, 6, 30),
          'sleep1',
        ),
        // Staged sleep fallback on yesterday (60 + 90 = 150 min)
        _numPoint(
          HealthDataType.SLEEP_DEEP,
          60,
          DateTime(2026, 12, 18, 1, 0),
          DateTime(2026, 12, 18, 2, 0),
          'sd1',
        ),
        _numPoint(
          HealthDataType.SLEEP_REM,
          90,
          DateTime(2026, 12, 18, 3, 0),
          DateTime(2026, 12, 18, 4, 30),
          'sd2',
        ),
        // Steps today
        _numPoint(
          HealthDataType.STEPS,
          4000,
          today.add(const Duration(hours: 9)),
          today.add(const Duration(hours: 10)),
          'st1',
        ),
        _numPoint(
          HealthDataType.STEPS,
          6500,
          today.add(const Duration(hours: 11)),
          today.add(const Duration(hours: 12)),
          'st2',
        ),
        // HRV average today: (60 + 80) / 2 = 70
        _numPoint(
          HealthDataType.HEART_RATE_VARIABILITY_SDNN,
          60,
          today.add(const Duration(hours: 6)),
          today.add(const Duration(hours: 6, minutes: 5)),
          'hrv1',
        ),
        _numPoint(
          HealthDataType.HEART_RATE_VARIABILITY_RMSSD,
          80,
          today.add(const Duration(hours: 7)),
          today.add(const Duration(hours: 7, minutes: 5)),
          'hrv2',
        ),
        // Resting HR today
        _numPoint(
          HealthDataType.RESTING_HEART_RATE,
          50,
          today.add(const Duration(hours: 6)),
          today.add(const Duration(hours: 6, minutes: 1)),
          'rhr1',
        ),
        // Respiratory rate today
        _numPoint(
          HealthDataType.RESPIRATORY_RATE,
          14.5,
          today.add(const Duration(hours: 5)),
          today.add(const Duration(hours: 5, minutes: 1)),
          'resp1',
        ),
        // Workout fallback on yesterday (45 min)
        _numPoint(
          HealthDataType.WORKOUT,
          45,
          yesterday.add(const Duration(hours: 17)),
          yesterday.add(const Duration(hours: 17, minutes: 45)),
          'wo1',
        ),
      ];

      final summaries = WellnessScoreCalculator.instance.buildDailySummaries(
        points,
        now,
      );
      expect(summaries, hasLength(30));

      final todaySummary = summaries.last;
      final yesterdaySummary = summaries[28];

      expect(todaySummary.sleepMinutes, 450.0);
      expect(todaySummary.steps, 10500);
      expect(todaySummary.hrv, closeTo(70.0, 1e-9));
      expect(todaySummary.restingHr, closeTo(50.0, 1e-9));
      expect(todaySummary.respiratoryRate, closeTo(14.5, 1e-9));

      expect(yesterdaySummary.sleepMinutes, 150.0);
      expect(yesterdaySummary.exerciseMinutes, 45.0);
    });

    test('HealthDataPoint payload is sendable to compute isolate', () async {
      final now = DateTime(2026, 12, 19, 12, 0);
      final points = [
        _numPoint(
          HealthDataType.STEPS,
          5000,
          DateTime(2026, 12, 19, 8, 0),
          DateTime(2026, 12, 19, 9, 0),
          'iso1',
        ),
      ];
      final snapshot = await compute(_computeWellnessTestIsolate, (
        points: points,
        now: now,
        profile: UserProfile(name: 'Iso', createdAt: DateTime.utc(2026)),
      ));
      expect(snapshot.dailySummaries, hasLength(30));
    });
  });
}
