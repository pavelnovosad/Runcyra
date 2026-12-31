import 'dart:convert';

import 'package:athletics_app/services/crash_reporting_service.dart';
import 'package:athletics_app/services/network/connectivity_service.dart';
import 'package:athletics_app/services/notifications/local_notification_service.dart';
import 'package:athletics_app/services/offline/offline_mode_service.dart';
import 'package:athletics_app/services/privacy/privacy_consent_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ConnectivityService', () {
    tearDown(() {
      ConnectivityService.instance.dispose();
    });

    test('defaults to online and handles missing plugin safely', () async {
      final service = ConnectivityService.instance;
      expect(service.isOnline.value, isTrue);

      await service.initialize();
      expect(service.isInitialized, isTrue);

      final reachable = await service.checkNow();
      expect(reachable, isTrue);
    });
  });

  group('LocalNotificationService', () {
    setUp(() {
      LocalNotificationService.instance.resetForTesting();
    });

    test(
      'handles missing plugin safely on init, permissions, show, and cancel',
      () async {
        final service = LocalNotificationService.instance;
        await service.initialize();
        final granted = await service.requestPermissions();
        expect(granted, isA<bool>());

        await service.showReminder(
          id: 101,
          title: 'Trénink',
          body: 'Čas vyběhnout!',
          payload: 'training',
        );
        await service.cancel(101);
        await service.cancelAll();
      },
    );
  });

  group('CrashReportingService transport', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await OfflineModeService.instance.setOfflineMode(false);
      CrashReportingService.instance.resetForTesting();
      PrivacyConsentService.instance.testConsentOverrides = {
        DataCategory.analytics: true,
      };
    });

    tearDown(() {
      PrivacyConsentService.instance.clearTestConsentOverrides();
      OfflineModeService.instance.resetForTesting();
    });

    test(
      'configureHttpTransport leaves transport unset when endpoint is empty',
      () {
        CrashReportingService.instance.configureHttpTransport(endpointUrl: '');
        expect(CrashReportingService.instance.hasTransport, isFalse);
      },
    );

    test(
      'configureHttpTransport dispatches JSON POST payload to mock endpoint',
      () async {
        final capturedBodies = <Map<String, dynamic>>[];
        String? capturedApiKey;

        final mockClient = MockClient((request) async {
          capturedApiKey = request.headers['x-api-key'];
          capturedBodies.add(json.decode(request.body) as Map<String, dynamic>);
          return http.Response('{"ok":true}', 200);
        });

        CrashReportingService.instance.configureHttpTransport(
          endpointUrl: 'https://telemetry.runcyra.app/crashes',
          apiKey: 'test-key-123',
          client: mockClient,
        );
        expect(CrashReportingService.instance.hasTransport, isTrue);

        final entry = await CrashReportingService.instance.recordError(
          StateError('Test crash'),
          StackTrace.current,
          reason: 'unit_test',
        );

        expect(entry, isNotNull);
        expect(capturedApiKey, 'test-key-123');
        expect(capturedBodies, hasLength(1));
        expect(capturedBodies.first['reason'], 'unit_test');
        expect(capturedBodies.first['message'], contains('Test crash'));
      },
    );

    test(
      'setTransportForTesting captures error entries and keeps local queue on failure',
      () async {
        final delivered = <CrashReportEntry>[];
        CrashReportingService.instance.setTransportForTesting((entry) async {
          delivered.add(entry);
          return true;
        });

        final entry = await CrashReportingService.instance.recordError(
          Exception('Mock failure'),
          null,
          reason: 'mock_transport',
        );

        expect(entry, isNotNull);
        expect(delivered, hasLength(1));
        expect(delivered.first.id, entry!.id);
        expect(CrashReportingService.instance.reportCount, 1);
      },
    );
  });
}
