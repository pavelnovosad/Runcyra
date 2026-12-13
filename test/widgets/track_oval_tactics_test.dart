import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:athletics_app/models/track_oval_tactics_models.dart';
import 'package:athletics_app/screens/training/track_oval_tactics_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group(
    'Feature 3: Track Oval Tactics & Centrifugal Deceleration Physics Tests',
    () {
      test('TrackLaneGeometry conforms to World Athletics Rule 14', () {
        final lane1 = TrackLaneGeometry.forLane(1);
        expect(lane1.laneNumber, equals(1));
        expect(lane1.radiusMeters, closeTo(36.50, 0.01));
        expect(lane1.effectiveRadiusMeters, closeTo(36.80, 0.01));
        expect(lane1.staggerOffsetMeters, closeTo(0.0, 0.01));

        final lane2 = TrackLaneGeometry.forLane(2);
        expect(lane2.radiusMeters, closeTo(37.72, 0.01));
        expect(lane2.effectiveRadiusMeters, closeTo(37.92, 0.01));
        expect(lane2.staggerOffsetMeters, closeTo(7.03, 0.1));

        final lane8 = TrackLaneGeometry.forLane(8);
        expect(lane8.radiusMeters, closeTo(45.04, 0.01));
        expect(lane8.effectiveRadiusMeters, closeTo(45.24, 0.01));
        expect(lane8.staggerOffsetMeters, closeTo(53.03, 0.2));
      });

      test(
        'Centripetal acceleration and lateral force formulas scale correctly',
        () {
          final lane1 = TrackLaneGeometry.forLane(1);
          final lane8 = TrackLaneGeometry.forLane(8);

          const speedMps = 10.0; // 36 km/h (sprinting speed)
          final aLane1 = lane1.centripetalAcceleration(speedMps);
          final aLane8 = lane8.centripetalAcceleration(speedMps);

          // Lane 1 has tighter curve radius, so higher centripetal acceleration
          expect(aLane1, greaterThan(aLane8));
          expect(aLane1, closeTo(100.0 / 36.80, 0.05)); // ~2.72 m/s^2
          expect(aLane8, closeTo(100.0 / 45.24, 0.05)); // ~2.21 m/s^2

          // G-force calculation
          final gLane1 = lane1.centripetalGForce(speedMps);
          expect(gLane1, closeTo(2.72 / 9.80665, 0.05)); // ~0.28g

          // Lateral force in Newtons for 70kg runner
          final forceN = lane1.centripetalForceNewtons(speedMps, 70.0);
          expect(forceN, closeTo(70.0 * aLane1, 0.5)); // ~190 N

          // Curve penalty is higher for Lane 1 than Lane 8
          final penalty1 = lane1.curvePenaltySeconds(speedMps);
          final penalty8 = lane8.curvePenaltySeconds(speedMps);
          expect(penalty1, greaterThan(penalty8));
          expect(penalty1, greaterThan(0.0));
        },
      );

      test(
        'TrackLapStrategyPlan generates tactical sectors and speed pacing',
        () {
          final plan = TrackLapStrategyPlan.generate(
            discipline: TrackDisciplineType.sprint400m,
            laneNumber: 1,
            targetTime: const Duration(seconds: 48),
            athleteWeightKg: 75.0,
          );

          expect(plan.discipline, equals(TrackDisciplineType.sprint400m));
          expect(plan.selectedLane, equals(1));
          expect(plan.sectors.length, equals(4));

          final curve1 = plan.sectors[0];
          final backStraight = plan.sectors[1];
          final curve2 = plan.sectors[2];
          final homeStraight = plan.sectors[3];

          expect(curve1.sectorName, contains('1. Zatáčka'));
          expect(curve1.centripetalGForce, greaterThan(0.2));
          expect(backStraight.centripetalGForce, equals(0.0));
          expect(curve2.centripetalGForce, greaterThan(0.15));
          expect(homeStraight.centripetalGForce, equals(0.0));

          // Anaerobic battery drains progressively through the race
          expect(
            curve1.anaerobicBatteryRemainingPercent,
            greaterThan(backStraight.anaerobicBatteryRemainingPercent),
          );
          expect(
            backStraight.anaerobicBatteryRemainingPercent,
            greaterThan(curve2.anaerobicBatteryRemainingPercent),
          );
          expect(
            curve2.anaerobicBatteryRemainingPercent,
            greaterThan(homeStraight.anaerobicBatteryRemainingPercent),
          );

          expect(plan.totalCurveTimePenaltySeconds, greaterThan(0.1));
          expect(plan.laneAdvantageAnalysis, contains('Dráha 1'));
        },
      );

      testWidgets(
        'TrackOvalTacticsScreen renders correctly and allows interaction',
        (tester) async {
          await tester.binding.setSurfaceSize(const Size(1080, 2400));
          addTearDown(() => tester.binding.setSurfaceSize(null));

          await tester.pumpWidget(
            const MaterialApp(
              home: TrackOvalTacticsScreen(autoAnimateRunner: false),
            ),
          );
          await tester.pumpAndSettle();

          // 1. Verify App Bar and Title
          expect(
            find.text('Dráhový 400m Taktik & Fyzika Zatáček'),
            findsOneWidget,
          );
          expect(
            find.textContaining('World Athletics Pravidlo 14'),
            findsOneWidget,
          );

          // 2. Verify Canvas Painter
          expect(find.byType(CustomPaint), findsWidgets);

          // 3. Verify Discipline Chips
          expect(find.text('400m Dlouhý Sprint'), findsOneWidget);
          expect(find.text('200m Sprint'), findsOneWidget);
          expect(find.text('800m Střední Trať'), findsOneWidget);

          // 4. Verify Lane Selector & Tap Lane 4
          expect(find.text('1'), findsWidgets);
          expect(find.text('4'), findsWidgets);
          await tester.tap(find.text('4').first);
          await tester.pumpAndSettle();

          // Lane 4 should now update the display
          expect(find.textContaining('DRÁHA 4'), findsOneWidget);

          // 5. Verify Physics Metrics Card
          expect(find.text('FYZIKA ZATÁČEK & DOSTŘEDIVÁ SÍLA'), findsOneWidget);
          expect(find.text('ODSTŘEDIVÉ G'), findsOneWidget);
          expect(find.text('BOČNÍ SÍLA Fc'), findsOneWidget);
          expect(find.text('ZTRÁTA V OBLOUKU'), findsOneWidget);

          // 6. Verify 4 Sectors
          expect(find.textContaining('1. Zatáčka'), findsOneWidget);
          expect(find.textContaining('Zadní rovinka'), findsOneWidget);
          expect(find.textContaining('2. Zatáčka'), findsOneWidget);
          expect(find.textContaining('Cílová rovinka'), findsOneWidget);

          // Tap on a sector to highlight it
          await tester.tap(find.textContaining('1. Zatáčka').first);
          await tester.pumpAndSettle();

          // 7. Verify CTA Button
          expect(find.text('SPUSTIT DRÁHOVÝ TRÉNINK'), findsOneWidget);
          await tester.tap(find.text('SPUSTIT DRÁHOVÝ TRÉNINK'));
          await tester.pumpAndSettle();

          // Verify SnackBar appears
          expect(find.textContaining('Dráhový plán pro'), findsOneWidget);
        },
      );

      testWidgets(
        'TrackOvalTacticsScreen switches surface theme and pauses runner',
        (tester) async {
          await tester.binding.setSurfaceSize(const Size(1080, 2400));
          addTearDown(() => tester.binding.setSurfaceSize(null));

          await tester.pumpWidget(
            const MaterialApp(
              home: TrackOvalTacticsScreen(autoAnimateRunner: false),
            ),
          );
          await tester.pumpAndSettle();

          // Toggle theme button
          final paletteButton = find.byIcon(Icons.palette_outlined);
          expect(paletteButton, findsOneWidget);
          await tester.tap(paletteButton);
          await tester.pumpAndSettle();

          // Play runner animation button
          final playButton = find.byIcon(Icons.play_circle_outline);
          expect(playButton, findsOneWidget);
          await tester.tap(playButton);
          await tester.pump(const Duration(milliseconds: 100));

          // Icon should now be pause_circle_outline
          expect(find.byIcon(Icons.pause_circle_outline), findsOneWidget);

          // Tap again to pause
          await tester.tap(find.byIcon(Icons.pause_circle_outline));
          await tester.pumpAndSettle();
          expect(find.byIcon(Icons.play_circle_outline), findsOneWidget);
        },
      );
    },
  );
}
