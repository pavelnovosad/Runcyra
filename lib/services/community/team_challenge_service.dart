import 'dart:async';
import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/team_challenge.dart';
import '../aws/aws_auth_service.dart';
import '../aws/aws_backup_service.dart';
import '../aws/aws_config.dart';
import '../security/spki_pinning_service.dart';
import '../offline/offline_mode_service.dart';

/// Service for managing cooperative team challenges.
///
/// Talks to the AWS-backed API for real-time team challenge data.
/// Falls back to locally cached data when offline or unauthenticated.
class TeamChallengeService {
  TeamChallengeService._();
  static final TeamChallengeService instance = TeamChallengeService._();

  static String get _endpoint => AwsConfig.awsEndpoint;
  static String get _secretKey => AwsConfig.hmacSecretKey;

  static const String _cacheKey = 'team_challenges_cache';

  // ── In-memory state ─────────────────────────────────────────────────────────
  List<TeamChallenge> _challenges = [];
  int _cacheEpoch = 0;
  int get cacheEpoch => _cacheEpoch;
  final StreamController<List<TeamChallenge>> _challengeController =
      StreamController<List<TeamChallenge>>.broadcast();

  /// Clears cached team challenges on sign-out.
  void clearCache() {
    _cacheEpoch++;
    _challenges = [];
    if (!_challengeController.isClosed) {
      _challengeController.add(const <TeamChallenge>[]);
    }
  }

  /// Stream of active challenges — widgets can listen for realtime updates.
  Stream<List<TeamChallenge>> get challengeStream =>
      _challengeController.stream;

  /// Current cached list of challenges.
  List<TeamChallenge> get challenges => List.unmodifiable(_challenges);

  // ── HMAC Signature ──────────────────────────────────────────────────────────
  String _sign(String payload) {
    final key = utf8.encode(_secretKey);
    final bytes = utf8.encode(payload);
    return Hmac(sha256, key).convert(bytes).toString();
  }

  Map<String, String> _headers(String body) {
    final timestamp = DateTime.now().toUtc().toIso8601String();
    final signature = _sign('$timestamp:$body');
    final auth = AwsAuthService.instance;
    return {
      'Content-Type': 'application/json',
      'X-Timestamp': timestamp,
      'X-Signature': signature,
      if (auth.isSignedIn && auth.currentUser != null)
        'X-User-Id': auth.currentUser!.id,
    };
  }

  // ── Fetch active challenges ─────────────────────────────────────────────────

  /// Fetches active team challenges for a given club from the API.
  Future<List<TeamChallenge>> fetchActiveChallenges(String clubId) async {
    final epoch = _cacheEpoch;
    final wipeEpoch = AwsBackupService.instance.wipeEpoch;
    if (OfflineModeService.instance.isOfflineMode || !AwsConfig.isConfigured) {
      final cached =
          await _loadFromCache(
            expectedEpoch: epoch,
            expectedWipeEpoch: wipeEpoch,
          ) ??
          const <TeamChallenge>[];
      if (_cacheEpoch != epoch ||
          AwsBackupService.instance.wipeEpoch != wipeEpoch) {
        return const <TeamChallenge>[];
      }
      _challenges = cached;
      if (!_challengeController.isClosed) {
        _challengeController.add(_challenges);
      }
      return _challenges;
    }
    try {
      final body = jsonEncode({'club_id': clubId});
      final response = await SpkiPinningService.instance.sharedClient
          .post(
            Uri.parse('$_endpoint/api/v1/team-challenges'),
            headers: _headers(body),
            body: body,
          )
          .timeout(const Duration(seconds: 8));
      if (_cacheEpoch != epoch ||
          AwsBackupService.instance.wipeEpoch != wipeEpoch) {
        return const <TeamChallenge>[];
      }

      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body) as List<dynamic>;
        final active = data
            .map((e) => TeamChallenge.fromJson(e as Map<String, dynamic>))
            .where((c) => c.isActive)
            .toList();
        if (_cacheEpoch != epoch ||
            AwsBackupService.instance.wipeEpoch != wipeEpoch) {
          return const <TeamChallenge>[];
        }
        _challenges = active;
        if (!_challengeController.isClosed) {
          _challengeController.add(_challenges);
        }
        await _cacheLocally(
          active,
          expectedEpoch: epoch,
          expectedWipeEpoch: wipeEpoch,
        );
        return _challenges;
      }
    } catch (e) {
      debugPrint('[TeamChallengeService] Fetch error: $e');
    }

    if (_cacheEpoch != epoch ||
        AwsBackupService.instance.wipeEpoch != wipeEpoch) {
      return const <TeamChallenge>[];
    }
    // Fallback: try local cache
    final cached =
        await _loadFromCache(
          expectedEpoch: epoch,
          expectedWipeEpoch: wipeEpoch,
        ) ??
        const <TeamChallenge>[];
    if (_cacheEpoch != epoch ||
        AwsBackupService.instance.wipeEpoch != wipeEpoch) {
      return const <TeamChallenge>[];
    }
    _challenges = cached;
    if (!_challengeController.isClosed) {
      _challengeController.add(_challenges);
    }
    return _challenges;
  }

  // ── Contribute to a challenge ───────────────────────────────────────────────

  /// Records a user's contribution to a team challenge.
  Future<bool> contribute({
    required String challengeId,
    required double value,
    required String displayName,
    String? sessionId,
  }) async {
    final epoch = _cacheEpoch;
    final wipeEpoch = AwsBackupService.instance.wipeEpoch;
    if (OfflineModeService.instance.isOfflineMode || !AwsConfig.isConfigured) {
      final idx = _challenges.indexWhere((c) => c.id == challengeId);
      if (idx >= 0) {
        final old = _challenges[idx];
        _challenges[idx] = TeamChallenge(
          id: old.id,
          clubId: old.clubId,
          title: old.title,
          description: old.description,
          targetValue: old.targetValue,
          currentValue: old.currentValue + value,
          metric: old.metric,
          startsAt: old.startsAt,
          endsAt: old.endsAt,
          createdBy: old.createdBy,
          createdAt: old.createdAt,
          contributions: [
            ...old.contributions,
            ChallengeContribution(
              id: DateTime.now().millisecondsSinceEpoch.toString(),
              challengeId: challengeId,
              userId: 'offline_athlete',
              displayName: displayName,
              value: value,
              sessionId: sessionId,
              contributedAt: DateTime.now(),
            ),
          ],
        );
        if (!_challengeController.isClosed) {
          _challengeController.add(_challenges);
        }
        unawaited(
          _cacheLocally(
            List<TeamChallenge>.of(_challenges),
            expectedEpoch: epoch,
            expectedWipeEpoch: wipeEpoch,
          ),
        );
      }
      return true;
    }

    final auth = AwsAuthService.instance;
    if (!auth.isSignedIn || auth.currentUser == null) {
      debugPrint('[TeamChallengeService] Cannot contribute — not signed in');
      return false;
    }
    final userId = auth.currentUser!.id;

    try {
      final body = jsonEncode({
        'challenge_id': challengeId,
        'user_id': userId,
        'display_name': displayName,
        'value': value,
        'session_id': sessionId,
      });
      final response = await SpkiPinningService.instance.sharedClient
          .post(
            Uri.parse('$_endpoint/api/v1/team-challenges/contribute'),
            headers: _headers(body),
            body: body,
          )
          .timeout(const Duration(seconds: 8));
      if (_cacheEpoch != epoch ||
          AwsBackupService.instance.wipeEpoch != wipeEpoch) {
        return false;
      }

      if (response.statusCode == 200 || response.statusCode == 201) {
        debugPrint('[TeamChallengeService] Contribution recorded: $value');

        // Optimistic update
        final idx = _challenges.indexWhere((c) => c.id == challengeId);
        if (idx >= 0) {
          final old = _challenges[idx];
          _challenges[idx] = TeamChallenge(
            id: old.id,
            clubId: old.clubId,
            title: old.title,
            description: old.description,
            targetValue: old.targetValue,
            currentValue: old.currentValue + value,
            metric: old.metric,
            startsAt: old.startsAt,
            endsAt: old.endsAt,
            createdBy: old.createdBy,
            createdAt: old.createdAt,
            contributions: [
              ...old.contributions,
              ChallengeContribution(
                id: DateTime.now().millisecondsSinceEpoch.toString(),
                challengeId: challengeId,
                userId: userId,
                displayName: displayName,
                value: value,
                sessionId: sessionId,
                contributedAt: DateTime.now(),
              ),
            ],
          );
          if (!_challengeController.isClosed) {
            _challengeController.add(_challenges);
          }
        }
        return true;
      }
    } catch (e) {
      debugPrint('[TeamChallengeService] Contribute error: $e');
    }
    return false;
  }

  // ── Fetch contributions for a challenge ─────────────────────────────────────

  /// Fetches all contributions for a specific challenge.
  Future<List<ChallengeContribution>> fetchContributions(
    String challengeId,
  ) async {
    if (OfflineModeService.instance.isOfflineMode || !AwsConfig.isConfigured) {
      return const [];
    }
    try {
      final body = jsonEncode({'challenge_id': challengeId});
      final response = await SpkiPinningService.instance.sharedClient
          .post(
            Uri.parse('$_endpoint/api/v1/team-challenges/contributions'),
            headers: _headers(body),
            body: body,
          )
          .timeout(const Duration(seconds: 8));

      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body) as List<dynamic>;
        return data
            .map(
              (e) => ChallengeContribution.fromJson(e as Map<String, dynamic>),
            )
            .toList();
      }
    } catch (e) {
      debugPrint('[TeamChallengeService] Contributions fetch error: $e');
    }
    return [];
  }

  // ── Local caching ───────────────────────────────────────────────────────────

  Future<void> _cacheLocally(
    List<TeamChallenge> challenges, {
    int? expectedEpoch,
    int? expectedWipeEpoch,
  }) async {
    final epoch = expectedEpoch ?? _cacheEpoch;
    final wipeEpoch = expectedWipeEpoch ?? AwsBackupService.instance.wipeEpoch;
    if (_cacheEpoch != epoch ||
        AwsBackupService.instance.wipeEpoch != wipeEpoch) {
      return;
    }
    try {
      final encoded = jsonEncode(challenges.map((c) => c.toJson()).toList());
      final prefs = await SharedPreferences.getInstance();
      if (_cacheEpoch != epoch ||
          AwsBackupService.instance.wipeEpoch != wipeEpoch) {
        return;
      }
      await prefs.setString(_cacheKey, encoded);
    } catch (e) {
      debugPrint('[TeamChallengeService] Cache write error: $e');
    }
  }

  Future<List<TeamChallenge>?> _loadFromCache({
    int? expectedEpoch,
    int? expectedWipeEpoch,
  }) async {
    final epoch = expectedEpoch ?? _cacheEpoch;
    final wipeEpoch = expectedWipeEpoch ?? AwsBackupService.instance.wipeEpoch;
    if (_cacheEpoch != epoch ||
        AwsBackupService.instance.wipeEpoch != wipeEpoch) {
      return null;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_cacheEpoch != epoch ||
          AwsBackupService.instance.wipeEpoch != wipeEpoch) {
        return null;
      }
      final raw = prefs.getString(_cacheKey);
      if (raw == null) return null;
      final List<dynamic> data = jsonDecode(raw) as List<dynamic>;
      return data
          .map((e) => TeamChallenge.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (e) {
      debugPrint('[TeamChallengeService] Cache read error: $e');
      return null;
    }
  }

  /// Disposes resources.
  void dispose() {
    _challengeController.close();
  }
}
