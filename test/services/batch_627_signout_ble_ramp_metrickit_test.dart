import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:athletics_app/services/analytics/metabolic_ramp_test_service.dart';
import 'package:athletics_app/services/aws/aws_backup_service.dart';
import 'package:athletics_app/services/sensors/ble_heart_rate_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const bleChannel = MethodChannel('runcyra/ble_hr');
  const metricKitChannel = MethodChannel('runcyra/metrickit');

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(bleChannel, null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(metricKitChannel, null);
    BleHeartRateService.instance.clearCache();
    MetabolicRampTestService.instance.resetForSignOut();
  });

  test(
    'BleHeartRateService.disconnect clears telemetry even when native channel throws',
    () async {
      final failingChannel = MethodChannel('runcyra/ble_hr_fail_test');
      final service = BleHeartRateService.createForTesting(failingChannel);
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(failingChannel, (call) async {
            if (call.method == 'disconnect') {
              throw PlatformException(code: 'bt_error', message: 'busy');
            }
            return null;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(failingChannel, null),
      );

      service.simulateHeartRateForTesting(
        162,
        deviceName: 'Polar H10 Alice',
        rrIntervalMs: 370,
      );
      await service.disconnect();

      expect(service.state.value.isConnected, isFalse);
      expect(service.state.value.isScanning, isFalse);
      expect(service.state.value.deviceName, isNull);
      expect(service.state.value.heartRateBpm, isNull);
      expect(service.state.value.rrIntervalMs, isNull);
      expect(service.state.value.batteryPercent, isNull);
    },
  );

  test(
    'BleHeartRateService.clearCache drops stale in-flight scanAndConnect result',
    () async {
      final testChannel = MethodChannel('runcyra/ble_hr_race_test');
      final completer = Completer<Map<Object?, Object?>>();
      final service = BleHeartRateService.createForTesting(testChannel);
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(testChannel, (call) async {
            if (call.method == 'scanAndConnect') {
              return completer.future;
            }
            return null;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(testChannel, null),
      );

      final scanFuture = service.scanAndConnect();
      service.clearCache();
      completer.complete({'connected': true, 'deviceName': 'Alice HRM'});

      final connected = await scanFuture;
      expect(connected, isFalse);
      expect(service.state.value.isConnected, isFalse);
      expect(service.state.value.deviceName, isNull);
    },
  );

  test(
    'MetabolicRampTestService.resetForSignOut cancels ticker and clears stages and athlete profile',
    () async {
      final service = MetabolicRampTestService.instance;
      service.configure(
        heightCm: 192,
        ageYears: 41,
        weightKg: 88,
        gender: 'FEMALE',
        restingHr: 52,
        maxHr: 178,
        warmupSpeedKmh: 9.0,
        initialRampSpeedKmh: 10.5,
      );
      service.startTest();
      service.recordTelemetry(
        heartRateBpm: 158,
        rrIntervalsMs: [380, 390, 375],
      );
      final emitted = <RampTestTickState>[];
      final sub = service.tickStream.listen(emitted.add);
      addTearDown(sub.cancel);

      service.resetForSignOut();

      expect(service.status, RampTestStatus.idle);
      expect(service.isRunning, isFalse);
      expect(service.totalElapsedSeconds, 0);
      expect(service.currentStageIndex, 0);
      expect(service.currentTargetSpeedKmh, 7.5);
      expect(service.completedStages, isEmpty);
      expect(service.certificate, isNull);
      await Future<void>.delayed(Duration.zero);
      expect(emitted.last.status, RampTestStatus.idle);
      expect(emitted.last.instantaneousHrBpm, 110.0);
    },
  );

  test(
    'AwsBackupService.clearLocalData disconnects BLE, resets ramp test, and clears MetricKit outbox',
    () async {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
      final invokedMethods = <String>[];

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(bleChannel, (call) async {
            invokedMethods.add('ble:${call.method}');
            return null;
          });
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(metricKitChannel, (call) async {
            invokedMethods.add('metrickit:${call.method}');
            return true;
          });

      BleHeartRateService.instance.simulateHeartRateForTesting(
        155,
        deviceName: 'Garmin HRM-Pro Alice',
      );
      MetabolicRampTestService.instance.configure(
        heightCm: 190,
        ageYears: 39,
        weightKg: 84,
      );
      MetabolicRampTestService.instance.startTest();
      MetabolicRampTestService.instance.recordTelemetry(heartRateBpm: 160);

      await AwsBackupService.instance.clearLocalData();

      expect(invokedMethods, contains('ble:disconnect'));
      expect(invokedMethods, contains('metrickit:clearOutbox'));
      expect(BleHeartRateService.instance.state.value.isConnected, isFalse);
      expect(BleHeartRateService.instance.state.value.deviceName, isNull);
      expect(BleHeartRateService.instance.state.value.heartRateBpm, isNull);
      expect(MetabolicRampTestService.instance.status, RampTestStatus.idle);
      expect(MetabolicRampTestService.instance.isRunning, isFalse);
      expect(MetabolicRampTestService.instance.completedStages, isEmpty);
      expect(MetabolicRampTestService.instance.currentTargetSpeedKmh, 7.5);
    },
  );
}
