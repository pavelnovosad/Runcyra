import 'package:flutter/material.dart' hide Split;
import 'package:flutter_test/flutter_test.dart';

import 'package:athletics_app/models/split_data.dart';
import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/screens/training/workout_comparison_screen.dart';
import 'package:athletics_app/services/training/workout_comparison_service.dart';

void main() {
  TrainingSession buildRun({
    required String id,
    required DateTime dateTime,
    required double distance,
    required Duration duration,
    required double avgPace,
    double? avgHr,
    List<Split>? splits,
    ActivityType type = ActivityType.running,
    String? notes,
  }) {
    return TrainingSession(
      id: id,
      dateTime: dateTime,
      activityType: type,
      distance: distance,
      duration: duration,
      movingTime: duration,
      averagePace: avgPace,
      averageHeartRate: avgHr,
      elevationGain: 60,
      heartRateZone: 3,
      paceZone: 3,
      perceivedExertion: 6,
      notes: notes,
      splitsData: splits != null
          ? SplitsData(
              splits: splits,
              unit: SplitUnit.km,
              totalTime: duration,
              totalActiveTime: duration,
              totalDistance: distance,
            )
          : null,
    );
  }

  group('WorkoutComparisonService', () {
    test(
      'computes negative pace delta, HR delta, EF delta, and uneven splits',
      () {
        final runA = buildRun(
          id: 'a',
          dateTime: DateTime(2026, 11, 22),
          distance: 5.0,
          duration: const Duration(minutes: 24, seconds: 10),
          avgPace: 290, // 4:50 /km
          avgHr: 156,
          notes: 'Rychlejší pětka',
          splits: const <Split>[
            Split(
              number: 1,
              time: Duration(minutes: 4, seconds: 55),
              distance: 1,
              paceSecondsPerKm: 295,
              avgHeartRate: 150,
            ),
            Split(
              number: 2,
              time: Duration(minutes: 4, seconds: 48),
              distance: 1,
              paceSecondsPerKm: 288,
              avgHeartRate: 158,
            ),
            Split(
              number: 3,
              time: Duration(minutes: 4, seconds: 45),
              distance: 1,
              paceSecondsPerKm: 285,
              avgHeartRate: 162,
            ),
          ],
        );

        final runB = buildRun(
          id: 'b',
          dateTime: DateTime(2026, 11, 15),
          distance: 6.0,
          duration: const Duration(minutes: 30, seconds: 0),
          avgPace: 300, // 5:00 /km
          avgHr: 160,
          notes: 'Minulý týden',
          splits: const <Split>[
            Split(
              number: 1,
              time: Duration(minutes: 5, seconds: 0),
              distance: 1,
              paceSecondsPerKm: 300,
              avgHeartRate: 154,
            ),
            Split(
              number: 2,
              time: Duration(minutes: 5, seconds: 2),
              distance: 1,
              paceSecondsPerKm: 302,
              avgHeartRate: 162,
            ),
            Split(
              number: 3,
              time: Duration(minutes: 4, seconds: 58),
              distance: 1,
              paceSecondsPerKm: 298,
              avgHeartRate: 164,
            ),
            Split(
              number: 4,
              time: Duration(minutes: 5, seconds: 10),
              distance: 1,
              paceSecondsPerKm: 310,
              avgHeartRate: 165,
            ),
            Split(
              number: 5,
              time: Duration(minutes: 4, seconds: 50),
              distance: 1,
              paceSecondsPerKm: 290,
              avgHeartRate: 168,
            ),
          ],
        );

        final report = WorkoutComparisonService.compare(runA, runB);
        expect(report.avgPaceDeltaSec, closeTo(-10.0, 0.1));
        expect(report.avgHrDelta, closeTo(-4.0, 0.1));
        expect(report.efficiencyDeltaPct, greaterThan(0.0));
        expect(report.splitRows.length, 5);
        expect(report.splitRows[0].paceDeltaSec, closeTo(-5.0, 0.1));
        expect(report.splitRows[3].paceASec, isNull);
        expect(report.splitRows[3].paceBSec, closeTo(310.0, 0.1));
        expect(report.headlineSummary, contains('10 s/km rychlejší'));
      },
    );

    test('rankComparableCandidates puts matching sport & distance first', () {
      final target = buildRun(
        id: 'target',
        dateTime: DateTime(2026, 11, 23),
        distance: 10.0,
        duration: const Duration(minutes: 50),
        avgPace: 300,
      );
      final bike10 = buildRun(
        id: 'bike10',
        dateTime: DateTime(2026, 11, 22),
        distance: 10.0,
        duration: const Duration(minutes: 25),
        avgPace: 150,
        type: ActivityType.cycling,
      );
      final run21 = buildRun(
        id: 'run21',
        dateTime: DateTime(2026, 11, 20),
        distance: 21.1,
        duration: const Duration(minutes: 105),
        avgPace: 298,
      );
      final run105 = buildRun(
        id: 'run105',
        dateTime: DateTime(2026, 11, 18),
        distance: 10.5,
        duration: const Duration(minutes: 52),
        avgPace: 297,
      );

      final ranked = WorkoutComparisonService.rankComparableCandidates(
        target,
        <TrainingSession>[target, bike10, run21, run105],
      );
      expect(
        ranked.map((s) => s.id),
        equals(<String>['run105', 'run21', 'bike10']),
      );
    });
  });

  testWidgets(
    'WorkoutComparisonScreen renders deltas & splits cleanly at 1.35x',
    (tester) async {
      final runA = buildRun(
        id: 'wa',
        dateTime: DateTime(2026, 11, 22),
        distance: 5.0,
        duration: const Duration(minutes: 24, seconds: 0),
        avgPace: 288,
        avgHr: 156,
        notes: 'Rychlý test A',
        splits: const <Split>[
          Split(
            number: 1,
            time: Duration(minutes: 4, seconds: 48),
            distance: 1,
            paceSecondsPerKm: 288,
          ),
          Split(
            number: 2,
            time: Duration(minutes: 4, seconds: 48),
            distance: 1,
            paceSecondsPerKm: 288,
          ),
        ],
      );
      final runB = buildRun(
        id: 'wb',
        dateTime: DateTime(2026, 11, 15),
        distance: 5.0,
        duration: const Duration(minutes: 25, seconds: 0),
        avgPace: 300,
        avgHr: 160,
        notes: 'Porovnávaný běh B',
        splits: const <Split>[
          Split(
            number: 1,
            time: Duration(minutes: 5, seconds: 0),
            distance: 1,
            paceSecondsPerKm: 300,
          ),
        ],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(390, 844),
              textScaler: TextScaler.linear(1.35),
            ),
            child: WorkoutComparisonScreen(
              sessionA: runA,
              initialSessionB: runB,
              candidates: <TrainingSession>[runB],
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Porovnání tréninků'), findsOneWidget);
      expect(find.text('-12 s/km'), findsOneWidget);
      expect(find.text('SPLITY PO KILOMETRECH'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
