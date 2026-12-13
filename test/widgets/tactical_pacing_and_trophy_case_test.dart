import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:athletics_app/models/race_pacing_fuel_models.dart';
import 'package:athletics_app/models/athlete_trophy_case_models.dart';
import 'package:athletics_app/services/athlete/athlete_trophy_case_service.dart';
import 'package:athletics_app/services/training/race_pacing_strategizer_service.dart';
import 'package:athletics_app/screens/training/tactical_race_pacing_screen.dart';
import 'package:athletics_app/screens/profile/athlete_holographic_trophy_screen.dart';
import 'package:athletics_app/widgets/effects/spatial_3d_trophy_showcase.dart';
import 'package:athletics_app/services/haptic_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await HapticService.init();
  });

  group('Feature 1: Tactical Race Pacing Strategizer & Fuel Matrix Tests', () {
    test('Default race presets contain iconic Czech courses', () {
      final presets = RaceRoutePreset.defaultPresets;
      expect(presets.length, greaterThanOrEqualTo(4));

      final halfMarathon = presets.firstWhere(
        (p) => p.id == 'preset_prague_half',
      );
      expect(halfMarathon.name, contains('Půlmaraton'));
      expect(halfMarathon.distanceKm, closeTo(21.1, 0.05));
      expect(halfMarathon.elevationProfileM.length, equals(22));

      final marathon = presets.firstWhere((p) => p.id == 'preset_prague_full');
      expect(marathon.distanceKm, closeTo(42.2, 0.05));
      expect(marathon.elevationProfileM.length, equals(43));

      final bechovice = presets.firstWhere(
        (p) => p.id == 'preset_bechovice_10k',
      );
      expect(bechovice.name, contains('Běchovice'));
      expect(bechovice.distanceKm, closeTo(10.0, 0.05));
      expect(bechovice.elevationProfileM.length, equals(11));
    });

    test(
      'RaceEnergyMatrix calculates correct carb, calorie and hydration burn',
      () {
        final preset = RaceRoutePreset.defaultPresets.firstWhere(
          (p) => p.id == 'preset_prague_full',
        );
        final targetTime = const Duration(hours: 3, minutes: 15);
        final weightKg = 70.0;

        final matrix = RaceEnergyMatrix.calculate(
          raceDistanceKm: preset.distanceKm,
          targetTime: targetTime,
          runnerWeightKg: weightKg,
        );

        // Total calories should be ~2500 - 3500 kcal for marathon at 70kg
        expect(matrix.totalCaloriesKcal, greaterThan(2300));
        expect(matrix.totalCaloriesKcal, lessThan(3600));

        // Carb burn rate for 3:15 marathon is elevated (~180-195 g/hr)
        expect(matrix.carbBurnRatePerHour, greaterThan(100.0));
        expect(matrix.carbBurnRatePerHour, lessThan(250.0));

        // Hydration rate should be realistic (500 - 900 ml/hr)
        expect(matrix.totalFluidLossMl, greaterThan(1500.0));
        expect(matrix.fluidIntakeRecommendedMl, greaterThan(1200.0));

        // Sodium loss should be calculated
        expect(matrix.sodiumLossMg, greaterThan(800));

        // Fueling schedule should have stations every ~5-6km
        expect(matrix.fuelingSchedule.length, greaterThanOrEqualTo(6));
        expect(matrix.fuelingSchedule.first.km, equals(6));
        expect(
          matrix.fuelingSchedule.first.gelType,
          contains('sacharidový gel'),
        );
        expect(
          matrix.isWallRiskDetected,
          isTrue,
        ); // 42.2km triggers glycogen exhaustion warning
      },
    );

    test(
      'Short fast race has low wall risk, long marathon triggers wall risk',
      () {
        final matrix5k = RaceEnergyMatrix.calculate(
          raceDistanceKm: 5.0,
          targetTime: const Duration(minutes: 20),
          runnerWeightKg: 70.0,
        );
        expect(matrix5k.isWallRiskDetected, isFalse);

        final matrixMarathon = RaceEnergyMatrix.calculate(
          raceDistanceKm: 42.2,
          targetTime: const Duration(hours: 4, minutes: 15),
          runnerWeightKg: 70.0,
        );
        expect(matrixMarathon.isWallRiskDetected, isTrue);
      },
    );

    test(
      'RacePacingStrategizerService generates splits for different strategies',
      () {
        const strategizer = RacePacingStrategizerService();
        final preset = RaceRoutePreset.defaultPresets.firstWhere(
          (p) => p.id == 'preset_bechovice_10k',
        );
        final targetTime = const Duration(minutes: 40); // 4:00 min/km average

        // Even pacing
        final evenPlan = strategizer.generatePlan(
          raceDistanceKm: preset.distanceKm,
          targetTime: targetTime,
          strategy: RacePacingStrategyType.evenPacing,
        );
        expect(evenPlan.splits.length, equals(10));
        for (final split in evenPlan.splits) {
          expect(split.targetPaceSecondsPerKm, closeTo(240.0, 1.0)); // 4:00
        }

        // Negative split (first split slower than last split)
        final negativePlan = strategizer.generatePlan(
          raceDistanceKm: preset.distanceKm,
          targetTime: targetTime,
          strategy: RacePacingStrategyType.negativeSplit,
        );
        final km1Pace = negativePlan.splits.first.targetPaceSecondsPerKm;
        final km10Pace = negativePlan.splits.last.targetPaceSecondsPerKm;
        expect(km1Pace, greaterThan(km10Pace));

        // Grade adjusted: kilometer 8 (Hrdlořezy hill +30m) has slower pace than flat kilometer 2
        final profile = preset.elevationProfileM;
        final elevDeltas = <double>[];
        for (int i = 0; i < profile.length - 1; i++) {
          elevDeltas.add(profile[i + 1] - profile[i]);
        }

        final gradePlan = strategizer.generatePlan(
          raceDistanceKm: preset.distanceKm,
          targetTime: targetTime,
          strategy: RacePacingStrategyType.gradeAdjusted,
          elevationDeltaPerKm: elevDeltas,
        );
        final hillSplit = gradePlan.splits.firstWhere((s) => s.kmNumber == 8);
        final flatSplit = gradePlan.splits.firstWhere((s) => s.kmNumber == 2);
        expect(
          hillSplit.targetPaceSecondsPerKm,
          greaterThan(flatSplit.targetPaceSecondsPerKm),
        );
      },
    );

    testWidgets(
      'TacticalRacePacingScreen renders route selector and switches preset',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1080, 2400));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          const MaterialApp(home: Scaffold(body: TacticalRacePacingScreen())),
        );
        await tester.pumpAndSettle();

        // Verify header title and badge
        expect(find.text('Taktický Závodní Plán'), findsOneWidget);
        expect(find.text('PACING STRATEGIZER'), findsOneWidget);

        // Verify preset chips are present
        expect(find.textContaining('Půlmaraton'), findsWidgets);
        expect(find.textContaining('Běchovice'), findsWidgets);

        // Verify target time indicator
        expect(find.textContaining('CÍLOVÝ ČAS'), findsOneWidget);

        // Tap Běchovice 10k chip
        final bechoviceChip = find.textContaining('Běchovice');
        await tester.tap(bechoviceChip, warnIfMissed: false);
        await tester.pumpAndSettle();

        // Distance should now show 10.0 km in the choice chip label
        expect(find.textContaining('10.0 km'), findsWidgets);

        // Strategy selector chips
        expect(find.text('Negativní Split'), findsOneWidget);
        expect(find.text('Rovnoměrné'), findsOneWidget);
        expect(find.text('Dle profilu'), findsOneWidget);

        // Tap 'Rovnoměrné' strategy
        await tester.tap(find.text('Rovnoměrné'));
        await tester.pumpAndSettle();

        // Verify energy matrix section
        expect(find.text('ENERGETICKÁ MATRICE & GLYKOGEN'), findsOneWidget);
        expect(
          find.text('ČASOVÝ HARMONOGRAM ENERGETICKÝCH GELŮ'),
          findsOneWidget,
        );

        // Verify bottom CTA button
        expect(find.text('SPUSTIT ZÁVOD S TÍMTO PACEREM'), findsOneWidget);
      },
    );
  });

  group('Feature 3: Holographic 3D Athlete Card & Trophy Case Tests', () {
    test(
      'AthleteTrophyCaseService generates and returns default trophies',
      () async {
        final service = AthleteTrophyCaseService.instance;
        final identity = await service.getAthleteIdentity();

        expect(identity.fullName, equals('Pavel Novosad'));
        expect(identity.callsign, contains('APEX PACER'));
        expect(identity.athleteLevel, greaterThanOrEqualTo(24));
        expect(identity.trophies.length, greaterThanOrEqualTo(4));

        final goldCup = identity.trophies.firstWhere(
          (t) => t.id == 'trophy_prague_half',
        );
        expect(goldCup.title, contains('Pražský Půlmaraton'));
        expect(goldCup.design, equals(TrophyDesign.championshipCup));
        expect(goldCup.material, equals(TrophyMaterial.gold24K));
        expect(goldCup.isUnlocked, isTrue);

        final komShield = identity.trophies.firstWhere(
          (t) => t.id == 'trophy_letna_kom',
        );
        expect(komShield.title, contains('Letenský KOM Štít'));
        expect(komShield.design, equals(TrophyDesign.shieldAward));
        expect(komShield.material, equals(TrophyMaterial.cyberPlatinum));
      },
    );

    test('AthletePersonalRecords formats duration accurately', () {
      const records = AthletePersonalRecords(
        oneKm: Duration(minutes: 2, seconds: 50),
        fiveKm: Duration(minutes: 18, seconds: 45),
        tenKm: Duration(minutes: 38, seconds: 20),
        halfMarathon: Duration(hours: 1, minutes: 24, seconds: 50),
        marathon: Duration(hours: 2, minutes: 58, seconds: 12),
        vo2Max: 62,
        longestStreakDays: 30,
        totalKilometersAllTime: 1250.0,
      );

      expect(records.formatDuration(records.fiveKm), equals('18:45'));
      expect(records.formatDuration(records.tenKm), equals('38:20'));
      expect(records.formatDuration(records.halfMarathon), equals('1:24:50'));
      expect(records.formatDuration(records.marathon), equals('2:58:12'));
    });

    test(
      'AthleteTrophyCaseService can unlock new trophy and persist',
      () async {
        final service = AthleteTrophyCaseService.instance;
        final newTrophy = AthleteTrophyItem(
          id: 'trophy_karlstejn_trail',
          title: 'Karlštejnský Trailový Štít',
          subtitle: 'Vítěz horské 15km etapy',
          eventCategory: 'Trail Run',
          achievementValue: '1:02:14 PB',
          design: TrophyDesign.shieldAward,
          material: TrophyMaterial.olympicBronze,
          dateAchieved: DateTime.now(),
          isUnlocked: true,
          loreDescription: 'Bronzový štít za překonání vápencových svahů.',
        );

        await service.unlockTrophy(newTrophy);
        final updatedIdentity = await service.getAthleteIdentity();
        expect(
          updatedIdentity.trophies.any((t) => t.id == 'trophy_karlstejn_trail'),
          isTrue,
        );
      },
    );

    testWidgets(
      'AthleteHolographicTrophyScreen renders 3D Card and Trophy Showcase',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1080, 2400));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(body: AthleteHolographicTrophyScreen()),
          ),
        );

        // Let asynchronous _loadIdentity() Future complete:
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pump(const Duration(milliseconds: 100));

        // Check for screen title and badge
        expect(find.text('Síň Slávy & 3D Karta'), findsOneWidget);
        expect(find.text('HALL OF FAME'), findsOneWidget);

        // Check for 3D Holographic Tilt Card layer elements
        expect(find.text('3D HOLOGRAFICKÁ KARTA ATLETA'), findsOneWidget);
        expect(find.textContaining('PAVEL NOVOSAD'), findsOneWidget);
        expect(find.text('5K PB'), findsOneWidget);
        expect(find.text('10K PB'), findsOneWidget);
        expect(find.text('21.1K PB'), findsOneWidget);
        expect(find.text('VO2 MAX'), findsOneWidget);

        // Check for 3D Trophy Showcase
        expect(find.byType(Spatial3DTrophyShowcase), findsOneWidget);
        expect(find.textContaining('Pražský Půlmaraton'), findsWidgets);

        // Check for material selector chips
        expect(find.text('24K Zlato'), findsOneWidget);
        expect(find.text('Platina'), findsOneWidget);
        expect(find.text('Bronz'), findsOneWidget);
        expect(find.text('Obsidián'), findsOneWidget);

        // Tap 'Platina' material chip
        await tester.tap(find.text('Platina'));
        await tester.pump(const Duration(milliseconds: 100));

        // Check trophy cabinet list
        expect(
          find.text('VITRÍNA MEDAILÍ & SEGMENTOVÝCH TROFEJÍ'),
          findsOneWidget,
        );
        expect(find.text('Letenský KOM Štít'), findsOneWidget);

        // Select another trophy (Letná KOM Shield)
        await tester.tap(find.text('Letenský KOM Štít'));
        await tester.pump(const Duration(milliseconds: 100));

        // Verify bottom share CTA button
        expect(find.text('SDÍLET DO STORIES (9:16)'), findsOneWidget);
      },
    );
  });
}
