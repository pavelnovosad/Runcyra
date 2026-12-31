import 'package:athletics_app/services/api/api_client.dart';
import 'package:athletics_app/services/crash_reporting_service.dart';
import 'package:athletics_app/services/offline/offline_mode_service.dart';
import 'package:athletics_app/services/privacy/privacy_consent_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await OfflineModeService.instance.setOfflineMode(false);
    await CrashReportingService.instance.clearReports();
    CrashReportingService.instance.throttleWindow = Duration.zero;
    CrashReportingService.instance.resolvedApiBaseUrlOverride =
        'https://api.runcyra.com';
    ApiClient.setGlobalAuthToken(
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.test.sig',
    );
    PrivacyConsentService.instance.testConsentOverrides = {
      DataCategory.analytics: true,
    };
  });

  tearDown(() {
    PrivacyConsentService.instance.clearTestConsentOverrides();
    CrashReportingService.instance.resolvedApiBaseUrlOverride = null;
    CrashReportingService.instance.configureHttpTransport(endpointUrl: '');
    ApiClient.setGlobalAuthToken(null);
    OfflineModeService.instance.resetForTesting();
  });

  test('rejects insecure non-local http endpoint', () {
    CrashReportingService.instance.configureHttpTransport(
      endpointUrl: 'http://crash.evil.example/ingest',
    );
    expect(CrashReportingService.instance.hasTransport, isFalse);
  });

  test('omits user JWT on off-origin HTTPS crash endpoint', () async {
    final captured = <http.Request>[];
    CrashReportingService.instance.configureHttpTransport(
      endpointUrl: 'https://crash.thirdparty.example/ingest',
      client: MockClient((request) async {
        captured.add(request);
        return http.Response('{"ok":true}', 202);
      }),
    );

    expect(CrashReportingService.instance.hasTransport, isTrue);
    await CrashReportingService.instance.recordError(
      StateError('off-origin test'),
      StackTrace.current,
      reason: 'off_origin_check',
    );

    expect(captured, isNotEmpty);
    expect(captured.first.headers.containsKey('Authorization'), isFalse);
  });

  test('attaches Bearer JWT only for same-origin API crash proxy', () async {
    final captured = <http.Request>[];
    CrashReportingService.instance.configureHttpTransport(
      endpointUrl: 'https://api.runcyra.com/api/v1/crash-reports',
      client: MockClient((request) async {
        captured.add(request);
        return http.Response('{"accepted":true}', 202);
      }),
    );

    await CrashReportingService.instance.recordError(
      StateError('same-origin test'),
      StackTrace.current,
      reason: 'same_origin_check',
    );

    expect(captured, isNotEmpty);
    expect(
      captured.first.headers['Authorization'],
      'Bearer eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.test.sig',
    );
  });

  test(
    'blocks HTTP dispatch while Offline Mode is active and resumes when online',
    () async {
      final captured = <http.Request>[];
      CrashReportingService.instance.configureHttpTransport(
        endpointUrl: 'https://api.runcyra.com/api/v1/crash-reports',
        client: MockClient((request) async {
          captured.add(request);
          return http.Response('{"accepted":true}', 202);
        }),
      );

      await OfflineModeService.instance.setOfflineMode(true);
      final offlineEntry = await CrashReportingService.instance.recordError(
        StateError('offline error'),
        StackTrace.current,
        reason: 'offline_check',
      );
      expect(offlineEntry, isNotNull);
      expect(captured, isEmpty);

      await OfflineModeService.instance.setOfflineMode(false);
      final onlineEntry = await CrashReportingService.instance.recordError(
        StateError('online error'),
        StackTrace.current,
        reason: 'online_check',
      );
      expect(onlineEntry, isNotNull);
      expect(captured, hasLength(1));
    },
  );
}
