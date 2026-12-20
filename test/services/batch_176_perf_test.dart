import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:athletics_app/models/training_plan.dart';
import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/models/user_profile.dart';
import 'package:athletics_app/services/alerts/adaptive_alert_routing_service.dart';
import 'package:athletics_app/services/alerts/adaptive_alert_service.dart';
import 'package:athletics_app/services/autopilot/autopilot_day_service.dart';
import 'package:athletics_app/services/autopilot/weekly_autopilot_service.dart';
import 'package:athletics_app/services/aws/aws_backup_service.dart';
import 'package:athletics_app/services/rules/rule_engine_service.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';
import 'package:athletics_app/services/streak_service.dart';
import 'package:athletics_app/services/training/training_plan_service.dart';
import 'package:athletics_app/services/truth/data_truth_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('TrainingPlanService.saveWeeklyPlansBatch', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      SecureStorageService.instance.setMockInitialized(healthy: true);
    });

    test(
      'saves multiple weeks and updates existing ids without duplicates',
      () async {
        final service = TrainingPlanService();
        final w1 = WeeklyPlan(
          id: 'batch_w1',
          name: 'Week 1',
          weekStartDate: DateTime(2026, 12, 7),
          workouts: const [],
          totalPlannedDistance: 30,
          totalPlannedDuration: const Duration(hours: 3),
        );
        final w2 = WeeklyPlan(
          id: 'batch_w2',
          name: 'Week 2',
          weekStartDate: DateTime(2026, 12, 14),
          workouts: const [],
          totalPlannedDistance: 35,
          totalPlannedDuration: const Duration(hours: 3, minutes: 30),
        );

        await service.saveWeeklyPlansBatch([w1, w2]);
        var loaded = await service.getAllWeeklyPlans();
        expect(loaded, hasLength(2));
        expect(loaded.map((p) => p.id).toSet(), {'batch_w1', 'batch_w2'});

        // Update week 1 and add week 3 in a single batch
        final w1Updated = WeeklyPlan(
          id: 'batch_w1',
          name: 'Week 1 Revised',
          weekStartDate: DateTime(2026, 12, 7),
          workouts: const [],
          totalPlannedDistance: 32,
          totalPlannedDuration: const Duration(hours: 3, minutes: 10),
        );
        final w3 = WeeklyPlan(
          id: 'batch_w3',
          name: 'Week 3',
          weekStartDate: DateTime(2026, 12, 21),
          workouts: const [],
          totalPlannedDistance: 40,
          totalPlannedDuration: const Duration(hours: 4),
        );

        await service.saveWeeklyPlansBatch([w1Updated, w3]);
        loaded = await service.getAllWeeklyPlans();
        expect(loaded, hasLength(3));
        expect(
          loaded.firstWhere((p) => p.id == 'batch_w1').name,
          'Week 1 Revised',
        );
      },
    );
  });

  group('StreakService.computeAndSyncStreaksFromSessions', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test(
      'computes streaks and skips redundant backup sync when unchanged',
      () async {
        final today = DateTime.now();
        final yesterday = today.subtract(const Duration(days: 1));
        final sessions = [
          TrainingSession(
            id: 'st_1',
            dateTime: today,
            activityType: ActivityType.running,
            duration: const Duration(minutes: 30),
            distance: 5.0,
            perceivedExertion: 5,
            heartRateZone: 2,
            paceZone: 2,
          ),
          TrainingSession(
            id: 'st_2',
            dateTime: yesterday,
            activityType: ActivityType.running,
            duration: const Duration(minutes: 30),
            distance: 5.0,
            perceivedExertion: 5,
            heartRateZone: 2,
            paceZone: 2,
          ),
        ];

        final service = StreakService();
        final first = await service.computeAndSyncStreaksFromSessions(sessions);
        expect(first.currentStreak, 2);
        expect(first.longestStreak, 2);

        // Clear pending backup dirty flag, then rerun with unchanged sessions
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool('aws_backup_pending_sync', false);

        final second = await service.computeAndSyncStreaksFromSessions(
          sessions,
        );
        expect(second.currentStreak, 2);
        expect(second.longestStreak, 2);
        expect(prefs.getBool('aws_backup_pending_sync'), isFalse);
      },
    );
  });

  group('Batch 176 command/alert caches & sign-out clearing', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      SecureStorageService.instance.setMockInitialized(healthy: true);
      DataTruthService.clearCache();
      RuleEngineService.clearCache();
      AutopilotDayService.clearCache();
      WeeklyAutopilotService.clearCache();
      AdaptiveAlertService.clearCache();
      AdaptiveAlertRoutingService.clearCache();
    });

    test('in-flight builds share cache and clearLocalData clears them', () async {
      final profile = UserProfile(
        name: 'Alert Runner',
        createdAt: DateTime.utc(2026, 1, 1),
      );
      final routing = AdaptiveAlertRoutingService();
      final results = await Future.wait([
        routing.build(profile: profile),
        routing.build(profile: profile),
      ]);
      expect(identical(results[0], results[1]), isTrue);

      try {
        await AwsBackupService.instance.clearLocalData();
      } catch (_) {
        // Native plugin channels may throw in unit tests after caches are cleared.
      }

      final afterClear = await routing.build(profile: profile);
      expect(identical(results[0], afterClear), isFalse);
    });
  });
}
