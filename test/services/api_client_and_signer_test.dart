import 'dart:convert';
import 'dart:io';

import 'package:athletics_app/services/api/api_client.dart';
import 'package:athletics_app/services/api/api_config.dart';
import 'package:athletics_app/services/aws/aws_request_signer.dart';
import 'package:athletics_app/services/offline/offline_mode_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    OfflineModeService.instance.resetForTesting();
    await OfflineModeService.instance.init();
    await OfflineModeService.instance.setOfflineMode(false);
    ApiClient.setGlobalAuthToken('global-token');
  });

  tearDown(() {
    ApiClient.setGlobalAuthToken(null);
    OfflineModeService.instance.resetForTesting();
  });

  group('AwsRequestSigner', () {
    test('generates unique 32-char lowercase hex nonces', () {
      final a = AwsRequestSigner.generateNonce();
      final b = AwsRequestSigner.generateNonce();
      expect(a, matches(RegExp(r'^[0-9a-f]{32}$')));
      expect(b, matches(RegExp(r'^[0-9a-f]{32}$')));
      expect(a, isNot(equals(b)));
    });

    test('computes deterministic HMAC-SHA256 signatures and derived keys', () {
      final sig1 = AwsRequestSigner.signPayload(
        key: 'secret',
        payload: 'POST:/backup:{}',
      );
      final sig2 = AwsRequestSigner.signPayload(
        key: 'secret',
        payload: 'POST:/backup:{}',
      );
      final sigOther = AwsRequestSigner.signPayload(
        key: 'other',
        payload: 'POST:/backup:{}',
      );
      expect(sig1, matches(RegExp(r'^[0-9a-f]{64}$')));
      expect(sig1, sig2);
      expect(sig1, isNot(equals(sigOther)));

      final derived = AwsRequestSigner.deriveUserKey(
        masterKey: 'master',
        userId: 'user-1',
      );
      expect(
        derived,
        AwsRequestSigner.signPayload(key: 'master', payload: 'user-1'),
      );
    });
  });

  group('ApiClient._sendRequest', () {
    test(
      'supports GET/POST/PUT/DELETE, auth override, extra headers, and multi-value queryParams',
      () async {
        final recorded = <http.Request>[];
        final client = ApiClient(
          client: MockClient((request) async {
            recorded.add(request);
            return http.Response(jsonEncode({'ok': true}), 200);
          }),
        );
        addTearDown(client.dispose);

        await client.get(
          '/api/v1/mapy/route',
          queryParams: {
            'start': '14.4,50.0',
            'waypoints': ['14.5,50.1', '14.6,50.2'],
          },
          extraHeaders: {'x-test': '1'},
        );
        await client.post(
          '/api/v1/auth/oidc/exchange',
          body: {'provider': 'apple'},
          requiresAuth: false,
        );
        await client.put('/users/me', body: {'name': 'Pavel'});
        await client.delete(
          '/api/v1/privacy/me',
          authTokenOverride: 'override-jwt',
        );

        expect(recorded.map((r) => r.method), ['GET', 'POST', 'PUT', 'DELETE']);
        expect(recorded[0].headers['Authorization'], 'Bearer global-token');
        expect(recorded[0].headers['x-test'], '1');
        expect(recorded[0].url.queryParametersAll['waypoints'], [
          '14.5,50.1',
          '14.6,50.2',
        ]);
        expect(recorded[1].headers.containsKey('Authorization'), isFalse);
        expect(recorded[2].headers['Authorization'], 'Bearer global-token');
        expect(recorded[3].headers['Authorization'], 'Bearer override-jwt');
      },
    );

    test('enforces offline mode unless skipOfflineCheck is true', () async {
      await OfflineModeService.instance.setOfflineMode(true);
      expect(ApiConfig.isOfflineMode, isTrue);

      final client = ApiClient(
        client: MockClient((_) async => http.Response('{}', 200)),
      );
      addTearDown(client.dispose);

      await expectLater(client.get('/health'), throwsA(isA<ApiException>()));
      final res = await client.delete(
        '/api/v1/privacy/me',
        skipOfflineCheck: true,
      );
      expect(res, isA<Map<String, dynamic>>());
    });

    test(
      'translates SocketException and certificate ClientException',
      () async {
        final socketClient = ApiClient(
          client: MockClient(
            (_) async => throw const SocketException('offline'),
          ),
        );
        addTearDown(socketClient.dispose);
        await expectLater(
          socketClient.get('/health'),
          throwsA(isA<ApiException>()),
        );

        final pinClient = ApiClient(
          client: MockClient(
            (_) async =>
                throw http.ClientException('Certificate verification failed'),
          ),
        );
        addTearDown(pinClient.dispose);
        await expectLater(
          pinClient.get('/health'),
          throwsA(isA<HandshakeException>()),
        );
      },
    );
  });
}
