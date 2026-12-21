import 'dart:math' as math;

import 'package:athletics_app/models/split_data.dart';
import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/services/training/split_derivation_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// Builds a cumulative distance stream (km, one sample per second) for a run
/// held at [paceSecondsPerKm] for [kilometres].
List<double> _steadyDistanceStream({
  required double kilometres,
  required int paceSecondsPerKm,
}) {
  final totalSeconds = (kilometres * paceSecondsPerKm).round();
  return <double>[
    for (var second = 0; second <= totalSeconds; second++)
      second / paceSecondsPerKm,
  ];
}

TrainingSession _session({
  required List<double> distanceBySecond,
  List<double>? heartRateBySecond,
  List<double>? elevationBySecond,
  double? distance,
}) {
  final seconds = math.max(0, distanceBySecond.length - 1);
  return TrainingSession(
    id: 'run',
    dateTime: DateTime(2026, 3, 1, 7),
    distance:
        distance ?? (distanceBySecond.isEmpty ? 0.0 : distanceBySecond.last),
    duration: Duration(seconds: seconds),
    heartRateZone: 2,
    paceZone: 2,
    perceivedExertion: 5,
    activityType: ActivityType.running,
    distanceBySecond: distanceBySecond,
    heartRateBySecond: heartRateBySecond,
    elevationBySecond: elevationBySecond,
  );
}

void main() {
  const service = SplitDerivationService();

  group('derive', () {
    test('a steady 5 km run produces five kilometre splits', () {
      final session = _session(
        distanceBySecond: _steadyDistanceStream(
          kilometres: 5,
          paceSecondsPerKm: 300,
        ),
      );

      final splits = service.derive(session);

      expect(splits, isNotNull);
      expect(splits!.splits, hasLength(5));
      expect(splits.unit, SplitUnit.km);
      for (final split in splits.splits) {
        expect(split.time.inSeconds, closeTo(300, 2));
        expect(split.computedPaceSecondsPerKm, closeTo(300, 5));
      }
    });

    test('a partial final kilometre becomes its own split', () {
      final session = _session(
        distanceBySecond: _steadyDistanceStream(
          kilometres: 3.4,
          paceSecondsPerKm: 300,
        ),
      );

      final splits = service.derive(session);

      expect(splits!.splits, hasLength(4));
      expect(splits.splits.last.distance, closeTo(0.4, 0.02));
    });

    test('a negligible final fragment is not shown as a split', () {
      final session = _session(
        distanceBySecond: _steadyDistanceStream(
          kilometres: 3.01,
          paceSecondsPerKm: 300,
        ),
      );

      final splits = service.derive(session);

      expect(splits!.splits, hasLength(3));
    });

    test('the fastest and slowest kilometre are identified', () {
      // 1st km at 5:00, 2nd km at 4:00, 3rd km at 6:00.
      final stream = <double>[];
      var distance = 0.0;
      for (final pace in <int>[300, 240, 360]) {
        for (var second = 0; second < pace; second++) {
          stream.add(distance);
          distance += 1 / pace;
        }
      }
      stream.add(distance);

      final splits = service.derive(_session(distanceBySecond: stream));

      expect(splits!.fastestSplitNumber, 2);
      expect(splits.slowestSplitNumber, 3);
      expect(splits.fastestKmSeconds, closeTo(240, 5));
    });

    test('heart rate and elevation are averaged per split', () {
      final distances = _steadyDistanceStream(
        kilometres: 2,
        paceSecondsPerKm: 300,
      );
      final heartRates = <double>[
        for (var i = 0; i < distances.length; i++) i < 300 ? 140.0 : 170.0,
      ];
      final elevations = <double>[
        for (var i = 0; i < distances.length; i++) 100.0 + i * 0.05,
      ];

      final splits = service.derive(
        _session(
          distanceBySecond: distances,
          heartRateBySecond: heartRates,
          elevationBySecond: elevations,
        ),
      );

      expect(splits!.splits.first.avgHeartRate, closeTo(140, 1));
      expect(splits.splits.last.avgHeartRate, closeTo(170, 1));
      expect(splits.splits.first.elevationChange, closeTo(15, 1));
    });

    test('returns null when there is no usable distance stream', () {
      expect(
        service.derive(_session(distanceBySecond: const <double>[])),
        isNull,
      );
      expect(
        service.derive(_session(distanceBySecond: <double>[0, 0, 0, 0])),
        isNull,
      );
    });

    test('refuses a stream that is not sampled once per second', () {
      // 40 samples for a 25-minute run: one point per record, not per second.
      final perRecord = <double>[for (var i = 0; i < 40; i++) i * 0.15];
      final session = TrainingSession(
        id: 'smart-recording',
        dateTime: DateTime(2026, 3, 1),
        distance: 6,
        duration: const Duration(minutes: 25),
        heartRateZone: 2,
        paceZone: 2,
        perceivedExertion: 5,
        activityType: ActivityType.running,
        distanceBySecond: perRecord,
      );

      expect(service.derive(session), isNull);
    });

    test('refuses a stream that looks like it is stored in metres', () {
      // 5 km run whose stream counts up in metres would otherwise yield
      // thousands of "splits".
      final metres = <double>[
        for (var second = 0; second <= 1500; second++) second * 3.33,
      ];

      final splits = service.derive(
        _session(distanceBySecond: metres, distance: 5.0),
      );

      expect(splits, isNull);
    });

    test('produces mile splits when isImperial is true', () {
      // 3.5 km at 300 s/km = 2.17 mi -> 2 full mile splits + 1 partial mile.
      final session = _session(
        distanceBySecond: _steadyDistanceStream(
          kilometres: 3.5,
          paceSecondsPerKm: 300,
        ),
      );

      final splits = service.derive(session, isImperial: true);

      expect(splits, isNotNull);
      expect(splits!.unit, SplitUnit.mile);
      expect(splits.splits, hasLength(3));
      expect(splits.splits.first.label, '1mi');
      expect(splits.splits.first.distance, closeTo(1.0, 0.01));
      expect(splits.splits.first.time.inSeconds, closeTo(483, 2));
      expect(splits.splits.first.paceSecondsPerKm, closeTo(300, 5));
      expect(splits.splits.last.label, endsWith('mi'));
      expect(splits.totalDistance, closeTo(3.5 / 1.609344, 0.02));
    });
  });

  group('enrich', () {
    test('attaches derived splits to a session that has none', () {
      final session = _session(
        distanceBySecond: _steadyDistanceStream(
          kilometres: 4,
          paceSecondsPerKm: 270,
        ),
      );

      final enriched = service.enrich(session);

      expect(enriched.splitsData?.splits, hasLength(4));
    });

    test('never overwrites splits that already came from the device', () {
      final original =
          _session(
            distanceBySecond: _steadyDistanceStream(
              kilometres: 4,
              paceSecondsPerKm: 270,
            ),
          ).copyWith(
            splitsData: SplitsData.create(
              splits: const <Split>[
                Split(number: 1, time: Duration(seconds: 250), distance: 1),
              ],
              unit: SplitUnit.km,
              totalTime: const Duration(seconds: 250),
              totalDistance: 1,
            ),
          );

      final enriched = service.enrich(original);

      expect(enriched.splitsData!.splits, hasLength(1));
      expect(enriched.splitsData!.splits.single.time.inSeconds, 250);
    });

    test('leaves a manually logged session without streams untouched', () {
      final manual = TrainingSession(
        id: 'manual',
        dateTime: DateTime(2026, 3, 1),
        distance: 8,
        duration: const Duration(minutes: 40),
        heartRateZone: 2,
        paceZone: 2,
        perceivedExertion: 5,
        activityType: ActivityType.running,
      );

      expect(service.enrich(manual).splitsData, isNull);
    });
  });
}
