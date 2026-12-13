import 'package:flutter/material.dart' hide Split;
import 'package:flutter_test/flutter_test.dart';
import 'package:athletics_app/models/split_data.dart';
import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/widgets/training/aerobic_decoupling_card.dart';

void main() {
  group('AerobicDecouplingCard Tests', () {
    testWidgets('Returns SizedBox.shrink() when no HR data exists', (
      tester,
    ) async {
      final session = TrainingSession(
        id: 's_no_hr',
        dateTime: DateTime.now(),
        activityType: ActivityType.running,
        distance: 5.0,
        duration: const Duration(minutes: 25),
        heartRateZone: 2,
        paceZone: 2,
        perceivedExertion: 4,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: AerobicDecouplingCard(session: session)),
        ),
      );

      expect(find.byType(AerobicDecouplingCard), findsOneWidget);
      expect(find.text('AEROBNÍ STABILITA (PW:HR DECOUPLING)'), findsNothing);
    });

    testWidgets('Renders decoupling from split laps data', (tester) async {
      final splits = [
        const Split(
          number: 1,
          time: Duration(minutes: 5), // 300s
          distance: 1.0,
          avgHeartRate: 140.0,
        ),
        const Split(
          number: 2,
          time: Duration(minutes: 5), // 300s
          distance: 1.0,
          avgHeartRate: 142.0,
        ),
        const Split(
          number: 3,
          time: Duration(minutes: 5), // 300s
          distance: 1.0,
          avgHeartRate: 145.0,
        ),
        const Split(
          number: 4,
          time: Duration(minutes: 5), // 300s
          distance: 1.0,
          avgHeartRate: 146.0,
        ),
      ];

      final session = TrainingSession(
        id: 's_splits',
        dateTime: DateTime.now(),
        activityType: ActivityType.running,
        distance: 4.0,
        duration: const Duration(minutes: 20),
        heartRateZone: 2,
        paceZone: 2,
        perceivedExertion: 4,
        splitsData: SplitsData(
          splits: splits,
          unit: SplitUnit.km,
          totalTime: const Duration(minutes: 20),
          totalActiveTime: const Duration(minutes: 20),
          totalDistance: 4.0,
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: AerobicDecouplingCard(session: session)),
        ),
      );

      expect(find.text('AEROBNÍ STABILITA (PW:HR DECOUPLING)'), findsOneWidget);
      expect(find.text('1. POLOVINA'), findsOneWidget);
      expect(find.text('2. POLOVINA'), findsOneWidget);
      expect(find.text('141 bpm'), findsOneWidget);
      expect(find.text('146 bpm'), findsOneWidget);
      expect(find.text('Stabilní základna (< 3.5 %)'), findsOneWidget);
    });

    testWidgets('Tapping info icon opens explainer modal sheet', (
      tester,
    ) async {
      final splits = [
        const Split(
          number: 1,
          time: Duration(minutes: 5),
          distance: 1.0,
          avgHeartRate: 140.0,
        ),
        const Split(
          number: 2,
          time: Duration(minutes: 5),
          distance: 1.0,
          avgHeartRate: 155.0,
        ),
      ];

      final session = TrainingSession(
        id: 's_drift',
        dateTime: DateTime.now(),
        activityType: ActivityType.running,
        distance: 2.0,
        duration: const Duration(minutes: 10),
        heartRateZone: 3,
        paceZone: 3,
        perceivedExertion: 6,
        splitsData: SplitsData(
          splits: splits,
          unit: SplitUnit.km,
          totalTime: const Duration(minutes: 10),
          totalActiveTime: const Duration(minutes: 10),
          totalDistance: 2.0,
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: AerobicDecouplingCard(session: session)),
        ),
      );

      expect(find.byIcon(Icons.info_outline_rounded), findsOneWidget);

      await tester.tap(find.byIcon(Icons.info_outline_rounded));
      await tester.pumpAndSettle();

      expect(find.text('Co znamená Aerobní Decoupling?'), findsOneWidget);
      expect(find.text('Rozumím'), findsOneWidget);

      await tester.tap(find.text('Rozumím'));
      await tester.pumpAndSettle();

      expect(find.text('Co znamená Aerobní Decoupling?'), findsNothing);
    });
  });
}
