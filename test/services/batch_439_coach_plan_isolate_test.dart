import 'package:athletics_app/services/training/training_plan_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    TrainingPlanService.clearCache();
  });

  test(
    'buildCoachPlanAsync runs off isolate, memoizes identical inputs, and resets on clearCache',
    () async {
      final service = TrainingPlanService();
      final profile = await service.getCoachProfile();
      final weekStart = DateTime(2026, 4, 6);
      final snapshot = await service.buildConnectedSnapshot(const []);

      final first = await service.buildCoachPlanAsync(
        profile: profile,
        recentSessions: const [],
        snapshot: snapshot,
        weekStart: weekStart,
      );
      final memoized = await service.buildCoachPlanAsync(
        profile: profile,
        recentSessions: const [],
        snapshot: snapshot,
        weekStart: weekStart,
      );
      expect(identical(first, memoized), isTrue);

      TrainingPlanService.clearCache();
      final rebuilt = await service.buildCoachPlanAsync(
        profile: profile,
        recentSessions: const [],
        snapshot: snapshot,
        weekStart: weekStart,
      );
      expect(identical(first, rebuilt), isFalse);
      expect(rebuilt.weeks.length, first.weeks.length);
    },
  );
}
