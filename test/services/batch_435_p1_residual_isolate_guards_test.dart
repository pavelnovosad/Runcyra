import 'package:athletics_app/services/aws/aws_backup_service.dart';
import 'package:athletics_app/services/meet_calendar_service.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';
import 'package:athletics_app/services/training/training_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => '/tmp/runcyra_batch_435',
        );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
          (call) async => null,
        );
    AwsBackupService.instance.disableSyncForTesting = false;
    TrainingService.clearCache();
    MeetCalendarService.clearCache();
    await SecureStorageService.instance.init();
  });

  test('TrainingService.clearCache increments cacheEpoch cleanly', () {
    final before = TrainingService.cacheEpoch;
    TrainingService.clearCache();
    expect(TrainingService.cacheEpoch, before + 1);
  });

  test(
    'AwsBackupService.scheduleSync aborts when wipeEpoch advances mid-flight',
    () async {
      final staleEpoch = AwsBackupService.instance.wipeEpoch;
      await AwsBackupService.instance.clearLocalData();
      expect(AwsBackupService.instance.wipeEpoch, greaterThan(staleEpoch));

      AwsBackupService.instance.scheduleSync(
        delay: const Duration(milliseconds: 20),
        expectedWipeEpoch: staleEpoch,
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('aws_backup_pending_sync_v1'), isNot(true));
    },
  );
}
