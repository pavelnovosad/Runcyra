import 'package:athletics_app/services/preferences/unit_preferences_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final units = UnitPreferencesService.instance;

  tearDown(() {
    units.clearCache();
  });

  group('UnitPreferencesService metric vs imperial', () {
    test('returns metric units and formatted strings by default', () {
      units.clearCache();
      expect(units.isImperial, isFalse);
      expect(units.distanceUnit, 'km');
      expect(units.paceUnit, 'min/km');
      expect(units.speedUnit, 'km/h');
      expect(units.elevationUnit, 'm');
      expect(units.weightUnit, 'kg');
      expect(units.temperatureUnit, '°C');
      expect(units.shortDistanceUnit, 'm');

      expect(units.weightInPreferredUnit(70), 70);
      expect(units.weightToKg(70), 70);
      expect(units.temperatureInPreferredUnit(20), 20);

      expect(units.formatDistance(10, decimals: 1), '10.0 km');
      expect(units.formatElevation(150), '150 m');
      expect(units.formatShortDistanceMeters(400), '400 m');
      expect(units.formatSpeed(12.5), '12.5 km/h');
      expect(units.formatWeight(72.4), '72.4 kg');
      expect(units.formatTemperature(22), '22°C');
      expect(units.formatTemperature(22.5, decimals: 1), '22.5°C');
      expect(units.formatPaceSecondsPerKm(300), '5:00 min/km');
    });

    test('converts and formats imperial units accurately', () {
      units.isImperialNotifier.value = true;
      expect(units.isImperial, isTrue);
      expect(units.distanceUnit, 'mi');
      expect(units.paceUnit, 'min/mi');
      expect(units.speedUnit, 'mph');
      expect(units.elevationUnit, 'ft');
      expect(units.weightUnit, 'lb');
      expect(units.temperatureUnit, '°F');
      expect(units.shortDistanceUnit, 'ft');

      expect(units.weightInPreferredUnit(100), closeTo(220.46226, 0.001));
      expect(units.weightToKg(220.46226), closeTo(100, 0.001));
      expect(units.temperatureInPreferredUnit(0), closeTo(32, 0.0001));
      expect(units.temperatureInPreferredUnit(100), closeTo(212, 0.0001));

      expect(units.formatDistance(10, decimals: 1), '6.2 mi');
      expect(units.formatElevation(100), '328 ft');
      expect(units.formatShortDistanceMeters(100), '328 ft');
      expect(units.formatSpeed(16.09344, decimals: 1), '10.0 mph');
      expect(units.formatWeight(70, decimals: 1), '154.3 lb');
      expect(units.formatTemperature(20), '68°F');
      expect(units.formatTemperature(25, decimals: 1), '77.0°F');
      expect(units.formatPaceSecondsPerKm(300), '8:03 min/mi');
    });
  });
}
