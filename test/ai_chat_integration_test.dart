import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:athletics_app/services/ai/ai_chat_service.dart';
import 'package:athletics_app/services/api/api_client.dart';
import 'package:athletics_app/services/privacy/privacy_consent_service.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';

// Inline mock ApiClient for clean, dependency-free unit testing
class MockApiClient extends ApiClient {
  final dynamic mockGetResponse;
  final dynamic mockPostResponse;
  final bool shouldThrow;

  MockApiClient({
    this.mockGetResponse,
    this.mockPostResponse,
    this.shouldThrow = false,
  });

  @override
  Future<dynamic> get(
    String endpoint, {
    Map<String, dynamic>? queryParams,
    bool requiresAuth = true,
    Duration? timeout,
    String? authTokenOverride,
    Map<String, String>? extraHeaders,
    bool skipOfflineCheck = false,
  }) async {
    if (shouldThrow) {
      throw Exception('Mock network failure');
    }
    return mockGetResponse;
  }

  @override
  Future<dynamic> post(
    String endpoint, {
    Map<String, dynamic>? body,
    bool requiresAuth = true,
    Duration? timeout,
    String? authTokenOverride,
    Map<String, String>? extraHeaders,
    bool skipOfflineCheck = false,
  }) async {
    if (shouldThrow) {
      throw Exception('Mock network failure');
    }
    return mockPostResponse;
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SecureStorageService.instance.setMockInitialized();
    PrivacyConsentService.instance.testConsentOverrides = {
      DataCategory.aiPersonalisation: true,
    };
  });

  tearDown(() {
    PrivacyConsentService.instance.clearTestConsentOverrides();
  });

  group('Stage 8: AiChatService Caching & Fallbacks', () {
    test('getSessions returns remote sessions and caches them', () async {
      final mockSessionsJson = [
        {
          'id': 'sess_1',
          'user_id': 'user_123',
          'title': 'Test Session 1',
          'created_at': DateTime.now().toIso8601String(),
          'updated_at': DateTime.now().toIso8601String(),
        },
      ];

      final mockClient = MockApiClient(mockGetResponse: mockSessionsJson);
      final chatService = AiChatService(apiClient: mockClient);

      final result = await chatService.getSessions('user_123');

      expect(result.length, 1);
      expect(result.first.id, 'sess_1');
      expect(result.first.title, 'Test Session 1');

      // Verify that calling it with a throwing client returns the cached session
      final throwingClient = MockApiClient(shouldThrow: true);
      final fallbackService = AiChatService(apiClient: throwingClient);

      final cachedResult = await fallbackService.getSessions('user_123');
      expect(cachedResult.length, 1);
      expect(cachedResult.first.id, 'sess_1');
    });

    test('getMessages returns remote history and caches it', () async {
      final mockMessagesJson = [
        {
          'id': 'msg_1',
          'session_id': 'sess_1',
          'sender': 'user',
          'message': 'Hello Coach',
          'created_at': DateTime.now().toIso8601String(),
        },
        {
          'id': 'msg_2',
          'session_id': 'sess_1',
          'sender': 'coach',
          'message': 'Hello Athlete',
          'created_at': DateTime.now().toIso8601String(),
        },
      ];

      final mockClient = MockApiClient(mockGetResponse: mockMessagesJson);
      final chatService = AiChatService(apiClient: mockClient);

      final result = await chatService.getMessages('sess_1');

      expect(result.length, 2);
      expect(result.first.message, 'Hello Coach');
      expect(result.last.message, 'Hello Athlete');

      // Verify fallback cache loads history offline
      final throwingClient = MockApiClient(shouldThrow: true);
      final fallbackService = AiChatService(apiClient: throwingClient);

      final cachedResult = await fallbackService.getMessages('sess_1');
      expect(cachedResult.length, 2);
      expect(cachedResult.last.sender, 'coach');
    });

    test(
      'sendMessage triggers offline simulation on network failure',
      () async {
        final throwingClient = MockApiClient(shouldThrow: true);
        final chatService = AiChatService(apiClient: throwingClient);

        final result = await chatService.sendMessage(
          'user_123',
          'Ahoj coach',
          sessionId: 'sess_1',
        );

        expect(result['sessionId'], 'sess_1');
        expect(
          result['response'],
          contains('Sorry, the server is currently unavailable'),
        );
        expect(result['suggestions'], isNotEmpty);
      },
    );

    test('getAthleteStory falls back to local readout on error', () async {
      final mockStoryJson = {
        'story': 'Výborný týden Pavle!',
        'stats': {
          'runsCount': 4,
          'totalDistanceKm': 42.5,
          'totalTimeFormatted': '3h 30m',
          'totalTss': 250,
          'acwr': 1.15,
          'avgHeartRate': 150,
        },
      };

      final mockClient = MockApiClient(mockPostResponse: mockStoryJson);
      final chatService = AiChatService(apiClient: mockClient);

      final result = await chatService.getAthleteStory('user_123');

      expect(result.story, 'Výborný týden Pavle!');
      expect(result.totalDistanceKm, 42.5);
      expect(result.totalTss, 250);

      // Verify offline fallback
      final throwingClient = MockApiClient(shouldThrow: true);
      final fallbackService = AiChatService(apiClient: throwingClient);

      final cachedResult = await fallbackService.getAthleteStory('user_123');
      expect(cachedResult.story, 'Výborný týden Pavle!');
    });
  });
}
