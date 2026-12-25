import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:athletics_app/models/training_plan.dart';
import 'package:athletics_app/widgets/today/today_watch_ecosystem_card.dart';

void main() {
  group('TodayWatchEcosystemCard Tests', () {
    testWidgets('Renders Apple Watch and Garmin device tiles and sync button', (
      tester,
    ) async {
      final sampleWorkout = PlannedWorkout(
        id: 'w_test_1',
        day: WeekDay.monday,
        type: TrainingType.tempoRun,
        title: 'Tempový běh 8 km Z3',
        plannedDistance: 8.0,
        targetPaceSeconds: 270.0,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TodayWatchEcosystemCard(todayWorkout: sampleWorkout),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('WATCHES & WEARABLES'), findsOneWidget);
      expect(find.text('Apple Watch'), findsOneWidget);
      expect(find.text('Garmin FIT'), findsOneWidget);
      expect(find.text('Tempový běh 8 km Z3'), findsOneWidget);
      expect(find.text('Send'), findsOneWidget);
      expect(find.text('NOT CONNECTED'), findsOneWidget);
      expect(find.text('Not paired'), findsOneWidget);
      expect(find.text('Export .FIT'), findsOneWidget);
      expect(find.text('PŘIPRAVENO'), findsNothing);
      expect(find.text('Plán synchronizován'), findsNothing);
    });
  });
}
