import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:athletics_app/models/training_plan.dart';
import 'package:athletics_app/services/garmin/garmin_service.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';
import 'package:athletics_app/services/sync/wearable_workout_sync_service.dart';
import 'package:athletics_app/services/game_mode/unity_sync_manager.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const unitySecurityChannel = MethodChannel(
    'com.runcyra.unity_bridge_security',
  );
  const wearableSyncChannel = MethodChannel('runcyra/watch_connectivity');

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    SecureStorageService.instance.setMockInitialized();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(unitySecurityChannel, null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(wearableSyncChannel, null);
  });

  group('Batch 143 Unity HMAC provisioning & SafeMode handling (3773be10)', () {
    test(
      'provisionNativeBridgeKey sends activeBridgeKey over trusted native MethodChannel',
      () async {
        MethodCall? capturedCall;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(unitySecurityChannel, (call) async {
              capturedCall = call;
              return true;
            });

        final provisioned = await UnitySyncManager.instance
            .provisionNativeBridgeKey();
        expect(provisioned, isTrue);
        expect(capturedCall, isNotNull);
        expect(capturedCall!.method, 'setBridgeHmacKey');
        expect(
          capturedCall!.arguments,
          equals(<String, dynamic>{
            'key': UnitySyncManager.instance.activeBridgeKey,
          }),
        );
      },
    );

    test(
      'Unity C# bridge resolves RUNCYRA_UNITY_HMAC_KEY lazily without ConfigureBridgeHmacKey and native hosts expose write-once setenv',
      () {
        final bridgeCs = File(
          'unity/Assets/Scripts/Bridge/FlutterUnityBridge.cs',
        ).readAsStringSync();
        expect(bridgeCs, contains('ResolveBridgeHmacKey()'));
        expect(bridgeCs, contains('RUNCYRA_UNITY_HMAC_KEY'));
        expect(bridgeCs, isNot(contains('ConfigureBridgeHmacKey')));

        final appDelegate = File(
          'ios/Runner/AppDelegate.swift',
        ).readAsStringSync();
        expect(appDelegate, contains('com.runcyra.unity_bridge_security'));
        expect(
          appDelegate,
          contains('setenv("RUNCYRA_UNITY_HMAC_KEY", key, 0)'),
        );

        final mainActivity = File(
          'android/app/src/main/kotlin/com/athletics/athletics_app/MainActivity.kt',
        ).readAsStringSync();
        expect(mainActivity, contains('com.runcyra.unity_bridge_security'));
        expect(
          mainActivity,
          contains('Os.setenv("RUNCYRA_UNITY_HMAC_KEY", key, false)'),
        );

        final worldScreen = File(
          'lib/screens/unity_world_screen.dart',
        ).readAsStringSync();
        expect(worldScreen, contains("command.payload['verified']"));
        expect(worldScreen, contains("command.payload['safeMode']"));
        expect(worldScreen, contains('verified == false || safeMode == true'));
      },
    );
  });

  group('Batch 143 Watch workout sync honest reporting (73a04f0f)', () {
    final sampleWorkout = WearableStructuredWorkout(
      id: 'wkt_batch143',
      title: 'Tempos 3x1000m',
      description: 'Test session',
      sportType: TrainingType.intervals,
      scheduledDate: DateTime(2026, 12, 18),
      steps: const <StructuredWorkoutStep>[
        StructuredWorkoutStep(
          id: 'step_1',
          stepType: WorkoutStepType.interval,
          name: 'Interval',
          distanceMeters: 1000,
          targetType: TargetType.pace,
          targetLow: 250,
          targetHigh: 260,
        ),
      ],
    );

    test(
      'GarminService.uploadWorkout returns false when disconnected',
      () async {
        final ok = await GarminService.instance.uploadWorkout(sampleWorkout);
        expect(ok, isFalse);
      },
    );

    test(
      'WearableWorkoutSyncService reports false when native Apple Watch channel is absent, true when mocked, and false for Polar/COROS/Suunto',
      () async {
        final sync = WearableWorkoutSyncService.instance;

        expect(
          await sync.pushWorkoutToDevice(
            workout: sampleWorkout,
            deviceType: WearableDeviceType.appleWatch,
          ),
          isFalse,
        );

        for (final unsupported in const <WearableDeviceType>[
          WearableDeviceType.polarFlow,
          WearableDeviceType.corosApp,
          WearableDeviceType.suuntoCloud,
        ]) {
          expect(
            await sync.pushWorkoutToDevice(
              workout: sampleWorkout,
              deviceType: unsupported,
            ),
            isFalse,
          );
        }

        MethodCall? capturedWatchCall;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(wearableSyncChannel, (call) async {
              capturedWatchCall = call;
              return true;
            });

        expect(
          await sync.pushWorkoutToDevice(
            workout: sampleWorkout,
            deviceType: WearableDeviceType.appleWatch,
          ),
          isTrue,
        );
        expect(capturedWatchCall, isNotNull);
        expect(capturedWatchCall!.method, 'pushStructuredWorkout');
      },
    );
  });
}
