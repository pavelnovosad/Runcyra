import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/models/user_zones.dart';
import 'package:athletics_app/services/training/training_load_model.dart';
import 'package:flutter_test/flutter_test.dart';

/// The Performance Lab compares today's training against a readiness-driven
/// strain target. Those two numbers used to live on different scales — an
/// sRPE-style load of ~42 for an ordinary hour against a target of ~13 — so a
/// single normal session pinned "load alignment" at its floor and saturated
/// the body-energy penalty. These tests pin the shared unit that replaced it.
void main() {
  final reference = DateTime(2026, 3, 1);
  final zones = UserZoneConfig.withDefaults(maxHR: 190);

  TrainingSession run(
    int daysAgo, {
    Duration duration = const Duration(minutes: 60),
    double heartRate = 150,
  }) {
    return TrainingSession(
      id: 'run_$daysAgo',
      dateTime: reference.subtract(Duration(days: daysAgo)),
      distance: 10,
      duration: duration,
      heartRateZone: 3,
      paceZone: 3,
      perceivedExertion: 6,
      averageHeartRate: heartRate,
      activityType: ActivityType.running,
    );
  }

  group('daily load reference', () {
    test(
      'an ordinary hour lands near a normal daily load, not far above it',
      () {
        // Arrange: eight weeks of one steady hour a day.
        final sessions = <TrainingSession>[for (var i = 0; i < 56; i++) run(i)];

        // Act
        final snapshot = TrainingLoadModel.build(
          sessions: sessions,
          referenceDate: reference,
          zoneConfig: zones,
        );
        final todaysLoad = snapshot.sessionLoads
            .where((load) => load.date == DateTime(2026, 3, 1))
            .fold<double>(0, (sum, load) => sum + load.tss);

        // Assert: today and the athlete's own baseline are the same magnitude,
        // which is what makes an alignment score meaningful at all.
        expect(snapshot.isFitnessReliable, isTrue);
        expect(todaysLoad / snapshot.ctl, closeTo(1.0, 0.45));
      },
    );

    test('a double session reads as clearly above the baseline', () {
      final sessions = <TrainingSession>[
        for (var i = 1; i < 56; i++) run(i),
        run(0),
        run(0, duration: const Duration(minutes: 75)),
      ];

      final snapshot = TrainingLoadModel.build(
        sessions: sessions,
        referenceDate: reference,
        zoneConfig: zones,
      );
      final todaysLoad = snapshot.sessionLoads
          .where((load) => load.date == DateTime(2026, 3, 1))
          .fold<double>(0, (sum, load) => sum + load.tss);

      expect(todaysLoad / snapshot.ctl, greaterThan(1.7));
    });

    test('a rest day reads as clearly below the baseline', () {
      final sessions = <TrainingSession>[for (var i = 1; i < 56; i++) run(i)];

      final snapshot = TrainingLoadModel.build(
        sessions: sessions,
        referenceDate: reference,
        zoneConfig: zones,
      );
      final todaysLoad = snapshot.sessionLoads
          .where((load) => load.date == DateTime(2026, 3, 1))
          .fold<double>(0, (sum, load) => sum + load.tss);

      expect(todaysLoad, 0);
      expect(snapshot.ctl, greaterThan(0));
    });

    test('a brand new athlete has no baseline to compare against', () {
      final snapshot = TrainingLoadModel.build(
        sessions: const <TrainingSession>[],
        referenceDate: reference,
        zoneConfig: zones,
      );

      expect(snapshot.isFitnessReliable, isFalse);
      expect(snapshot.acuteDailyAverage, 0);
    });
  });
}
