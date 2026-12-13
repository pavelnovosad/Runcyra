import 'package:flutter_test/flutter_test.dart';
import 'package:athletics_app/services/nutrition/race_fueling_service.dart';
import 'package:athletics_app/models/nutrition/race_fueling_strategy.dart';

void main() {
  late RaceFuelingService service;

  setUp(() {
    service = RaceFuelingService.instance;
  });

  group('RaceFuelingService Tests', () {
    test('5K sprint (< 45 min) does not overload with energy gels', () {
      final strategy = service.generateStrategy(
        distanceKm: 5.0,
        targetDuration: const Duration(minutes: 22),
      );

      expect(strategy.distanceKm, 5.0);
      expect(strategy.carbsPerHourGrams, 0.0);
      expect(strategy.totalGelsCount, 0);
      expect(strategy.checkpoints.length, greaterThanOrEqualTo(1));
      expect(strategy.checkpoints.first.type, FuelingType.water);
    });

    test(
      'Half Marathon (21.1 km, 1h 35m) calculates optimal 45-60g carbs/h',
      () {
        final strategy = service.generateStrategy(
          distanceKm: 21.0975,
          targetDuration: const Duration(hours: 1, minutes: 35),
          bodyWeightKg: 70.0,
        );

        expect(strategy.carbsPerHourGrams, inInclusiveRange(40.0, 60.0));
        expect(strategy.totalGelsCount, inInclusiveRange(2, 4));
        expect(strategy.totalCaffeineGelsCount, greaterThanOrEqualTo(1));
        expect(
          strategy.preRaceProtocol.targetDailyCarbsGrams,
          greaterThan(400.0),
        );
      },
    );

    test(
      'Marathon (42.2 km, 3h 15m) schedules high carbs, caffeine and 3-day carbo-loading',
      () {
        final strategy = service.generateStrategy(
          distanceKm: 42.195,
          targetDuration: const Duration(hours: 3, minutes: 15),
          bodyWeightKg: 72.0,
          ambientTempC: 18.0,
        );

        expect(strategy.carbsPerHourGrams, inInclusiveRange(60.0, 90.0));
        expect(strategy.totalGelsCount, inInclusiveRange(6, 11));
        expect(strategy.totalCaffeineGelsCount, inInclusiveRange(1, 3));
        expect(
          strategy.preRaceProtocol.carboLoadingDurationDays,
          contains('3 dny'),
        );
        expect(
          strategy.preRaceProtocol.targetDailyCarbsGrams,
          greaterThanOrEqualTo(500.0),
        );

        // Kontrola, že checkpointy obsahují startovní nakopnutí a kofeinový gel
        expect(strategy.checkpoints.any((c) => c.kilometer == 0.0), isTrue);
        expect(
          strategy.checkpoints.any((c) => c.type == FuelingType.caffeineGel),
          isTrue,
        );
      },
    );

    test('Elevated temperature increases sodium and fluid loss', () {
      final coolStrategy = service.generateStrategy(
        distanceKm: 42.195,
        targetDuration: const Duration(hours: 3, minutes: 30),
        ambientTempC: 15.0,
      );

      final hotStrategy = service.generateStrategy(
        distanceKm: 42.195,
        targetDuration: const Duration(hours: 3, minutes: 30),
        ambientTempC: 28.0,
      );

      expect(
        hotStrategy.fluidPerHourMl,
        greaterThan(coolStrategy.fluidPerHourMl),
      );
      expect(
        hotStrategy.sodiumPerHourMg,
        greaterThan(coolStrategy.sodiumPerHourMg),
      );
    });
  });
}
