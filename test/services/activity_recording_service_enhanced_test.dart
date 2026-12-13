import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart' hide ActivityType;
import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/services/training/activity_recording_service.dart';

void main() {
  group('ActivityRecordingService Enhanced Telemetry & Pacing Tests', () {
    late ActivityRecordingService service;

    setUp(() {
      service = ActivityRecordingService();
    });

    tearDown(() async {
      await service.discard();
    });

    test(
      'initial state has default zeroed biometrics and null ghost runner',
      () {
        expect(service.currentPowerWatts, equals(0));
        expect(service.maxPowerWatts, isNull);
        expect(service.averagePowerWatts, isNull);
        expect(service.currentCadence, equals(0));
        expect(service.averageCadence, isNull);
        expect(service.splits, isEmpty);
        expect(service.latestSplit, isNull);
        expect(service.hasGhostRunner, isFalse);
        expect(service.ghostTargetPaceSecondsPerKm, isNull);
        expect(service.targetZone, isNull);
        expect(service.isInTargetZone, isNull);
      },
    );

    test('calculates running power and cadence accurately on flat motion', () {
      service.startForTesting(ActivityType.running);
      service.setRunnerWeightKg(70.0);

      final t0 = DateTime(2026, 10, 7, 10, 0, 0);
      final t1 = DateTime(2026, 10, 7, 10, 0, 10);

      // Point 1: Prague origin
      service.handlePositionForTesting(
        Position(
          longitude: 14.4378,
          latitude: 50.0755,
          timestamp: t0,
          accuracy: 5.0,
          altitude: 200.0,
          altitudeAccuracy: 1.0,
          heading: 0.0,
          headingAccuracy: 1.0,
          speed: 3.333, // ~12.0 km/h (flat)
          speedAccuracy: 0.5,
        ),
      );

      // Point 2: 33.3 meters away in 10 seconds (~12.0 km/h)
      service.handlePositionForTesting(
        Position(
          longitude: 14.4382,
          latitude: 50.0757,
          timestamp: t1,
          accuracy: 5.0,
          altitude: 200.0,
          altitudeAccuracy: 1.0,
          heading: 0.0,
          headingAccuracy: 1.0,
          speed: 3.333,
          speedAccuracy: 0.5,
        ),
      );

      // Power: Flat running power ≈ 1.04 * mass * v ≈ 1.04 * 70 * 3.333 ≈ 242 W
      expect(service.currentPowerWatts, inInclusiveRange(230, 255));
      expect(service.maxPowerWatts, inInclusiveRange(230, 255));

      // Cadence: ~152 + (12 - 8) * 3.2 ≈ 165 spm
      expect(service.currentCadence, inInclusiveRange(160, 170));
    });

    test('grade resistance increases power output on steep uphill', () {
      service.startForTesting(ActivityType.running);
      service.setRunnerWeightKg(70.0);

      final t0 = DateTime(2026, 10, 7, 10, 0, 0);
      final t1 = DateTime(2026, 10, 7, 10, 0, 10);

      // Start position
      service.handlePositionForTesting(
        Position(
          longitude: 14.4378,
          latitude: 50.0755,
          timestamp: t0,
          accuracy: 5.0,
          altitude: 200.0,
          altitudeAccuracy: 1.0,
          heading: 0.0,
          headingAccuracy: 1.0,
          speed: 2.77, // 10.0 km/h
          speedAccuracy: 0.5,
        ),
      );

      // Climb 5 meters vertically over ~27.7 meters horizontal (approx 18% slope)
      service.handlePositionForTesting(
        Position(
          longitude: 14.43815,
          latitude: 50.07568,
          timestamp: t1,
          accuracy: 5.0,
          altitude: 205.0,
          altitudeAccuracy: 1.0,
          heading: 0.0,
          headingAccuracy: 1.0,
          speed: 2.77,
          speedAccuracy: 0.5,
        ),
      );

      // Power on hill should exceed flat power (202W flat + climbing gravitational component)
      expect(service.currentPowerWatts, greaterThan(280));
    });

    test(
      'ghost runner virtual pacer computes delta meters and time feedback',
      () {
        // Set Ghost Runner to 5:00 / km (300 seconds per km)
        service.setGhostTargetPace(300.0);
        expect(service.hasGhostRunner, isTrue);
        expect(service.ghostTargetPaceSecondsPerKm, equals(300.0));

        // Test Case A: User runs 1 km faster than target pace
        // If moving time = 270s (4:30 pace) for 1.0 km:
        // Delta seconds = (1.0 * 300) - 270 = +30s ahead
        // Ghost expected distance = (270 / 300) * 1000 = 900m -> Ahead by +100m
        service.startForTesting(
          ActivityType.running,
          customStart: DateTime.now().subtract(const Duration(seconds: 270)),
        );

        // Point 1
        service.handlePositionForTesting(
          Position(
            longitude: 14.4378,
            latitude: 50.0755,
            timestamp: DateTime.now().subtract(const Duration(seconds: 270)),
            accuracy: 5.0,
            altitude: 200.0,
            altitudeAccuracy: 1.0,
            heading: 0.0,
            headingAccuracy: 1.0,
            speed: 3.7,
            speedAccuracy: 0.5,
          ),
        );

        // Point 2: Exactly 1.0 km away
        // In Prague: 1 deg lat ~ 111.3 km -> 1 km ~ 0.00898 deg lat
        service.handlePositionForTesting(
          Position(
            longitude: 14.4378,
            latitude: 50.0755 + 0.0090, // ~1000m
            timestamp: DateTime.now(),
            accuracy: 5.0,
            altitude: 200.0,
            altitudeAccuracy: 1.0,
            heading: 0.0,
            headingAccuracy: 1.0,
            speed: 3.7,
            speedAccuracy: 0.5,
          ),
        );

        expect(service.ghostDeltaSeconds, greaterThan(0));
        expect(service.ghostDeltaMeters, greaterThan(0));
        expect(service.ghostPacingFeedback, contains('ahead'));

        // Test Case B: Clearing Ghost Runner
        service.setGhostTargetPace(null);
        expect(service.hasGhostRunner, isFalse);
        expect(service.ghostPacingFeedback, isEmpty);
      },
    );

    test(
      'automatically derives 1.0 km lap split when crossing distance threshold',
      () {
        service.startForTesting(ActivityType.running);

        final t0 = DateTime(2026, 10, 7, 10, 0, 0);
        final t1 = DateTime(2026, 10, 7, 10, 4, 30); // 4m 30s later (270s)

        // Start position
        service.handlePositionForTesting(
          Position(
            longitude: 14.4378,
            latitude: 50.0755,
            timestamp: t0,
            accuracy: 5.0,
            altitude: 200.0,
            altitudeAccuracy: 1.0,
            heading: 0.0,
            headingAccuracy: 1.0,
            speed: 3.7,
            speedAccuracy: 0.5,
          ),
        );

        // Cross 1.0 km mark (~1005 meters)
        service.handlePositionForTesting(
          Position(
            longitude: 14.4378,
            latitude: 50.0755 + 0.0091,
            timestamp: t1,
            accuracy: 5.0,
            altitude: 212.0,
            altitudeAccuracy: 1.0,
            heading: 0.0,
            headingAccuracy: 1.0,
            speed: 3.7,
            speedAccuracy: 0.5,
          ),
        );

        // Verify that split was automatically recorded
        expect(service.splits.length, equals(1));
        final split1 = service.splits.first;
        expect(split1.number, equals(1));
        expect(split1.distance, equals(1.0));
        expect(split1.elevationChange, closeTo(12.0, 1.0));
        expect(split1.label, equals('1 km'));
        expect(service.latestSplit, equals(split1));
      },
    );

    test('target pacing zone setter and adherence verification', () {
      service.setTargetZone(2);
      expect(service.targetZone, equals(2));
      // With 0 speed, zone is 1, so isInTargetZone is false
      expect(service.isInTargetZone, isFalse);

      service.setTargetZone(null);
      expect(service.targetZone, isNull);
      expect(service.isInTargetZone, isNull);
    });

    test(
      'finish packages splitsData and power series into TrainingSession',
      () async {
        service.startForTesting(ActivityType.running);

        final t0 = DateTime(2026, 10, 7, 10, 0, 0);
        final t1 = DateTime(2026, 10, 7, 10, 5, 0);

        service.handlePositionForTesting(
          Position(
            longitude: 14.4378,
            latitude: 50.0755,
            timestamp: t0,
            accuracy: 5.0,
            altitude: 200.0,
            altitudeAccuracy: 1.0,
            heading: 0.0,
            headingAccuracy: 1.0,
            speed: 3.5,
            speedAccuracy: 0.5,
          ),
        );

        // Cross 1.0 km mark
        service.handlePositionForTesting(
          Position(
            longitude: 14.4378,
            latitude: 50.0755 + 0.0092,
            timestamp: t1,
            accuracy: 5.0,
            altitude: 205.0,
            altitudeAccuracy: 1.0,
            heading: 0.0,
            headingAccuracy: 1.0,
            speed: 3.5,
            speedAccuracy: 0.5,
          ),
        );

        service.appendStreamSampleForTesting();

        final session = await service.finish();
        expect(session, isNotNull);
        expect(session!.splitsData, isNotNull);
        expect(session.splitsData!.splits, isNotEmpty);
        expect(session.powerBySecond, isNotNull);
        expect(session.avgPower, isNotNull);
      },
    );
  });
}
