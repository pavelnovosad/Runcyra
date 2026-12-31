import 'dart:convert';

import 'package:athletics_app/models/user_profile.dart';
import 'package:athletics_app/services/aws/aws_backup_service.dart';
import 'package:athletics_app/services/offline/offline_mode_service.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';
import 'package:athletics_app/services/sync/aws_sync_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'analytics_consent': true,
      'aws_auth_signed_in': false,
    });
    await SecureStorageService.instance.init();
    await OfflineModeService.instance.setOfflineMode(false);
    AwsSyncService.instance.allowUnconfiguredForTesting = true;
    AwsSyncService.instance.beforeUploadPostForTesting = null;
  });

  tearDown(() async {
    AwsSyncService.instance.beforeUploadPostForTesting = null;
    AwsSyncService.instance.allowUnconfiguredForTesting = false;
    await OfflineModeService.instance.setOfflineMode(false);
  });

  group('Batch 837 AwsSyncService post-await upload fence (5950c1c2)', () {
    test(
      'syncAthleteState aborts HTTP POST when resetForSignOut runs before POST',
      () async {
        var postCount = 0;
        AwsSyncService.instance.setClientForTesting(
          MockClient((request) async {
            postCount++;
            return http.Response(jsonEncode({'ok': true}), 200);
          }),
        );
        await UserProfileService().saveProfile(
          UserProfile(name: 'Test Runner', createdAt: DateTime(2026)),
        );

        AwsSyncService.instance.beforeUploadPostForTesting = (path) async {
          if (path == '/sync') {
            AwsSyncService.instance.resetForSignOut();
          }
        };

        final ok = await AwsSyncService.instance.syncAthleteState();
        expect(ok, isFalse);
        expect(postCount, 0);
      },
    );

    test(
      'backupCloudDataWithConfirmation aborts HTTP POST when wipeEpoch changes mid-flight',
      () async {
        var postCount = 0;
        AwsSyncService.instance.setClientForTesting(
          MockClient((request) async {
            postCount++;
            return http.Response(jsonEncode({'ok': true}), 200);
          }),
        );
        await UserProfileService().saveProfile(
          UserProfile(name: 'Test Runner', createdAt: DateTime(2026)),
        );

        AwsSyncService.instance.beforeUploadPostForTesting = (path) async {
          if (path == '/backup') {
            await AwsBackupService.instance.clearLocalData();
          }
        };

        final result = await AwsSyncService.instance
            .backupCloudDataWithConfirmation({'k': 'v'});
        expect(result.success, isFalse);
        expect(postCount, 0);
      },
    );

    test(
      'sendTelemetry aborts HTTP POST when sign-out occurs before POST',
      () async {
        var postCount = 0;
        AwsSyncService.instance.setClientForTesting(
          MockClient((request) async {
            postCount++;
            return http.Response(jsonEncode({'isValid': true}), 200);
          }),
        );
        await UserProfileService().saveProfile(
          UserProfile(name: 'Test Runner', createdAt: DateTime(2026)),
        );

        AwsSyncService.instance.beforeUploadPostForTesting = (path) async {
          if (path == '/telemetry') {
            AwsSyncService.instance.resetForSignOut();
          }
        };

        final res = await AwsSyncService.instance.sendTelemetry(
          sessionId: 's1',
          maxSpeed: 14.0,
          avgHr: 150.0,
          distance: 5.0,
          durationSeconds: 1500,
          activityType: 'running',
        );
        expect(res['success'], isFalse);
        expect(res['skipped'], isTrue);
        expect(postCount, 0);
      },
    );

    test(
      'syncAthleteState skips HTTP POST when offline mode is enabled mid-flight',
      () async {
        var postCount = 0;
        AwsSyncService.instance.setClientForTesting(
          MockClient((request) async {
            postCount++;
            return http.Response(jsonEncode({'ok': true}), 200);
          }),
        );
        await UserProfileService().saveProfile(
          UserProfile(name: 'Test Runner', createdAt: DateTime(2026)),
        );

        AwsSyncService.instance.beforeUploadPostForTesting = (path) async {
          if (path == '/sync') {
            await OfflineModeService.instance.setOfflineMode(true);
          }
        };

        final ok = await AwsSyncService.instance.syncAthleteState();
        expect(ok, isFalse);
        expect(postCount, 0);
      },
    );
  });
}
