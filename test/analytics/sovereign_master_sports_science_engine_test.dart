import 'package:flutter_test/flutter_test.dart';
import 'package:athletics_app/services/analytics/sovereign_master_sports_science_engine_service.dart';

void main() {
  group('SovereignMasterSportsScienceEngineService (Gold-Standard Precision Suite)', () {
    test(
      '1. computes ultra-precise tri-model VO2max consensus with full environmental derating',
      () {
        final result =
            SovereignMasterSportsScienceEngineService.computeUltraPreciseVo2MaxConsensus(
              durationSeconds: 2400.0,
              distanceMeters: 10000.0,
              averageHeartRateBpm: 165.0,
              restingHeartRateBpm: 40.0,
              maxHeartRateBpm: 195.0,
              gender: 'MALE',
              ageYears: 26,
              inclineGradePercent: 1.2,
              ambientTemperatureCelsius: 24.0,
              altitudeMeters: 1200.0,
              footwearEnergyReturnPercent: 85.0,
              hasCarbonPlate: true,
            );

        final vo2 = (result['consensusVo2MaxMlKgMin'] as num).toDouble();
        expect(vo2 >= 55.0 && vo2 <= 75.0, true);
        expect((result['danielsVo2Max'] as num) > 0, true);
        expect((result['uthVo2Max'] as num) > 0, true);
        expect((result['firstbeatVo2Max'] as num) > 0, true);
        expect((result['vVo2MaxKmh'] as num) >= 15.0, true);
        expect((result['cardiacDriftPercent'] as num) > 0, true);
        expect((result['environmentalFactor'] as num) < 1.0, true);
        expect((result['footwearBenefitPercent'] as num) > 0, true);
      },
    );

    test(
      '2. computes Banister gender-specific exponential TRIMP, Lucia 3-Zone and coupled EWMA ACWR',
      () {
        final maleResult =
            SovereignMasterSportsScienceEngineService.computeComprehensiveTrainingStress(
              durationSeconds: 3600.0,
              averageHeartRateBpm: 160.0,
              restingHeartRateBpm: 45.0,
              maxHeartRateBpm: 190.0,
              gender: 'MALE',
              timeInZone1Sec: 900.0,
              timeInZone2Sec: 1800.0,
              timeInZone3Sec: 900.0,
              historicalCtl: 60.0,
              historicalAtl: 60.0,
            );

        final femaleResult =
            SovereignMasterSportsScienceEngineService.computeComprehensiveTrainingStress(
              durationSeconds: 3600.0,
              averageHeartRateBpm: 160.0,
              restingHeartRateBpm: 45.0,
              maxHeartRateBpm: 190.0,
              gender: 'FEMALE',
              timeInZone1Sec: 900.0,
              timeInZone2Sec: 1800.0,
              timeInZone3Sec: 900.0,
              historicalCtl: 60.0,
              historicalAtl: 60.0,
            );

        expect((maleResult['banisterTrimp'] as num) > 0, true);
        expect((femaleResult['banisterTrimp'] as num) > 0, true);
        expect(
          maleResult['banisterTrimp'] != femaleResult['banisterTrimp'],
          true,
        );
        expect(maleResult['luciaTrimp'], 120.0);
        expect((maleResult['hrTss'] as num) > 0, true);
        expect((maleResult['coupledAcwr'] as num) > 0, true);
        expect(
          [
            'OPTIMAL_SWEET_SPOT',
            'MODERATE_OVERREACHING_WARNING',
          ].contains(maleResult['injuryRiskStatus']),
          true,
        );
      },
    );

    test(
      '3. computes Skiba dynamic W\'bal depletion and variable tau reconstitution',
      () {
        final result =
            SovereignMasterSportsScienceEngineService.computeSkibaDynamicWPrimeBalance(
              criticalPowerWatts: 300.0,
              initialWPrimeJoules: 20000.0,
              intervalSegments: [
                {'durationSec': 120.0, 'powerOrSpeed': 380.0},
                {'durationSec': 180.0, 'powerOrSpeed': 200.0},
                {'durationSec': 90.0, 'powerOrSpeed': 420.0},
              ],
            );

        expect(result['initialWPrime'], 20000.0);
        expect((result['finalWPrimeRemaining'] as num) < 20000.0, true);
        expect((result['finalPctRemaining'] as num) < 100.0, true);
        expect((result['trace'] as List).length, 3);
      },
    );

    test(
      '4. simulates Mader & Heck metabolic glycolysis, MLSS, and carbohydrate/fat oxidation',
      () {
        final result =
            SovereignMasterSportsScienceEngineService.computeMaderMetabolicGlycolyticFlux(
              vo2MaxMlKgMin: 68.0,
              vLaMaxMmolLSec: 0.32,
              bodyMassKg: 65.0,
              workloadWatts: 260.0,
            );

        expect((result['mlssFraction'] as num) > 70.0, true);
        expect((result['estimatedMlssWatts'] as num) > 200.0, true);
        expect((result['fatOxidationGramsPerHour'] as num) >= 0.0, true);
        expect((result['choOxidationGramsPerHour'] as num) >= 0.0, true);
        expect(result['metabolicProfile'], 'HIGH_AEROBIC_DIESEL_ENDURANCE');
      },
    );

    test(
      '5. computes Minetti terrain-adjusted aerobic decoupling and net HRR efficiency factor',
      () {
        final result =
            SovereignMasterSportsScienceEngineService.computeTerrainAdjustedAerobicDecoupling(
              firstHalfAvgSpeedMps: 4.0,
              secondHalfAvgSpeedMps: 4.0,
              firstHalfAvgGradePercent: -1.0,
              secondHalfAvgGradePercent: 1.5,
              firstHalfAvgHrBpm: 152.0,
              secondHalfAvgHrBpm: 160.0,
              restingHeartRateBpm: 45.0,
            );

        expect((result['firstHalfGapSpeedMps'] as num) > 0, true);
        expect((result['secondHalfGapSpeedMps'] as num) > 0, true);
        expect(result['grossDecouplingPct'] is num, true);
        expect(result['netHrrDecouplingPct'] is num, true);
        expect(result['physiologicalClassification'], isNotNull);
      },
    );

    test(
      '6. computes Fletcher CURE caloric cost and Morin spring-mass leg stiffness',
      () {
        final result =
            SovereignMasterSportsScienceEngineService.computeBiomechanicalRunningEconomy(
              bodyMassKg: 70.0,
              speedMps: 4.5,
              vo2MlKgMin: 52.0,
              rer: 0.86,
              cadenceSpm: 184,
              groundContactTimeMs: 205.0,
              verticalOscillationCm: 6.8,
            );

        final cure = (result['cureKcalPerKgKm'] as num).toDouble();
        expect(cure > 0.8 && cure < 1.3, true);
        final o2 = (result['oxygenCostMlKgKm'] as num).toDouble();
        expect(o2 > 150.0 && o2 < 230.0, true);
        expect(
          (result['peakGroundReactionForceNewtons'] as num) > 1500.0,
          true,
        );
        expect((result['springMassLegStiffnessKNpm'] as num) > 10.0, true);
        expect((result['dutyFactorPercent'] as num) > 0, true);
      },
    );

    test(
      '7. evaluates Dynamic Strength Index (DSI) and athlete neuromuscular transfer',
      () {
        final ballisticDeficit =
            SovereignMasterSportsScienceEngineService.computeDynamicStrengthIndex(
              peakForceSquatJumpNewtons: 1800.0,
              peakForceImtpNewtons: 3600.0,
            );
        expect(ballisticDeficit['dsi'], 0.5);
        expect(ballisticDeficit['neuromuscularProfile'], 'BALLISTIC_DEFICIT');

        final maxDeficit =
            SovereignMasterSportsScienceEngineService.computeDynamicStrengthIndex(
              peakForceSquatJumpNewtons: 2700.0,
              peakForceImtpNewtons: 3000.0,
            );
        expect(maxDeficit['dsi'], 0.9);
        expect(maxDeficit['neuromuscularProfile'], 'MAXIMAL_STRENGTH_DEFICIT');
      },
    );

    test(
      '8. projects tri-model consensus race times and verifies cryptographic signature',
      () {
        final predictions =
            SovereignMasterSportsScienceEngineService.computeMultiModelConsensusRacePredictions(
              vVo2MaxKmh: 19.5,
              recentRaceDistanceMeters: 5000.0,
              recentRaceTimeSeconds: 960.0,
            );

        expect(predictions['1500m'], isNotNull);
        expect(predictions['5000m'], isNotNull);
        expect(predictions['10000m'], isNotNull);
        expect(predictions['Half Marathon'], isNotNull);
        expect(predictions['Marathon'], isNotNull);
        final mSec = (predictions['Marathon']['predictedSeconds'] as num)
            .toDouble();
        final hmSec = (predictions['Half Marathon']['predictedSeconds'] as num)
            .toDouble();
        expect(mSec > hmSec, true);

        final signed = SovereignMasterSportsScienceEngineService.signPayload({
          'testData': 'Runcyra Gold-Standard Scientific Consensus',
          'predictions': predictions,
        });
        expect(signed['pqcSignatureToken'], isNotNull);
        expect(
          SovereignMasterSportsScienceEngineService.verifySignature(signed),
          true,
        );

        signed['testData'] = 'Tampered Data';
        expect(
          SovereignMasterSportsScienceEngineService.verifySignature(signed),
          false,
        );
      },
    );
  });
}
