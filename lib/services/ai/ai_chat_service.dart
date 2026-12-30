import 'dart:convert';
import 'package:flutter/foundation.dart';
import '../../localization/app_locale_controller.dart';
import '../../localization/app_strings.dart';
import '../../models/chat_models.dart';
import '../api/api_client.dart';
import '../api/endpoints.dart';
import '../aws/aws_auth_service.dart';
import '../privacy/privacy_consent_service.dart';
import '../security/secure_storage_service.dart';
import '../training/training_service.dart';

/// Raised when an AI Coach / Athlete Story request is blocked because
/// [DataCategory.aiPersonalisation] consent has not been granted.
class AiConsentRequiredException implements Exception {
  const AiConsentRequiredException([this.message]);

  final String? message;

  @override
  String toString() =>
      message ??
      'AI personalization consent is required in Privacy & Data.'.tr();
}

class AiChatService {
  final ApiClient _apiClient;
  final Future<bool> Function() _hasAiConsent;

  AiChatService({ApiClient? apiClient, Future<bool> Function()? hasAiConsent})
    : _apiClient = apiClient ?? ApiClient.shared,
      _hasAiConsent =
          hasAiConsent ??
          (() => PrivacyConsentService.instance.canUseAiPersonalisation);

  Future<void> _requireAiConsent() async {
    if (!(await _hasAiConsent())) {
      throw const AiConsentRequiredException();
    }
  }

  /// The signed-in athlete's id, or null when nobody is signed in.
  ///
  /// The coach chat and the athlete story used to pass a hard-coded
  /// 'demo-user-uuid-mocked', so every real user talked to the same demo
  /// account's history.
  static Future<String?> resolveUserId() async {
    final auth = AwsAuthService.instance;
    final authUserId = auth.isSignedIn ? auth.currentUser?.id : null;
    if (authUserId != null && authUserId.isNotEmpty) return authUserId;

    final storedId = await TrainingService().getUserId();
    if (storedId != null && storedId.isNotEmpty) return storedId;

    return null;
  }

  static const String _localChatUserIdKey = 'ai_chat_local_user_id';

  /// Id to file chat history under, signed in or not.
  ///
  /// Falls back to a device-local id so the offline coach keeps working
  /// without an account. The local id is deliberately namespaced and random,
  /// so it can never collide with a real account and the backend simply has
  /// no history for it — unlike the previous hard-coded demo id, which put
  /// one demo athlete's conversations in front of every user.
  static Future<String> resolveChatUserId() async {
    final signedInId = await resolveUserId();
    if (signedInId != null) return signedInId;

    final storage = SecureStorageService.instance;
    final existing = await storage.getStringMigrated(_localChatUserIdKey);
    if (existing != null && existing.isNotEmpty) return existing;

    final generated =
        'local-${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}';
    await storage.putAndPurgeLegacy(_localChatUserIdKey, generated);
    return generated;
  }

  static const String _sessionsCacheKey = 'ai_chat_sessions_cache';
  static const String _messagesCacheKeyPrefix = 'ai_chat_messages_cache_';
  static const String _storyCacheKey = 'ai_athlete_story_cache';
  static const int _isolateThresholdChars = 4096;
  static const int _maxCachedSessions = 20;
  static const int _maxPersistedMessagesPerSession = 200;

  static int _cacheEpoch = 0;
  static List<ChatSession>? _cachedSessions;
  static String? _cachedSessionsRaw;
  static final Map<String, List<ChatMessage>> _cachedMessagesBySession = {};
  static final Map<String, String> _cachedMessagesRawBySession = {};
  static AthleteStoryResponse? _cachedStory;
  static String? _cachedStoryRaw;

  static void clearCache() {
    _cacheEpoch++;
    _cachedSessions = null;
    _cachedSessionsRaw = null;
    _cachedMessagesBySession.clear();
    _cachedMessagesRawBySession.clear();
    _cachedStory = null;
    _cachedStoryRaw = null;
  }

  static List<ChatSession> _decodeSessionsIsolate(String rawJson) {
    final List<dynamic> decoded = jsonDecode(rawJson) as List<dynamic>;
    return decoded
        .map((json) => ChatSession.fromJson(json as Map<String, dynamic>))
        .toList();
  }

  static List<ChatMessage> _decodeMessagesIsolate(String rawJson) {
    final List<dynamic> decoded = jsonDecode(rawJson) as List<dynamic>;
    return decoded
        .map((json) => ChatMessage.fromJson(json as Map<String, dynamic>))
        .toList();
  }

  static String _encodeSessionsIsolate(List<ChatSession> sessions) =>
      jsonEncode(sessions.map((s) => s.toJson()).toList(growable: false));

  static String _encodeMessagesIsolate(List<ChatMessage> messages) =>
      jsonEncode(messages.map((m) => m.toJson()).toList(growable: false));

  static void _storeMessagesInMemory(
    String sessionId,
    List<ChatMessage> messages,
    String rawJson,
  ) {
    _cachedMessagesBySession.remove(sessionId);
    _cachedMessagesRawBySession.remove(sessionId);
    _cachedMessagesBySession[sessionId] = List<ChatMessage>.unmodifiable(
      messages,
    );
    _cachedMessagesRawBySession[sessionId] = rawJson;
    while (_cachedMessagesBySession.length > _maxCachedSessions) {
      final oldest = _cachedMessagesBySession.keys.first;
      _cachedMessagesBySession.remove(oldest);
      _cachedMessagesRawBySession.remove(oldest);
    }
  }

  /// Fetch user chat sessions, using encrypted local fallback if offline
  Future<List<ChatSession>> getSessions(String userId) async {
    await _requireAiConsent();
    try {
      final response = await _apiClient.get(
        Endpoints.chatSessions,
        queryParams: {'userId': userId},
      );

      if (response is List) {
        final List<ChatSession> sessions = response
            .map((json) => ChatSession.fromJson(json as Map<String, dynamic>))
            .toList();

        // Cache in background
        _cacheSessions(sessions);
        return sessions;
      }
      throw Exception('Invalid response format from server'.tr());
    } catch (e) {
      debugPrint(
        '[AiChatService] Chyba při načítání relací, vracím lokální mezipaměť: $e',
      );
      return _getCachedSessions(userId);
    }
  }

  /// Fetch message history for a specific session
  Future<List<ChatMessage>> getMessages(String sessionId) async {
    await _requireAiConsent();
    try {
      final response = await _apiClient.get(
        '${Endpoints.chatSessions}/$sessionId',
      );

      if (response is List) {
        final List<ChatMessage> messages = response
            .map((json) => ChatMessage.fromJson(json as Map<String, dynamic>))
            .toList();

        // Cache in background
        _cacheMessages(sessionId, messages);
        return messages;
      }
      throw Exception('Invalid response format from server'.tr());
    } catch (e) {
      debugPrint(
        '[AiChatService] Chyba při načítání zpráv pro $sessionId, vracím mezipaměť: $e',
      );
      return _getCachedMessages(sessionId);
    }
  }

  /// Post a new chat message and get response
  Future<Map<String, dynamic>> sendMessage(
    String userId,
    String message, {
    String? sessionId,
    String? persona,
  }) async {
    await _requireAiConsent();
    try {
      final body = {
        'userId': userId,
        'message': message,
        'locale': AppLocaleController.instance.currentCode,
      };
      if (sessionId != null && sessionId != 'new') {
        body['sessionId'] = sessionId;
      }
      if (persona != null) {
        body['persona'] = persona;
      }

      final response = await _apiClient.post(Endpoints.coachChat, body: body);

      if (response != null && response is Map<String, dynamic>) {
        final String resSessionId =
            response['sessionId']?.toString() ?? 'fallback-session-id';
        final String coachText =
            response['response']?.toString() ??
            'Could not retrieve a response.'.tr();

        // Return structured session info
        return {
          'sessionId': resSessionId,
          'response': coachText,
          'timestamp':
              response['timestamp'] ?? DateTime.now().toIso8601String(),
          'suggestions': response['suggestions'] ?? <String>[],
          'isOffline': false,
        };
      }
      throw Exception('Invalid response format from server'.tr());
    } on AiConsentRequiredException {
      rethrow;
    } on ApiException catch (e) {
      if (e.statusCode == 401 ||
          e.statusCode == 402 ||
          e.statusCode == 403 ||
          e.statusCode == 429 ||
          e.statusCode == 503) {
        rethrow;
      }
      if (kDebugMode) {
        debugPrint(
          '[AiChatService] Chyba při odesílání zprávy, spouštím offline simulaci: $e',
        );
      }
      return _buildOfflineFallbackResponse(
        userId: userId,
        message: message,
        sessionId: sessionId,
        persona: persona,
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint(
          '[AiChatService] Chyba při odesílání zprávy, spouštím offline simulaci: $e',
        );
      }
      return _buildOfflineFallbackResponse(
        userId: userId,
        message: message,
        sessionId: sessionId,
        persona: persona,
      );
    }
  }

  Future<Map<String, dynamic>> _buildOfflineFallbackResponse({
    required String userId,
    required String message,
    String? sessionId,
    String? persona,
  }) async {
    // Simulate locally if server is unreachable (never masks 401/402/403/429/503).
    final simulatedSessionId = sessionId ?? 'fallback-session-id';

    String simulatedResponse;
    List<String> simulatedSuggestions;

    final normalizedPersona = (persona ?? 'DataNerd').toLowerCase();
    if (normalizedPersona == 'sergeant') {
      simulatedResponse =
          'Server connection is offline. Stay disciplined and focus on safe completion of your planned session once connected again.'
              .tr();
      simulatedSuggestions = <String>[
        'Give me a tough challenge!'.tr(),
        'How do I push through fatigue?'.tr(),
        'Why run block starts?'.tr(),
      ];
    } else if (normalizedPersona == 'zen') {
      simulatedResponse =
          'Server connection is offline. Take a deep breath, prioritize recovery, and check your connection before asking again.'
              .tr();
      simulatedSuggestions = <String>[
        'How should I breathe today?'.tr(),
        'How to calm my mind before a race?'.tr(),
        'What to do for calf tightness?'.tr(),
      ];
    } else if (normalizedPersona == 'cheerleader') {
      simulatedResponse =
          'Offline right now, but keep showing up! Check your connection and try sending your message again soon.'
              .tr();
      simulatedSuggestions = <String>[
        'I need encouragement!'.tr(),
        'How to celebrate today\'s workout?'.tr(),
        'Hydration recommendations'.tr(),
      ];
    } else {
      // datanerd / default
      simulatedResponse =
          'Sorry, the server is currently unavailable. Please check your internet connection and try sending your question again.'
              .tr();
      simulatedSuggestions = <String>[
        'What is my ACWR ratio?'.tr(),
        'Explain Zone 2 training'.tr(),
        'What are my weak spots?'.tr(),
      ];
    }

    // Update local message cache
    final List<ChatMessage> currentMessages = await _getCachedMessages(
      simulatedSessionId,
    );
    final updatedMessages = [
      ...currentMessages,
      ChatMessage(
        id: 'user_${DateTime.now().millisecondsSinceEpoch}',
        sessionId: simulatedSessionId,
        sender: 'user',
        message: message,
        createdAt: DateTime.now(),
      ),
      ChatMessage(
        id: 'coach_${DateTime.now().millisecondsSinceEpoch}',
        sessionId: simulatedSessionId,
        sender: 'coach',
        message: simulatedResponse,
        createdAt: DateTime.now().add(const Duration(seconds: 1)),
      ),
    ];
    await _cacheMessages(simulatedSessionId, updatedMessages);

    // Add to session list if new
    final List<ChatSession> currentSessions = await _getCachedSessions(userId);
    if (!currentSessions.any((s) => s.id == simulatedSessionId)) {
      final newSession = ChatSession(
        id: simulatedSessionId,
        userId: userId,
        title:
            message.substring(0, message.length > 30 ? 30 : message.length) +
            (message.length > 30 ? '...' : ''),
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      currentSessions.insert(0, newSession);
      await _cacheSessions(currentSessions);
    }

    return {
      'sessionId': simulatedSessionId,
      'response': simulatedResponse,
      'timestamp': DateTime.now().toIso8601String(),
      'suggestions': simulatedSuggestions,
      'isOffline': true,
    };
  }

  /// Get microcycle story summary
  Future<AthleteStoryResponse> getAthleteStory(String userId) async {
    await _requireAiConsent();
    try {
      final response = await _apiClient.post(
        Endpoints.athleteStory,
        body: {
          'userId': userId,
          'locale': AppLocaleController.instance.currentCode,
        },
      );

      if (response != null && response is Map<String, dynamic>) {
        final storyResponse = AthleteStoryResponse.fromJson(response);
        _cacheStory(storyResponse);
        return storyResponse;
      }
      throw Exception('Invalid response format from server'.tr());
    } catch (e) {
      debugPrint(
        '[AiChatService] Chyba při stahování Athlete Story, vracím mezipaměť: $e',
      );
      return _getCachedStory();
    }
  }

  // ============== PRIVATE CACHE HELPERS ==============

  Future<void> _cacheSessions(List<ChatSession> sessions) async {
    try {
      final epoch = _cacheEpoch;
      final storageEpoch = SecureStorageService.instance.clearEpoch;
      final snapshot = List<ChatSession>.from(sessions, growable: false);
      final String rawJson = snapshot.length >= 20
          ? await compute(_encodeSessionsIsolate, snapshot)
          : _encodeSessionsIsolate(snapshot);
      if (epoch != _cacheEpoch) return;
      await SecureStorageService.instance.putAndPurgeLegacy(
        _sessionsCacheKey,
        rawJson,
        expectedEpoch: storageEpoch,
      );
      if (epoch == _cacheEpoch) {
        _cachedSessions = List<ChatSession>.unmodifiable(sessions);
        _cachedSessionsRaw = rawJson;
      }
    } catch (e) {
      debugPrint('[AiChatService] Selhalo ukládání relací do mezipaměti: $e');
    }
  }

  Future<List<ChatSession>> _getCachedSessions(String userId) async {
    try {
      final epoch = _cacheEpoch;
      final String? rawJson = await SecureStorageService.instance
          .getStringMigrated(_sessionsCacheKey);
      if (rawJson != null && rawJson.isNotEmpty) {
        if (_cachedSessions != null && _cachedSessionsRaw == rawJson) {
          return List<ChatSession>.from(_cachedSessions!);
        }
        final parsed = rawJson.length >= _isolateThresholdChars
            ? await compute(_decodeSessionsIsolate, rawJson)
            : _decodeSessionsIsolate(rawJson);
        if (epoch == _cacheEpoch) {
          _cachedSessions = List<ChatSession>.unmodifiable(parsed);
          _cachedSessionsRaw = rawJson;
        }
        return List<ChatSession>.from(parsed);
      }
    } catch (e) {
      debugPrint('[AiChatService] Selhalo čtení relací z mezipaměti: $e');
    }
    return <ChatSession>[];
  }

  Future<void> _cacheMessages(
    String sessionId,
    List<ChatMessage> messages,
  ) async {
    try {
      final epoch = _cacheEpoch;
      final storageEpoch = SecureStorageService.instance.clearEpoch;
      final capped = List<ChatMessage>.from(
        messages.length > _maxPersistedMessagesPerSession
            ? messages.sublist(
                messages.length - _maxPersistedMessagesPerSession,
              )
            : messages,
        growable: false,
      );
      final String rawJson = capped.length >= 25
          ? await compute(_encodeMessagesIsolate, capped)
          : _encodeMessagesIsolate(capped);
      if (epoch != _cacheEpoch) return;
      final cacheKey = '$_messagesCacheKeyPrefix$sessionId';
      await SecureStorageService.instance.putAndPurgeLegacy(
        cacheKey,
        rawJson,
        expectedEpoch: storageEpoch,
      );
      if (epoch != _cacheEpoch) return;
      _storeMessagesInMemory(sessionId, capped, rawJson);
      final keepKeys = _cachedMessagesBySession.keys
          .map((id) => '$_messagesCacheKeyPrefix$id')
          .toList(growable: false);
      await SecureStorageService.instance.pruneKeysWithPrefix(
        _messagesCacheKeyPrefix,
        maxEntries: SecureStorageService.maxAiChatMessageCacheKeys,
        keepKeys: keepKeys,
      );
    } catch (e) {
      debugPrint('[AiChatService] Selhalo ukládání zpráv do mezipaměti: $e');
    }
  }

  /// Removes locally persisted message cache for [sessionId].
  Future<void> deleteCachedMessages(String sessionId) async {
    _cachedMessagesBySession.remove(sessionId);
    _cachedMessagesRawBySession.remove(sessionId);
    await SecureStorageService.instance.removeBoth(
      '$_messagesCacheKeyPrefix$sessionId',
    );
  }

  Future<List<ChatMessage>> _getCachedMessages(String sessionId) async {
    try {
      final epoch = _cacheEpoch;
      final String? rawJson = await SecureStorageService.instance
          .getStringMigrated('$_messagesCacheKeyPrefix$sessionId');
      if (rawJson != null && rawJson.isNotEmpty) {
        final mem = _cachedMessagesBySession[sessionId];
        if (mem != null && _cachedMessagesRawBySession[sessionId] == rawJson) {
          return List<ChatMessage>.from(mem);
        }
        final parsed = rawJson.length >= _isolateThresholdChars
            ? await compute(_decodeMessagesIsolate, rawJson)
            : _decodeMessagesIsolate(rawJson);
        if (epoch == _cacheEpoch) {
          _storeMessagesInMemory(sessionId, parsed, rawJson);
        }
        return List<ChatMessage>.from(parsed);
      }
    } catch (e) {
      debugPrint('[AiChatService] Selhalo čtení zpráv z mezipaměti: $e');
    }
    return [];
  }

  Future<void> _cacheStory(AthleteStoryResponse response) async {
    try {
      final epoch = _cacheEpoch;
      final String rawJson = jsonEncode({
        'story': response.story,
        'stats': {
          'runsCount': response.runsCount,
          'totalDistanceKm': response.totalDistanceKm,
          'totalTimeFormatted': response.totalTimeFormatted,
          'totalTss': response.totalTss,
          'acwr': response.acwr,
          'avgHeartRate': response.avgHeartRate,
        },
      });
      await SecureStorageService.instance.putAndPurgeLegacy(
        _storyCacheKey,
        rawJson,
      );
      if (epoch == _cacheEpoch) {
        _cachedStory = response;
        _cachedStoryRaw = rawJson;
      }
    } catch (e) {
      debugPrint(
        '[AiChatService] Selhalo ukládání Athlete Story do mezipaměti: $e',
      );
    }
  }

  Future<AthleteStoryResponse> _getCachedStory() async {
    try {
      final epoch = _cacheEpoch;
      final String? rawJson = await SecureStorageService.instance
          .getStringMigrated(_storyCacheKey);
      if (rawJson != null && rawJson.isNotEmpty) {
        if (_cachedStory != null && _cachedStoryRaw == rawJson) {
          return _cachedStory!;
        }
        final Map<String, dynamic> decoded =
            jsonDecode(rawJson) as Map<String, dynamic>;
        final parsed = AthleteStoryResponse.fromJson(decoded);
        if (epoch == _cacheEpoch) {
          _cachedStory = parsed;
          _cachedStoryRaw = rawJson;
        }
        return parsed;
      }
    } catch (e) {
      debugPrint(
        '[AiChatService] Selhalo čtení Athlete Story z mezipaměti: $e',
      );
    }
    return AthleteStoryResponse(
      story:
          'No synced weekly telemetry available yet. Connect to sync your recent runs.'
              .tr(),
      runsCount: 0,
      totalDistanceKm: 0.0,
      totalTimeFormatted: '0m',
      totalTss: 0,
      acwr: 0.0,
      avgHeartRate: 0,
    );
  }
}
