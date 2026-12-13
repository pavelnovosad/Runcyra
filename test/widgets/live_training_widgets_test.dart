import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:athletics_app/models/live/live_models.dart';
import 'package:athletics_app/services/live/live_service.dart';
import 'package:athletics_app/widgets/live/live_widgets.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('LiveCheerBar Widget', () {
    testWidgets('Renders all 3 quick reaction cheer buttons', (tester) async {
      LiveCheerType? sentCheer;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 320,
                child: LiveCheerBar(
                  runnerId: 'runner_1',
                  runnerName: 'Petr',
                  onCheerSent: (type) {
                    sentCheer = type;
                  },
                ),
              ),
            ),
          ),
        ),
      );

      expect(find.text('👏'), findsOneWidget);
      expect(find.text('Tlesknout'), findsOneWidget);
      expect(find.text('🔥'), findsOneWidget);
      expect(find.text('Plyn!'), findsOneWidget);
      expect(find.text('⚡'), findsOneWidget);
      expect(find.text('Finišuj!'), findsOneWidget);

      // Tap 'Plyn!'
      await tester.tap(find.text('Plyn!'));
      await tester.pump();

      expect(sentCheer, LiveCheerType.fire);

      // Tap 'Tlesknout'
      await tester.tap(find.text('Tlesknout'));
      await tester.pump();

      expect(sentCheer, LiveCheerType.clap);

      // Tap 'Finišuj!'
      await tester.tap(find.text('Finišuj!'));
      await tester.pump();

      expect(sentCheer, LiveCheerType.lightning);
    });
  });

  group('LiveTrainingBar Widget', () {
    testWidgets(
      'Renders active runners count and cards when runners are on track',
      (tester) async {
        LiveSpectatorService.instance.seedDemoRunnersForTesting();
        addTearDown(() => LiveSpectatorService.instance.setDemoMode(false));

        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(body: SafeArea(child: LiveTrainingBar())),
          ),
        );
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.textContaining('Live Trénink'), findsOneWidget);
        expect(find.text('Petr Svoboda'), findsOneWidget);
        expect(find.text('3:52/km'), findsOneWidget);
        expect(find.text('Tereza Dvořáková'), findsOneWidget);
      },
    );
  });

  group('LiveTelemetryHud Widget', () {
    testWidgets(
      'Renders structured plan progress segments and dominant metrics',
      (tester) async {
        const planSteps = [
          LiveWorkoutStepSummary(
            id: 's0',
            name: 'Rozklus 2km',
            shortLabel: 'Rozklus',
            isWork: false,
          ),
          LiveWorkoutStepSummary(
            id: 's1',
            name: '1. úsek 1km',
            shortLabel: '1.',
            isWork: true,
          ),
          LiveWorkoutStepSummary(
            id: 's2',
            name: '2. úsek 1km',
            shortLabel: '2. ÚSEK',
            isWork: true,
          ),
          LiveWorkoutStepSummary(
            id: 's3',
            name: 'Výklus',
            shortLabel: 'Výklus',
            isWork: false,
          ),
        ];

        final state = LiveRunnerState(
          userId: 'runner_1',
          userName: 'Petr Svoboda',
          latitude: 50.0792,
          longitude: 14.3888,
          paceSecondsPerKm: 232.0, // 3:52
          heartRate: 168,
          cadence: 184,
          currentStepName: '2. úsek (1000m)',
          currentStepIndex: 2, // 3rd step
          totalSteps: 4,
          stepRemainingMeters: 420.0,
          totalDistanceMeters: 4580.0,
          elapsedSeconds: 1140,
          batteryLevel: 84,
          isFastInterval: true,
          workoutName: 'Intervaly 4×1000m',
          planSteps: planSteps,
          timestamp: DateTime.now(),
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: LiveTelemetryHud(state: state),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Check dominant metrics
        expect(find.text('TEMPO'), findsOneWidget);
        expect(find.text('3:52'), findsOneWidget);
        expect(find.text('TEP'), findsOneWidget);
        expect(find.text('168'), findsOneWidget);
        expect(find.text('VZDÁLENOST'), findsOneWidget);
        expect(find.text('4.58'), findsOneWidget);

        // Check structured steps: completed steps & active step
        expect(find.text('Rozklus'), findsOneWidget);
        expect(find.text('1.'), findsOneWidget);
        expect(find.textContaining('2. ÚSEK: zbývá 420 m'), findsOneWidget);
        expect(find.text('Výklus'), findsOneWidget);

        // Check secondary status row
        expect(find.text('184 spm'), findsOneWidget);
        expect(find.text('84%'), findsOneWidget);
      },
    );
  });
}
