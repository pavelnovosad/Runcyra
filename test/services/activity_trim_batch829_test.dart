import 'package:flutter_test/flutter_test.dart';

import 'package:athletics_app/models/split_data.dart';
import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/services/training/activity_trim_service.dart';
import 'package:athletics_app/services/training/split_derivation_service.dart';

void main() {
  const trimService = ActivityTrimService();

  TrainingSession buildStreamSession({int durationSec = 600}) {
    final distStream = List<double>.generate(
      durationSec,
      (i) => (i / (durationSec - 1)) * 2.5,
    );
    final hrStream = List<double>.generate(
      durationSec,
      (i) => 140.0 + (i % 20),
    );
    final route = List<LatLng>.generate(
      60,
      (i) => LatLng(
        latitude: 50.0800 + (i * 0.00035),
        longitude: 14.4300 + (i * 0.00020),
      ),
    );
    return TrainingSession(
      id: 'trim_test_1',
      dateTime: DateTime.utc(2026, 12, 20, 8, 0, 0),
      distance: 2.5,
      duration: Duration(seconds: durationSec),
      movingTime: Duration(seconds: durationSec),
      heartRateZone: 3,
      paceZone: 3,
      perceivedExertion: 6,
      route: route,
      distanceBySecond: distStream,
      heartRateBySecond: hrStream,
      splitsData: SplitsData(
        splits: [
          Split(
            number: 1,
            label: '1 km',
            distance: 1.0,
            time: const Duration(minutes: 4),
            paceSecondsPerKm: 240,
          ),
        ],
        unit: SplitUnit.km,
        totalTime: Duration(seconds: durationSec),
        totalActiveTime: Duration(seconds: durationSec),
        totalDistance: 2.5,
      ),
    );
  }

  test('recalculateGpsDistanceKm sums plausible Haversine segments', () {
    final route = [
      LatLng(latitude: 50.0800, longitude: 14.4300),
      LatLng(latitude: 50.0890, longitude: 14.4300), // ~1.0 km north
    ];
    final km = ActivityTrimService.recalculateGpsDistanceKm(
      route,
      totalDurationSeconds: 300,
    );
    expect(km, closeTo(1.0, 0.05));
  });

  test(
    'trimSession slices streams, route, rebases distance, and rebuilds splits',
    () {
      final session = buildStreamSession(durationSec: 600);
      final trimmed = trimService.trimSession(
        session,
        trimStartSeconds: 60,
        trimEndSeconds: 120,
        isImperial: false,
      );

      expect(trimmed.duration, const Duration(seconds: 420));
      expect(trimmed.movingTime, const Duration(seconds: 420));
      expect(trimmed.dateTime, DateTime.utc(2026, 12, 20, 8, 1, 0));
      expect(trimmed.distanceBySecond!.first, closeTo(0.0, 1e-9));
      expect(trimmed.distance, closeTo(trimmed.distanceBySecond!.last, 1e-6));
      expect(trimmed.distance, lessThan(session.distance));
      expect(trimmed.route!.length, lessThan(session.route!.length));
      expect(trimmed.zoneBreakdown, isNull);
      expect(trimmed.splitsData, isNotNull);
      expect(trimmed.splitsData!.splits, isNotEmpty);
    },
  );

  test('trimSession validates minimum remaining seconds', () {
    final session = buildStreamSession(durationSec: 60);
    expect(
      () => trimService.trimSession(
        session,
        trimStartSeconds: 30,
        trimEndSeconds: 25,
      ),
      throwsArgumentError,
    );
  });

  test('SplitDerivationService.enrich(force: true) recomputes splits', () {
    final session = buildStreamSession(durationSec: 600);
    final recomputed = const SplitDerivationService().enrich(
      session,
      isImperial: false,
      force: true,
    );
    expect(recomputed.splitsData!.splits.length, greaterThanOrEqualTo(2));
  });

  test(
    'TrainingSession.copyWith clear flags clear splits, zones, and streams',
    () {
      final session = buildStreamSession(durationSec: 600);
      final cleared = session.copyWith(
        clearSplitsData: true,
        clearZoneBreakdown: true,
        clearTelemetryStreams: true,
      );
      expect(cleared.splitsData, isNull);
      expect(cleared.zoneBreakdown, isNull);
      expect(cleared.distanceBySecond, isNull);
      expect(cleared.heartRateBySecond, isNull);
    },
  );
}
