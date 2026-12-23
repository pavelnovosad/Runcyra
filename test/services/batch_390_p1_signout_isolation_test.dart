import 'package:athletics_app/models/habit_models.dart';
import 'package:athletics_app/models/nutrition_models.dart';
import 'package:athletics_app/models/user_profile.dart';
import 'package:athletics_app/models/xp_transaction.dart';
import 'package:athletics_app/services/aws/aws_backup_service.dart';
import 'package:athletics_app/services/habits/habit_service.dart';
import 'package:athletics_app/services/notifications/notification_preferences_service.dart';
import 'package:athletics_app/services/nutrition/glucose_command_service.dart';
import 'package:athletics_app/services/nutrition/nutrition_service.dart';
import 'package:athletics_app/services/push_notification_handler.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';
import 'package:athletics_app/services/training/training_plan_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    AwsBackupService.instance.disableSyncForTesting = false;
    NotificationPreferencesService.instance.clearCache();
    PushNotificationHandler.instance.clearCache();
    UserProfileService.clearCache();
    GlucoseCommandService.clearCache();
    HabitService.clearCache();
    TrainingPlanService.clearCache();
    NutritionService.clearCache();
    try {
      await SecureStorageService.instance.init();
      await SecureStorageService.instance.clear();
    } catch (error) {
      debugPrint('SecureStorageService setup skipped in unit test: $error');
    }
  });

  tearDown(() {
    AwsBackupService.instance.cancelTimers();
    NutritionService.cancelPendingCoachRefresh();
  });

  test(
    'clearCache resets NotificationPreferencesService and PushNotificationHandler state',
    () async {
      final notifPrefs = NotificationPreferencesService.instance;
      await notifPrefs.setTrainingRemindersEnabled(false);
      await notifPrefs.setPlanAdaptationsEnabled(false);
      await notifPrefs.setWeeklySummaryEnabled(false);
      await notifPrefs.setCycleRemindersEnabled(false);
      await notifPrefs.setDailyChallengesEnabled(false);
      await notifPrefs.setReminderTime(19, 45);
      await notifPrefs.setQuietHours(enabled: true, startHour: 23, endHour: 6);
      PushNotificationHandler.instance.setPersonality('serzant');

      // Simulate sign-out clearing SharedPreferences and resetting caches.
      final prefs = await SharedPreferences.getInstance();
      await prefs.clear();
      notifPrefs.clearCache();
      PushNotificationHandler.instance.clearCache();

      expect(notifPrefs.isLoaded, isFalse);
      expect(
        PushNotificationHandler.instance.notificationPersonality,
        'mentor',
      );

      await notifPrefs.ensureLoaded();
      expect(notifPrefs.trainingRemindersEnabled, isTrue);
      expect(notifPrefs.planAdaptationsEnabled, isTrue);
      expect(notifPrefs.weeklySummaryEnabled, isTrue);
      expect(notifPrefs.cycleRemindersEnabled, isTrue);
      expect(notifPrefs.dailyChallengesEnabled, isTrue);
      expect(notifPrefs.reminderHour, 7);
      expect(notifPrefs.reminderMinute, 0);
      expect(notifPrefs.quietHoursEnabled, isFalse);
      expect(notifPrefs.quietStartHour, 22);
      expect(notifPrefs.quietEndHour, 7);
    },
  );

  test(
    'in-flight isolate writes abort after clearCache without persisting or dirtying backup sync',
    () async {
      // 1. UserProfileService (>= 30 items triggers compute)
      final bigProfile = UserProfile(
        name: 'Prior User',
        createdAt: DateTime(2026, 1, 1),
        xpHistory: [
          for (var i = 0; i < 35; i++)
            XpTransaction(
              id: 'xp_$i',
              amount: 10,
              title: 'Run $i',
              timestamp: DateTime(2026, 1, 1).add(Duration(days: i)),
              type: XpTransactionType.other,
            ),
        ],
      );
      final profileWrite = UserProfileService().saveProfile(bigProfile);
      UserProfileService.clearCache();
      await profileWrite;
      expect(SecureStorageService.instance.getString('user_profile'), isNull);

      // 2. HabitService
      final habitService = HabitService();
      final checkIn = RecoveryCheckIn(
        date: DateTime(2026, 1, 1),
        energy: 4,
        mood: 4,
        soreness: 2,
        stress: 2,
        sleepQuality: 4,
        note: 'pre-signout',
      );
      final habitWrite = habitService.saveRecoveryCheckIn(checkIn);
      HabitService.clearCache();
      await habitWrite;

      // 3. NutritionService (>= 30 items triggers compute)
      final nutritionService = await NutritionService.init();
      final now = DateTime(2026, 1, 1, 12, 0);
      final entries = [
        for (var i = 0; i < 35; i++)
          FoodEntry(
            id: 'entry_$i',
            food: Food(
              id: 'food_$i',
              name: 'Apple $i',
              calories: 95,
              protein: 0.5,
              carbs: 25,
              fat: 0.3,
              servingSize: 182,
            ),
            amount: 100,
            mealType: MealType.snack,
            timestamp: now,
          ),
      ];
      final mealBatch = nutritionService.saveMealEntriesBatch(entries);
      NutritionService.clearCache();
      await mealBatch;

      // 4. TrainingPlanService (check empty after clearCache)
      final planService = TrainingPlanService();
      final autoRefresh = planService.autoRefreshCurrentCoachWeek(
        reason: 'pre-signout',
      );
      TrainingPlanService.clearCache();
      expect(await autoRefresh, isNull);

      // 5. GlucoseCommandService
      final glucoseService = GlucoseCommandService();
      final glucoseWrite = glucoseService.addCustomCheckpoint(
        mgDl: 110,
        contextLabel: 'pre-signout',
        note: 'should abort',
      );
      GlucoseCommandService.clearCache();
      await glucoseWrite;

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('supabase_backup_pending_sync'), isNot(isTrue));
    },
  );
}
