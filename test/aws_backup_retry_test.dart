import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:athletics_app/services/aws/aws_backup_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  // `testWidgets` fails the test if any timer is still pending when it ends,
  // which is exactly the invariant this regression guards: a signed-out sync
  // used to arm a retry that re-entered the same signed-out branch, so the app
  // woke itself up forever for work it could never do.
  testWidgets(
    'a signed-out sync marks work pending without arming a retry timer',
    (WidgetTester tester) async {
      final AwsBackupService service = AwsBackupService.instance;
      expect(service.isAvailable, isFalse, reason: 'no AWS session under test');

      final BackupWriteResult result = await service.syncNowDetailed(
        reason: 'test',
      );

      expect(result.success, isFalse);
      expect(result.skipped, isTrue);
      expect(result.error, contains('not available'));
    },
  );

  testWidgets('repeated signed-out syncs never accumulate timers', (
    WidgetTester tester,
  ) async {
    final AwsBackupService service = AwsBackupService.instance;
    for (int i = 0; i < 5; i++) {
      await service.syncNowDetailed(reason: 'test_$i');
    }
    // Reaching teardown without a pending-timer assertion is the assertion.
  });
}
