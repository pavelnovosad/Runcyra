import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:athletics_app/services/notifications/local_notification_service.dart';
import 'package:athletics_app/services/push_notification_handler.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    LocalNotificationService.instance.resetForTesting();
  });

  test(
    'PushNotificationHandler delegates safely without dead channel',
    () async {
      await PushNotificationHandler.instance.init();
      final ok = await LocalNotificationService.instance.scheduleReminder(
        id: 42,
        title: 'Test',
        body: 'Body',
        scheduledAt: DateTime.now().add(const Duration(minutes: 5)),
      );
      expect(ok, isFalse); // Headless test binding has no native plugin.

      await PushNotificationHandler.instance.scheduleMeetReminder(
        'meet_1',
        'Prague Half',
        DateTime.now().add(const Duration(days: 5)),
      );
      await PushNotificationHandler.instance.cancelMeetReminder('meet_1');
      await PushNotificationHandler.instance.cancelAll();
    },
  );

  test('resolveRouteForPayload maps known IDs and allowlists routes', () {
    expect(
      PushNotificationHandler.resolveRouteForPayload(
        '{"notificationId":"runcyra_meet_reminder"}',
      ),
      '/events/hub',
    );
    expect(
      PushNotificationHandler.resolveRouteForPayload(
        '{"notificationId":"runcyra_meet_reminder_42"}',
      ),
      '/events/hub',
    );
    expect(
      PushNotificationHandler.resolveRouteForPayload(
        '{"notificationId":"runcyra_training_reminder"}',
      ),
      '/training/plan',
    );
    expect(
      PushNotificationHandler.resolveRouteForPayload(
        '{"notificationId":"runcyra_plan_adapt"}',
      ),
      '/training/plan',
    );
    expect(
      PushNotificationHandler.resolveRouteForPayload(
        '{"notificationId":"runcyra_weekly_summary"}',
      ),
      '/training/load',
    );
    expect(
      PushNotificationHandler.resolveRouteForPayload('{"route":"/game/stats"}'),
      '/game/stats',
    );
    expect(
      PushNotificationHandler.resolveRouteForPayload(
        '{"route":"/training/plan"}',
      ),
      '/training/plan',
    );
    expect(
      PushNotificationHandler.resolveRouteForPayload(
        '{"route":"/evil/arbitrary"}',
      ),
      isNull,
    );
    expect(PushNotificationHandler.resolveRouteForPayload('not-json'), isNull);
    expect(PushNotificationHandler.resolveRouteForPayload(null), isNull);
  });

  test(
    'getLaunchNotificationPayload and training schedule helpers return safely without native plugin',
    () async {
      await PushNotificationHandler.instance.init();
      final launchPayload = await LocalNotificationService.instance
          .getLaunchNotificationPayload();
      expect(launchPayload, isNull);

      final adapted = await PushNotificationHandler.instance.notifyPlanAdapted(
        'test adaptation',
      );
      final reminder = await PushNotificationHandler.instance
          .scheduleTrainingReminder('Tempo Run', 7, 0);
      final summary = await PushNotificationHandler.instance
          .scheduleWeeklySummary();
      expect(adapted, isFalse);
      expect(reminder, isFalse);
      expect(summary, isFalse);
    },
  );
}
