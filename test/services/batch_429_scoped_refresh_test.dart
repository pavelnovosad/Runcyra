import 'package:athletics_app/models/user_profile.dart';
import 'package:athletics_app/services/app_refresh_service.dart';
import 'package:athletics_app/services/command_deck_service.dart';
import 'package:athletics_app/services/habits/habit_service.dart';
import 'package:athletics_app/services/nutrition/nutrition_command_service.dart';
import 'package:athletics_app/services/wellness/sleep_command_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    CommandDeckService.clearCache();
  });

  test(
    'AppRefreshService.bump(domains: {nutrition}) preserves unrelated leaf caches',
    () async {
      final profile = UserProfile(
        name: 'Scoped Refresh Tester',
        createdAt: DateTime(2026, 1, 1),
      );
      final deckService = CommandDeckService();
      final habitService = HabitService();
      final sleepService = SleepCommandService();
      final nutritionService = NutritionCommandService();

      final deckBefore = await deckService.build(profile: profile);
      final habitBefore = await habitService.getDashboardSnapshot();
      final sleepBefore = await sleepService.build();
      final nutritionBefore = await nutritionService.build();

      final beforeRev = AppRefreshService.instance.revision.value;
      AppRefreshService.instance.bump(domains: const {RefreshDomain.nutrition});
      expect(AppRefreshService.instance.revision.value, beforeRev + 1);

      // CommandDeckSnapshot and nutrition leaf cache are invalidated.
      final deckAfter = await deckService.build(profile: profile);
      final nutritionAfter = await nutritionService.build();
      expect(identical(deckBefore, deckAfter), isFalse);
      expect(identical(nutritionBefore, nutritionAfter), isFalse);

      // Unrelated domain caches remain warm.
      final habitAfter = await habitService.getDashboardSnapshot();
      final sleepAfter = await sleepService.build();
      expect(identical(habitBefore, habitAfter), isTrue);
      expect(identical(sleepBefore, sleepAfter), isTrue);

      // Unscoped bump clears every leaf cache.
      AppRefreshService.instance.bump();
      final habitAfterFull = await habitService.getDashboardSnapshot();
      final sleepAfterFull = await sleepService.build();
      expect(identical(habitBefore, habitAfterFull), isFalse);
      expect(identical(sleepBefore, sleepAfterFull), isFalse);
    },
  );
}
