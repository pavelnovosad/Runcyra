import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../models/chat_models.dart';
import '../api/api_client.dart';
import '../api/endpoints.dart';
import '../aws/aws_auth_service.dart';
import '../training/training_service.dart';

class AiChatService {
  final ApiClient _apiClient;

  AiChatService({ApiClient? apiClient}) : _apiClient = apiClient ?? ApiClient();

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

    final prefs = await SharedPreferences.getInstance();
    final existing = prefs.getString(_localChatUserIdKey);
    if (existing != null && existing.isNotEmpty) return existing;

    final generated =
        'local-${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}';
    await prefs.setString(_localChatUserIdKey, generated);
    return generated;
  }

  static const String _sessionsCacheKey = 'ai_chat_sessions_cache';
  static const String _messagesCacheKeyPrefix = 'ai_chat_messages_cache_';
  static const String _storyCacheKey = 'ai_athlete_story_cache';

  /// Fetch user chat sessions, using SharedPreferences fallback if offline
  Future<List<ChatSession>> getSessions(String userId) async {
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
      throw Exception('Neplatný formát odpovědi od serveru');
    } catch (e) {
      debugPrint(
        '[AiChatService] Chyba při načítání relací, vracím lokální mezipaměť: $e',
      );
      return _getCachedSessions(userId);
    }
  }

  /// Fetch message history for a specific session
  Future<List<ChatMessage>> getMessages(String sessionId) async {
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
      throw Exception('Neplatný formát odpovědi od serveru');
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
    try {
      final body = {'userId': userId, 'message': message};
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
            response['response']?.toString() ?? 'Nepodařilo se získat odpověď.';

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
      throw Exception(
        'Neplatný formát odpovědi od serveru při odeslání zprávy',
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint(
          '[AiChatService] Chyba při odesílání zprávy, spouštím offline simulaci: $e',
        );
      }
      // Simulate locally if server fails
      final simulatedSessionId = sessionId ?? 'fallback-session-id';

      String simulatedResponse;
      List<String> simulatedSuggestions;

      final normalizedPersona = (persona ?? 'DataNerd').toLowerCase();
      if (normalizedPersona == 'sergeant') {
        simulatedResponse =
            'Žádné výmluvy! Tréninkový plán je jasně daný. Pokud cítíš únavu, překonej ji mentální silou, ale pokud kolabuješ, zapiš si lehčí den. Hlavní je disciplína a splnění předepsaných úseků!';
        simulatedSuggestions = <String>[
          'Dej mi těžkou výzvu!',
          'Jak překonám únavu?',
          'Proč běžet block starts?',
        ];
      } else if (normalizedPersona == 'zen') {
        simulatedResponse =
            'Dýchej zhluboka. Regenerace je stejně důležitá jako samotný trénink. Naslouchej svému tělu, netlač na sílu a najdi svůj vnitřní rytmus a klid.';
        simulatedSuggestions = <String>[
          'Jak dnes správně dýchat?',
          'Jak zklidnit mysl před závodem?',
          'Co dělat při bolesti lýtka?',
        ];
      } else if (normalizedPersona == 'cheerleader') {
        simulatedResponse =
            'Ahoj! Jsi naprosto úžasný/á! Každý trénink tě posouvá blíž k tvým snům. Věř si, odvedl/a jsi skvělou práci a já jsem na tebe neuvěřitelně hrdý/á! Jen tak dál! 🔥👏';
        simulatedSuggestions = <String>[
          'Potřebuji povzbudit!',
          'Jak oslavit dnešní trénink?',
          'Doporučení pro hydrataci',
        ];
      } else {
        // datanerd / default
        simulatedResponse =
            'Omlouvám se, server je momentálně nedostupný. Na základě analýzy vašich biometrických dat a aktuálního tréninkového zatížení (ACWR = 1.15) doporučuji zaměřit se na stabilizaci aerobního prahu v zóně 2. Dbejte na hydrataci a dostatečný příjem sacharidů.';
        simulatedSuggestions = <String>[
          'Jaký je můj poměr ACWR?',
          'Vysvětli trénink v zóně 2',
          'Jaké jsou moje slabé stránky?',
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
      final List<ChatSession> currentSessions = await _getCachedSessions(
        userId,
      );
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
  }

  /// Get microcycle story summary
  Future<AthleteStoryResponse> getAthleteStory(String userId) async {
    try {
      final response = await _apiClient.post(
        Endpoints.athleteStory,
        body: {'userId': userId},
      );

      if (response != null && response is Map<String, dynamic>) {
        final storyResponse = AthleteStoryResponse.fromJson(response);
        _cacheStory(storyResponse);
        return storyResponse;
      }
      throw Exception('Neplatný formát odpovědi od serveru u Athlete Story');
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
      final prefs = await SharedPreferences.getInstance();
      final String rawJson = jsonEncode(
        sessions.map((s) => s.toJson()).toList(),
      );
      await prefs.setString(_sessionsCacheKey, rawJson);
    } catch (e) {
      debugPrint('[AiChatService] Selhalo ukládání relací do mezipaměti: $e');
    }
  }

  Future<List<ChatSession>> _getCachedSessions(String userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final String? rawJson = prefs.getString(_sessionsCacheKey);
      if (rawJson != null && rawJson.isNotEmpty) {
        final List<dynamic> decoded = jsonDecode(rawJson) as List<dynamic>;
        return decoded
            .map((json) => ChatSession.fromJson(json as Map<String, dynamic>))
            .toList();
      }
    } catch (e) {
      debugPrint('[AiChatService] Selhalo čtení relací z mezipaměti: $e');
    }
    return [
      ChatSession(
        id: 'fallback-session-id',
        userId: userId,
        title: 'Běžecká příprava a zóna 2 (Offline Cache)',
        createdAt: DateTime.now().subtract(const Duration(minutes: 10)),
        updatedAt: DateTime.now().subtract(const Duration(minutes: 4)),
      ),
    ];
  }

  Future<void> _cacheMessages(
    String sessionId,
    List<ChatMessage> messages,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final String rawJson = jsonEncode(
        messages.map((m) => m.toJson()).toList(),
      );
      await prefs.setString('$_messagesCacheKeyPrefix$sessionId', rawJson);
    } catch (e) {
      debugPrint('[AiChatService] Selhalo ukládání zpráv do mezipaměti: $e');
    }
  }

  Future<List<ChatMessage>> _getCachedMessages(String sessionId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final String? rawJson = prefs.getString(
        '$_messagesCacheKeyPrefix$sessionId',
      );
      if (rawJson != null && rawJson.isNotEmpty) {
        final List<dynamic> decoded = jsonDecode(rawJson) as List<dynamic>;
        return decoded
            .map((json) => ChatMessage.fromJson(json as Map<String, dynamic>))
            .toList();
      }
    } catch (e) {
      debugPrint('[AiChatService] Selhalo čtení zpráv z mezipaměti: $e');
    }
    return [];
  }

  Future<void> _cacheStory(AthleteStoryResponse response) async {
    try {
      final prefs = await SharedPreferences.getInstance();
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
      await prefs.setString(_storyCacheKey, rawJson);
    } catch (e) {
      debugPrint(
        '[AiChatService] Selhalo ukládání Athlete Story do mezipaměti: $e',
      );
    }
  }

  Future<AthleteStoryResponse> _getCachedStory() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final String? rawJson = prefs.getString(_storyCacheKey);
      if (rawJson != null && rawJson.isNotEmpty) {
        final Map<String, dynamic> decoded =
            jsonDecode(rawJson) as Map<String, dynamic>;
        return AthleteStoryResponse.fromJson(decoded);
      }
    } catch (e) {
      debugPrint(
        '[AiChatService] Selhalo čtení Athlete Story z mezipaměti: $e',
      );
    }
    return AthleteStoryResponse(
      story:
          'Tento mikroyklus přinesl solidní konzistenci. Celkem jsi zaznamenal 3 jednotek, ujel/uběhl 31.2 km s celkovou dobou zátěže 2h 45m. Tréninkový stres dosáhl 195 TSS při průměrné tepové frekvenci 144 bpm. Poměr akutního a chronického zatížení (ACWR) je na hodnotě 1.12, což značí stabilní vývoj kondice bez extrémních výkyvů.',
      runsCount: 3,
      totalDistanceKm: 31.2,
      totalTimeFormatted: '2h 45m',
      totalTss: 195,
      acwr: 1.12,
      avgHeartRate: 144,
    );
  }
}
