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
      'scheduleSync persists aws_backup_pending_sync=true while in offline mode',
      () async {
        await OfflineModeService.instance.setOfflineMode(true);
        AwsBackupService.instance.scheduleSync();
        await Future<void>.delayed(const Duration(milliseconds: 50));

        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getBool('aws_backup_pending_sync'), isTrue);
      },
    );

    test(
      'migrates legacy supabase_backup_* keys to aws_backup_* losslessly on read',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{
          'supabase_backup_pending_sync': true,
          'supabase_backup_restored_at': '2026-01-01T00:00:00Z',
          'supabase_pending_restore_after_sign_out': true,
          'supabase_backup_last_sync_hash': 'abc123',
        });

        final hasPending = await AwsBackupService.instance
            .hasPendingRestoreAfterSignOut();
        expect(hasPending, isTrue);

        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getBool('aws_backup_pending_sync'), isTrue);
        expect(
          prefs.getString('aws_backup_restored_at'),
          '2026-01-01T00:00:00Z',
        );
        expect(prefs.getBool('aws_pending_restore_after_sign_out'), isTrue);
        expect(prefs.getString('aws_backup_last_sync_hash'), 'abc123');
        expect(prefs.containsKey('supabase_backup_pending_sync'), isFalse);
        expect(prefs.containsKey('supabase_backup_restored_at'), isFalse);
        expect(
          prefs.containsKey('supabase_pending_restore_after_sign_out'),
          isFalse,
        );
        expect(prefs.containsKey('supabase_backup_last_sync_hash'), isFalse);
      },
    );
  });
}
