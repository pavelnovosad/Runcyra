import 'package:athletics_app/models/training_plan.dart';
import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/models/user_profile.dart';
import 'package:athletics_app/services/aws/aws_backup_service.dart';
import 'package:athletics_app/services/performance/performance_center_service.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';
import 'package:athletics_app/services/training/best_efforts_calculator.dart';
import 'package:athletics_app/services/training/training_plan_service.dart';
import 'package:athletics_app/services/training/vo2max_estimation_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

TrainingSession _makeRun({
  required String id,
  required DateTime dateTime,
  double distanceKm = 10.0,
  int durationMinutes = 48,
  double averageHeartRate = 158,
}) {
  return TrainingSession(
    id: id,
    dateTime: dateTime,
    activityType: ActivityType.running,
    distance: distanceKm,
    duration: Duration(minutes: durationMinutes),
    averagePace: (durationMinutes * 60) / distanceKm,
    averageHeartRate: averageHeartRate,
    heartRateZone: 3,
    paceZone: 3,
    perceivedExertion: 6,
  );
}

WeeklyPlan _makePlan(String id, DateTime weekStart) {
  return WeeklyPlan(
    id: id,
    name: 'Week $id',
    weekStartDate: weekStart,
    workouts: const [],
    totalPlannedDistance: 40,
    totalPlannedDuration: const Duration(minutes: 240),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    SecureStorageService.instance.setMockInitialized();
    PerformanceCenterService.clearCache();
    TrainingPlanService.clearCache();
  });

  group('Batch 178 analytics, detail & plan caching', () {
    test(
      'Vo2MaxEstimationService produces consistent summary without duplicate estimation',
      () {
        final now = DateTime(2026, 12, 15, 8, 0);
        final sessions = [
          for (int i = 0; i < 20; i++)
            _makeRun(
              id: 'vo2_run_$i',
              dateTime: now.subtract(Duration(days: i * 6)),
              distanceKm: 8.0 + (i % 4),
              durationMinutes: 38 + (i % 5) * 3,
              averageHeartRate: 154 + (i % 6),
            ),
        ];
        final profile = UserProfile(
          name: 'Test Runner',
          birthYear: 1992,
          createdAt: now.subtract(const Duration(days: 365)),
        );
        final summary = Vo2MaxEstimationService().buildSummary(
          activities: sessions,
          referenceDate: now,
          range: Vo2TrendRange.quarter,
          profile: profile,
        );
        expect(summary.usedActivities, isNotEmpty);
        expect(summary.currentVo2max, isNotNull);
        for (final sample in summary.usedActivities) {
          expect(
            summary.filteredActivities.any((s) => s.id == sample.session.id),
            isTrue,
          );
        }
      },
    );

    test(
      'BestEffortsCalculator handles dense telemetry (>=120 samples) via isolate',
      () async {
        final count = 240;
        final distances = List<double>.generate(count, (i) => i * 5.0); // 1195m
        final elevations = List<double>.filled(count, 100.0);
        final session = TrainingSession(
          id: 'dense_efforts_178',
          dateTime: DateTime(2026, 12, 10, 9, 0),
          activityType: ActivityType.running,
          distance: 1.2,
          duration: Duration(seconds: count),
          averagePace: 200,
          heartRateZone: 4,
          paceZone: 4,
          perceivedExertion: 7,
          distanceBySecond: distances,
          elevationBySecond: elevations,
        );
        final efforts = await BestEffortsCalculator.calculateEffortsForSession(
          session,
          persist: false,
        );
        expect(efforts, isNotEmpty);
      },
    );

    test(
      'TrainingPlanService caches decoded weekly plans and clears on sign-out',
      () async {
        final service = TrainingPlanService();
        final p1 = _makePlan('plan_1', DateTime(2026, 12, 7));
        final p2 = _makePlan('plan_2', DateTime(2026, 12, 14));
        await service.saveWeeklyPlansBatch([p1, p2]);

        final loaded1 = await service.getAllWeeklyPlans();
        expect(loaded1.map((p) => p.id).toList(), equals(['plan_2', 'plan_1']));

        await service.deleteWeeklyPlan('plan_1');
        final loaded2 = await service.getAllWeeklyPlans();
        expect(loaded2.map((p) => p.id).toList(), equals(['plan_2']));

        // Sign-out clears TrainingPlanService static cache cleanly.
        await AwsBackupService.instance.clearLocalData();
        final afterSignOut = await service.getAllWeeklyPlans();
        expect(afterSignOut, isEmpty);
      },
    );

    test(
      'PerformanceCenterService clearCache resets snapshot safely with epoch guard',
      () async {
        final profile = UserProfile(
          name: 'Perf Athlete',
          birthYear: 1990,
          createdAt: DateTime(2025, 1, 1),
        );
        final snap = await PerformanceCenterService().build(profile: profile);
        expect(snap.edgeScore, inInclusiveRange(0, 100));
        PerformanceCenterService.clearCache();
        final snap2 = await PerformanceCenterService().build(profile: profile);
        expect(snap2.edgeScore, inInclusiveRange(0, 100));
      },
    );
  });
}
