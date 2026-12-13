import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/game_leaderboard.dart';
import '../models/game_mode_athlete.dart';
import '../models/user_profile.dart';
import 'aws/aws_backup_service.dart';
import 'sync/aws_sync_service.dart';

class LeaderboardFilters {
  final String? ageGroup;
  final String? regionCode;
  final String? performanceTier;

  const LeaderboardFilters({
    this.ageGroup,
    this.regionCode,
    this.performanceTier,
  });

  bool get isEmpty =>
      ageGroup == null && regionCode == null && performanceTier == null;
}

class GameLeaderboardService {
  static const String _cacheKey = 'game_mode_leaderboard_cache_v2';
  static GameLeaderboardSnapshot? _snapshotCache;

  static void clearCache() {
    _snapshotCache = null;
  }

  Future<SharedPreferences> _prefs() {
    return SharedPreferences.getInstance();
  }

  Future<GameLeaderboardSnapshot> getSnapshot({
    required UserProfile profile,
    required GameModeAthlete athlete,
    LeaderboardFilters? filters,
  }) async {
    final currentUser = _buildCurrentUserEntry(
      profile: profile,
      athlete: athlete,
    );

    // 1. Background Side-Effect: Securely sync current athlete and profile progress to AWS DynamoDB
    unawaited(AwsSyncService.instance.syncAthleteState());
    unawaited(
      AwsSyncService.instance.reportLeaderboardStats(
        prestige: athlete.prestige,
        fans: athlete.fans,
      ),
    );

    GameLeaderboardSnapshot rawSnapshot;

    // 2. Fetch Live online rankings directly from AWS Serverless API Gateway
    try {
      final liveRaw = await AwsSyncService.instance.fetchGlobalLeaderboard();
      if (liveRaw.isNotEmpty) {
        // The server no longer publishes user ids, only an opaque ref, so this
        // is how the athlete finds themselves in the table.
        final myRef = await AwsSyncService.instance.currentUserRef(
          currentUser.userId,
        );
        final List<GameLeaderboardEntry> liveEntries = liveRaw.map((item) {
          final ref = item['user_ref']?.toString() ?? '';
          final isMe = ref.isNotEmpty && ref == myRef;
          return GameLeaderboardEntry(
            // Deliberately not an identifier: everything downstream selects the
            // athlete through isCurrentUser.
            userId: '',
            rank: item['rank'] as int?,
            displayName:
                item['display_name']?.toString() ?? 'Anonymous Athlete',
            level: item['career_level'] as int? ?? 1,
            xp: item['xp'] as int? ?? 0,
            regionLabel: (item['is_pro'] == true || item['is_pro'] == 1)
                ? 'PRO Member'
                : 'Elite Athlete',
            focusEvent: item['focus_event']?.toString() ?? '100m',
            overall: item['fans'] as int? ?? item['prestige'] as int? ?? 0,
            bestByEvent: const <String, double>{},
            trend: 0,
            isCurrentUser: isMe,
            ageGroup: item['age_group']?.toString() ?? '30-39',
            regionCode: item['region_code']?.toString() ?? 'CZ',
            performanceTier:
                item['performance_tier']?.toString() ?? 'Developing',
          );
        }).toList();

        final liveSnapshot = GameLeaderboardSnapshot(
          hasRemoteData: true,
          isCached: false,
          status: 'synced',
          seasonLabel: 'Season 1',
          message: 'Live AWS rankings synced.',
          lastUpdated: DateTime.now(),
          windowRadius: 100,
          currentUser: currentUser,
          top200: liveEntries,
          aroundUser: liveEntries.take(5).toList(),
        );

        // Cache the live snapshot for offline-first backup support
        _snapshotCache = liveSnapshot;
        unawaited(cacheSnapshot(liveSnapshot));

        rawSnapshot = _mergeCurrentUser(
          snapshot: liveSnapshot,
          currentUser: currentUser,
        );
      } else {
        rawSnapshot = await _getFallbackSnapshot(currentUser);
      }
    } catch (e) {
      debugPrint("AWS Online Leaderboards offline fallback: $e");
      rawSnapshot = await _getFallbackSnapshot(currentUser);
    }

    // Apply segmented filtering and local re-ranking if filters are specified
    if (filters != null && !filters.isEmpty) {
      rawSnapshot = _applyLeaderboardSegmentFilters(
        rawSnapshot,
        filters,
        currentUser,
      );
    }

    return rawSnapshot;
  }

  Future<GameLeaderboardSnapshot> _getFallbackSnapshot(
    GameLeaderboardEntry currentUser,
  ) async {
    final cachedSnapshot = _snapshotCache;
    if (cachedSnapshot != null) {
      return _mergeCurrentUser(
        snapshot: _sanitizeSnapshot(cachedSnapshot),
        currentUser: currentUser,
      );
    }

    final prefs = await _prefs();
    final raw = prefs.getString(_cacheKey);
    if (raw == null) {
      return GameLeaderboardSnapshot.pending(currentUser: currentUser);
    }

    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final snapshot = GameLeaderboardSnapshot.fromJson(decoded);
      _snapshotCache = snapshot;
      return _mergeCurrentUser(snapshot: snapshot, currentUser: currentUser);
    } catch (_) {
      return GameLeaderboardSnapshot.pending(currentUser: currentUser);
    }
  }

  GameLeaderboardSnapshot _applyLeaderboardSegmentFilters(
    GameLeaderboardSnapshot snapshot,
    LeaderboardFilters filters,
    GameLeaderboardEntry currentUser,
  ) {
    // Helper to check match
    bool matches(GameLeaderboardEntry entry) {
      if (filters.ageGroup != null && entry.ageGroup != filters.ageGroup) {
        return false;
      }
      if (filters.regionCode != null &&
          entry.regionCode != filters.regionCode) {
        return false;
      }
      if (filters.performanceTier != null &&
          entry.performanceTier != filters.performanceTier) {
        return false;
      }
      return true;
    }

    // Filter list
    final filteredTop200 = snapshot.top200.where(matches).toList();
    final filteredAroundUser = snapshot.aroundUser.where(matches).toList();

    // Re-rank items sequentially
    final reRankedTop200 = <GameLeaderboardEntry>[];
    for (int i = 0; i < filteredTop200.length; i++) {
      reRankedTop200.add(filteredTop200[i].copyWith(rank: i + 1));
    }

    final reRankedAroundUser = <GameLeaderboardEntry>[];
    for (int i = 0; i < filteredAroundUser.length; i++) {
      reRankedAroundUser.add(filteredAroundUser[i].copyWith(rank: i + 1));
    }

    // Find current user's new rank in this segment
    final myEntryIndex = reRankedTop200.indexWhere(
      (entry) => entry.userId == currentUser.userId || entry.isCurrentUser,
    );
    final GameLeaderboardEntry reRankedCurrentUser = currentUser.copyWith(
      rank: myEntryIndex != -1 ? myEntryIndex + 1 : null,
      ageGroup: currentUser.ageGroup,
      regionCode: currentUser.regionCode,
      performanceTier: currentUser.performanceTier,
    );

    return snapshot.copyWith(
      currentUser: reRankedCurrentUser,
      top200: reRankedTop200,
      aroundUser: reRankedAroundUser.isEmpty
          ? <GameLeaderboardEntry>[reRankedCurrentUser]
          : reRankedAroundUser,
      message: 'Segmented rankings applied locally.',
    );
  }

  Future<void> cacheSnapshot(GameLeaderboardSnapshot snapshot) async {
    final prefs = await _prefs();
    await prefs.setString(_cacheKey, jsonEncode(snapshot.toJson()));
    _snapshotCache = snapshot;
    AwsBackupService.instance.scheduleSync();
  }

  GameLeaderboardSnapshot _mergeCurrentUser({
    required GameLeaderboardSnapshot snapshot,
    required GameLeaderboardEntry currentUser,
  }) {
    final mergedTop200 = snapshot.top200.map((entry) {
      if (entry.userId == currentUser.userId || entry.isCurrentUser) {
        return currentUser.copyWith(
          rank: entry.rank,
          trend: entry.trend,
          ageGroup: entry.ageGroup,
          regionCode: entry.regionCode,
          performanceTier: entry.performanceTier,
        );
      }
      return entry;
    }).toList();

    final mergedAroundUser = snapshot.aroundUser.map((entry) {
      if (entry.userId == currentUser.userId || entry.isCurrentUser) {
        return currentUser.copyWith(
          rank: entry.rank,
          trend: entry.trend,
          ageGroup: entry.ageGroup,
          regionCode: entry.regionCode,
          performanceTier: entry.performanceTier,
        );
      }
      return entry;
    }).toList();

    final rankFromTop = mergedTop200
        .where(
          (entry) => entry.userId == currentUser.userId || entry.isCurrentUser,
        )
        .map((entry) => entry.rank)
        .whereType<int>()
        .cast<int?>()
        .toList();
    final rankFromAround = mergedAroundUser
        .where(
          (entry) => entry.userId == currentUser.userId || entry.isCurrentUser,
        )
        .map((entry) => entry.rank)
        .whereType<int>()
        .cast<int?>()
        .toList();

    final mergedCurrentUser = currentUser.copyWith(
      rank: rankFromTop.isNotEmpty
          ? rankFromTop.first
          : rankFromAround.isNotEmpty
          ? rankFromAround.first
          : null,
    );

    return snapshot.copyWith(
      currentUser: mergedCurrentUser,
      top200: mergedTop200,
      aroundUser: mergedAroundUser.isEmpty
          ? <GameLeaderboardEntry>[mergedCurrentUser]
          : mergedAroundUser,
    );
  }

  GameLeaderboardSnapshot _sanitizeSnapshot(GameLeaderboardSnapshot snapshot) {
    final sanitizedTop200 = snapshot.top200
        .where(_isUsableRemoteEntry)
        .take(200)
        .toList();
    final sanitizedAroundUser = snapshot.aroundUser
        .where(_isUsableRemoteEntry)
        .toList();

    if (sanitizedTop200.isEmpty && sanitizedAroundUser.isEmpty) {
      return snapshot.copyWith(
        hasRemoteData: false,
        isCached: false,
        status: 'pending',
        message:
            'Multiplayer leaderboard is ready for backend sync, but no valid live player rows have been delivered yet.',
      );
    }

    return snapshot.copyWith(
      hasRemoteData: true,
      top200: sanitizedTop200,
      aroundUser: sanitizedAroundUser,
    );
  }

  bool _isUsableRemoteEntry(GameLeaderboardEntry entry) {
    return entry.userId.trim().isNotEmpty &&
        entry.displayName.trim().isNotEmpty;
  }

  GameLeaderboardEntry _buildCurrentUserEntry({
    required UserProfile profile,
    required GameModeAthlete athlete,
  }) {
    final stableId = profile.createdAt.microsecondsSinceEpoch.toString();
    final displayName = profile.name.trim().isEmpty
        ? 'You'
        : profile.name.trim();

    return GameLeaderboardEntry(
      userId: stableId,
      rank: null,
      displayName: displayName,
      level: profile.level,
      xp: profile.totalXp,
      regionLabel: 'Local profile',
      focusEvent: athlete.focusEvent,
      overall: athlete.overall,
      bestByEvent: athlete.bestMetricByEvent(),
      trend: 0,
      isCurrentUser: true,
      ageGroup: '30-39', // Standard default, will be overwritten by live sync
      regionCode: 'CZ',
      performanceTier: 'Developing',
    );
  }
}
