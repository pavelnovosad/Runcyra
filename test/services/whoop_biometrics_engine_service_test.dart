import 'package:flutter_test/flutter_test.dart';
import 'package:athletics_app/services/wellness/whoop_biometrics_engine_service.dart';

void main() {
  group('WhoopBiometricsEngineService Tests', () {
    final engine = WhoopBiometricsEngineService.instance;

    test('Recovery Score calculates correctly with normal baseline (Z ~ 0)', () {
      final snapshot = engine.calculateSnapshot(
        todayHrv: 60.0,
        pastHrvs: const [60.0, 60.0, 60.0, 60.0],
        todayRhr: 50.0,
        pastRhrs: const [50.0, 50.0, 50.0, 50.0],
        actualSleepMinutes: 450,
        yesterdayStrain: 10.0,
        sleepDebtMinutes: 0,
      );

      // With Z_hrv = 0 and Z_rhr = 0 and 100% sleep performance:
      // Sub-scores are 62.0 each, sleep is 100%.
      // 0.60 * 62 + 0.25 * 62 + 0.15 * 100 = 37.2 + 15.5 + 15.0 = 67.7 -> ~68%
      expect(snapshot.recoveryScore, inInclusiveRange(66, 70));
      expect(snapshot.recoveryZone, WhoopRecoveryZone.green);
      expect(snapshot.isSicknessWarning, isFalse);
    });

    test(
      'Recovery Score drops to Red zone with suppressed HRV and elevated RHR',
      () {
        final snapshot = engine.calculateSnapshot(
          todayHrv: 35.0, // Suppressed
          pastHrvs: const [
            60.0,
            62.0,
            58.0,
            60.0,
          ], // std ~ 2, minStd 4 -> Z ~ -6.25
          todayRhr: 68.0, // High RHR
          pastRhrs: const [50.0, 51.0, 49.0, 50.0],
          actualSleepMinutes: 280, // Poor sleep
          yesterdayStrain: 18.0,
          sleepDebtMinutes: 90,
        );

        expect(snapshot.recoveryScore, lessThanOrEqualTo(33));
        expect(snapshot.recoveryZone, WhoopRecoveryZone.red);
        expect(snapshot.isSicknessWarning, isFalse);
      },
    );

    test(
      'Sickness penalty forces Recovery into RED zone when respiratory rate jumps > 1.2 rpm',
      () {
        final snapshot = engine.calculateSnapshot(
          todayHrv: 85.0, // High HRV (would normally be 90%+ green)
          pastHrvs: const [60.0, 62.0, 60.0, 58.0],
          todayRhr: 45.0, // Low RHR
          pastRhrs: const [50.0, 50.0, 50.0, 50.0],
          todayRespiratoryRate:
              15.5, // 1.5 rpm above baseline 14.0 (> 1.2 threshold)
          pastRespiratoryRates: const [14.0, 14.0, 14.0, 14.0],
          actualSleepMinutes: 480,
        );

        expect(snapshot.isSicknessWarning, isTrue);
        expect(snapshot.sicknessWarningMessage, isNotNull);
        // Forced into red zone <= 33%
        expect(snapshot.recoveryScore, lessThanOrEqualTo(33));
        expect(snapshot.recoveryZone, WhoopRecoveryZone.red);
      },
    );

    test('Strain Target matches 14.0-16.5 when Recovery is 85%', () {
      final target = engine.calculateStrainTargetForRecovery(85);

      // Target bounds should be 14.0 and 16.5
      expect(target.start, closeTo(14.0, 0.2));
      expect(target.end, closeTo(16.5, 0.2));
    });

    test(
      'Borg Day Strain saturates exponentially towards 21.0 on extreme loads',
      () {
        final lightStrain = engine.calculateBorgStrain(
          zoneMinutes: {1: 20.0, 2: 20.0},
        );
        final moderateStrain = engine.calculateBorgStrain(
          zoneMinutes: {2: 45.0, 3: 20.0},
        );
        final extremeStrain = engine.calculateBorgStrain(
          zoneMinutes: {3: 30.0, 4: 45.0, 5: 30.0},
        );

        expect(lightStrain, inInclusiveRange(3.0, 8.0));
        expect(moderateStrain, inInclusiveRange(12.0, 16.5));
        expect(extremeStrain, inInclusiveRange(18.5, 21.0));
        expect(extremeStrain, lessThanOrEqualTo(21.0));
      },
    );

    test(
      'Dynamic Sleep Need includes baseline, yesterday strain, 25% debt minus naps',
      () {
        final need = engine.calculateSleepNeed(
          yesterdayStrain: 15.0, // 15 * 4.5 = 67.5 min
          sleepDebtMinutes: 60, // 60 * 0.25 = 15 min
          napMinutes: 30, // -30 min
          baselineMinutes: 450, // 7.5h
        );

        // 450 + 67.5 + 15 - 30 = 502.5 -> ~503 minutes (~8h 23m)
        expect(need, inInclusiveRange(500, 505));
      },
    );
  });
}
