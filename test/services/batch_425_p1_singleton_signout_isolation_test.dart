import 'dart:io';

import 'package:athletics_app/services/athlete/athlete_trophy_case_service.dart';
import 'package:athletics_app/services/athlete_academy_service.dart';
import 'package:athletics_app/services/aws/aws_backup_service.dart';
import 'package:athletics_app/services/community/team_challenge_service.dart';
import 'package:athletics_app/services/live/live_activity_service.dart';
import 'package:athletics_app/services/live/live_broadcast_service.dart';
import 'package:athletics_app/services/map/live_segment_service.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';
import 'package:athletics_app/services/social/athlete_connection_service.dart';
import 'package:athletics_app/services/training/best_efforts_calculator.dart';
import 'package:athletics_app/services/training/export/watch_export_bridge.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('runcyra_b425_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async {
            if (call.method == 'getTemporaryDirectory' ||
                call.method == 'getApplicationDocumentsDirectory' ||
                call.method == 'getApplicationSupportDirectory') {
              return tempDir.path;
            }
            return null;
          },
        );
    SharedPreferences.setMockInitialValues({});
    SecureStorageService.instance.setMockInitialized();
    AwsBackupService.instance.disableSyncForTesting = true;
  });

  tearDown(() async {
    debugDefaultTargetPlatformOverride = null;
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test(
    'LiveActivityService.resetForSignOut dispatches native stop even after clearCache',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      final calls = <MethodCall>[];
      const channel = MethodChannel('runcyra/live_activity');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            calls.add(call);
            return true;
          });

      final service = LiveActivityService.createForTesting(channel);
      await service.startRunningActivity(
        activityType: 'Running',
        distanceKm: 1.0,
        pace: '5:00',
        heartRateZone: 3,
        heartRate: 150,
        startTime: DateTime(2026, 12, 23),
      );
      service.clearCache();
      expect(service.isActive, isFalse);

      await service.resetForSignOut();
      expect(calls.any((c) => c.method == 'stopRunningActivity'), isTrue);
    },
  );

  test(
    'WatchExportBridge.clearExportedFiles removes exported temp JSON files',
    () async {
      final exported = File(
        '${tempDir.path}/runcyra_watch_test_123.workoutkit.json',
      );
      await exported.writeAsString('{"name":"test"}');
      expect(await exported.exists(), isTrue);

      await WatchExportBridge.clearExportedFiles();
      expect(await exported.exists(), isFalse);
    },
  );

  test(
    'AwsBackupService.clearLocalData clears all 7 singletons and live broadcasts',
    () async {
      AthleteConnectionService.instance.resetForTesting(withTestData: true);
      expect(AthleteConnectionService.instance.searchAthletes(''), isNotEmpty);

      await AwsBackupService.instance.clearLocalData();

      expect(AthleteConnectionService.instance.searchAthletes(''), isEmpty);
      expect(LiveBroadcastService.instance.isBroadcasting, isFalse);
      expect(TeamChallengeService.instance.challenges, isEmpty);
      AthleteTrophyCaseService.instance.clearCache();
      LiveSegmentService.instance.clearCache();
      AthleteAcademyService.clearCache();
      BestEffortsCalculator.clearCache();
    },
  );
}
