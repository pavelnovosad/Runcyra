import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/social/athlete_connection_models.dart';
import '../aws/aws_backup_service.dart';
import '../haptic_service.dart';

/// Service managing athlete connections, discovery, QR code links and live training permissions.
class AthleteConnectionService extends ChangeNotifier {
  static final AthleteConnectionService _instance =
      AthleteConnectionService._internal();
  static AthleteConnectionService get instance => _instance;

  AthleteConnectionService._internal() {
    _initLocalCatalog();
  }

  static const String _prefCacheKey = 'runcyra_cached_connections_v2';

  final List<AthleteProfileSummary> _directory = [];
  final Map<String, AthleteConnection> _activeConnections = {};

  bool _initialized = false;
  int _cacheEpoch = 0;
  int get cacheEpoch => _cacheEpoch;

  /// Initialize local catalog from local cache
  Future<void> init(String currentUserId) async {
    if (_initialized) return;
    final epoch = _cacheEpoch;
    final wipeEpoch = AwsBackupService.instance.wipeEpoch;
    _initLocalCatalog();
    await _loadFromLocalCache(
      expectedEpoch: epoch,
      expectedWipeEpoch: wipeEpoch,
    );
    if (_cacheEpoch != epoch ||
        AwsBackupService.instance.wipeEpoch != wipeEpoch) {
      return;
    }
    _initialized = true;
  }

  void _initLocalCatalog() {
    // Zero fake data: catalog starts empty and is populated strictly from real local cache or remote sync.
  }

  @visibleForTesting
  void seedForTesting(List<AthleteProfileSummary> testAthletes) {
    _directory.clear();
    _directory.addAll(testAthletes);
    notifyListeners();
  }

  /// Returns athletes currently followed by the current user
  List<AthleteProfileSummary> getFollowing(String currentUserId) {
    return _directory.where((a) => a.isFollowing).toList();
  }

  /// Returns athletes who are following the current user
  List<AthleteProfileSummary> getFollowers(String currentUserId) {
    return _directory.where((a) => a.isFollower).toList();
  }

  /// Search athletes by full name, handle or athletic club (case-insensitive)
  List<AthleteProfileSummary> searchAthletes(String query) {
    final clean = query.trim().toLowerCase();
    if (clean.isEmpty) return List.unmodifiable(_directory);

    return _directory.where((athlete) {
      final nameMatch = athlete.name.toLowerCase().contains(clean);
      final handleMatch = athlete.handle.toLowerCase().contains(clean);
      final clubMatch = athlete.club?.toLowerCase().contains(clean) ?? false;
      return nameMatch || handleMatch || clubMatch;
    }).toList();
  }

  /// Toggle or follow athlete with instant zero-lag local state update
  Future<void> followAthlete(
    String currentUserId,
    String targetId, {
    bool bidirectional = false,
  }) async {
    HapticService.medium();

    final index = _directory.indexWhere((a) => a.userId == targetId);
    final target = index != -1
        ? _directory[index]
        : AthleteProfileSummary(
            userId: targetId,
            name: 'Běžec na oválu',
            handle: '@athlete',
          );

    final connId = 'conn_${currentUserId}_$targetId';
    final updated = target.copyWith(
      connectionStatus: target.isPrivate
          ? AthleteConnectionStatus.pending
          : AthleteConnectionStatus.accepted,
      connectionId: connId,
      canViewLiveTraining: true,
      isFollower: bidirectional ? true : target.isFollower,
    );

    if (index != -1) {
      _directory[index] = updated;
    } else {
      _directory.add(updated);
    }

    _activeConnections[targetId] = AthleteConnection(
      id: connId,
      requesterId: currentUserId,
      targetId: targetId,
      status: updated.connectionStatus!,
      canViewLiveTraining: true,
      createdAt: DateTime.now(),
    );

    notifyListeners();
    unawaited(_saveToLocalCache());
  }

  /// Unfollow an athlete
  Future<void> unfollowAthlete(String currentUserId, String targetId) async {
    HapticService.selection();

    final index = _directory.indexWhere((a) => a.userId == targetId);
    if (index != -1) {
      _directory[index] = _directory[index].copyWith(
        resetConnectionStatus: true,
        resetConnectionId: true,
      );
    }
    _activeConnections.remove(targetId);

    notifyListeners();
    unawaited(_saveToLocalCache());
  }

  /// Remove a follower
  Future<void> removeFollower(String currentUserId, String followerId) async {
    HapticService.selection();

    final index = _directory.indexWhere((a) => a.userId == followerId);
    if (index != -1) {
      _directory[index] = _directory[index].copyWith(isFollower: false);
    }

    notifyListeners();
    unawaited(_saveToLocalCache());
  }

  /// Update permission for a follower/friend to view live training
  Future<void> updateLivePermission(
    String connectionIdOrUserId,
    bool canView,
  ) async {
    HapticService.selection();

    // Update in directory
    for (int i = 0; i < _directory.length; i++) {
      if (_directory[i].connectionId == connectionIdOrUserId ||
          _directory[i].userId == connectionIdOrUserId) {
        _directory[i] = _directory[i].copyWith(canViewLiveTraining: canView);
      }
    }

    // Update active connection
    for (final key in _activeConnections.keys) {
      if (_activeConnections[key]!.id == connectionIdOrUserId ||
          _activeConnections[key]!.targetId == connectionIdOrUserId ||
          _activeConnections[key]!.requesterId == connectionIdOrUserId) {
        _activeConnections[key] = _activeConnections[key]!.copyWith(
          canViewLiveTraining: canView,
        );
      }
    }

    notifyListeners();
    unawaited(_saveToLocalCache());
  }

  /// Returns user IDs of followers who are accepted and allowed to watch live runs.
  ///
  /// Used by push notifications to broadcast starting run.
  Future<List<String>> getLiveEligibleFollowerIds(String myUserId) async {
    return _directory
        .where((a) => a.isFollower && a.canViewLiveTraining)
        .map((a) => a.userId)
        .toList();
  }

  /// Returns user IDs of athletes I follow who permitted me to view their live runs.
  ///
  /// Used to filter Presence counter `Live Training (X)`.
  Future<List<String>> getLiveEligibleFollowingIds(String myUserId) async {
    return _directory
        .where((a) => a.isFollowing && a.canViewLiveTraining)
        .map((a) => a.userId)
        .toList();
  }

  /// Immediate stadium QR code connection.
  ///
  /// Parses `runcyra://athlete/{userId}` and creates an instant connection.
  Future<AthleteProfileSummary?> connectViaQr(
    String currentUserId,
    String qrPayload,
  ) async {
    final targetId = _extractUserIdFromQr(qrPayload);
    if (targetId == null || targetId.isEmpty || targetId == currentUserId) {
      return null;
    }

    HapticService.success();
    await followAthlete(currentUserId, targetId, bidirectional: true);

    return _directory.firstWhere(
      (a) => a.userId == targetId,
      orElse: () => AthleteProfileSummary(
        userId: targetId,
        name: 'Nový přítel ze stadionu',
        handle: '@bezec',
        connectionStatus: AthleteConnectionStatus.accepted,
        isFollower: true,
      ),
    );
  }

  /// Generates the QR payload string for a given user ID
  String generateQrPayload(String userId) {
    return 'runcyra://athlete/$userId';
  }

  /// Generates shareable web link
  String generateShareableProfileUrl(String userId) {
    return 'https://runcyra.app/athlete/$userId';
  }

  String? _extractUserIdFromQr(String payload) {
    final trimmed = payload.trim();
    if (trimmed.startsWith('runcyra://athlete/')) {
      return trimmed.replaceFirst('runcyra://athlete/', '').split('?').first;
    }
    if (trimmed.startsWith('https://runcyra.app/athlete/')) {
      return trimmed
          .replaceFirst('https://runcyra.app/athlete/', '')
          .split('?')
          .first;
    }
    if (trimmed.startsWith('athlete:')) {
      return trimmed.replaceFirst('athlete:', '');
    }
    // Direct userId fallback
    if (trimmed.isNotEmpty && !trimmed.contains('://')) {
      return trimmed;
    }
    return null;
  }

  Future<void> _loadFromLocalCache({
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
      final prefs = await SharedPreferences.getInstance();
      if (_cacheEpoch != epoch ||
          AwsBackupService.instance.wipeEpoch != wipeEpoch) {
        return;
      }
      // Purge legacy v1 cache key that contained fake demo connections
      await prefs.remove('runcyra_cached_connections_v1');
      if (_cacheEpoch != epoch ||
          AwsBackupService.instance.wipeEpoch != wipeEpoch) {
        return;
      }

      final list = prefs.getStringList(_prefCacheKey);
      if (list != null && list.isNotEmpty) {
        for (final item in list) {
          if (_cacheEpoch != epoch ||
              AwsBackupService.instance.wipeEpoch != wipeEpoch) {
            return;
          }
          try {
            if (item.startsWith('{')) {
              final json = jsonDecode(item) as Map<String, dynamic>;
              final summary = AthleteProfileSummary.fromJson(json);
              // Filter out legacy default demo connections
              if (summary.userId.startsWith('demo_') &&
                  (summary.connectionId == 'conn_petr' ||
                      summary.connectionId == 'conn_tereza' ||
                      summary.connectionId == 'conn_jakub')) {
                continue;
              }
              final index = _directory.indexWhere(
                (a) => a.userId == summary.userId,
              );
              if (index != -1) {
                _directory[index] = summary;
              } else {
                _directory.add(summary);
              }
              if (summary.connectionStatus != null &&
                  summary.connectionId != null) {
                _activeConnections[summary.userId] = AthleteConnection(
                  id: summary.connectionId!,
                  requesterId: 'current_user',
                  targetId: summary.userId,
                  status: summary.connectionStatus!,
                  canViewLiveTraining: summary.canViewLiveTraining,
                  createdAt: DateTime.now(),
                );
              }
            }
          } catch (e) {
            debugPrint(
              '[AthleteConnectionService] Error reading cached item: $e',
            );
          }
        }
      }
    } catch (e) {
      debugPrint('[AthleteConnectionService] Error reading cache: $e');
    }
  }

  Future<void> _saveToLocalCache({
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
      final list = _directory
          .where((a) => a.isFollowing || a.isFollower || a.isPending)
          .map((a) => jsonEncode(a.toJson()))
          .toList();
      final prefs = await SharedPreferences.getInstance();
      if (_cacheEpoch != epoch ||
          AwsBackupService.instance.wipeEpoch != wipeEpoch) {
        return;
      }
      await prefs.setStringList(_prefCacheKey, list);
    } catch (e) {
      debugPrint('[AthleteConnectionService] Error writing cache: $e');
    }
  }

  /// Clears cached social directory, active connections, and initialized flag on sign-out.
  void clearCache() {
    _cacheEpoch++;
    _directory.clear();
    _activeConnections.clear();
    _initialized = false;
    notifyListeners();
  }

  @visibleForTesting
  void resetForTesting({bool withTestData = true}) {
    _cacheEpoch++;
    _directory.clear();
    _activeConnections.clear();
    _initialized = false;
    if (withTestData) {
      _directory.addAll(const [
        AthleteProfileSummary(
          userId: 'demo_petr',
          name: 'Petr Svoboda',
          handle: '@petr_svoboda',
          club: 'Dukla Praha',
        ),
        AthleteProfileSummary(
          userId: 'demo_tereza',
          name: 'Tereza Dvořáková',
          handle: '@tereza_dvorak',
          club: 'SK Čtyři Dvory',
        ),
        AthleteProfileSummary(
          userId: 'demo_jakub',
          name: 'Jakub Král',
          handle: '@jakub_kral',
          club: 'Olymp Praha',
        ),
        AthleteProfileSummary(
          userId: 'demo_martin',
          name: 'Martin Veselý',
          handle: '@martin_vesely',
          club: 'USK Praha',
        ),
        AthleteProfileSummary(
          userId: 'demo_eliska',
          name: 'Eliška Novotná',
          handle: '@eliska_run',
          club: 'TJ Sokol Kolín',
        ),
        AthleteProfileSummary(
          userId: 'demo_david',
          name: 'David Černý',
          handle: '@david_cerny',
          club: 'AK Škodovka Plzeň',
        ),
      ]);
    }
    notifyListeners();
  }
}
