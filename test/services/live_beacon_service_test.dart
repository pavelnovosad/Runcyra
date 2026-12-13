import 'dart:convert';

import 'package:athletics_app/services/api/api_client.dart';
import 'package:athletics_app/services/live/live_beacon_service.dart';
import 'package:athletics_app/services/offline/offline_mode_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await OfflineModeService.instance.setOfflineMode(false);
    ApiClient.setGlobalAuthToken(null);
  });

  tearDown(() async {
    ApiClient.setGlobalAuthToken(null);
    await OfflineModeService.instance.setOfflineMode(false);
  });

  group('LiveBeaconService authentication', () {
    test(
      'attaches Bearer token from ApiClient.setGlobalAuthToken on POST /api/social/beacon and clears on reset',
      () async {
        final capturedAuthHeaders = <String?>[];
        final mockHttp = MockClient((http.Request request) async {
          if (request.url.path == '/api/social/beacon' &&
              request.method == 'POST') {
            capturedAuthHeaders.add(request.headers['Authorization']);
            return http.Response(jsonEncode({'ok': true}), 200);
          }
          return http.Response(jsonEncode({'cheers': []}), 200);
        });

        ApiClient.setGlobalAuthToken('test-beacon-jwt');
        final authedService = LiveBeaconService.forTesting(
          apiClient: ApiClient(client: mockHttp),
        );

        authedService.startBeacon(
          athleteName: 'Pavel',
          activityType: 'running',
        );
        await Future<void>.delayed(const Duration(milliseconds: 30));

        expect(capturedAuthHeaders, isNotEmpty);
        expect(capturedAuthHeaders.first, equals('Bearer test-beacon-jwt'));
        expect(
          authedService.syncState.value,
          equals(LiveBeaconSyncState.synced),
        );

        authedService.stopBeacon();
        await Future<void>.delayed(const Duration(milliseconds: 20));

        // After clearing global auth token, new ApiClient omits Authorization
        ApiClient.setGlobalAuthToken(null);
        final unauthedHeaders = <String?>[];
        final unauthedMock = MockClient((http.Request request) async {
          if (request.url.path == '/api/social/beacon' &&
              request.method == 'POST') {
            unauthedHeaders.add(request.headers['Authorization']);
            return http.Response(jsonEncode({'ok': true}), 200);
          }
          return http.Response(jsonEncode({'cheers': []}), 200);
        });

        final unauthedService = LiveBeaconService.forTesting(
          apiClient: ApiClient(client: unauthedMock),
        );
        unauthedService.startBeacon(
          athleteName: 'Pavel',
          activityType: 'running',
        );
        await Future<void>.delayed(const Duration(milliseconds: 30));

        expect(unauthedHeaders, isNotEmpty);
        expect(unauthedHeaders.first, isNull);
        unauthedService.stopBeacon();
      },
    );

    test(
      'shareBeaconLink refuses to share when backend publish fails (401/error) or offline (a1393869)',
      () async {
        final failMock = MockClient((http.Request request) async {
          if (request.url.path == '/api/social/beacon' &&
              request.method == 'POST') {
            return http.Response(jsonEncode({'error': 'Unauthorized'}), 401);
          }
          return http.Response(jsonEncode({'cheers': []}), 200);
        });

        final failingService = LiveBeaconService.forTesting(
          apiClient: ApiClient(client: failMock),
        );
        failingService.startBeacon(
          athleteName: 'Pavel',
          activityType: 'running',
        );

        final shared = await failingService.shareBeaconLink();
        expect(shared, isFalse);
        expect(
          failingService.syncState.value,
          equals(LiveBeaconSyncState.error),
        );
        expect(failingService.lastSyncError.value, isNotNull);
        failingService.stopBeacon();
      },
    );
  });
}
