import 'package:flutter_test/flutter_test.dart';
import 'package:athletics_app/services/analytics/metabolic_ramp_test_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('MetabolicRampTestService (15-min Controlled Ramp Protocol)', () {
    late MetabolicRampTestService service;

    setUp(() {
      service = MetabolicRampTestService.instance;
    });

    tearDown(() {
      if (service.isRunning) {
        service.cancelTest();
      }
    });

    test('1. initializes and configures athlete test parameters', () {
      service.configure(
        heightCm: 182,
        ageYears: 27,
        weightKg: 73,
        gender: 'MALE',
        restingHr: 44,
        maxHr: 194,
        warmupSpeedKmh: 7.5,
        initialRampSpeedKmh: 8.5,
        speedStepKmh: 0.5,
        stageDurationSeconds: 90,
      );

      expect(service.status, RampTestStatus.idle);
      expect(service.totalElapsedSeconds, 0);
      expect(service.completedStages.isEmpty, true);
      expect(service.certificate, isNull);
    });

    test(
      '2. starts warmup and transitions through telemetry recordings',
      () async {
        service.configure(
          heightCm: 180,
          ageYears: 28,
          weightKg: 70,
          warmupSpeedKmh: 7.5,
          initialRampSpeedKmh: 8.5,
          speedStepKmh: 0.5,
          stageDurationSeconds: 2, // Fast test duration
        );

        service.startTest();
        expect(service.isRunning, true);
        expect(service.status, RampTestStatus.warmup);
        expect(service.currentTargetSpeedKmh, 7.5);
        expect(service.currentTargetPace, '8:00 /km');

        // Record simulated telemetry
        service.recordTelemetry(
          heartRateBpm: 125.0,
          rrIntervalsMs: [900, 920, 880, 870, 910],
        );

        // Finish test manually
        service.finishTest();

        expect(service.status, RampTestStatus.completed);
        expect(service.completedStages.isNotEmpty, true);
      },
    );
  });
}
