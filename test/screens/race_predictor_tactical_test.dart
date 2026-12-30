import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:athletics_app/localization/app_locale_controller.dart';
import 'package:athletics_app/screens/training/race_predictor_screen.dart';
import 'package:athletics_app/services/nutrition/smart_hydration_service.dart';
import 'package:athletics_app/services/training/race_pacing_strategizer_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({'app_locale_code': 'cs'});
    await AppLocaleController.instance.setLocaleCode('cs');
  });

  tearDown(() async {
    await AppLocaleController.instance.setLocaleCode('en');
  });

  group('RacePacingStrategizerService Comprehensive Tests', () {
    const strategizer = RacePacingStrategizerService();

    test('generates accurate kilometer splits for 10K race', () {
      final plan = strategizer.generatePlan(
        raceDistanceKm: 10.0,
        targetTime: const Duration(minutes: 45),
        strategy: RacePacingStrategyType.evenPacing,
      );

      expect(plan.splits.length, 10);
      expect(plan.averagePaceSecondsPerKm, closeTo(270.0, 1.0)); // 4:30 / km
      for (final split in plan.splits) {
        expect(split.targetPaceSecondsPerKm, closeTo(270.0, 2.0));
        expect(split.targetHeartRateZone, greaterThanOrEqualTo(3));
      }
    });

    test(
      'negative split enforces conservative opening and faster back-half',
      () {
        final plan = strategizer.generatePlan(
          raceDistanceKm: 10.0,
          targetTime: const Duration(minutes: 50),
          strategy: RacePacingStrategyType.negativeSplit,
        );

        expect(plan.splits.length, 10);
        expect(plan.firstHalfTime, greaterThan(plan.secondHalfTime));
        // First kilometer is slower than the final full kilometer
        expect(
          plan.splits.first.targetPaceSecondsPerKm,
          greaterThan(plan.splits.last.targetPaceSecondsPerKm),
        );
      },
    );

    test(
      'marathon plan provides nutritional fueling checkpoints and hydration cues',
      () {
        final plan = strategizer.generatePlan(
          raceDistanceKm: 42.195,
          targetTime: const Duration(hours: 3, minutes: 30),
          strategy: RacePacingStrategyType.evenPacing,
        );

        expect(plan.splits.length, 43);
        final splitsWithFueling = plan.splits
            .where((s) => s.fuelingCue != null)
            .toList();
        expect(splitsWithFueling.length, greaterThanOrEqualTo(5));
        expect(plan.tacticalBriefing, isNotEmpty);
      },
    );
  });

  group('SmartHydrationService Climate & Carb Loading Tests', () {
    const hydrationService = SmartHydrationService();

    test('calculates accurate NOAA heat index and thermal strain risk', () {
      final normalHeat = hydrationService.calculateHeatIndex(22.0, 45.0);
      expect(normalHeat, closeTo(25.0, 2.0));

      final highHeat = hydrationService.calculateHeatIndex(34.0, 80.0);
      expect(highHeat, greaterThan(40.0));

      final risk = hydrationService.classifyHeatRisk(highHeat);
      expect(
        risk == HeatIndexRisk.danger || risk == HeatIndexRisk.extremeCaution,
        isTrue,
      );
    });

    test('generates scientific hydration plan and sip cadence', () {
      final plan = hydrationService.calculateHydrationPlan(
        bodyWeightKg: 70.0,
        estimatedDuration: const Duration(minutes: 90),
        averageSpeedKmh: 12.0,
        ambientTemperatureC: 28.0,
        relativeHumidityPercent: 65.0,
      );

      expect(plan.sweatRateMlPerHour, greaterThan(700.0));
      expect(plan.totalFluidRequiredMl, greaterThan(600.0));
      expect(plan.totalSodiumLossMg, greaterThan(500.0));
      expect(plan.drinkingIntervalMinutes, isIn([15, 20]));
      expect(plan.sipVolumeMl, greaterThan(50.0));
      expect(plan.actionableTips, isNotEmpty);
    });

    test('generates ISSN compliant carb loading plan', () {
      final marathonPlan = hydrationService.calculateCarbLoadingPlan(
        bodyWeightKg: 70.0,
        raceDistanceKm: 42.195,
      );

      expect(marathonPlan.loadingDurationDays, 3);
      expect(marathonPlan.carbsPerKgBodyWeight, greaterThanOrEqualTo(8.0));
      expect(marathonPlan.dailyCarbsGrams, greaterThanOrEqualTo(560.0));
      expect(marathonPlan.recommendedSources, isNotEmpty);
      expect(marathonPlan.strategicReminders, isNotEmpty);
    });
  });

  group('RacePredictorScreen Tactical Modal Widget Tests', () {
    testWidgets(
      'renders prediction screen and opens tactical split modal on row tap',
      (tester) async {
        tester.view.physicalSize = const Size(1200, 3000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          const MaterialApp(
            locale: Locale('cs'),
            supportedLocales: [Locale('cs'), Locale('en')],
            localizationsDelegates: [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: RacePredictorScreen(),
          ),
        );
        await tester.pump(const Duration(milliseconds: 500));

        // Verify header and prediction rows
        expect(find.text('Běžecká kalkulačka & zóny'), findsOneWidget);
        expect(find.text('10 kilometrů (10K)'), findsOneWidget);

        // Ensure 10K item is visible and tap on it to open tactical split modal
        await tester.ensureVisible(find.text('10 kilometrů (10K)'));
        await tester.pump(const Duration(milliseconds: 200));
        await tester.tap(find.text('10 kilometrů (10K)'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        // Verify modal opened with tactical information
        expect(find.text('TAKTIKA ZÁVODU & GHOST RUNNER'), findsOneWidget);
        expect(find.text('Rovnoměrné'), findsOneWidget);
        expect(find.text('Negativní split'), findsOneWidget);
        expect(find.text('Profil trati'), findsOneWidget);
        expect(find.text('KILOMETROVÝ ROZPIS'), findsOneWidget);
        expect(find.byType(ElevatedButton), findsOneWidget);

        // Switch to negative split
        await tester.tap(find.text('Negativní split'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        // Verify Ghost runner button is present
        expect(find.textContaining('Spustit Ghost Runner'), findsOneWidget);

        // Close modal
        await tester.tap(find.byTooltip('Zavřít taktiku'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        expect(find.text('TAKTIKA ZÁVODU & GHOST RUNNER'), findsNothing);
      },
    );
  });
}
