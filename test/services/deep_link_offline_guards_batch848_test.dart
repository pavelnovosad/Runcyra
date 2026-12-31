import 'dart:io';

import 'package:athletics_app/services/garmin/garmin_auth_service.dart';
import 'package:athletics_app/services/garmin/garmin_service.dart';
import 'package:athletics_app/services/native/metrickit_telemetry_service.dart';
import 'package:athletics_app/services/offline/offline_mode_service.dart';
import 'package:athletics_app/services/strava/strava_auth_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await OfflineModeService.instance.setOfflineMode(true);
  });

  tearDown(() {
    OfflineModeService.instance.resetForTesting();
  });

  test(
    'main.dart fails closed on external deep links before OAuth and quick_start',
    () {
      final mainSrc = File('lib/main.dart').readAsStringSync();
      final handlerStart = mainSrc.indexOf(
        'Future<void> _handleIncomingAppUri',
      );
      expect(handlerStart, greaterThan(-1));
      final handlerSlice = mainSrc.substring(handlerStart, handlerStart + 1800);
      final shieldGuardIndex = handlerSlice.indexOf(
        'if (_isDeviceCompromised || _isPrivacyShieldActive)',
      );
      final oauthIndex = handlerSlice.indexOf('if (isHttpsOAuthCallback)');
      expect(shieldGuardIndex, greaterThan(-1));
      expect(oauthIndex, greaterThan(shieldGuardIndex));
      expect(
        mainSrc,
        contains(
          'void pushRecording() {\n        if (_isDeviceCompromised || _isPrivacyShieldActive) return;',
        ),
      );
      expect(
        mainSrc,
        contains(
          'if (!OfflineModeService.instance.isOfflineMode) {\n        unawaited(\n          MetricKitTelemetryService.instance',
        ),
      );
    },
  );

  test(
    'SettingsScreen uses GuardedOAuthLinkBus instead of duplicate AppLinks stream',
    () {
      final src = File(
        'lib/screens/profile/settings_screen.dart',
      ).readAsStringSync();
      expect(src, isNot(contains('_appLinks.uriLinkStream')));
      expect(src, contains('GuardedOAuthLinkBus.instance.stream.listen'));
      expect(
        'if (OfflineModeService.instance.isOfflineMode) return;'
            .allMatches(src)
            .length,
        greaterThanOrEqualTo(4),
      );
    },
  );

  test(
    'MetricKitTelemetryService does not forward or advance watermark while offline',
    () async {
      const channel = MethodChannel('runcyra/metrickit_offline_test');
      var channelCalls = 0;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            channelCalls++;
            return <String, Object?>{
              'isSupported': true,
              'metricReportCount': 1,
              'diagnosticReportCount': 1,
              'crashDiagnosticCount': 1,
              'hangDiagnosticCount': 0,
              'cpuExceptionCount': 0,
              'diskWriteExceptionCount': 0,
              'lastReceivedAt': '2026-06-01T10:00:00.000Z',
            };
          });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null);
      });

      final service = MetricKitTelemetryService.createForTesting(channel);
      final prefs = await SharedPreferences.getInstance();
      final result = await service.forwardDiagnosticsToCrashReporting(
        prefs: prefs,
        hasAnalyticsConsent: () async => true,
      );
      expect(result, isFalse);
      expect(channelCalls, 0);
      expect(
        prefs.getString(MetricKitTelemetryService.lastReportedWatermarkKey),
        isNull,
      );
    },
  );

  test(
    'StravaAuthService, GarminAuthService, and GarminService fail closed while offline',
    () async {
      expect(
        await StravaAuthService.instance.exchangeCodeDirect('test_code'),
        isFalse,
      );
      expect(
        await GarminAuthService.instance.handleDeepLink(
          Uri.parse(
            'https://runcyra.com/auth/garmin/callback?code=abc&state=xyz',
          ),
        ),
        isFalse,
      );
      expect(
        await GarminAuthService.instance.exchangeCodeDirect('test_code'),
        isFalse,
      );
      expect(await GarminService.instance.triggerSync(), 0);
    },
  );
}
