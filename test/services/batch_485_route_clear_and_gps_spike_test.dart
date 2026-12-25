import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/services/training/activity_recording_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Batch 485 TrainingSession.copyWith(clearRoute: true)', () {
    test('clears route when clearRoute is true and preserves it otherwise', () {
      final base = TrainingSession(
        id: 'run_1',
        dateTime: DateTime(2026, 12, 20, 7, 30),
        distance: 10.0,
        duration: const Duration(minutes: 50),
        heartRateZone: 3,
        paceZone: 3,
        perceivedExertion: 6,
        route: <LatLng>[
          LatLng(latitude: 50.0755, longitude: 14.4378),
          LatLng(latitude: 50.0855, longitude: 14.4478),
        ],
      );

      expect(base.copyWith().route, isNotNull);
      expect(base.copyWith().route!.length, equals(2));
      expect(base.copyWith(route: null).route!.length, equals(2));
      expect(base.copyWith(clearRoute: true).route, isNull);
    });
  });

  group('Batch 485 ActivityRecordingService GPS spike filter', () {
    test('accepts plausible running and cycling segments', () {
      // 15 km/h run: 4.17 m/s
      expect(
        ActivityRecordingService.isPlausibleGpsSegment(
          segmentMeters: 4.17,
          dtSeconds: 1.0,
          isCyclingLike: false,
        ),
        isTrue,
      );
      // 45 km/h bike: 12.5 m/s
      expect(
        ActivityRecordingService.isPlausibleGpsSegment(
          segmentMeters: 12.5,
          dtSeconds: 1.0,
          isCyclingLike: true,
        ),
        isTrue,
      );
    });

    test('rejects GPS teleports, absurd speeds, and invalid inputs', () {
      // 800 m teleport in 2 s during run
      expect(
        ActivityRecordingService.isPlausibleGpsSegment(
          segmentMeters: 800.0,
          dtSeconds: 2.0,
          isCyclingLike: false,
        ),
        isFalse,
      );
      // 200 km/h cycling spike (55.56 m/s)
      expect(
        ActivityRecordingService.isPlausibleGpsSegment(
          segmentMeters: 55.56,
          dtSeconds: 1.0,
          isCyclingLike: true,
        ),
        isFalse,
      );
      // 60 km/h running spike (16.67 m/s > 48 km/h max)
      expect(
        ActivityRecordingService.isPlausibleGpsSegment(
          segmentMeters: 16.67,
          dtSeconds: 1.0,
          isCyclingLike: false,
        ),
        isFalse,
      );
      // Non-positive dtSeconds or negative distance
      expect(
        ActivityRecordingService.isPlausibleGpsSegment(
          segmentMeters: 10.0,
          dtSeconds: 0.0,
          isCyclingLike: false,
        ),
        isFalse,
      );
      expect(
        ActivityRecordingService.isPlausibleGpsSegment(
          segmentMeters: -5.0,
          dtSeconds: 1.0,
          isCyclingLike: false,
        ),
        isFalse,
      );
    });
  });
}
