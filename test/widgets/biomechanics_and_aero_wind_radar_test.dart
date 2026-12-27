import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:athletics_app/models/running_biomechanics_models.dart';
import 'package:athletics_app/models/aero_wind_radar_models.dart';
import 'package:athletics_app/models/race_pacing_fuel_models.dart';
import 'package:athletics_app/screens/training/biomechanics_lab_screen.dart';
import 'package:athletics_app/screens/training/aero_wind_radar_screen.dart';
import 'package:athletics_app/services/haptic_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await HapticService.init();
  });

  group('Feature 1: Running Biomechanics & Foot Strike Lab Tests', () {
    test('Default biomechanics presets contain valid physiological data', () {
      final presets = RunningGaitMetrics.defaultPresets;
      expect(presets.length, equals(3));

      final elite = presets.firstWhere((p) => p.id == 'preset_elite_midfoot');
      expect(elite.footStrike, equals(FootStrikeType.midfoot));
      expect(elite.cadenceSpm, equals(182));
      expect(elite.groundContactTimeMs, closeTo(208.0, 0.1));
      expect(elite.isSymmetric, isTrue);
      expect(elite.efficiencyScore, greaterThan(90.0));
      expect(elite.gctRating, contains('Výborná'));
      expect(elite.verticalRatioRating, contains('Špičková'));

      final asymmetric = presets.firstWhere(
        (p) => p.id == 'preset_asymmetric_heel',
      );
      expect(asymmetric.footStrike, equals(FootStrikeType.heelStrike));
      expect(asymmetric.isSymmetric, isFalse);
      expect(asymmetric.asymmetryDeltaPercent, greaterThan(4.0));
      expect(asymmetric.injuryRiskSummary, contains('Varování'));
    });

    test(
      'PlantarPressureMap calculates average pressure and serializes JSON',
      () {
        const pressure = PlantarPressureMap(
          heelLateral: 0.30,
          heelMedial: 0.20,
          midfootArch: 0.40,
          lateralForefoot: 0.80,
          medialBall: 0.90,
          halluxToe: 0.70,
        );

        expect(pressure.averagePressure, closeTo(0.55, 0.01));

        final json = pressure.toJson();
        final decoded = PlantarPressureMap.fromJson(json);
        expect(decoded.halluxToe, equals(pressure.halluxToe));
        expect(decoded.heelLateral, equals(pressure.heelLateral));
      },
    );

    testWidgets(
      'BiomechanicsLabScreen renders interactive heatmap and telemetry',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1080, 2400));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          const MaterialApp(home: Scaffold(body: BiomechanicsLabScreen())),
        );
        await tester.pumpAndSettle();

        // Verify Header & Badge
        expect(find.text('BIOMECHANICS LAB'), findsOneWidget);
        expect(find.text('Laboratoř Běžecké Dynamiky'), findsOneWidget);

        // Verify Efficiency Hero Card
        expect(find.text('BĚŽECKÁ EFEKTIVITA'), findsOneWidget);
        expect(find.text('94.5'), findsOneWidget);
        expect(find.text('ELITNÍ EKONOMIKA'), findsOneWidget);
        expect(find.text('Dopad na střed (Midfoot Neutral)'), findsOneWidget);

        // Verify Plantar Pressure Heatmap Card
        expect(find.text('PLANTÁRNÍ TLAKOVÁ HEATMAPA'), findsOneWidget);

        // Toggle foot view mode to Left only ('L')
        final leftToggle = find.text('L');
        await tester.tap(leftToggle);
        await tester.pumpAndSettle();

        // Tap an anatomical zone inspection chip ('Palec (Odraz)')
        final halluxChip = find.text('Palec (Odraz)');
        await tester.tap(halluxChip);
        await tester.pumpAndSettle();

        // Verify L/R Balance section
        expect(find.text('ROVNOVÁHA KONTAKTU (L / P)'), findsOneWidget);
        expect(find.text('SYMETRICKÝ BĚH'), findsOneWidget);
        expect(find.text('LEVÁ: 49.9%'), findsOneWidget);
        expect(find.text('PRAVÁ: 50.1%'), findsOneWidget);

        // Verify 6-Factor Telemetry Metrics Grid
        expect(find.text('182 SPM'), findsOneWidget);
        expect(find.text('208 ms'), findsOneWidget);
        expect(find.text('6.8 cm'), findsOneWidget);
        expect(find.text('6.4%'), findsOneWidget);
        expect(find.text('1.34 m'), findsOneWidget);
        expect(find.text('1.4 / 10'), findsOneWidget);

        // Scroll back up to preset selector before tapping asymmetric preset
        await tester.drag(
          find.byType(SingleChildScrollView).first,
          const Offset(0, 600),
        );
        await tester.pumpAndSettle();

        // Switch profile preset to asymmetric run by scrolling horizontal list cleanly into viewport
        final horizontalPresetScrollable = find.byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.right,
        );
        await tester.drag(horizontalPresetScrollable, const Offset(-500, 0));
        await tester.pumpAndSettle();

        final asymmetricPreset = find.textContaining('Únavový');
        await tester.ensureVisible(asymmetricPreset);
        await tester.tap(asymmetricPreset);
        await tester.pumpAndSettle();

        // Verify asymmetric warning badge
        expect(find.text('ZVÝŠENÁ ASYMETRIE'), findsOneWidget);
        expect(find.text('KLINICKÝ PŘEHLED ZATÍŽENÍ'), findsOneWidget);
        expect(find.text('KOREKČNÍ BĚŽECKÁ CVIČENÍ'), findsOneWidget);
      },
    );
  });

  group('Feature 2: Aerodynamic Wind Vector & Radar Tests', () {
    test(
      'WindWeatherConditions calculates air density and cardinal directions accurately',
      () {
        const nwWind = WindWeatherConditions(
          windSpeedMps: 6.0,
          windDirectionDegrees: 315.0,
          gustSpeedMps: 9.0,
          temperatureCelsius: 15.0,
          barometricPressureHpa: 1013.25,
          relativeHumidityPercent: 55.0,
        );

        expect(nwWind.windSpeedKmh, closeTo(21.6, 0.1));
        expect(nwWind.gustSpeedKmh, closeTo(32.4, 0.1));
        expect(nwWind.cardinalDirection, contains('SZ'));

        // Air density at 15°C and 1013.25 hPa should be ~1.225 kg/m^3
        expect(nwWind.airDensityKgM3, closeTo(1.225, 0.05));

        const eastWind = WindWeatherConditions(
          windSpeedMps: 4.0,
          windDirectionDegrees: 90.0,
          gustSpeedMps: 6.0,
          temperatureCelsius: 20.0,
          barometricPressureHpa: 1015.0,
          relativeHumidityPercent: 50.0,
        );
        expect(eastWind.cardinalDirection, contains('V'));
      },
    );

    test(
      'AeroCourseAnalysis decomposes course vectors and computes drag penalty',
      () {
        final preset = RaceRoutePreset.defaultPresets.firstWhere(
          (p) => p.id == 'preset_prague_half',
        );
        const conditions = WindWeatherConditions(
          windSpeedMps: 5.5,
          windDirectionDegrees:
              180.0, // South wind directly opposes southern leg
          gustSpeedMps: 8.0,
          temperatureCelsius: 16.0,
          barometricPressureHpa: 1013.25,
          relativeHumidityPercent: 60.0,
        );
        final targetTime = const Duration(hours: 1, minutes: 40);

        final analysis = AeroCourseAnalysis.evaluate(
          preset: preset,
          conditions: conditions,
          targetTime: targetTime,
        );

        expect(analysis.segments.length, equals(22)); // 21.1 km rounded up
        expect(analysis.maxHeadwindMps, greaterThan(3.0));
        expect(analysis.avgAeroWatts, greaterThan(10.0));
        expect(analysis.avgDraftingSavingsWatts, greaterThan(0.0));

        final firstSegment = analysis.segments.first;
        expect(firstSegment.kmNumber, equals(1));
        expect(firstSegment.aeroDragPowerWatts, greaterThan(5.0));
      },
    );

    testWidgets(
      'AeroWindRadarScreen renders compass dial, sliders and aero timeline',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1080, 2400));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          const MaterialApp(home: Scaffold(body: AeroWindRadarScreen())),
        );
        await tester.pumpAndSettle();

        // Verify Header and Badge
        expect(find.text('AERO RADAR'), findsOneWidget);
        expect(find.text('Course Wind Aero-Vector'), findsOneWidget);

        // Verify Net Aero Summary Card
        expect(find.text('NET WIND TIME IMPACT'), findsOneWidget);
        expect(find.text('HEADWIND'), findsOneWidget);
        expect(find.text('TAILWIND'), findsOneWidget);
        expect(find.text('MAX HEADWIND'), findsOneWidget);
        expect(find.text('AERO DRAG'), findsOneWidget);

        // Verify 360° Aero-Compass Card
        expect(find.text('360° WIND VECTOR ROSE'), findsOneWidget);
        expect(find.textContaining('Course heading'), findsOneWidget);
        expect(find.textContaining('Wind direction ('), findsOneWidget);

        // Verify Weather Simulation Controls
        expect(find.text('WEATHER CONDITIONS SIMULATION'), findsOneWidget);
        expect(find.text('Wind speed:'), findsOneWidget);
        expect(find.text('Wind direction from:'), findsOneWidget);

        // Verify Drafting Benefits Card
        expect(find.text('DRAFTING TACTICS (DRAFTING EFFECT)'), findsOneWidget);
        expect(find.text('PACK SAVINGS'), findsOneWidget);

        // Verify Aero Timeline
        expect(
          find.text('KILOMETER-BY-KILOMETER AERO TIMELINE'),
          findsOneWidget,
        );
        expect(find.text('1k'), findsOneWidget);

        // Tap on kilometer 2 in timeline
        final km2 = find.text('2k');
        await tester.tap(km2, warnIfMissed: false);
        await tester.pumpAndSettle();

        // Verify active inspection segment reflects KM 2
        expect(find.text('KM 2'), findsOneWidget);

        // Verify New Minimalist & AI Features:
        // 1. Telemetry pills
        expect(find.text('APPARENT WIND'), findsOneWidget);
        expect(find.text('YAW ANGLE'), findsOneWidget);
        expect(find.text('PACE OFFSET'), findsOneWidget);

        // 2. Route wind profile scrubber
        expect(find.text('COURSE WIND RESISTANCE PROFILE'), findsOneWidget);
        expect(find.text('Start (KM 1)'), findsOneWidget);

        // 3. AI Tactical Co-pilot card and directives
        expect(find.text('AI TACTICAL ADVISOR (CO-PILOT)'), findsOneWidget);
        expect(find.text('All'), findsOneWidget);
        expect(find.text('Headwind'), findsOneWidget);
        expect(find.text('Pack & Drafting'), findsOneWidget);

        // 4. Quick weather presets
        expect(find.text('Klidno'), findsOneWidget);
        expect(find.text('Pražský vánek'), findsOneWidget);
        expect(find.text('Silný protivítr'), findsOneWidget);

        // Tap on 'Pražský vánek' preset
        await tester.tap(find.text('Pražský vánek'));
        await tester.pumpAndSettle();

        // Tap on expandable advanced CdA physics toggle
        final advancedToggle = find.text('Advanced body aerodynamics & CdA');
        expect(advancedToggle, findsOneWidget);
        await tester.tap(advancedToggle);
        await tester.pumpAndSettle();

        // Verify CdA profile chips appeared
        expect(find.text('RUNNER AERO PROFILE (CdA)'), findsOneWidget);
        expect(find.text('Elitní aero (0.21 m²)'), findsOneWidget);
        expect(find.text('Runner weight:'), findsOneWidget);
      },
    );

    test('Beaufort scale, presets and apparent wind vector calculations', () {
      const calm = WindWeatherConditions(
        windSpeedMps: 0.2,
        windDirectionDegrees: 0.0,
        gustSpeedMps: 0.5,
        temperatureCelsius: 18.0,
        barometricPressureHpa: 1013.25,
        relativeHumidityPercent: 50.0,
      );
      expect(calm.beaufortNumber, equals(0));
      expect(calm.beaufortDescription, contains('Bezvětří'));

      const gale = WindWeatherConditions(
        windSpeedMps: 15.0,
        windDirectionDegrees: 270.0,
        gustSpeedMps: 22.0,
        temperatureCelsius: 8.0,
        barometricPressureHpa: 1000.0,
        relativeHumidityPercent: 80.0,
      );
      expect(gale.beaufortNumber, equals(7));
      expect(gale.beaufortDescription, contains('Prudký vítr'));

      expect(WeatherSimulationPreset.defaults.length, greaterThanOrEqualTo(4));
      expect(AthleteAeroProfile.defaults.length, equals(3));
    });

    test(
      'AeroCourseAnalysis generates AI strategic insights and tactical recommendations',
      () {
        final preset = RaceRoutePreset.defaultPresets.firstWhere(
          (p) => p.id == 'preset_prague_half',
        );
        const conditions = WindWeatherConditions(
          windSpeedMps: 6.5,
          windDirectionDegrees: 185.0, // Strong headwind on southern segment
          gustSpeedMps: 9.0,
          temperatureCelsius: 14.0,
          barometricPressureHpa: 1013.25,
          relativeHumidityPercent: 55.0,
        );

        final analysis = AeroCourseAnalysis.evaluate(
          preset: preset,
          conditions: conditions,
          targetTime: const Duration(hours: 1, minutes: 40),
          athleteCdA: 0.24,
          athleteWeightKg: 72.0,
        );

        expect(analysis.aiStrategicInsights.isNotEmpty, isTrue);

        final headwindInsight = analysis.aiStrategicInsights.firstWhere(
          (ins) => ins.category == AiAeroInsightCategory.headwindWarning,
        );
        expect(headwindInsight.title, contains('Zóna protivětru'));
        expect(headwindInsight.actionTip, isNotEmpty);

        // Verify each segment has AI advice, yaw and apparent airspeed
        final segment1 = analysis.segments.first;
        expect(segment1.apparentAirspeedMps, greaterThan(0.0));
        expect(segment1.yawAngleDegrees, greaterThanOrEqualTo(0.0));
        expect(segment1.aiTacticalRecommendation, isNotEmpty);
        expect(analysis.totalDraftingTimeSavedSeconds, greaterThan(0.0));
        expect(analysis.totalCarbsSavedGrams, greaterThan(0.0));
      },
    );
  });
}
