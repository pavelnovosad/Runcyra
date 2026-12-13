import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/widgets/today/today_fueling_coach_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('TodayFuelingCoachWidget Tests', () {
    testWidgets('renders active recovery message when no workouts today', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: TodayFuelingCoachWidget(sessions: [])),
        ),
      );

      expect(find.text('Active Recovery Protocol'), findsOneWidget);
    });

    testWidgets(
      'renders workout-specific message when running session exists today',
      (tester) async {
        final todaySession = TrainingSession(
          id: 'run_today',
          dateTime: DateTime.now(),
          distance: 5.0,
          duration: const Duration(minutes: 30),
          heartRateZone: 2,
          paceZone: 2,
          perceivedExertion: 5,
          activityType: ActivityType.running,
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: TodayFuelingCoachWidget(sessions: [todaySession]),
            ),
          ),
        );

        expect(find.text('Targeting: Running (5.0 km)'), findsOneWidget);
      },
    );

    testWidgets(
      'renders strength-specific message when strength session exists today',
      (tester) async {
        final todaySession = TrainingSession(
          id: 'strength_today',
          dateTime: DateTime.now(),
          distance: 0.0,
          duration: const Duration(minutes: 45),
          heartRateZone: 2,
          paceZone: 1,
          perceivedExertion: 7,
          activityType: ActivityType.strengthTraining,
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: TodayFuelingCoachWidget(sessions: [todaySession]),
            ),
          ),
        );

        expect(
          find.text('Targeting: Strength Training (45 mins)'),
          findsOneWidget,
        );
        expect(find.text('Protein Priming'), findsOneWidget);
      },
    );
  });
}
