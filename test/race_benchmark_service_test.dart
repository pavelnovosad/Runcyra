import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/services/training/race_benchmark_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// A run whose distance stream advances at a constant pace, so a best 5 km
/// effort can be found inside it.
TrainingSession _run({
  required String id,
  required DateTime date,
  required double kilometres,
  required int paceSecondsPerKm,
  bool isRace = false,
}) {
  final totalSeconds = (kilometres * paceSecondsPerKm).round();
  return TrainingSession(
    id: id,
    dateTime: date,
    distance: kilometres,
    duration: Duration(seconds: totalSeconds),
    heartRateZone: 3,
    paceZone: 3,
    perceivedExertion: 6,
    activityType: ActivityType.running,
    isRace: isRace,
    distanceBySecond: <double>[
      for (var second = 0; second <= totalSeconds; second++)
        second / paceSecondsPerKm,
    ],
  );
}

void main() {
  final reference = DateTime(2026, 3, 1);

  group('VDOT conversion', () {
    test('a faster 5 km yields a higher VDOT', () {
      expect(
        RaceBenchmarkService.vdotForFiveKMinutes(18),
        greaterThan(RaceBenchmarkService.vdotForFiveKMinutes(25)),
      );
    });

    test('converting a 5 km time to VDOT and back round-trips', () {
      for (final minutes in <double>[17, 20, 24, 30, 36]) {
        final vdot = RaceBenchmarkService.vdotForFiveKMinutes(minutes);
        final recovered = RaceBenchmarkService.fiveKMinutesForVdot(vdot);

        expect(recovered, isNotNull);
        expect(recovered!, closeTo(minutes, 0.1));
      }
    });

    test('an implausible VDOT has no 5 km time', () {
      expect(RaceBenchmarkService.fiveKMinutesForVdot(200), isNull);
    });
  });

  group('resolve', () {
    test('uses the fastest measured 5 km inside recent runs', () async {
      final service = RaceBenchmarkService();

      final benchmark = await service.resolve(
        sessions: <TrainingSession>[
          _run(
            id: 'easy',
            date: reference.subtract(const Duration(days: 10)),
            kilometres: 12,
            paceSecondsPerKm: 330,
          ),
          _run(
            id: 'tempo',
            date: reference.subtract(const Duration(days: 4)),
            kilometres: 8,
            paceSecondsPerKm: 258,
          ),
        ],
        referenceDate: reference,
      );

      expect(benchmark, isNotNull);
      expect(benchmark!.source, RaceBenchmarkSource.measuredEffort);
      expect(benchmark.fiveKSeconds, closeTo(258 * 5, 15));
      expect(benchmark.date, reference.subtract(const Duration(days: 4)));
    });

    test('flags the benchmark as a race when the session is one', () async {
      final service = RaceBenchmarkService();

      final benchmark = await service.resolve(
        sessions: <TrainingSession>[
          _run(
            id: 'race',
            date: reference.subtract(const Duration(days: 2)),
            kilometres: 5,
            paceSecondsPerKm: 240,
            isRace: true,
          ),
        ],
        referenceDate: reference,
      );

      expect(benchmark!.source, RaceBenchmarkSource.race);
      expect(benchmark.isMeasured, isTrue);
    });

    test('ignores runs outside the lookback window', () async {
      final service = RaceBenchmarkService();

      final benchmark = await service.resolve(
        sessions: <TrainingSession>[
          _run(
            id: 'ancient',
            date: reference.subtract(const Duration(days: 400)),
            kilometres: 10,
            paceSecondsPerKm: 250,
          ),
        ],
        referenceDate: reference,
      );

      expect(benchmark, isNull);
    });

    test('returns null when the athlete has logged nothing', () async {
      final service = RaceBenchmarkService();

      final benchmark = await service.resolve(
        sessions: const <TrainingSession>[],
        referenceDate: reference,
      );

      expect(benchmark, isNull);
    });
  });
}
