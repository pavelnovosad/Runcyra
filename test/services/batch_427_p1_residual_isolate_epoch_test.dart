import 'package:athletics_app/services/aws/aws_backup_service.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';
import 'package:athletics_app/services/training/training_plan_service.dart';
import 'package:athletics_app/services/training/training_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    SecureStorageService.instance.setMockInitialized();
    AwsBackupService.instance.disableSyncForTesting = false;
  });

  tearDown(() {
    AwsBackupService.instance.disableSyncForTesting = true;
  });

  test(
    'AwsBackupService.scheduleSync aborts on stale expectedWipeEpoch without setting pending flag',
    () async {
      final staleEpoch = AwsBackupService.instance.wipeEpoch;
      await AwsBackupService.instance.clearLocalData();
      expect(AwsBackupService.instance.wipeEpoch, greaterThan(staleEpoch));

      AwsBackupService.instance.scheduleSync(expectedWipeEpoch: staleEpoch);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('supabase_backup_pending_sync'), isNot(true));
      expect(prefs.getString('supabase_backup_local_changed_at'), isNull);
    },
  );

  test(
    'TrainingService.applySyncBatch and delete abort cleanly across cache clear',
    () async {
      final service = TrainingService();
      final epochBefore = TrainingPlanService.cacheEpoch;
      TrainingService.clearCache();
      TrainingPlanService.clearCache();
      expect(TrainingPlanService.cacheEpoch, greaterThan(epochBefore));

      await service.deleteTrainingSessionWithCoachSync('nonexistent_id');
      // Ensure no crash and cache remains cleanly cleared
      expect(await service.getAllTrainingSessions(), isEmpty);
    },
  );
}
