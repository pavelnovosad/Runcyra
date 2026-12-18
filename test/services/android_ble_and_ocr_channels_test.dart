import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Batch 145 Android native BLE HR & OCR channels (283f2d75)', () {
    test(
      'AndroidManifest declares BLE runtime permissions and optional bluetooth_le feature',
      () {
        final manifest = File(
          'android/app/src/main/AndroidManifest.xml',
        ).readAsStringSync();
        expect(manifest, contains('android.permission.BLUETOOTH_SCAN'));
        expect(manifest, contains('android.permission.BLUETOOTH_CONNECT'));
        expect(manifest, contains('android.hardware.bluetooth_le'));
      },
    );

    test('build.gradle.kts bundles com.google.mlkit:text-recognition', () {
      final gradle = File('android/app/build.gradle.kts').readAsStringSync();
      expect(gradle, contains('com.google.mlkit:text-recognition'));
    });

    test(
      'MainActivity registers runcyra/ble_hr and runcyra/ocr and cleans up in onDestroy',
      () {
        final mainActivity = File(
          'android/app/src/main/kotlin/com/athletics/athletics_app/MainActivity.kt',
        ).readAsStringSync();
        expect(mainActivity, contains('runcyra/ble_hr'));
        expect(mainActivity, contains('runcyra/ocr'));
        expect(mainActivity, contains('BleHeartRateManager'));
        expect(mainActivity, contains('OnDeviceOcrHandler'));
        expect(mainActivity, contains('override fun onDestroy()'));
      },
    );

    test(
      'BleHeartRateManager and OnDeviceOcrHandler implement expected contracts',
      () {
        final bleManager = File(
          'android/app/src/main/kotlin/com/athletics/athletics_app/BleHeartRateManager.kt',
        ).readAsStringSync();
        expect(bleManager, contains('0000180d-0000-1000-8000-00805f9b34fb'));
        expect(bleManager, contains('00002a37-0000-1000-8000-00805f9b34fb'));
        expect(bleManager, contains('fun scanAndConnect('));
        expect(bleManager, contains('fun disconnect()'));
        expect(bleManager, contains('onHeartRateSample'));

        final ocrHandler = File(
          'android/app/src/main/kotlin/com/athletics/athletics_app/OnDeviceOcrHandler.kt',
        ).readAsStringSync();
        expect(ocrHandler, contains('fun recognizeText('));
        expect(ocrHandler, contains('TextRecognition.getClient'));

        final ocrDart = File(
          'lib/services/training/ocr/on_device_ocr_service.dart',
        ).readAsStringSync();
        expect(ocrDart, isNot(contains('dostupné na iOS')));
      },
    );
  });
}
