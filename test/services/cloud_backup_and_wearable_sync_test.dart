import 'package:athletics_app/services/aws/aws_backup_service.dart';
import 'package:athletics_app/services/aws/aws_config.dart';
import 'package:athletics_app/services/offline/offline_mode_service.dart';
import 'package:athletics_app/services/offline/offline_mutation_queue.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';
import 'package:athletics_app/services/strava/strava_auth_service.dart';
import 'package:athletics_app/services/strava/strava_service.dart';
import 'package:athletics_app/services/sync/activity_sync_service.dart';
import 'package:athletics_app/services/sync/aws_sync_service.dart';
import 'package:athletics_app/services/training/training_service.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FailingStravaService extends StravaService {
  _FailingStravaService(super.authService);

  @override
  Future<List<Map<String, dynamic>>> getActivities({
    int limit = 30,
    int offset = 0,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    throw Exception('Strava upstream 503');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    FlutterSecureStorage.setMockInitialValues(<String, String>{});
    SecureStorageService.instance.setMockInitialized(healthy: true);
    await OfflineModeService.instance.setOfflineMode(false);
    AwsSyncService.instance.allowUnconfiguredForTesting = false;
    ActivitySyncService.sharedLastSyncedAt.value = null;
    ActivitySyncService.sharedLastSyncError.value = null;
  });

  group('Cloud backup & wearable sync reliability (c84c64af)', () {
    test(
      'AwsSyncService guards all write/restore endpoints when AwsConfig is unconfigured',
      () async {
        expect(AwsConfig.isConfigured, isFalse);

        var httpCallCount = 0;
        AwsSyncService.instance.setClientForTesting(
          MockClient((request) async {
            httpCallCount++;
            fail('Unexpected HTTP request to ${request.url}');
          }),
        );

        final syncOk = await AwsSyncService.instance.syncAthleteState();
        final backupOk = await AwsSyncService.instance.backupCloudData({
          'user_profile': '{"name":"Runner"}',
        });
        final deleteRes = await AwsSyncService.instance.deleteCloudBackup(
          'athlete-1',
        );
        final restoreRes = await AwsSyncService.instance
            .restoreCloudDataDetailed();
        final telemetryRes = await AwsSyncService.instance.sendTelemetry(
          sessionId: 'sess-1',
          maxSpeed: 4.5,
          avgHr: 155,
          distance: 5.0,
          durationSeconds: 1500,
          activityType: 'Run',
        );
        final leaderboardOk = await AwsSyncService.instance
            .reportLeaderboardStats(prestige: 10, fans: 20);

        expect(syncOk, isFalse);
        expect(backupOk, isFalse);
        expect(deleteRes.statusCode, 503);
        expect(restoreRes.fetchFailed, isTrue);
        expect(restoreRes.payload, isNull);
        expect(telemetryRes['success'], isFalse);
        expect(leaderboardOk, isFalse);
        expect(httpCallCount, 0);
        expect(OfflineMutationQueue.instance.length, 0);
        expect(AwsBackupService.instance.isAvailable, isFalse);
      },
    );

    test(
      'ActivitySyncService records lastSyncError on failure and persists lastSyncedAt on success',
      () async {
        final authService = StravaAuthService.instance;
        await authService.exchangeCode('mock_code_sandbox');

        final failingSync = ActivitySyncService(
          authService: authService,
          stravaService: _FailingStravaService(authService),
          trainingService: TrainingService(),
        );

        final autoResult = await failingSync.autoSyncSilently(force: true);
        expect(autoResult, isNull);
        expect(
          failingSync.lastSyncError.value,
          contains('Strava upstream 503'),
        );
        expect(failingSync.lastSyncedAt.value, isNull);

        await expectLater(
          failingSync.syncActivitiesToLocal(rethrowOnError: true),
          throwsException,
        );

        final okSync = ActivitySyncService(
          authService: authService,
          stravaService: StravaService(authService),
          trainingService: TrainingService(),
        );
        final okResult = await okSync.syncActivitiesToLocal(
          rethrowOnError: true,
        );
        expect(okResult.importedCount, greaterThan(0));
        expect(okSync.lastSyncError.value, isNull);
        expect(okSync.lastSyncedAt.value, isNotNull);

        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getString('strava_last_synced_at'), isNotEmpty);
      },
    );
  });
}
