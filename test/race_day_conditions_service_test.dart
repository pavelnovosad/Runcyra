import 'package:flutter_test/flutter_test.dart';
import 'package:athletics_app/models/athlete_identity_profile.dart';
import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/services/today/race_day_conditions_service.dart';
import 'package:athletics_app/services/weather/weather_service.dart';

void main() {
  const service = RaceDayConditionsService();

  group('RaceDayConditionsService - Sports Science Environmental Physics', () {
    test('Calculates Dew Point accurately across atmospheric conditions', () {
      // 25°C at 50% RH gives ~13.8°C
      final dpModerate = service.calculateDewPoint(25.0, 50.0);
      expect(dpModerate, inInclusiveRange(13.0, 14.5));

      // 30°C at 80% RH (heavy tropical humidity) gives ~26.2°C
      final dpMuggy = service.calculateDewPoint(30.0, 80.0);
      expect(dpMuggy, inInclusiveRange(25.5, 27.0));

      // 10°C at 30% RH (dry crisp air) gives ~ -6.0°C
      final dpColdDry = service.calculateDewPoint(10.0, 30.0);
      expect(dpColdDry, lessThan(0.0));
    });

    test('Estimates Wet-Bulb Temperature with Stull empirical formula', () {
      final tw = service.calculateWetBulb(25.0, 50.0);
      // At 25°C and 50% RH, wet-bulb is typically ~17.5°C
      expect(tw, inInclusiveRange(16.5, 18.5));
    });

    test('Computes WBGT proxy and categorizes ACSM heat risk levels', () {
      // Low risk: 14°C, 45% RH
      final wbgtLow = service.calculateWBGT(14.0, 45.0);
      expect(service.evaluateHeatRisk(wbgtLow), equals(HeatRiskLevel.low));

      // Moderate risk: 23°C, 55% RH
      final wbgtMod = service.calculateWBGT(23.0, 55.0);
      expect(service.evaluateHeatRisk(wbgtMod), equals(HeatRiskLevel.moderate));

      // High / Extreme risk: 34°C, 75% RH
      final wbgtHigh = service.calculateWBGT(34.0, 75.0);
      expect(
        service.evaluateHeatRisk(wbgtHigh),
        isIn([HeatRiskLevel.high, HeatRiskLevel.extreme]),
      );
    });

    test('Calculates altitude pace penalties above 800m threshold', () {
      expect(service.calculateAltitudePacePenalty(300.0), equals(0.0));
      expect(service.calculateAltitudePacePenalty(800.0), equals(0.0));

      // At 1800m (1000m above 800m), penalty is 5.0%
      expect(service.calculateAltitudePacePenalty(1800.0), equals(5.0));

      // At 2800m (Flagstaff / high altitude training), penalty is 10.0%
      expect(service.calculateAltitudePacePenalty(2800.0), equals(10.0));
    });

    test('Adjusts baseline pace strings accurately according to penalty %', () {
      // 4:00 min/km (240s) + 5.0% = 252s = 4:12 min/km
      expect(service.adjustPace('4:00', 5.0), equals('4:12'));

      // 5:00 min/km (300s) + 10.0% = 330s = 5:30 min/km
      expect(service.adjustPace('5:00', 10.0), equals('5:30'));

      // Invalid format fallback
      expect(service.adjustPace('invalid', 5.0), equals('invalid'));
    });

    test(
      'buildWithRealWeather produces complete cues with hydration recommendations',
      () async {
        final identity = AthleteIdentityProfile.defaults(
          athleteName: 'Test Athlete',
        );

        final race = TrainingSession(
          id: 'race-01',
          dateTime: DateTime.now().add(const Duration(days: 7)),
          distance: 42.195,
          duration: const Duration(hours: 3),
          heartRateZone: 3,
          paceZone: 3,
          perceivedExertion: 8,
          isRace: true,
          activityType: ActivityType.running,
          trainingTag: 'road marathon',
        );

        final hotWeather = WeatherData(
          temperature: 28.5,
          windSpeed: 12.0,
          humidity: 68,
          weatherCode: 1,
          condition: 'Slunečno a dusno',
          fetchedAt: DateTime.now(),
          isLive: true,
        );

        final cue = await service.buildWithRealWeather(
          identity: identity,
          race: race,
          weather: hotWeather,
        );

        expect(cue.conditionsLine, contains('vysoká'));
        expect(cue.gearLine, contains('silnici'));
        expect(cue.dewPoint, isNotNull);
        expect(cue.wbgt, isNotNull);
        expect(cue.heatRiskLevel, isNotNull);
        expect(cue.paceAdjustmentPercent, greaterThan(0.0));
        expect(cue.hydrationRecommendation, isNotNull);
        expect(cue.hydrationRecommendation, contains('tekutin'));
      },
    );
  });
}
