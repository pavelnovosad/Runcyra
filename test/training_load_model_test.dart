import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/models/user_zones.dart';
import 'package:athletics_app/services/training/training_load_model.dart';
import 'package:flutter_test/flutter_test.dart';

TrainingSession _session({
  required DateTime date,
  double distance = 10,
  Duration duration = const Duration(minutes: 60),
  Duration? movingTime,
  double? averageHeartRate,
  int perceivedExertion = 5,
  int heartRateZone = 2,
  int paceZone = 2,
  ActivityType activityType = ActivityType.running,
  int? avgPower,
}) {
  return TrainingSession(
    id: 'session-${date.microsecondsSinceEpoch}',
    dateTime: date,
    distance: distance,
    duration: duration,
    movingTime: movingTime,
    heartRateZone: heartRateZone,
    paceZone: paceZone,
    perceivedExertion: perceivedExertion,
    averageHeartRate: averageHeartRate,
    activityType: activityType,
    avgPower: avgPower,
  );
}

void main() {
  final reference = DateTime(2026, 3, 1);
  final zones = UserZoneConfig.withDefaults(maxHR: 190);

  group('sessionLoad', () {
    test('an hour at threshold heart rate is 100 TSS', () {
      // Arrange: zone 4 starts at 152 bpm in the default config.
      final session = _session(
        date: reference,
        averageHeartRate: 152,
        duration: const Duration(minutes: 60),
      );

      // Act
      final load = TrainingLoadModel.sessionLoad(session, zoneConfig: zones);

      // Assert
      expect(load.source, TrainingLoadSource.heartRate);
      expect(load.tss, closeTo(100, 0.5));
    });

    test('easy heart rate produces far less load than threshold', () {
      final easy = TrainingLoadModel.sessionLoad(
        _session(date: reference, averageHeartRate: 120),
        zoneConfig: zones,
      );
      final hard = TrainingLoadModel.sessionLoad(
        _session(date: reference, averageHeartRate: 172),
        zoneConfig: zones,
      );

      expect(easy.tss, lessThan(hard.tss * 0.7));
    });

    test('falls back to perceived effort when no heart rate exists', () {
      final load = TrainingLoadModel.sessionLoad(
        _session(date: reference, perceivedExertion: 9),
        zoneConfig: zones,
      );

      expect(load.source, TrainingLoadSource.perceivedEffort);
      expect(load.tss, greaterThan(0));
    });

    test('uses moving time rather than elapsed time', () {
      final paused = TrainingLoadModel.sessionLoad(
        _session(
          date: reference,
          averageHeartRate: 152,
          duration: const Duration(minutes: 120),
          movingTime: const Duration(minutes: 60),
        ),
        zoneConfig: zones,
      );

      expect(paused.tss, closeTo(100, 0.5));
    });

    test('prefers cycling power over heart rate when both exist', () {
      final load = TrainingLoadModel.sessionLoad(
        _session(
          date: reference,
          activityType: ActivityType.cycling,
          averageHeartRate: 130,
          avgPower: 250,
        ),
        zoneConfig: zones,
      );

      expect(load.source, TrainingLoadSource.power);
    });

    test('a zero-duration session contributes nothing', () {
      final load = TrainingLoadModel.sessionLoad(
        _session(
          date: reference,
          duration: Duration.zero,
          movingTime: Duration.zero,
        ),
        zoneConfig: zones,
      );

      expect(load.tss, 0);
    });
  });

  group('build', () {
    test('invents nothing for an athlete with no sessions', () {
      final snapshot = TrainingLoadModel.build(
        sessions: const <TrainingSession>[],
        referenceDate: reference,
        zoneConfig: zones,
      );

      expect(snapshot.hasAnyData, isFalse);
      expect(snapshot.ctl, 0);
      expect(snapshot.atl, 0);
      expect(snapshot.acwr, 0);
      expect(snapshot.status, TrainingLoadStatus.unknown);
      expect(snapshot.isAcwrReliable, isFalse);
      expect(snapshot.days, hasLength(30));
      expect(snapshot.days.every((day) => day.tss == 0), isTrue);
    });

    test(
      'steady daily training converges CTL and ATL towards the daily load',
      () {
        final sessions = <TrainingSession>[
          for (var i = 0; i < 120; i++)
            _session(
              date: reference.subtract(Duration(days: i)),
              averageHeartRate: 152,
            ),
        ];

        final snapshot = TrainingLoadModel.build(
          sessions: sessions,
          referenceDate: reference,
          zoneConfig: zones,
        );

        expect(snapshot.ctl, closeTo(100, 15));
        expect(snapshot.atl, closeTo(100, 5));
        expect(snapshot.acwr, closeTo(1.0, 0.05));
        expect(snapshot.status, TrainingLoadStatus.optimal);
        expect(snapshot.isFitnessReliable, isTrue);
      },
    );

    test('a sudden spike after a quiet month lands in the danger zone', () {
      final sessions = <TrainingSession>[
        for (var i = 7; i < 45; i++)
          if (i % 4 == 0)
            _session(
              date: reference.subtract(Duration(days: i)),
              averageHeartRate: 130,
              duration: const Duration(minutes: 30),
            ),
        for (var i = 0; i < 6; i++)
          _session(
            date: reference.subtract(Duration(days: i)),
            averageHeartRate: 170,
            duration: const Duration(minutes: 110),
          ),
      ];

      final snapshot = TrainingLoadModel.build(
        sessions: sessions,
        referenceDate: reference,
        zoneConfig: zones,
      );

      expect(snapshot.isAcwrReliable, isTrue);
      expect(snapshot.acwr, greaterThan(1.5));
      expect(snapshot.status, TrainingLoadStatus.danger);
    });

    test('marks the ratio unreliable while history is still short', () {
      final sessions = <TrainingSession>[
        for (var i = 0; i < 5; i++)
          _session(
            date: reference.subtract(Duration(days: i)),
            averageHeartRate: 150,
          ),
      ];

      final snapshot = TrainingLoadModel.build(
        sessions: sessions,
        referenceDate: reference,
        zoneConfig: zones,
      );

      expect(snapshot.hasAnyData, isTrue);
      expect(snapshot.isAcwrReliable, isFalse);
      expect(snapshot.isFitnessReliable, isFalse);
      expect(snapshot.status, TrainingLoadStatus.unknown);
      expect(snapshot.daysUntilFitnessReliable, greaterThan(0));
    });

    test('ignores sessions logged in the future', () {
      final snapshot = TrainingLoadModel.build(
        sessions: <TrainingSession>[
          _session(
            date: reference.add(const Duration(days: 3)),
            averageHeartRate: 160,
          ),
        ],
        referenceDate: reference,
        zoneConfig: zones,
      );

      expect(snapshot.sessionCount, 0);
      expect(snapshot.ctl, 0);
    });

    test('the day series ends on the reference date and is ordered', () {
      final snapshot = TrainingLoadModel.build(
        sessions: <TrainingSession>[
          _session(date: reference, averageHeartRate: 150),
        ],
        referenceDate: reference,
        zoneConfig: zones,
      );

      expect(snapshot.days.last.date, DateTime(2026, 3, 1));
      for (var i = 1; i < snapshot.days.length; i++) {
        expect(
          snapshot.days[i].date.isAfter(snapshot.days[i - 1].date),
          isTrue,
        );
      }
    });
  });

  group('project', () {
    test('a hard planned day raises fatigue more than fitness', () {
      final sessions = <TrainingSession>[
        for (var i = 0; i < 60; i++)
          _session(
            date: reference.subtract(Duration(days: i)),
            averageHeartRate: 150,
          ),
      ];
      final snapshot = TrainingLoadModel.build(
        sessions: sessions,
        referenceDate: reference,
        zoneConfig: zones,
      );

      final projection = snapshot.project(300);

      expect(
        projection.atl - snapshot.atl,
        greaterThan(projection.ctl - snapshot.ctl),
      );
      expect(projection.tsb, lessThan(snapshot.tsb));
    });

    test('projection does not mutate the snapshot', () {
      final snapshot = TrainingLoadModel.build(
        sessions: <TrainingSession>[
          _session(date: reference, averageHeartRate: 150),
        ],
        referenceDate: reference,
        zoneConfig: zones,
      );
      final ctlBefore = snapshot.ctl;
      final acwrBefore = snapshot.acwr;

      snapshot.project(250);

      expect(snapshot.ctl, ctlBefore);
      expect(snapshot.acwr, acwrBefore);
    });

    test('a rest day projection lowers fatigue', () {
      final sessions = <TrainingSession>[
        for (var i = 0; i < 30; i++)
          _session(
            date: reference.subtract(Duration(days: i)),
            averageHeartRate: 160,
          ),
      ];
      final snapshot = TrainingLoadModel.build(
        sessions: sessions,
        referenceDate: reference,
        zoneConfig: zones,
      );

      final projection = snapshot.project(0);

      expect(projection.atl, lessThan(snapshot.atl));
      expect(projection.tsb, greaterThan(snapshot.tsb));
    });
  });
}
