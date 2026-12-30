import 'package:athletics_app/services/ai/ai_chat_service.dart';
import 'package:athletics_app/services/api/api_client.dart';
import 'package:athletics_app/services/privacy/privacy_consent_service.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _ThrowingApiClient extends ApiClient {
  _ThrowingApiClient(this.error) : super();

  Object error;

  @override
  Future<dynamic> get(
    String path, {
    Map<String, dynamic>? queryParams,
    bool requiresAuth = true,
    Duration? timeout,
    String? authTokenOverride,
    Map<String, String>? extraHeaders,
    bool skipOfflineCheck = false,
  }) async {
    throw error;
  }

  @override
  Future<dynamic> post(
    String path, {
    Map<String, dynamic>? body,
    bool requiresAuth = true,
    Duration? timeout,
    String? authTokenOverride,
    Map<String, String>? extraHeaders,
    bool skipOfflineCheck = false,
  }) async {
    throw error;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    SecureStorageService.instance.setMockInitialized();
    await SecureStorageService.instance.clear();
    PrivacyConsentService.instance.testConsentOverrides = {
      DataCategory.aiPersonalisation: true,
    };
    AiChatService.clearCache();
  });

  tearDown(() {
    PrivacyConsentService.instance.clearTestConsentOverrides();
  });

  group('Batch 192 AI Coach error transparency (2ac3027d)', () {
    for (final code in <int>[401, 402, 403, 429, 503]) {
      test(
        'sendMessage rethrows ApiException($code) instead of canned offline reply',
        () async {
          final client = _ThrowingApiClient(
            ApiException('error_$code', statusCode: code),
          );
          final service = AiChatService(apiClient: client);

          await expectLater(
            () => service.sendMessage('u1', 'How is my ACWR?'),
            throwsA(
              isA<ApiException>().having((e) => e.statusCode, 'status', code),
            ),
          );
        },
      );
    }

    test(
      'getSessions returns empty list instead of synthetic fallback-session-id when cache is empty',
      () async {
        final client = _ThrowingApiClient(Exception('offline'));
        final service = AiChatService(apiClient: client);

        final sessions = await service.getSessions('u1');
        expect(sessions, isEmpty);
      },
    );
  });
}
