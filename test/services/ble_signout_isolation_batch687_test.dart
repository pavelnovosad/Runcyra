import 'dart:async';
import 'dart:io';

import 'package:athletics_app/services/sensors/ble_heart_rate_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'BleHeartRateService ignores trailing HR samples after clearCache and resetForSignOut',
    () async {
      const channel = MethodChannel('runcyra/ble_hr_test_687_trailing');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      var disconnectCalled = false;

      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'scanAndConnect') {
          return <String, Object>{'connected': true, 'deviceName': 'Polar H10'};
        }
        if (call.method == 'disconnect') {
          disconnectCalled = true;
          return true;
        }
        return null;
      });

      final service = BleHeartRateService.createForTesting(channel);
      expect(await service.scanAndConnect(), isTrue);
      expect(service.state.value.isConnected, isTrue);

      await service.resetForSignOut();
      expect(disconnectCalled, isTrue);
      expect(service.state.value.isConnected, isFalse);
      expect(service.state.value.deviceName, isNull);
      expect(service.state.value.heartRateBpm, isNull);

      // Trailing native sample after sign-out must be ignored.
      final codec = const StandardMethodCodec();
      await messenger.handlePlatformMessage(
        channel.name,
        codec.encodeMethodCall(
          const MethodCall('onHeartRateSample', <String, Object>{
            'bpm': 152,
            'rrMs': 390,
            'deviceName': 'Polar H10',
          }),
        ),
        (_) {},
      );

      expect(service.state.value.isConnected, isFalse);
      expect(service.state.value.heartRateBpm, isNull);
      expect(service.state.value.deviceName, isNull);

      messenger.setMockMethodCallHandler(channel, null);
    },
  );

  test(
    'BleHeartRateService discards in-flight scan result and survives throwing native disconnect',
    () async {
      const channel = MethodChannel('runcyra/ble_hr_test_687_inflight');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final completer = Completer<Map<String, Object>>();

      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'scanAndConnect') {
          return completer.future;
        }
        if (call.method == 'disconnect') {
          throw PlatformException(code: 'ERR', message: 'disconnect failed');
        }
        return null;
      });

      final service = BleHeartRateService.createForTesting(channel);
      final scanFuture = service.scanAndConnect();
      await service.resetForSignOut();

      completer.complete(<String, Object>{
        'connected': true,
        'deviceName': 'Garmin HRM',
      });
      expect(await scanFuture, isFalse);
      expect(service.state.value.isConnected, isFalse);
      expect(service.state.value.deviceName, isNull);
      expect(service.state.value.heartRateBpm, isNull);

      messenger.setMockMethodCallHandler(channel, null);
    },
  );

  test(
    'Native iOS/Android BLE bridges and AwsBackupService enforce disconnect hardening',
    () {
      final swift = File(
        'ios/Runner/RunCyraWatchBridge.swift',
      ).readAsStringSync();
      expect(swift, contains('peripheral.delegate = nil'));
      expect(
        swift,
        contains('guard\n      peripheral === connectedPeripheral'),
      );

      final kt = File(
        'android/app/src/main/kotlin/com/athletics/athletics_app/BleHeartRateManager.kt',
      ).readAsStringSync();
      expect(kt, contains('if (gatt != bluetoothGatt) return'));

      final backup = File(
        'lib/services/aws/aws_backup_service.dart',
      ).readAsStringSync();
      expect(
        backup,
        contains('BleHeartRateService.instance.resetForSignOut()'),
      );
      expect(
        backup,
        contains('MetricKitTelemetryService.instance.clearOutbox()'),
      );
      expect(
        backup,
        contains('MetabolicRampTestService.instance.resetForSignOut()'),
      );
    },
  );
}
