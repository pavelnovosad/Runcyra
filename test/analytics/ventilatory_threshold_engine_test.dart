import 'package:flutter_test/flutter_test.dart';
import 'package:athletics_app/services/analytics/ventilatory_threshold_engine_service.dart';
import 'package:athletics_app/services/analytics/sovereign_master_sports_science_engine_service.dart';

void main() {
  group('VentilatoryThresholdEngineService (TYMEWEAR Virtual Spiroergometry Suite)', () {
    test(
      '1. NaturalCubicSpline accurately fits points and computes 1st & 2nd derivatives',
      () {
        final xVals = [8.0, 10.0, 12.0, 14.0, 16.0];
        // Parabolic y = x^2 (where y'' is constantly 2.0)
        final yVals = xVals.map((x) => x * x).toList();

        final spline = NaturalCubicSpline.fit(xVals, yVals);

        // Check interpolation at knot points
        for (int i = 0; i < xVals.length; i++) {
          expect((spline.evaluate(xVals[i]) - yVals[i]).abs() < 1e-3, true);
        }

        // Check interpolation between knots
        final midY = spline.evaluate(11.0);
        expect((midY - 121.0).abs() < 2.0, true);

        // Check derivatives
        final d1 = spline.evaluateFirstDerivative(10.0);
        expect(d1 > 15.0 && d1 < 25.0, true);

        final d2 = spline.evaluateSecondDerivative(12.0);
        expect(d2 > 0.0, true);
      },
    );

    test(
      '2. estimateEdrVentilation computes breathing rate, tidal volume and minute ventilation from RR intervals',
      () {
        // 60 BPM with 4-beat respiratory sinus arrhythmia cycle (inhalation accelerates, exhalation decelerates)
        final rrIntervals = [
          950.0, 920.0, 890.0, 860.0, // Inhalation (acceleration)
          900.0, 940.0, 980.0, 1020.0, // Exhalation (deceleration)
          960.0, 910.0, 880.0, 850.0, // Cycle 2
          890.0, 930.0, 990.0, 1010.0,
        ];

        final edr = VentilatoryThresholdEngineService.estimateEdrVentilation(
          rrIntervalsMs: rrIntervals,
          runnerHeightCm: 182.0,
          runnerAgeYears: 28,
          runnerGender: 'MALE',
          currentHeartRateBpm: 145.0,
          restingHeartRateBpm: 45.0,
          maxHeartRateBpm: 192.0,
        );

        final br = edr['breathingRateBpm']!;
        final vt = edr['tidalVolumeLiters']!;
        final ve = edr['minuteVentilationLmin']!;
        final vc = edr['vitalCapacityLiters']!;

        expect(br >= 12.0 && br <= 60.0, true);
        expect(
          vc >= 4.5 && vc <= 6.5,
          true,
        ); // Typical male vital capacity ~5.2 L
        expect(vt >= 0.8 && vt <= 0.5 * vc, true);
        expect((ve - (br * vt)).abs() < 0.2, true);
      },
    );

    test(
      '3. computeSubstrateOxidation adheres strictly to Frayn stoichiometric formulas',
      () {
        const vo2 = 35.0; // ml/kg/min
        const weight = 70.0; // kg -> VO2 = 2.45 L/min

        // A: Pure Fat oxidation at RER = 0.707
        final pureFat =
            VentilatoryThresholdEngineService.computeSubstrateOxidation(
              vo2MlKgMin: vo2,
              bodyMassKg: weight,
              rer: 0.707,
            );
        // Fat [g/h] = 60 * (2.45 * (1.0 - 0.707)) / 0.293 = 60 * 2.45 = 147.0 g/h
        expect(pureFat['fatOxidationGramsPerHour']! >= 145.0, true);
        expect(pureFat['choOxidationGramsPerHour']!, 0.0);
        expect(pureFat['fatPercent']! > 98.0, true);

        // B: Pure Carbohydrate oxidation at RER = 1.00
        final pureCho =
            VentilatoryThresholdEngineService.computeSubstrateOxidation(
              vo2MlKgMin: vo2,
              bodyMassKg: weight,
              rer: 1.00,
            );
        // CHO [g/h] = 60 * (2.45 * (1.0 - 0.707)) / 0.293 = 60 * 2.45 = 147.0 g/h
        expect(pureCho['fatOxidationGramsPerHour']!, 0.0);
        expect(pureCho['choOxidationGramsPerHour']! >= 145.0, true);
        expect(pureCho['choPercent']! > 98.0, true);

        // C: Mixed aerobic oxidation at RER = 0.85
        final mixed =
            VentilatoryThresholdEngineService.computeSubstrateOxidation(
              vo2MlKgMin: vo2,
              bodyMassKg: weight,
              rer: 0.85,
            );
        expect(mixed['fatOxidationGramsPerHour']! > 0, true);
        expect(mixed['choOxidationGramsPerHour']! > 0, true);
        expect(
          mixed['fatPercent']! > 25.0 && mixed['fatPercent']! < 75.0,
          true,
        );
        expect(
          mixed['choPercent']! > 25.0 && mixed['choPercent']! < 75.0,
          true,
        );
      },
    );

    test(
      '4. detectThresholdsFromRampTest identifies VT1, VT2 and FatMax via 2nd derivative spline',
      () {
        final stages = [
          {
            'speedKmh': 8.0,
            'heartRateBpm': 120.0,
            'minuteVentilationLmin': 26.0,
          },
          {
            'speedKmh': 9.0,
            'heartRateBpm': 128.0,
            'minuteVentilationLmin': 31.0,
          },
          {
            'speedKmh': 10.0,
            'heartRateBpm': 136.0,
            'minuteVentilationLmin': 36.5,
          },
          {
            'speedKmh': 11.0,
            'heartRateBpm': 143.0,
            'minuteVentilationLmin': 42.0,
          },
          {
            'speedKmh': 12.0,
            'heartRateBpm': 150.0,
            'minuteVentilationLmin': 49.0,
          }, // VT1 inflection
          {
            'speedKmh': 13.0,
            'heartRateBpm': 158.0,
            'minuteVentilationLmin': 58.0,
          },
          {
            'speedKmh': 14.0,
            'heartRateBpm': 167.0,
            'minuteVentilationLmin': 72.0,
          }, // Isocapnic buffering
          {
            'speedKmh': 15.0,
            'heartRateBpm': 176.0,
            'minuteVentilationLmin': 95.0,
          }, // VT2 inflection
          {
            'speedKmh': 16.0,
            'heartRateBpm': 185.0,
            'minuteVentilationLmin': 130.0,
          }, // Hyperventilation
          {
            'speedKmh': 17.0,
            'heartRateBpm': 192.0,
            'minuteVentilationLmin': 155.0,
          },
        ];

        final profile =
            VentilatoryThresholdEngineService.detectThresholdsFromRampTest(
              stageSamples: stages,
              runnerHeightCm: 180.0,
              runnerAgeYears: 28,
              runnerWeightKg: 72.0,
              runnerGender: 'MALE',
              restingHeartRateBpm: 45.0,
              maxHeartRateBpm: 192.0,
            );

        expect(
          profile.vt1.speedKmh > 8.0 &&
              profile.vt1.speedKmh < profile.vt2.speedKmh,
          true,
        );
        expect(
          profile.vt2.speedKmh > profile.vt1.speedKmh &&
              profile.vt2.speedKmh <= 16.5,
          true,
        );
        expect(profile.vt1.heartRateBpm < profile.vt2.heartRateBpm, true);
        expect(profile.fatMax.fatOxidationGramsPerHour > 0, true);
        expect(profile.vt1.paceMinPerKm.contains(':'), true);
        expect(profile.vt2.paceMinPerKm.contains(':'), true);

        // Verify cryptographic signature token in audit payload
        expect(
          SovereignMasterSportsScienceEngineService.verifySignature(
            profile.rawAuditPayload,
            secretKey: VentilatoryThresholdEngineService.engineSecret,
          ),
          true,
        );
      },
    );
  });
}
