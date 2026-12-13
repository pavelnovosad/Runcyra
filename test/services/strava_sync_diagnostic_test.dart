import 'package:flutter_test/flutter_test.dart';
import 'package:athletics_app/services/strava/strava_auth_service.dart';
import 'package:athletics_app/services/strava/strava_service.dart';
import 'package:athletics_app/services/sync/activity_sync_service.dart';
import 'package:athletics_app/services/training/training_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  group('Strava Sync & Sandbox Diagnostic Tests', () {
    test('StravaAuthService successfully handles mock_code_sandbox', () async {
      final authService = StravaAuthService.instance;
      await authService.clearAll();

      expect(authService.isConnected, isFalse);

      final success = await authService.exchangeCode('mock_code_sandbox');
      expect(success, isTrue);
      expect(authService.isConnected, isTrue);
      expect(authService.currentUserId, equals('strava_sandbox_athlete'));
      expect(authService.athleteInfo?['name'], equals('Strava Athlete 🏃'));

      final token = await authService.getValidAuthToken();
      expect(token, isNotNull);
      expect(token!.startsWith('mock_strava_access_token_'), isTrue);
    });

    test(
      'StravaService returns simulated activities in sandbox mode',
      () async {
        final authService = StravaAuthService.instance;
        await authService.exchangeCode('mock_code_sandbox');

        final stravaService = StravaService(authService);
        final activities = await stravaService.getActivities();

        expect(activities.isNotEmpty, isTrue);
        expect(activities.length, greaterThanOrEqualTo(3));

        final first = activities.first;
        expect(first['id'], startsWith('strava_mock_'));
        expect(first['distance'], greaterThan(0));
        expect(first['activityType'], equals('Run'));
      },
    );

    test(
      'ActivitySyncService syncs sandbox activities into TrainingService',
      () async {
        final authService = StravaAuthService.instance;
        await authService.exchangeCode('mock_code_sandbox');

        final stravaService = StravaService(authService);
        final trainingService = TrainingService();

        final syncService = ActivitySyncService(
          authService: authService,
          stravaService: stravaService,
          trainingService: trainingService,
        );

        final result = await syncService.syncActivitiesToLocal();

        expect(result.importedCount, greaterThan(0));
        expect(result.totalProcessed, greaterThanOrEqualTo(3));

        final sessions = await trainingService.getAllTrainingSessions();
        final stravaSessions = sessions
            .where((s) => s.id.startsWith('strava_'))
            .toList();
        expect(stravaSessions.isNotEmpty, isTrue);
      },
    );

    test(
      'StravaAuthService returns empty unconfigured secret, sanitizes placeholders, and stores custom secret',
      () async {
        final authService = StravaAuthService.instance;
        expect(await authService.getClientSecret(), isEmpty);

        const storage = FlutterSecureStorage();
        await storage.write(
          key: 'strava_custom_client_secret',
          value: 'REDACTED_STRAVA_CLIENT_SECRET',
        );
        expect(await authService.getClientSecret(), isEmpty);

        await authService.setCustomClientSecret(
          'custom_strava_secret_for_test',
        );
        expect(
          await authService.getClientSecret(),
          equals('custom_strava_secret_for_test'),
        );
      },
    );

    test(
      'ActivitySyncService shared instance supports autoSyncSilently',
      () async {
        final authService = StravaAuthService.instance;
        await authService.exchangeCode('mock_code_sandbox');

        final syncService = ActivitySyncService.instance;
        final result = await syncService.autoSyncSilently(force: true);
        expect(result, isNotNull);
        expect(
          result!.importedCount + result.upgradedCount + result.replacedCount,
          greaterThanOrEqualTo(0),
        );
      },
    );
  });
}
