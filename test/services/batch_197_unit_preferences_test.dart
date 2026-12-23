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

    test('round-trips distance, elevation, and pace conversions', () async {
      final prefsService = UnitPreferencesService.instance;
      await prefsService.setImperial(false);
      expect(prefsService.elevationUnit, 'm');
      expect(prefsService.distanceToKm(10.0), 10.0);
      expect(prefsService.elevationInPreferredUnit(100.0), 100.0);
      expect(prefsService.elevationToMeters(100.0), 100.0);
      expect(prefsService.paceMinPerKmInPreferredUnit(5.0), 5.0);
      expect(prefsService.paceToMinPerKm(5.0), 5.0);

      await prefsService.setImperial(true);
      expect(prefsService.elevationUnit, 'ft');
      final miles = prefsService.distanceInPreferredUnit(10.0);
      expect(miles, closeTo(6.21371, 1e-4));
      expect(prefsService.distanceToKm(miles), closeTo(10.0, 1e-4));

      final feet = prefsService.elevationInPreferredUnit(100.0);
      expect(feet, closeTo(328.084, 1e-3));
      expect(prefsService.elevationToMeters(feet), closeTo(100.0, 1e-3));

      final minPerMi = prefsService.paceMinPerKmInPreferredUnit(5.0);
      expect(minPerMi, closeTo(8.04672, 1e-4));
      expect(prefsService.paceToMinPerKm(minPerMi), closeTo(5.0, 1e-4));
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
