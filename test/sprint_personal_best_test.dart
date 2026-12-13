import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/models/user_profile.dart';
import 'package:athletics_app/services/personal_best_level_system.dart';
import 'package:flutter_test/flutter_test.dart';

/// Personal bests used to start at 1000 m, which leaves an athletics app blind
/// to the two distances its users care about most on the track.
TrainingSession _intervalSession({
  required int repeatMetres,
  required int repeatSeconds,
  required int repeats,
  required int recoverySeconds,
}) {
  final distances = <double>[];
  var distanceKm = 0.0;

  for (var rep = 0; rep < repeats; rep++) {
    for (var second = 0; second < repeatSeconds; second++) {
      distances.add(distanceKm);
      distanceKm += (repeatMetres / 1000) / repeatSeconds;
    }
    for (var second = 0; second < recoverySeconds; second++) {
      distances.add(distanceKm);
      distanceKm += 0.00002; // barely moving during the jog back
    }
  }
  distances.add(distanceKm);

  return TrainingSession(
    id: 'intervals',
    dateTime: DateTime(2026, 3, 1, 17),
    distance: distanceKm,
    duration: Duration(seconds: distances.length - 1),
    heartRateZone: 4,
    paceZone: 5,
    perceivedExertion: 8,
    activityType: ActivityType.running,
    trainingTag: 'intervals',
    distanceBySecond: distances,
  );
}

void main() {
  group('best effort inside a session', () {
    test('finds a 400 m rep inside an interval session', () {
      final session = _intervalSession(
        repeatMetres: 400,
        repeatSeconds: 62,
        repeats: 6,
        recoverySeconds: 120,
      );

      final seconds = PersonalBestLevelSystem.bestTimeForDistanceKm(
        session,
        0.4,
      );

      expect(seconds, isNotNull);
      expect(seconds!, closeTo(62, 4));
    });

    test('finds an 800 m effort inside a longer run', () {
      final session = _intervalSession(
        repeatMetres: 800,
        repeatSeconds: 140,
        repeats: 4,
        recoverySeconds: 180,
      );

      final seconds = PersonalBestLevelSystem.bestTimeForDistanceKm(
        session,
        0.8,
      );

      expect(seconds!, closeTo(140, 6));
    });

    test('a session with no usable stream yields no sprint record', () {
      final manual = TrainingSession(
        id: 'manual',
        dateTime: DateTime(2026, 3, 1),
        distance: 6,
        duration: const Duration(minutes: 30),
        heartRateZone: 3,
        paceZone: 3,
        perceivedExertion: 6,
        activityType: ActivityType.running,
      );

      expect(
        PersonalBestLevelSystem.bestTimeForDistanceKm(manual, 0.4),
        isNull,
      );
    });

    test('derived records include the track distances', () {
      final session = _intervalSession(
        repeatMetres: 400,
        repeatSeconds: 62,
        repeats: 6,
        recoverySeconds: 120,
      );

      final records = PersonalBestLevelSystem.mergeRecordsWithActivities(
        UserProfile(name: 'Athlete', createdAt: DateTime(2025, 1, 1)),
        <TrainingSession>[session],
      );
      final disciplines = records.map((record) => record.discipline).toSet();

      expect(disciplines, contains('400m'));
    });
  });
}
