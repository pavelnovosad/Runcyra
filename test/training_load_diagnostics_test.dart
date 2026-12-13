import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/models/user_zones.dart';
import 'package:athletics_app/services/training/training_load_model.dart';
import 'package:flutter_test/flutter_test.dart';

/// Guards the contract the Load Diagnostics screen relies on.
///
/// The screen previously seeded its own synthetic training history and carried
/// a private TSS formula; these tests pin the behaviour that replaced it.
void main() {
  final reference = DateTime(2026, 3, 1);
  final zones = UserZoneConfig.withDefaults(maxHR: 190);

  TrainingSession session(
    int daysAgo, {
    double? heartRate,
    int rpe = 6,
    Duration duration = const Duration(minutes: 60),
  }) {
    return TrainingSession(
      id: 'session_$daysAgo',
      dateTime: reference.subtract(Duration(days: daysAgo)),
      distance: 10,
      duration: duration,
      heartRateZone: 3,
      paceZone: 3,
      perceivedExertion: rpe,
      averageHeartRate: heartRate,
      activityType: ActivityType.running,
    );
  }

  group('Training Load & ACWR diagnostics', () {
    test(
      'an empty log produces zeroed diagnostics, never a plausible guess',
      () {
        final snapshot = TrainingLoadModel.build(
          sessions: const <TrainingSession>[],
          referenceDate: reference,
          zoneConfig: zones,
        );

        expect(snapshot.ctl, 0);
        expect(snapshot.atl, 0);
        expect(snapshot.tsb, 0);
        expect(snapshot.acwr, 0);
        expect(snapshot.status, TrainingLoadStatus.unknown);
      },
    );

    test('a session without heart rate still contributes load from RPE', () {
      final snapshot = TrainingLoadModel.build(
        sessions: <TrainingSession>[session(0, rpe: 7)],
        referenceDate: reference,
        zoneConfig: zones,
      );

      expect(snapshot.sessionCount, 1);
      expect(snapshot.atl, greaterThan(0));
      expect(
        snapshot.sessionLoads.single.source,
        TrainingLoadSource.perceivedEffort,
      );
    });

    test('acute:chronic ratio classifies the Gabbett risk zones', () {
      expect(
        TrainingLoadModel.statusForAcwr(0.6),
        TrainingLoadStatus.undertraining,
      );
      expect(TrainingLoadModel.statusForAcwr(1.0), TrainingLoadStatus.optimal);
      expect(
        TrainingLoadModel.statusForAcwr(1.4),
        TrainingLoadStatus.overreaching,
      );
      expect(TrainingLoadModel.statusForAcwr(1.8), TrainingLoadStatus.danger);
    });

    test('a real ramp is detected as elevated risk', () {
      final sessions = <TrainingSession>[
        for (var i = 7; i < 60; i++)
          if (i % 3 == 0)
            session(i, heartRate: 128, duration: const Duration(minutes: 40)),
        for (var i = 0; i < 6; i++)
          session(i, heartRate: 168, duration: const Duration(minutes: 100)),
      ];

      final snapshot = TrainingLoadModel.build(
        sessions: sessions,
        referenceDate: reference,
        zoneConfig: zones,
      );

      expect(snapshot.isAcwrReliable, isTrue);
      expect(snapshot.acwr, greaterThan(1.3));
      expect(
        snapshot.status,
        anyOf(TrainingLoadStatus.overreaching, TrainingLoadStatus.danger),
      );
    });

    test('the chart series always covers the requested display window', () {
      final snapshot = TrainingLoadModel.build(
        sessions: <TrainingSession>[session(2, heartRate: 150)],
        referenceDate: reference,
        zoneConfig: zones,
        displayDays: 30,
      );

      expect(snapshot.days, hasLength(30));
      expect(snapshot.days.last.date, DateTime(2026, 3, 1));
    });
  });
}
