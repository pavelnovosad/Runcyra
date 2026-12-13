import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:athletics_app/services/live/live_activity_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('LiveActivityService Unit Tests', () {
    late List<MethodCall> methodCalls;
    late MethodChannel testChannel;
    late LiveActivityService service;

    setUp(() {
      methodCalls = [];
      testChannel = const MethodChannel('runcyra/live_activity');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(testChannel, (call) async {
            methodCalls.add(call);
            switch (call.method) {
              case 'isSupported':
                return true;
              case 'startRunningActivity':
                return {'success': true, 'activityId': 'act_test_run_123'};
              case 'updateRunningActivity':
                return true;
              case 'stopRunningActivity':
                return true;
              default:
                return null;
            }
          });

      service = LiveActivityService.createForTesting(testChannel);
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(testChannel, null);
    });

    test('calculateHeartRateZone returns proper zones 1 to 5', () {
      expect(LiveActivityService.calculateHeartRateZone(0, maxHr: 190), 1);
      // < 60% of 190 (114) -> Z1
      expect(LiveActivityService.calculateHeartRateZone(110, maxHr: 190), 1);
      // 60-70% of 190 (114 - 133) -> Z2
      expect(LiveActivityService.calculateHeartRateZone(125, maxHr: 190), 2);
      // 70-80% of 190 (133 - 152) -> Z3
      expect(LiveActivityService.calculateHeartRateZone(145, maxHr: 190), 3);
      // 80-90% of 190 (152 - 171) -> Z4
      expect(LiveActivityService.calculateHeartRateZone(165, maxHr: 190), 4);
      // >= 90% of 190 (> 171) -> Z5
      expect(LiveActivityService.calculateHeartRateZone(180, maxHr: 190), 5);
      expect(LiveActivityService.calculateHeartRateZone(195, maxHr: 190), 5);
    });

    test(
      'startRunningActivity records state and invokes method on iOS mock',
      () async {
        final start = DateTime(2026, 10, 31, 10, 0, 0);
        final ok = await service.startRunningActivity(
          activityType: 'Běh',
          distanceKm: 0.0,
          pace: '--:--',
          heartRateZone: 2,
          heartRate: 130,
          startTime: start,
          targetPaceSeconds: 300,
          athleteName: 'Pavel',
        );

        expect(ok, isTrue);
        expect(service.isActive, isTrue);
        expect(service.activityStartTime, equals(start));
        expect(service.lastHeartRateZone, equals(2));
        expect(service.lastHeartRate, equals(130));
      },
    );

    test('updateRunningActivity updates metrics and state', () async {
      final start = DateTime(2026, 10, 31, 10, 0, 0);
      await service.startRunningActivity(
        activityType: 'Běh',
        distanceKm: 0.0,
        pace: '--:--',
        heartRateZone: 2,
        heartRate: 130,
        startTime: start,
      );

      final ok = await service.updateRunningActivity(
        distanceKm: 5.42,
        pace: '4:28',
        heartRateZone: 3,
        heartRate: 154,
        formattedDuration: '24:15',
        isPaused: false,
      );

      expect(ok, isTrue);
      expect(service.lastDistanceKm, equals(5.42));
      expect(service.lastPace, equals('4:28'));
      expect(service.lastHeartRateZone, equals(3));
      expect(service.lastHeartRate, equals(154));
      expect(service.isPaused, isFalse);
    });

    test('stopRunningActivity ends active activity and resets state', () async {
      final start = DateTime(2026, 10, 31, 10, 0, 0);
      await service.startRunningActivity(
        activityType: 'Běh',
        distanceKm: 0.0,
        pace: '--:--',
        heartRateZone: 2,
        heartRate: 130,
        startTime: start,
      );
      expect(service.isActive, isTrue);

      final stopped = await service.stopRunningActivity(
        dismissalPolicy: 'default',
        finalDistanceKm: 10.0,
        finalDuration: '45:00',
        finalAveragePace: '4:30',
      );

      expect(stopped, isTrue);
      expect(service.isActive, isFalse);
    });
  });
}
