import 'package:athletics_app/services/privacy/tracking_transparency_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('runcyra/privacy');

  setUp(() {
    TrackingTransparencyService.instance.resetForTesting();
    SharedPreferences.setMockInitialValues({});
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    debugDefaultTargetPlatformOverride = null;
    TrackingTransparencyService.instance.resetForTesting();
  });

  test(
    'skips ATT prompt while onboarding is incomplete and does not cache',
    () async {
      int calls = 0;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            calls++;
            return 3;
          });

      SharedPreferences.setMockInitialValues({
        'has_completed_apple_onboarding': false,
      });

      final first = await TrackingTransparencyService.instance
          .requestAuthorizationIfNeeded();
      expect(first, TrackingAuthorizationStatus.notDetermined);
      expect(calls, 0);

      // Once onboarding completes, subsequent call actually invokes native ATT.
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('has_completed_apple_onboarding', true);

      final second = await TrackingTransparencyService.instance
          .requestAuthorizationIfNeeded();
      expect(second, TrackingAuthorizationStatus.authorized);
      expect(calls, 1);
    },
  );

  test(
    'maps raw ATT status codes 0..3 and deduplicates concurrent/repeat calls',
    () async {
      final codes = <int, TrackingAuthorizationStatus>{
        0: TrackingAuthorizationStatus.notDetermined,
        1: TrackingAuthorizationStatus.restricted,
        2: TrackingAuthorizationStatus.denied,
        3: TrackingAuthorizationStatus.authorized,
      };

      for (final entry in codes.entries) {
        TrackingTransparencyService.instance.resetForTesting();
        SharedPreferences.setMockInitialValues({
          'has_completed_apple_onboarding': true,
        });

        int calls = 0;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, (call) async {
              if (call.method == 'requestTrackingAuthorization') {
                calls++;
                await Future<void>.delayed(const Duration(milliseconds: 10));
                return entry.key;
              }
              return entry.key;
            });

        final results = await Future.wait([
          TrackingTransparencyService.instance.requestAuthorizationIfNeeded(),
          TrackingTransparencyService.instance.requestAuthorizationIfNeeded(),
        ]);

        expect(results[0], entry.value);
        expect(results[1], entry.value);
        expect(calls, 1);

        final cached = await TrackingTransparencyService.instance
            .requestAuthorizationIfNeeded();
        expect(cached, entry.value);
        expect(calls, 1);

        final status = await TrackingTransparencyService.instance.getStatus();
        expect(status, entry.value);
      }
    },
  );

  test(
    'returns notApplicable gracefully when channel is unavailable or non-iOS',
    () async {
      SharedPreferences.setMockInitialValues({
        'has_completed_apple_onboarding': true,
      });

      // No handler installed -> MissingPluginException caught cleanly
      final missing = await TrackingTransparencyService.instance
          .requestAuthorizationIfNeeded();
      expect(missing, TrackingAuthorizationStatus.notApplicable);

      final missingStatus = await TrackingTransparencyService.instance
          .getStatus();
      expect(missingStatus, TrackingAuthorizationStatus.notApplicable);

      // Non-iOS platform exits immediately
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      final nonIos = await TrackingTransparencyService.instance
          .requestAuthorizationIfNeeded();
      expect(nonIos, TrackingAuthorizationStatus.notApplicable);
    },
  );
}
