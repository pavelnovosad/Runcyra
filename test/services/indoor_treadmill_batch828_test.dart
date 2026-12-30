import 'package:flutter_test/flutter_test.dart';

import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/services/training/activity_recording_service.dart';
import 'package:athletics_app/services/training/live_interval_controller.dart';
import 'package:athletics_app/utils/calorie_calculator.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ActivityType.treadmill (Batch 828)', () {
    test('parses treadmill aliases and marks indoor + running-like', () {
      for (final raw in [
        'treadmill',
        'indoor_run',
        'indoor_running',
        'indoorrun',
        'indoorrunning',
        'indoor run',
      ]) {
        final t = ActivityTypeX.fromString(raw);
        expect(t, ActivityType.treadmill, reason: 'Failed for $raw');
        expect(t.isIndoor, isTrue);
        expect(t.isRunningLike, isTrue);
        expect(t.usesPace, isTrue);
        expect(t.storageKey, 'treadmill');
        expect(t.displayName, 'Treadmill');
      }
      expect(ActivityType.running.isIndoor, isFalse);
    });

    test('CalorieCalculator assigns running-equivalent MET for treadmill', () {
      final session = TrainingSession(
        id: 'tm_cal_1',
        dateTime: DateTime.utc(2026, 12, 30, 8),
        distance: 5.0,
        duration: const Duration(minutes: 30),
        heartRateZone: 3,
        paceZone: 3,
        perceivedExertion: 5,
        activityType: ActivityType.treadmill,
      );
      expect(
        CalorieCalculator.estimate(session, weightKg: 70),
        greaterThan(250),
      );
    });
  });

  group('ActivityRecordingService indoor calibration (Batch 828)', () {
    test(
      'calibrateIndoorSession scales distance, streams, pace, speed, and clears route',
      () {
        final distStream = List<double>.generate(600, (i) => (i / 599) * 2.0);
        final speedStream = List<double>.filled(600, 12.0);
        final paceStream = List<double>.filled(600, 300.0);
        final raw = TrainingSession(
          id: 'tm_raw_1',
          dateTime: DateTime.utc(2026, 12, 30, 8),
          distance: 2.0,
          duration: const Duration(seconds: 600),
          movingTime: const Duration(seconds: 600),
          heartRateZone: 3,
          paceZone: 3,
          perceivedExertion: 6,
          activityType: ActivityType.treadmill,
          distanceBySecond: distStream,
          speedBySecond: speedStream,
          paceBySecond: paceStream,
        );

        final calibrated = ActivityRecordingService.calibrateIndoorSession(
          raw,
          calibratedDistanceKm: 2.5,
          isImperial: false,
        );

        expect(calibrated.distance, closeTo(2.5, 1e-6));
        expect(calibrated.route, isNull);
        expect(calibrated.distanceBySecond!.last, closeTo(2.5, 1e-6));
        expect(calibrated.speedBySecond!.first, closeTo(15.0, 1e-6));
        expect(calibrated.paceBySecond!.first, closeTo(240.0, 1e-6));
        expect(calibrated.averagePace, closeTo(4.0, 1e-6));
        expect(calibrated.avgSpeed, closeTo(15.0, 1e-6));
        expect(calibrated.splitsData, isNotNull);
        expect(calibrated.splitsData!.splits, isNotEmpty);
      },
    );

    test(
      'LiveIntervalController indoor fallback advances distance-based rep without GPS delta',
      () {
        final controller = LiveIntervalController();
        const preset = IntervalWorkoutPreset(
          id: 'indoor_400s',
          name: '400m Repeats',
          subtitle: 'Test',
          warmupDuration: Duration.zero,
          cooldownDuration: Duration.zero,
          repetitions: 2,
          workDistanceMeters: 400,
          targetPaceLabel: '4:10 /km', // 250s/km -> 100s per 400m
          recoveryDuration: Duration(seconds: 60),
        );
        controller.selectPreset(preset);
        controller.start();

        var event = controller.updateProgress(
          totalDistanceKm: 0.0,
          movingElapsed: const Duration(seconds: 99),
          isPaused: false,
          isIndoor: true,
        );
        expect(event, isNull);
        expect(controller.phase, IntervalPhase.work);

        event = controller.updateProgress(
          totalDistanceKm: 0.0,
          movingElapsed: const Duration(seconds: 100),
          isPaused: false,
          isIndoor: true,
        );
        expect(event, isNotNull);
        expect(controller.phase, IntervalPhase.recovery);
      },
    );
  });
}
