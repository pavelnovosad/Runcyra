import 'package:athletics_app/services/notifications/local_notification_service.dart';
import 'package:athletics_app/services/notifications/notification_preferences_service.dart';
import 'package:athletics_app/services/push_notification_handler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    NotificationPreferencesService.instance.resetForTesting();
    LocalNotificationService.instance.resetForTesting();
  });

  test('defaults and persistence across reload', () async {
    final prefs = NotificationPreferencesService.instance;
    await prefs.ensureLoaded();
    expect(prefs.trainingRemindersEnabled, isTrue);
    expect(prefs.planAdaptationsEnabled, isTrue);
    expect(prefs.weeklySummaryEnabled, isTrue);
    expect(prefs.cycleRemindersEnabled, isTrue);
    expect(prefs.dailyChallengesEnabled, isTrue);
    expect(prefs.reminderHour, 7);
    expect(prefs.reminderMinute, 0);
    expect(prefs.quietHoursEnabled, isFalse);

    await prefs.setTrainingRemindersEnabled(false);
    await prefs.setPlanAdaptationsEnabled(false);
    await prefs.setWeeklySummaryEnabled(false);
    await prefs.setCycleRemindersEnabled(false);
    await prefs.setDailyChallengesEnabled(false);
    await prefs.setReminderTime(18, 30);
    await prefs.setQuietHours(enabled: true, startHour: 23, endHour: 6);

    prefs.resetForTesting();
    await prefs.ensureLoaded();
    expect(prefs.trainingRemindersEnabled, isFalse);
    expect(prefs.planAdaptationsEnabled, isFalse);
    expect(prefs.weeklySummaryEnabled, isFalse);
    expect(prefs.cycleRemindersEnabled, isFalse);
    expect(prefs.dailyChallengesEnabled, isFalse);
    expect(prefs.reminderHour, 18);
    expect(prefs.reminderMinute, 30);
    expect(prefs.formattedReminderTime, '18:30');
    expect(prefs.quietHoursEnabled, isTrue);
    expect(prefs.formattedQuietHours, '23:00–06:00');
  });

  test(
    'quiet hours adjusts overnight and daytime windows accurately',
    () async {
      final prefs = NotificationPreferencesService.instance;
      await prefs.setQuietHours(enabled: false, startHour: 22, endHour: 7);
      final lateNight = DateTime(2026, 12, 22, 23, 15);
      expect(prefs.adjustForQuietHours(lateNight), lateNight);

      await prefs.setQuietHours(enabled: true, startHour: 22, endHour: 7);
      expect(prefs.isInQuietHours(lateNight), isTrue);
      expect(
        prefs.adjustForQuietHours(lateNight),
        DateTime(2026, 12, 23, 7, 0),
      );

      final earlyMorning = DateTime(2026, 12, 23, 5, 45);
      expect(
        prefs.adjustForQuietHours(earlyMorning),
        DateTime(2026, 12, 23, 7, 0),
      );

      final midday = DateTime(2026, 12, 23, 12, 0);
      expect(prefs.isInQuietHours(midday), isFalse);
      expect(prefs.adjustForQuietHours(midday), midday);

      // Same-day window (13:00–15:00)
      await prefs.setQuietHours(enabled: true, startHour: 13, endHour: 15);
      final afternoon = DateTime(2026, 12, 23, 14, 10);
      expect(
        prefs.adjustForQuietHours(afternoon),
        DateTime(2026, 12, 23, 15, 0),
      );
    },
  );

  test(
    'PushNotificationHandler honors category toggles and checkPermissions is safe',
    () async {
      final prefs = NotificationPreferencesService.instance;
      await prefs.setTrainingRemindersEnabled(false);
      await prefs.setPlanAdaptationsEnabled(false);
      await prefs.setWeeklySummaryEnabled(false);
      await prefs.setCycleRemindersEnabled(false);
      await prefs.setDailyChallengesEnabled(false);

      expect(
        await PushNotificationHandler.instance.scheduleTrainingReminder(
          'Easy Run',
        ),
        isFalse,
      );
      expect(
        await PushNotificationHandler.instance.notifyPlanAdapted('fatigue'),
        isFalse,
      );
      expect(
        await PushNotificationHandler.instance.scheduleWeeklySummary(),
        isFalse,
      );
      expect(
        await PushNotificationHandler.instance.scheduleMenstrualPhaseReminder(
          'luteal',
          'reduce load',
        ),
        isFalse,
      );
      expect(
        await PushNotificationHandler.instance.scheduleDailyChallenge(),
        isFalse,
      );

      final granted = await LocalNotificationService.instance
          .checkPermissions();
      expect(granted, isFalse);
    },
  );
}
