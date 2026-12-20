import 'package:athletics_app/services/aws/aws_backup_service.dart';
import 'package:athletics_app/services/offline/offline_mode_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    AwsBackupService.instance.disableSyncForTesting = false;
    await OfflineModeService.instance.setOfflineMode(false);
  });

  tearDown(() async {
    AwsBackupService.instance.cancelTimers();
    await OfflineModeService.instance.setOfflineMode(false);
  });

  group('Batch 193 offline pending sync & i18n (28747802 / 473e61d9)', () {
    test(
      'scheduleSync persists supabase_backup_pending_sync=true while in offline mode',
      () async {
        await OfflineModeService.instance.setOfflineMode(true);
        AwsBackupService.instance.scheduleSync();
        await Future<void>.delayed(const Duration(milliseconds: 50));

        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getBool('supabase_backup_pending_sync'), isTrue);
      },
    );
  });
}
