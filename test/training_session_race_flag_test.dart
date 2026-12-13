import 'package:athletics_app/models/training_session.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('persists race flag through json', () {
    final session = TrainingSession(
      id: 'strava_123',
      dateTime: DateTime(2026, 5, 6, 12),
      distance: 0.8,
      duration: const Duration(minutes: 2),
      heartRateZone: 4,
      paceZone: 5,
      perceivedExertion: 9,
      isRace: true,
      activityType: ActivityType.running,
    );

    final decoded = TrainingSession.fromJson(session.toJson());

    expect(decoded.isRace, isTrue);
    expect(decoded.resolvedTrainingTag, 'Race');
  });

  test('derives race flag from legacy training tag', () {
    final decoded = TrainingSession.fromJson({
      'id': 'legacy',
      'dateTime': DateTime(2026, 5, 6, 12).toIso8601String(),
      'distance': 5.0,
      'duration': 1500,
      'movingTime': 1500,
      'heartRateZone': 4,
      'paceZone': 4,
      'perceivedExertion': 8,
      'activityType': 'running',
      'trainingTag': 'závod',
    });

    expect(decoded.isRace, isTrue);
  });
}
