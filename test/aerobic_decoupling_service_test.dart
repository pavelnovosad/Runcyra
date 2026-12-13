import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/services/training/aerobic_decoupling_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// Builds a run of [seconds] held at a constant speed while heart rate moves
/// linearly from [startHr] to [endHr].
TrainingSession _run({
  required int seconds,
  required double speedKmh,
  required double startHr,
  required double endHr,
  DateTime? date,
  String id = 'run',
}) {
  final heartRates = <double>[
    for (var i = 0; i < seconds; i++)
      startHr + (endHr - startHr) * (i / (seconds - 1)),
  ];
  final speeds = <double>[for (var i = 0; i < seconds; i++) speedKmh];

  return TrainingSession(
    id: id,
    dateTime: date ?? DateTime(2026, 3, 1, 7),
    distance: speedKmh * seconds / 3600,
    duration: Duration(seconds: seconds),
    heartRateZone: 2,
    paceZone: 2,
    perceivedExertion: 5,
    activityType: ActivityType.running,
    averageHeartRate: (startHr + endHr) / 2,
    heartRateBySecond: heartRates,
    speedBySecond: speeds,
  );
}

void main() {
  const service = AerobicDecouplingService();

  group('analyze', () {
    test('a flat heart rate at constant speed shows no decoupling', () {
      final result = service.analyze(
        _run(seconds: 3600, speedKmh: 12, startHr: 145, endHr: 145),
      );

      expect(result, isNotNull);
      expect(result!.decouplingPercent, closeTo(0, 0.5));
      expect(result.heartRateDriftBpm, closeTo(0, 0.5));
    });

    test('rising heart rate at constant speed is measured as drift', () {
      final result = service.analyze(
        _run(seconds: 3600, speedKmh: 12, startHr: 140, endHr: 160),
      );

      expect(result!.heartRateDriftBpm, greaterThan(5));
      expect(result.decouplingPercent, greaterThan(3));
      expect(result.secondHalfEfficiency, lessThan(result.firstHalfEfficiency));
    });

    test('negative decoupling is reported when efficiency improves', () {
      final result = service.analyze(
        _run(seconds: 3600, speedKmh: 12, startHr: 165, endHr: 145),
      );

      expect(result!.decouplingPercent, lessThan(0));
      expect(result.heartRateDriftBpm, lessThan(0));
    });

    test('the warm-up block is excluded from the comparison', () {
      final result = service.analyze(
        _run(seconds: 3600, speedKmh: 12, startHr: 140, endHr: 160),
      );

      // 3600 s minus a 600 s warm-up leaves 3000 s analysed.
      expect(result!.analysedDuration.inSeconds, 3000);
    });

    test('a short session cannot be analysed', () {
      final result = service.analyze(
        _run(seconds: 900, speedKmh: 12, startHr: 140, endHr: 160),
      );

      expect(result, isNull);
    });

    test('a session without heart rate cannot be analysed', () {
      final session = TrainingSession(
        id: 'no-hr',
        dateTime: DateTime(2026, 3, 1),
        distance: 12,
        duration: const Duration(minutes: 60),
        heartRateZone: 2,
        paceZone: 2,
        perceivedExertion: 5,
        activityType: ActivityType.running,
      );

      expect(service.analyze(session), isNull);
    });

    test('derives speed from the distance stream when none is stored', () {
      const seconds = 3600;
      const speedKmh = 12.0;
      final session = TrainingSession(
        id: 'distance-only',
        dateTime: DateTime(2026, 3, 1),
        distance: speedKmh * seconds / 3600,
        duration: const Duration(seconds: seconds),
        heartRateZone: 2,
        paceZone: 2,
        perceivedExertion: 5,
        activityType: ActivityType.running,
        heartRateBySecond: <double>[
          for (var i = 0; i < seconds; i++) 140 + 20 * (i / (seconds - 1)),
        ],
        distanceBySecond: <double>[
          for (var i = 0; i < seconds; i++) speedKmh * i / 3600,
        ],
      );

      final result = service.analyze(session);

      expect(result, isNotNull);
      expect(result!.heartRateDriftBpm, greaterThan(5));
    });
  });

  group('latestFor', () {
    test('picks the most recent session that can actually be measured', () {
      final sessions = <TrainingSession>[
        _run(
          id: 'old-long',
          seconds: 3600,
          speedKmh: 12,
          startHr: 140,
          endHr: 150,
          date: DateTime(2026, 2, 20),
        ),
        _run(
          id: 'recent-short',
          seconds: 600,
          speedKmh: 12,
          startHr: 140,
          endHr: 150,
          date: DateTime(2026, 2, 28),
        ),
      ];

      final result = service.latestFor(
        sessions,
        referenceDate: DateTime(2026, 3, 1),
      );

      expect(result?.session.id, 'old-long');
    });

    test('returns null when nothing in the window qualifies', () {
      final sessions = <TrainingSession>[
        _run(
          seconds: 3600,
          speedKmh: 12,
          startHr: 140,
          endHr: 150,
          date: DateTime(2025, 1, 1),
        ),
      ];

      expect(
        service.latestFor(sessions, referenceDate: DateTime(2026, 3, 1)),
        isNull,
      );
    });
  });
}
