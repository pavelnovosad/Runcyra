import 'dart:convert';

import 'package:athletics_app/services/aws/aws_config.dart';
import 'package:athletics_app/services/offline/offline_mode_service.dart';
import 'package:athletics_app/services/privacy/privacy_consent_service.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';
import 'package:athletics_app/services/sync/aws_sync_service.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

String _expectedSignature({
  required String userId,
  required String signedPayload,
}) {
  final derivedKey = Hmac(
    sha256,
    utf8.encode(AwsConfig.hmacSecretKey),
  ).convert(utf8.encode(userId)).toString();
  return Hmac(
    sha256,
    utf8.encode(derivedKey),
  ).convert(utf8.encode(signedPayload)).toString();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    SecureStorageService.instance.setMockInitialized();
    await OfflineModeService.instance.setOfflineMode(false);
    PrivacyConsentService.instance.testConsentOverrides = {
      DataCategory.analytics: true,
    };
    AwsSyncService.instance.allowUnconfiguredForTesting = true;
  });

  tearDown(() {
    PrivacyConsentService.instance.clearTestConsentOverrides();
    AwsSyncService.instance.allowUnconfiguredForTesting = false;
  });

  test(
    'AwsSyncService POST endpoints and DELETE /backup follow Lambda X-Timestamp HMAC protocol',
    () async {
      final capturedRequests = <http.Request>[];
      AwsSyncService.instance.setClientForTesting(
        MockClient((request) async {
          capturedRequests.add(request);
          return http.Response('{"isValid": true, "ok": true}', 200);
        }),
      );

      final syncOk = await AwsSyncService.instance.syncAthleteState();
      expect(syncOk, isTrue);

      final backupOk = await AwsSyncService.instance.backupCloudData({
        'user_profile': '{"name":"Test"}',
      });
      expect(backupOk, isTrue);

      final telemetryRes = await AwsSyncService.instance.sendTelemetry(
        sessionId: 'sess-hmac-1',
        maxSpeed: 14.0,
        avgHr: 150.0,
        distance: 5.0,
        durationSeconds: 1500,
        activityType: 'running',
      );
      expect(telemetryRes['success'], isTrue);

      final leaderboardOk = await AwsSyncService.instance
          .reportLeaderboardStats(prestige: 100, fans: 50);
      expect(leaderboardOk, isTrue);

      expect(capturedRequests, hasLength(4));
      for (final req in capturedRequests) {
        expect(req.method, 'POST');
        final ts = req.headers['X-Timestamp'] ?? req.headers['x-timestamp'];
        final nonce = req.headers['X-Nonce'] ?? req.headers['x-nonce'];
        final sig = req.headers['X-Signature'] ?? req.headers['x-signature'];
        expect(ts, isNotNull);
        expect(int.tryParse(ts!), isNotNull);
        expect(nonce, isNotNull);
        expect(nonce!.length, greaterThanOrEqualTo(16));
        final bodyMap = jsonDecode(req.body) as Map<String, dynamic>;
        final userId = bodyMap['user_id'] as String;
        expect(
          sig,
          equals(
            _expectedSignature(
              userId: userId,
              signedPayload: 'POST:${req.url.path}:${req.body}:$ts:$nonce',
            ),
          ),
          reason:
              'POST ${req.url.path} must sign method:path:body:timestamp:nonce',
        );
      }

      final deleteRes = await AwsSyncService.instance.deleteCloudBackup(
        'user-del-42',
      );
      expect(deleteRes.statusCode, 200);
      final deleteReq = capturedRequests.last;
      expect(deleteReq.method, 'DELETE');
      final delTs =
          deleteReq.headers['X-Timestamp'] ?? deleteReq.headers['x-timestamp'];
      final delNonce =
          deleteReq.headers['X-Nonce'] ?? deleteReq.headers['x-nonce'];
      final delSig =
          deleteReq.headers['X-Signature'] ?? deleteReq.headers['x-signature'];
      expect(delTs, isNotNull);
      expect(delNonce, isNotNull);
      expect(deleteReq.url.queryParameters['user_id'], 'user-del-42');
      expect(deleteReq.url.queryParameters['timestamp'], delTs);
      expect(deleteReq.url.queryParameters['nonce'], delNonce);
      expect(
        delSig,
        equals(
          _expectedSignature(
            userId: 'user-del-42',
            signedPayload:
                'DELETE:/backup?user_id=user-del-42&timestamp=$delTs&nonce=$delNonce',
          ),
        ),
      );
    },
  );

  test(
    'hasDynamicSessionKey fails closed when testing bypass is off and no dynamic key exists',
    () async {
      AwsSyncService.instance.allowUnconfiguredForTesting = false;
      expect(await AwsSyncService.instance.hasDynamicSessionKey(), isFalse);
    },
  );

  test(
    'AwsSyncService.logoutCloudSession signs POST /logout with X-Timestamp and X-Nonce protocol',
    () async {
      final captured = <http.Request>[];
      AwsSyncService.instance.setClientForTesting(
        MockClient((request) async {
          captured.add(request);
          return http.Response('{"status": "logout_success"}', 200);
        }),
      );

      final ok = await AwsSyncService.instance.logoutCloudSession(
        'user-out-98',
      );
      expect(ok, isTrue);
      expect(captured, hasLength(1));
      final req = captured.single;
      expect(req.method, 'POST');
      expect(req.url.path, endsWith('/logout'));
      final ts = req.headers['X-Timestamp'] ?? req.headers['x-timestamp'];
      final nonce = req.headers['X-Nonce'] ?? req.headers['x-nonce'];
      final sig = req.headers['X-Signature'] ?? req.headers['x-signature'];
      expect(ts, isNotNull);
      expect(nonce, isNotNull);
      expect(
        sig,
        equals(
          _expectedSignature(
            userId: 'user-out-98',
            signedPayload: 'POST:/logout:${req.body}:$ts:$nonce',
          ),
        ),
      );
    },
  );
}
