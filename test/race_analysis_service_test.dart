import 'package:athletics_app/models/synced_activity.dart';
import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/services/activity/race_analysis_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('detects fastest 800m segment inside a slightly longer activity', () {
    final distanceBySecond = <double>[];
    double distance = 0;

    for (var i = 0; i < 5; i++) {
      distanceBySecond.add(distance);
    }

    for (var i = 0; i < 32; i++) {
      distance += 200 / 32;
      distanceBySecond.add(distance);
    }
    for (var i = 0; i < 29; i++) {
      distance += 200 / 29;
      distanceBySecond.add(distance);
    }
    for (var i = 0; i < 29; i++) {
      distance += 200 / 29;
      distanceBySecond.add(distance);
    }
    for (var i = 0; i < 30; i++) {
      distance += 200 / 30;
      distanceBySecond.add(distance);
    }
    for (var i = 0; i < 10; i++) {
      distance += 5;
      distanceBySecond.add(distance);
    }

    final activity = SyncedActivity(
      id: '1',
      stravaActivityId: '1',
      name: 'Track session',
      startDate: DateTime(2026, 5, 6, 10),
      activityType: ActivityType.running,
      activityTypeLabel: 'Run',
      distanceMeters: distanceBySecond.last,
      movingTime: Duration(seconds: distanceBySecond.length - 1),
      elapsedTime: Duration(seconds: distanceBySecond.length - 1),
      distanceBySecond: distanceBySecond,
    );

    final result = RaceAnalysisService.analyze(activity);

    expect(result, isNotNull);
    expect(result!.targetDistanceMeters, closeTo(800, 0.1));
    expect(result.estimatedStartSeconds, closeTo(4, 1));
    expect(result.durationSeconds, closeTo(120, 1.5));
    expect(result.checkpoints.length, 4);
  });
}
