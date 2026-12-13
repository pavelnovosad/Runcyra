import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:athletics_app/services/analytics/ventilatory_threshold_engine_service.dart';
import 'package:athletics_app/widgets/analytics/metabolic_threshold_card.dart';
import 'package:athletics_app/widgets/analytics/threshold_curve_chart.dart';
import 'package:athletics_app/widgets/analytics/live_fueling_widget.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Create a sample profile for widget testing
  late VentilatoryThresholdProfile testProfile;

  setUp(() {
    final stages = [
      {'speedKmh': 8.0, 'heartRateBpm': 122.0, 'minuteVentilationLmin': 28.0},
      {'speedKmh': 9.5, 'heartRateBpm': 134.0, 'minuteVentilationLmin': 34.0},
      {'speedKmh': 11.0, 'heartRateBpm': 145.0, 'minuteVentilationLmin': 42.0},
      {'speedKmh': 12.5, 'heartRateBpm': 154.0, 'minuteVentilationLmin': 52.0},
      {'speedKmh': 14.0, 'heartRateBpm': 168.0, 'minuteVentilationLmin': 72.0},
      {'speedKmh': 15.5, 'heartRateBpm': 180.0, 'minuteVentilationLmin': 105.0},
    ];

    testProfile =
        VentilatoryThresholdEngineService.detectThresholdsFromRampTest(
          stageSamples: stages,
          runnerHeightCm: 180.0,
          runnerAgeYears: 28,
          runnerWeightKg: 72.0,
        );
  });

  group('Metabolic UI Components (Apple/OLED Minimalist Style)', () {
    testWidgets(
      '1. MetabolicThresholdCard renders VT1, VT2 and FatMax data correctly',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: MetabolicThresholdCard(profile: testProfile),
              ),
            ),
          ),
        );

        // Verify VT1 & VT2 labels
        expect(find.text('METABOLICKÝ CERTIFIKÁT'), findsOneWidget);
        expect(find.text('AEROBNÍ STROP'), findsOneWidget);
        expect(find.text('ANAEROBNÍ PRÁH'), findsOneWidget);
        expect(find.text('Konec Zóny 2'), findsOneWidget);
        expect(find.text('Laktátový zlom'), findsOneWidget);
        expect(find.textContaining('FATMAX'), findsOneWidget);

        // Verify recommendation text is shown
        expect(find.text(testProfile.recommendation), findsOneWidget);
      },
    );

    testWidgets('2. ThresholdCurveChart renders and handles touch scrubbing', (
      tester,
    ) async {
      MetabolicDataPoint? scrubbedPoint;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ThresholdCurveChart(
              profile: testProfile,
              height: 300,
              onScrubUpdate: (pt) {
                scrubbedPoint = pt;
              },
            ),
          ),
        ),
      );

      expect(find.byType(ThresholdCurveChart), findsOneWidget);
      expect(find.text('Ventilace VE'), findsOneWidget);
      expect(find.text('Srdeční tep'), findsOneWidget);

      // Simulate dragging/scrubbing across chart
      final chartFinder = find.byType(CustomPaint).first;
      await tester.drag(chartFinder, const Offset(60, 0));
      await tester.pumpAndSettle();

      expect(scrubbedPoint != null, true);
    });

    testWidgets(
      '3. LiveFuelingWidget displays dual-color substrate percentages and rates',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: LiveFuelingWidget(
                fatPercent: 45.0,
                choPercent: 55.0,
                fatGramsPerHour: 32.0,
                choGramsPerHour: 39.0,
                isAboveVt1: false,
                isAboveVt2: false,
              ),
            ),
          ),
        );

        expect(find.text('Tuky 45%'), findsOneWidget);
        expect(find.text('Sacharidy 55%'), findsOneWidget);
        expect(find.text('32 g/h'), findsOneWidget);
        expect(find.text('39 g/h'), findsOneWidget);
        expect(
          find.text('AEROBNÍ BÁZE (OPTIMÁLNÍ LIPIDOVÉ KRYTÍ)'),
          findsOneWidget,
        );
      },
    );

    testWidgets('4. LiveFuelingWidget shifts to acidosis state above VT2', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: LiveFuelingWidget(
              fatPercent: 5.0,
              choPercent: 95.0,
              fatGramsPerHour: 4.0,
              choGramsPerHour: 120.0,
              isAboveVt1: true,
              isAboveVt2: true,
            ),
          ),
        ),
      );

      expect(find.text('ANAEROBNÍ ACIDÓZA (ČISTÝ GLYKOGEN)'), findsOneWidget);
      expect(find.text('Sacharidy 95%'), findsOneWidget);
    });
  });
}
