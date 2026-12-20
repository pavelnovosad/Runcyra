import 'package:athletics_app/services/aws/aws_backup_service.dart';
import 'package:athletics_app/services/preferences/unit_preferences_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    UnitPreferencesService.instance.clearCache();
  });

  group('Batch 197 UnitPreferencesService (b3105dc6)', () {
    test('defaults to metric and persists imperial toggle', () async {
      final prefsService = UnitPreferencesService.instance;
      expect(await prefsService.loadIsImperial(), isFalse);
      expect(prefsService.formatDistance(10), '10.00 km');
      expect(prefsService.formatPaceSecondsPerKm(300), '5:00 min/km');

      await prefsService.setImperial(true);
      expect(prefsService.isImperial, isTrue);
      expect(prefsService.distanceUnit, 'mi');
      expect(prefsService.paceUnit, 'min/mi');
      expect(prefsService.speedUnit, 'mph');
      expect(prefsService.formatDistance(10), '6.21 mi');
      expect(prefsService.formatPaceSecondsPerKm(300), '8:03 min/mi');

      prefsService.clearCache();
      expect(prefsService.isImperial, isFalse);
      expect(await prefsService.loadIsImperial(), isTrue);
    });

    test(
      'AwsBackupService.clearLocalData resets UnitPreferencesService cache',
      () async {
        final prefsService = UnitPreferencesService.instance;
        await prefsService.setImperial(true);
        expect(prefsService.isImperial, isTrue);

        await AwsBackupService.instance.clearLocalData();
        expect(prefsService.isImperial, isFalse);
      },
    );
  });
}
