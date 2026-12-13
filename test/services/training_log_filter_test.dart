import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/services/training/training_log_filter.dart';
import 'package:athletics_app/widgets/map/mini_route_silhouette.dart';

void main() {
  TrainingSession makeSession({
    required String id,
    required ActivityType type,
    required double distance,
    required Duration duration,
    double? averagePace,
    String? notes,
  }) {
    return TrainingSession(
      id: id,
      dateTime: DateTime(2026, 11, 20, 8, 0),
      activityType: type,
      distance: distance,
      duration: duration,
      averagePace: averagePace,
      notes: notes,
      heartRateZone: 3,
      paceZone: 3,
      perceivedExertion: 6,
    );
  }

  group('TrainingLogFilter', () {
    final sessions = <TrainingSession>[
      makeSession(
        id: 'run_5k_slow',
        type: ActivityType.running,
        distance: 5.2,
        duration: const Duration(minutes: 28),
        averagePace: 323,
        notes: 'Ranní Stromovka',
      ),
      makeSession(
        id: 'run_5k_fast',
        type: ActivityType.running,
        distance: 5.5,
        duration: const Duration(minutes: 24),
        averagePace: 262,
        notes: 'Tempo Ladronka',
      ),
      makeSession(
        id: 'trail_12k',
        type: ActivityType.trailRunning,
        distance: 12.4,
        duration: const Duration(minutes: 70),
        averagePace: 338,
        notes: 'Šárka trail',
      ),
      makeSession(
        id: 'ride_40k',
        type: ActivityType.cycling,
        distance: 40.0,
        duration: const Duration(minutes: 85),
        notes: 'Karlštejn švih',
      ),
      makeSession(
        id: 'gym_1',
        type: ActivityType.strengthTraining,
        distance: 0.0,
        duration: const Duration(minutes: 50),
        notes: 'Core a dřepy',
      ),
    ];

    test('filters cleanly by sport category and text query', () {
      expect(
        TrainingLogFilter.apply(
          sessions,
          sportFilter: TrainingSportFilter.running,
        ).map((s) => s.id),
        equals(<String>['run_5k_slow', 'run_5k_fast']),
      );

      expect(
        TrainingLogFilter.apply(
          sessions,
          sportFilter: TrainingSportFilter.trail,
        ).map((s) => s.id),
        equals(<String>['trail_12k']),
      );

      expect(
        TrainingLogFilter.apply(
          sessions,
          sportFilter: TrainingSportFilter.cycling,
        ).map((s) => s.id),
        equals(<String>['ride_40k']),
      );

      expect(
        TrainingLogFilter.apply(
          sessions,
          sportFilter: TrainingSportFilter.strength,
        ).map((s) => s.id),
        equals(<String>['gym_1']),
      );

      expect(
        TrainingLogFilter.apply(
          sessions,
          sportFilter: TrainingSportFilter.all,
          query: 'ladronka',
        ).map((s) => s.id),
        equals(<String>['run_5k_fast']),
      );
    });

    test(
      'detects personal best pace within bracket and longest qualifying run',
      () {
        final pbIds = TrainingLogFilter.findPersonalBestSessionIds(sessions);
        expect(pbIds, contains('run_5k_fast'));
        expect(pbIds, contains('trail_12k'));
        expect(pbIds, isNot(contains('run_5k_slow')));
        expect(pbIds, isNot(contains('ride_40k')));
      },
    );
  });

  testWidgets(
    'MiniRouteSilhouette paints valid route and skips degenerate routes',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Row(
              children: [
                MiniRouteSilhouette(
                  route: <LatLng>[
                    LatLng(latitude: 50.0755, longitude: 14.4378),
                    LatLng(latitude: 50.0785, longitude: 14.4420),
                  ],
                  accentColor: const Color(0xFF38BDF8),
                ),
                MiniRouteSilhouette(
                  route: <LatLng>[
                    LatLng(latitude: 50.0755, longitude: 14.4378),
                  ],
                  accentColor: const Color(0xFF38BDF8),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.byType(CustomPaint), findsWidgets);
      expect(tester.takeException(), isNull);
    },
  );
}
