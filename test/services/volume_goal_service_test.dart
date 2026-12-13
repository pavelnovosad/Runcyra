import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/models/user_profile.dart';
import 'package:athletics_app/services/native/widgetkit_sync_service.dart';
import 'package:athletics_app/services/training/volume_goal_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const service = VolumeGoalService();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('VolumeGoalService persistence', () {
    test(
      'loads null goals initially and saves rounded weekly/monthly values',
      () async {
        final initial = await service.load();
        expect(initial.weeklyGoalKm, isNull);
        expect(initial.monthlyGoalKm, isNull);

        await service.saveWeeklyGoal(42.36);
        await service.saveMonthlyGoal(180.04);

        final loaded = await service.load();
        expect(loaded.weeklyGoalKm, 42.4);
        expect(loaded.monthlyGoalKm, 180.0);
      },
    );

    test(
      'clears goals when saving null, zero, negative, or non-finite values',
      () async {
        await service.saveWeeklyGoal(50);
        await service.saveMonthlyGoal(200);

        await service.saveWeeklyGoal(null);
        await service.saveMonthlyGoal(0);
        var loaded = await service.load();
        expect(loaded.weeklyGoalKm, isNull);
        expect(loaded.monthlyGoalKm, isNull);

        await service.saveWeeklyGoal(double.nan);
        await service.saveMonthlyGoal(-10);
        loaded = await service.load();
        expect(loaded.weeklyGoalKm, isNull);
        expect(loaded.monthlyGoalKm, isNull);
      },
    );
  });

  group('VolumeGoalService.evaluateProgress', () {
    test('computes pro-rated weekly schedule pace and clamped completion', () {
      // Wednesday (weekday = 3 -> 3/7 elapsed)
      final wed = DateTime(2026, 11, 25, 10, 0);
      final ahead = VolumeGoalService.evaluateProgress(
        completedKm: 35.0,
        goalKm: 70.0,
        isMonthly: false,
        now: wed,
      );
      expect(ahead.progressFraction, closeTo(0.5, 0.0001));
      expect(ahead.percentInt, 50);
      expect(ahead.remainingKm, closeTo(35.0, 0.0001));
      expect(ahead.expectedPaceKm, closeTo(30.0, 0.0001));
      expect(ahead.deltaVsExpectedKm, closeTo(5.0, 0.0001));

      // Over 100% on Sunday
      final sun = DateTime(2026, 11, 29, 20, 0);
      final completed = VolumeGoalService.evaluateProgress(
        completedKm: 75.0,
        goalKm: 70.0,
        isMonthly: false,
        now: sun,
      );
      expect(completed.progressFraction, 1.0);
      expect(completed.percentInt, 107);
      expect(completed.remainingKm, 0.0);
      expect(completed.expectedPaceKm, closeTo(70.0, 0.0001));
      expect(completed.deltaVsExpectedKm, closeTo(5.0, 0.0001));
    });

    test(
      'computes pro-rated monthly schedule pace using exact days in month',
      () {
        // Nov 15 -> 15 / 30 = 0.5 elapsed
        final midNov = DateTime(2026, 11, 15, 9, 0);
        final progress = VolumeGoalService.evaluateProgress(
          completedKm: 50.0,
          goalKm: 120.0,
          isMonthly: true,
          now: midNov,
        );
        expect(progress.progressFraction, closeTo(50 / 120, 0.0001));
        expect(progress.percentInt, 42);
        expect(progress.remainingKm, closeTo(70.0, 0.0001));
        expect(progress.expectedPaceKm, closeTo(60.0, 0.0001));
        expect(progress.deltaVsExpectedKm, closeTo(-10.0, 0.0001));
      },
    );
  });

  group('WidgetKitSyncService goal summary integration', () {
    test(
      'formats weekly goal progress into preset summary when weeklyGoalKm > 0',
      () {
        final profile = UserProfile(
          name: 'Karel Běžec',
          createdAt: DateTime(2026, 1, 1),
        );
        final refNow = DateTime(2026, 11, 25, 18, 0);
        final sessions = <TrainingSession>[
          TrainingSession(
            id: 'r1',
            dateTime: DateTime(2026, 11, 23, 7, 30),
            activityType: ActivityType.running,
            distance: 17.6,
            duration: const Duration(minutes: 88),
            averagePace: 300,
            heartRateZone: 3,
            paceZone: 3,
            perceivedExertion: 6,
          ),
        ];

        final snapshot = WidgetKitSyncService.buildSnapshot(
          profile: profile,
          sessions: sessions,
          recoveryScore: 80,
          weeklyGoalKm: 40.0,
          now: refNow,
        );

        expect(snapshot.presets[0].summary, 'Cíl 17.6 / 40 km (44 %)');
        expect(snapshot.presets[1].summary, 'Cíl 17.6 / 40 km (44 %)');
      },
    );
  });
}
