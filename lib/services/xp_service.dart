import 'dart:async';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/nutrition_models.dart';
import '../models/training_session.dart';
import '../models/xp_transaction.dart';
import '../models/user_profile.dart';
import 'nutrition/nutrition_service.dart';
import 'aws/aws_backup_service.dart';
import 'training/training_service.dart';
import 'effects/celebration_service.dart';

class _XpBatchContext {
  _XpBatchContext({
    required this.profile,
    required this.remainingUnlocksToday,
    required this.wipeEpoch,
    required this.profileEpoch,
  }) : unlockedChallenges = profile.unlockedChallenges.toSet(),
       nowMicros = DateTime.now().microsecondsSinceEpoch;

  final UserProfile profile;
  final Set<String> unlockedChallenges;
  final int wipeEpoch;
  final int profileEpoch;
  int remainingUnlocksToday;
  int unlocksUsed = 0;
  int nowMicros;
  final List<XpTransaction> pendingTransactions = [];
  final List<String> pendingUnlocks = [];

  int nextIdStamp() => ++nowMicros;
}

class XpService {
  final UserProfileService _profileService;
  final TrainingService _trainingService;

  XpService(this._profileService, this._trainingService);

  static const int _dailyChallengeUnlockLimit = 5;
  static final RegExp _trailingIntRegex = RegExp(r'_(\d+)$');
  static final RegExp _nonAlnumRegex = RegExp(r'[^a-z0-9]+');
  static final RegExp _multiUnderscoreRegex = RegExp(r'_+');
  static final RegExp _edgeUnderscoreRegex = RegExp(r'^_|_$');
  static final Map<String, List<({Challenge challenge, int target})>>
  _seriesIndex = _buildSeriesIndex();

  static Map<String, List<({Challenge challenge, int target})>>
  _buildSeriesIndex() {
    final index = <String, List<({Challenge challenge, int target})>>{};
    for (final challenge in AppChallenges.all) {
      final match = _trailingIntRegex.firstMatch(challenge.id);
      if (match == null) continue;
      final target = int.tryParse(match.group(1) ?? '');
      if (target == null) continue;
      final prefix = challenge.id.substring(0, match.start);
      (index[prefix] ??= []).add((challenge: challenge, target: target));
    }
    for (final list in index.values) {
      list.sort((a, b) => a.target.compareTo(b.target));
    }
    return index;
  }

  _XpBatchContext? _activeBatch;

  bool _isEpochCurrent(int wipeEpoch, int profileEpoch) =>
      AwsBackupService.instance.wipeEpoch == wipeEpoch &&
      UserProfileService.cacheEpoch == profileEpoch;

  Future<void> _flushBatch(_XpBatchContext batch) async {
    if (!_isEpochCurrent(batch.wipeEpoch, batch.profileEpoch)) return;
    await _profileService.applyXpBatch(
      transactions: batch.pendingTransactions,
      unlockedChallenges: batch.pendingUnlocks,
      expectedEpoch: batch.profileEpoch,
      expectedWipeEpoch: batch.wipeEpoch,
    );
    if (!_isEpochCurrent(batch.wipeEpoch, batch.profileEpoch)) return;
    if (batch.unlocksUsed > 0) {
      final prefs = await SharedPreferences.getInstance();
      if (!_isEpochCurrent(batch.wipeEpoch, batch.profileEpoch)) return;
      final today = _ymd(DateTime.now());
      final storedDay = prefs.getString('challenge_unlock_day') ?? '';
      final baseUsed = storedDay == today
          ? (prefs.getInt('challenge_unlock_used') ?? 0)
          : 0;
      if (storedDay != today) {
        await prefs.setString('challenge_unlock_day', today);
        if (!_isEpochCurrent(batch.wipeEpoch, batch.profileEpoch)) return;
      }
      await prefs.setInt('challenge_unlock_used', baseUsed + batch.unlocksUsed);
      if (!_isEpochCurrent(batch.wipeEpoch, batch.profileEpoch)) return;
      AwsBackupService.instance.scheduleSync(
        expectedWipeEpoch: batch.wipeEpoch,
      );
    }
  }

  Future<void> processNewWorkout(
    TrainingSession newSession, {
    List<TrainingSession>? allSessionsOverride,
    int? expectedWipeEpoch,
    int? expectedProfileEpoch,
  }) => processNewWorkoutsBatch(
    [newSession],
    allSessionsOverride: allSessionsOverride,
    expectedWipeEpoch: expectedWipeEpoch,
    expectedProfileEpoch: expectedProfileEpoch,
  );

  /// Processes XP transactions, streaks, PRs, and global challenge checks for
  /// one or more newly saved workouts with a single profile write.
  Future<void> processNewWorkoutsBatch(
    List<TrainingSession> newSessions, {
    List<TrainingSession>? allSessionsOverride,
    int? expectedWipeEpoch,
    int? expectedProfileEpoch,
  }) async {
    if (newSessions.isEmpty) return;
    final wipeEpoch = expectedWipeEpoch ?? AwsBackupService.instance.wipeEpoch;
    final profileEpoch = expectedProfileEpoch ?? UserProfileService.cacheEpoch;
    if (!_isEpochCurrent(wipeEpoch, profileEpoch)) return;

    final profileFuture = _profileService.getProfile();
    final sessionsFuture = allSessionsOverride != null
        ? Future.value(allSessionsOverride)
        : _trainingService.getAllTrainingSessions();
    final remainingFuture = _remainingUnlocksToday(
      expectedWipeEpoch: wipeEpoch,
      expectedProfileEpoch: profileEpoch,
    );
    final loaded = await Future.wait([
      profileFuture,
      sessionsFuture,
      remainingFuture,
    ]);
    if (!_isEpochCurrent(wipeEpoch, profileEpoch)) return;
    final profile = loaded[0] as UserProfile;
    final sessions = loaded[1] as List<TrainingSession>;
    final remainingUnlocks = loaded[2] as int;

    final batch = _XpBatchContext(
      profile: profile,
      remainingUnlocksToday: remainingUnlocks,
      wipeEpoch: wipeEpoch,
      profileEpoch: profileEpoch,
    );
    _activeBatch = batch;
    try {
      final now = DateTime.now();
      for (var i = 0; i < newSessions.length; i++) {
        batch.pendingTransactions.add(
          XpTransaction(
            id: '${batch.nextIdStamp()}_workout',
            amount: 10,
            title: 'Workout Completed',
            timestamp: now,
            type: XpTransactionType.workout,
          ),
        );
      }

      int? dailyStreak;
      int? weeklyStreak;
      if (sessions.isNotEmpty) {
        dailyStreak = _calculateDailyStreak(sessions);
        weeklyStreak = _calculateWeeklyStreak(sessions);
        final dayCounts = <int, int>{};
        final weekCounts = <int, int>{};
        for (final sess in sessions) {
          final d = sess.dateTime;
          final dayKey = d.year * 10000 + d.month * 100 + d.day;
          dayCounts[dayKey] = (dayCounts[dayKey] ?? 0) + 1;
          final ws = DateTime(d.year, d.month, d.day - (d.weekday - 1));
          final weekKey = ws.year * 10000 + ws.month * 100 + ws.day;
          weekCounts[weekKey] = (weekCounts[weekKey] ?? 0) + 1;
        }
        for (final newSession in newSessions) {
          final d = newSession.dateTime;
          final dayKey = d.year * 10000 + d.month * 100 + d.day;
          if (dailyStreak > 0 &&
              dailyStreak % 5 == 0 &&
              (dayCounts[dayKey] ?? 0) == 1) {
            CelebrationService.instance.trigger(
              CelebrationType.streakMilestone,
            );
            batch.pendingTransactions.add(
              XpTransaction(
                id: '${batch.nextIdStamp()}_daily_$dailyStreak',
                amount: 50,
                title: '$dailyStreak Day Streak!',
                timestamp: now,
                type: XpTransactionType.dailyStreak,
              ),
            );
          }

          final ws = DateTime(d.year, d.month, d.day - (d.weekday - 1));
          final weekKey = ws.year * 10000 + ws.month * 100 + ws.day;
          if (weeklyStreak > 1 && (weekCounts[weekKey] ?? 0) == 1) {
            CelebrationService.instance.trigger(
              CelebrationType.streakMilestone,
            );
            batch.pendingTransactions.add(
              XpTransaction(
                id: '${batch.nextIdStamp()}_weekly_$weeklyStreak',
                amount: 50,
                title: '$weeklyStreak Week Streak!',
                timestamp: now,
                type: XpTransactionType.weeklyStreak,
              ),
            );
          }

          await _checkPersonalRecords(newSession, profile);
        }
      }

      await updateGlobalChallenges(
        includeNutrition: true,
        profileOverride: profile,
        sessionsOverride: sessions,
        dailyStreakOverride: dailyStreak,
        weeklyStreakOverride: weeklyStreak,
        expectedWipeEpoch: wipeEpoch,
        expectedProfileEpoch: profileEpoch,
      );
      if (!_isEpochCurrent(wipeEpoch, profileEpoch)) return;
      await _flushBatch(batch);
    } finally {
      _activeBatch = null;
    }
  }

  static Timer? _nutritionChallengeDebounceTimer;

  /// Cancels any pending debounced nutrition challenge sync (e.g. on sign-out).
  static void cancelPendingNutritionChallengeSync() {
    _nutritionChallengeDebounceTimer?.cancel();
    _nutritionChallengeDebounceTimer = null;
  }

  /// Schedules a coalesced, non-blocking nutrition-only challenge evaluation so
  /// rapid water taps or back-to-back meal logs do not block the UI.
  static void scheduleNutritionChallengeSync({
    Duration delay = const Duration(milliseconds: 350),
  }) {
    NutritionService.onCacheCleared = cancelPendingNutritionChallengeSync;
    final wipeEpoch = AwsBackupService.instance.wipeEpoch;
    final profileEpoch = UserProfileService.cacheEpoch;
    final nutritionEpoch = NutritionService.cacheEpoch;
    _nutritionChallengeDebounceTimer?.cancel();
    _nutritionChallengeDebounceTimer = Timer(delay, () {
      _nutritionChallengeDebounceTimer = null;
      if (wipeEpoch != AwsBackupService.instance.wipeEpoch ||
          profileEpoch != UserProfileService.cacheEpoch ||
          nutritionEpoch != NutritionService.cacheEpoch) {
        return;
      }
      unawaited(
        XpService(
          UserProfileService(),
          TrainingService(),
        ).updateNutritionChallengesOnly(
          expectedWipeEpoch: wipeEpoch,
          expectedProfileEpoch: profileEpoch,
        ),
      );
    });
  }

  /// Evaluates ONLY nutrition challenges without loading training sessions.
  /// Short-circuits before reading the user profile or nutrition shards when
  /// the daily unlock cap (5/day) is already exhausted.
  Future<void> updateNutritionChallengesOnly({
    UserProfile? profileOverride,
    int? expectedWipeEpoch,
    int? expectedProfileEpoch,
  }) async {
    final ownsBatch = _activeBatch == null;
    final wipeEpoch =
        expectedWipeEpoch ??
        _activeBatch?.wipeEpoch ??
        AwsBackupService.instance.wipeEpoch;
    final profileEpoch =
        expectedProfileEpoch ??
        _activeBatch?.profileEpoch ??
        UserProfileService.cacheEpoch;
    if (!_isEpochCurrent(wipeEpoch, profileEpoch)) return;

    final remainingUnlocks = ownsBatch
        ? await _remainingUnlocksToday(
            expectedWipeEpoch: wipeEpoch,
            expectedProfileEpoch: profileEpoch,
          )
        : _activeBatch!.remainingUnlocksToday;
    if (remainingUnlocks <= 0 || !_isEpochCurrent(wipeEpoch, profileEpoch)) {
      return;
    }

    final profile =
        profileOverride ??
        _activeBatch?.profile ??
        await _profileService.getProfile();
    if (!_isEpochCurrent(wipeEpoch, profileEpoch)) return;

    _XpBatchContext? localBatch;
    if (ownsBatch) {
      localBatch = _XpBatchContext(
        profile: profile,
        remainingUnlocksToday: remainingUnlocks,
        wipeEpoch: wipeEpoch,
        profileEpoch: profileEpoch,
      );
      _activeBatch = localBatch;
    }

    try {
      await _unlockNutritionChallenges();
    } finally {
      if (ownsBatch && localBatch != null) {
        await _flushBatch(localBatch);
        _activeBatch = null;
      }
    }
  }

  /// Evaluates challenges that depend on global profile status rather than a specific session.
  /// Call this after manual PR entries or level-up events.
  Future<void> updateGlobalChallenges({
    bool includeNutrition = false,
    UserProfile? profileOverride,
    List<TrainingSession>? sessionsOverride,
    int? dailyStreakOverride,
    int? weeklyStreakOverride,
    int? expectedWipeEpoch,
    int? expectedProfileEpoch,
  }) async {
    final ownsBatch = _activeBatch == null;
    final wipeEpoch =
        expectedWipeEpoch ??
        _activeBatch?.wipeEpoch ??
        AwsBackupService.instance.wipeEpoch;
    final profileEpoch =
        expectedProfileEpoch ??
        _activeBatch?.profileEpoch ??
        UserProfileService.cacheEpoch;
    if (!_isEpochCurrent(wipeEpoch, profileEpoch)) return;

    final profile =
        profileOverride ??
        _activeBatch?.profile ??
        await _profileService.getProfile();
    if (!_isEpochCurrent(wipeEpoch, profileEpoch)) return;
    final sessions =
        sessionsOverride ?? await _trainingService.getAllTrainingSessions();
    if (!_isEpochCurrent(wipeEpoch, profileEpoch)) return;

    _XpBatchContext? localBatch;
    if (ownsBatch) {
      final remainingUnlocks = await _remainingUnlocksToday(
        expectedWipeEpoch: wipeEpoch,
        expectedProfileEpoch: profileEpoch,
      );
      if (!_isEpochCurrent(wipeEpoch, profileEpoch)) return;
      localBatch = _XpBatchContext(
        profile: profile,
        remainingUnlocksToday: remainingUnlocks,
        wipeEpoch: wipeEpoch,
        profileEpoch: profileEpoch,
      );
      _activeBatch = localBatch;
    }

    try {
      final dailyStreak =
          dailyStreakOverride ?? _calculateDailyStreak(sessions);
      final weeklyStreak =
          weeklyStreakOverride ?? _calculateWeeklyStreak(sessions);

      final totalSessions = sessions.length;
      final totalDistanceKm = sessions.fold<double>(
        0.0,
        (sum, s) => sum + s.distance,
      );
      final totalElevationM = sessions.fold<double>(
        0.0,
        (sum, s) => sum + (s.elevationGain ?? 0),
      );

      // PR Count Check (Goal Hunter)
      final prCount =
          profile.xpHistory
              .where((t) => t.type == XpTransactionType.personalRecord)
              .length +
          (_activeBatch?.pendingTransactions
                  .where((t) => t.type == XpTransactionType.personalRecord)
                  .length ??
              0);
      await _unlockSeriesNextTier(
        seriesPrefix: 'pr_total',
        currentValue: prCount,
        xpBase: 30,
        xpPerTier: 10,
      );

      // Big legacy badges (still supported)
      await _unlockIf(
        id: AppChallenges.records_10.id,
        shouldUnlock: prCount >= 10,
        xpBonus: 200,
      );
      await _unlockIf(
        id: AppChallenges.level_50.id,
        shouldUnlock: profile.level >= 50,
        xpBonus: 500,
      );

      // Streak ladders
      await _unlockSeriesNextTier(
        seriesPrefix: 'streak_daily',
        currentValue: dailyStreak,
        xpBase: 25,
        xpPerTier: 8,
      );
      await _unlockSeriesNextTier(
        seriesPrefix: 'streak_weekly',
        currentValue: weeklyStreak,
        xpBase: 25,
        xpPerTier: 8,
      );

      // Core activity ladders
      await _unlockSeriesNextTier(
        seriesPrefix: 'sessions_total',
        currentValue: totalSessions,
        xpBase: 20,
        xpPerTier: 6,
      );
      await _unlockSeriesNextTier(
        seriesPrefix: 'distance_total_km',
        currentValue: totalDistanceKm.floor(),
        xpBase: 20,
        xpPerTier: 6,
      );
      await _unlockSeriesNextTier(
        seriesPrefix: 'elevation_total_m',
        currentValue: totalElevationM.floor(),
        xpBase: 20,
        xpPerTier: 6,
      );

      // Legacy “single-condition” challenges (drip fed by daily cap)
      await _unlockLegacyWorkoutBadges(
        sessions: sessions,
        dailyStreak: dailyStreak,
        weeklyStreak: weeklyStreak,
      );

      // Discipline mastery ladders: unlock at most one per update call (budget permitting)
      await _unlockNextDisciplineTier(profile);

      if (includeNutrition) {
        await _unlockNutritionChallenges();
      }

      if (ownsBatch && localBatch != null) {
        if (!_isEpochCurrent(wipeEpoch, profileEpoch)) return;
        await _flushBatch(localBatch);
      }
    } finally {
      if (ownsBatch) {
        _activeBatch = null;
      }
    }
  }

  Future<void> _checkPersonalRecords(
    TrainingSession session,
    UserProfile profile,
  ) async {
    // 1. Check for 1km PR from splits
    if (session.splitsData != null &&
        session.splitsData!.fastestKmSeconds != null) {
      double fastestKm = session.splitsData!.fastestKmSeconds!;

      // Safety threshold: discard anything under 2:10 (world record is ~2:11)
      // to avoid GPS glitches resulting in 0:00.0
      if (fastestKm < 130) return;

      final existing1k = profile.getRecordFor('1000m');

      bool isNewPR = false;
      if (existing1k == null || existing1k.entries.isEmpty) {
        isNewPR = true;
      } else {
        double? currentBestSeconds = _parsePerformanceToSeconds(
          existing1k.current?.performance,
        );
        if (currentBestSeconds != null && fastestKm < currentBestSeconds) {
          isNewPR = true;
        }
      }

      if (isNewPR) {
        final tx = XpTransaction(
          id: '${_activeBatch?.nextIdStamp() ?? DateTime.now().microsecondsSinceEpoch}_auto_pr_1000m_${session.id}',
          amount: 100,
          title: 'New 1000m PR from activity!',
          timestamp: DateTime.now(),
          type: XpTransactionType.personalRecord,
        );
        final batch = _activeBatch;
        if (batch != null) {
          batch.pendingTransactions.add(tx);
        } else {
          await _profileService.addXpTransaction(tx);
        }
      }
    }

    // 2. Check for distance milestones (5k, 10k, Half, Full)
    final milestones = {
      '5000m': 5.0,
      '10000m': 10.0,
      'Half Marathon': 21.1,
      'Marathon': 42.2,
    };

    for (var entry in milestones.entries) {
      double distance = entry.value;
      // If session distance is at least the milestone, and not more than 5% over (to ensure it's a representative effort)
      if (session.distance >= distance && session.distance <= distance * 1.05) {
        final existing = profile.getRecordFor(entry.key);
        double sessionSeconds = session.duration.inSeconds.toDouble();

        bool isNewPR = false;
        if (existing == null || existing.entries.isEmpty) {
          isNewPR = true;
        } else {
          double? currentBestSeconds = _parsePerformanceToSeconds(
            existing.current?.performance,
          );
          if (currentBestSeconds != null &&
              sessionSeconds < currentBestSeconds) {
            isNewPR = true;
          }
        }

        if (isNewPR) {
          final tx = XpTransaction(
            id: '${_activeBatch?.nextIdStamp() ?? DateTime.now().microsecondsSinceEpoch}_auto_pr_${entry.key.replaceAll(' ', '_')}_${session.id}',
            amount: 100,
            title: 'New ${entry.key} PR from activity!',
            timestamp: DateTime.now(),
            type: XpTransactionType.personalRecord,
          );
          final batch = _activeBatch;
          if (batch != null) {
            batch.pendingTransactions.add(tx);
          } else {
            await _profileService.addXpTransaction(tx);
          }
        }
      }
    }
  }

  double? _parsePerformanceToSeconds(String? performance) {
    if (performance == null) return null;
    try {
      final parts = performance.split(':');
      if (parts.length == 3) {
        return double.parse(parts[0]) * 3600 +
            double.parse(parts[1]) * 60 +
            double.parse(parts[2]);
      } else if (parts.length == 2) {
        return double.parse(parts[0]) * 60 + double.parse(parts[1]);
      }
      return double.tryParse(performance);
    } catch (_) {
      return null;
    }
  }

  Future<void> _unlockIf({
    required String id,
    required bool shouldUnlock,
    required int xpBonus,
  }) async {
    if (!shouldUnlock) return;
    await _unlockChallengeById(id: id, xpBonus: xpBonus);
  }

  Future<void> _unlockSeriesNextTier({
    required String seriesPrefix,
    required int currentValue,
    required int xpBase,
    required int xpPerTier,
  }) async {
    final batch = _activeBatch;
    if (batch != null) {
      if (batch.remainingUnlocksToday <= 0) return;
      final candidates = _seriesIndex[seriesPrefix];
      if (candidates == null || candidates.isEmpty) return;
      for (var i = 0; i < candidates.length; i++) {
        final item = candidates[i];
        if (currentValue < item.target) return;
        if (batch.unlockedChallenges.contains(item.challenge.id)) continue;
        final xp = xpBase + (i * xpPerTier);
        await _unlockChallengeById(id: item.challenge.id, xpBonus: xp);
        return;
      }
      return;
    }

    if (await _remainingUnlocksToday() <= 0) return;
    final profile = await _profileService.getProfile();
    final unlocked = profile.unlockedChallenges.toSet();
    final candidates = _seriesIndex[seriesPrefix];
    if (candidates == null || candidates.isEmpty) return;

    for (var i = 0; i < candidates.length; i++) {
      final item = candidates[i];
      if (currentValue < item.target) return;
      if (unlocked.contains(item.challenge.id)) continue;
      final xp = xpBase + (i * xpPerTier);
      await _unlockChallengeById(id: item.challenge.id, xpBonus: xp);
      return;
    }
  }

  Future<void> _unlockChallengeById({
    required String id,
    required int xpBonus,
  }) async {
    final batch = _activeBatch;
    if (batch != null) {
      if (batch.remainingUnlocksToday <= 0) return;
      if (!batch.unlockedChallenges.add(id)) return;
      batch.remainingUnlocksToday--;
      batch.unlocksUsed++;
      batch.pendingUnlocks.add(id);
      CelebrationService.instance.trigger(CelebrationType.challengeClaim);
      final title = AppChallenges.byId[id]?.title ?? id;
      batch.pendingTransactions.add(
        XpTransaction(
          id: '${batch.nextIdStamp()}_badge_$id',
          amount: xpBonus,
          title: 'Badge Unlocked: $title',
          timestamp: DateTime.now(),
          type: XpTransactionType.other,
        ),
      );
      return;
    }

    final wipeEpoch = AwsBackupService.instance.wipeEpoch;
    final profileEpoch = UserProfileService.cacheEpoch;
    if (await _remainingUnlocksToday(
          expectedWipeEpoch: wipeEpoch,
          expectedProfileEpoch: profileEpoch,
        ) <=
        0) {
      return;
    }
    if (!_isEpochCurrent(wipeEpoch, profileEpoch)) return;

    final profile = await _profileService.getProfile();
    if (!_isEpochCurrent(wipeEpoch, profileEpoch)) return;
    if (profile.unlockedChallenges.contains(id)) return;

    await _profileService.unlockChallenge(
      id,
      expectedEpoch: profileEpoch,
      expectedWipeEpoch: wipeEpoch,
    );
    if (!_isEpochCurrent(wipeEpoch, profileEpoch)) return;
    await _recordUnlockUsed(
      expectedWipeEpoch: wipeEpoch,
      expectedProfileEpoch: profileEpoch,
    );
    if (!_isEpochCurrent(wipeEpoch, profileEpoch)) return;

    // Trigger celebration animation overlay
    CelebrationService.instance.trigger(CelebrationType.challengeClaim);

    final title = AppChallenges.byId[id]?.title ?? id;
    await _profileService.addXpTransaction(
      XpTransaction(
        id: '${DateTime.now().millisecondsSinceEpoch}_badge_$id',
        amount: xpBonus,
        title: 'Badge Unlocked: $title',
        timestamp: DateTime.now(),
        type: XpTransactionType.other,
      ),
      expectedEpoch: profileEpoch,
      expectedWipeEpoch: wipeEpoch,
    );
  }

  Future<int> _remainingUnlocksToday({
    int? expectedWipeEpoch,
    int? expectedProfileEpoch,
  }) async {
    final wipeEpoch =
        expectedWipeEpoch ??
        _activeBatch?.wipeEpoch ??
        AwsBackupService.instance.wipeEpoch;
    final profileEpoch =
        expectedProfileEpoch ??
        _activeBatch?.profileEpoch ??
        UserProfileService.cacheEpoch;
    if (!_isEpochCurrent(wipeEpoch, profileEpoch)) return 0;
    final prefs = await SharedPreferences.getInstance();
    if (!_isEpochCurrent(wipeEpoch, profileEpoch)) return 0;
    final today = _ymd(DateTime.now());
    final storedDay = prefs.getString('challenge_unlock_day') ?? '';
    final storedUsed = prefs.getInt('challenge_unlock_used') ?? 0;
    if (storedDay != today) {
      await prefs.setString('challenge_unlock_day', today);
      if (!_isEpochCurrent(wipeEpoch, profileEpoch)) return 0;
      await prefs.setInt('challenge_unlock_used', 0);
      if (!_isEpochCurrent(wipeEpoch, profileEpoch)) return 0;
      AwsBackupService.instance.scheduleSync(expectedWipeEpoch: wipeEpoch);
      return _dailyChallengeUnlockLimit;
    }
    return (_dailyChallengeUnlockLimit - storedUsed).clamp(
      0,
      _dailyChallengeUnlockLimit,
    );
  }

  Future<void> _recordUnlockUsed({
    int? expectedWipeEpoch,
    int? expectedProfileEpoch,
  }) async {
    final wipeEpoch =
        expectedWipeEpoch ??
        _activeBatch?.wipeEpoch ??
        AwsBackupService.instance.wipeEpoch;
    final profileEpoch =
        expectedProfileEpoch ??
        _activeBatch?.profileEpoch ??
        UserProfileService.cacheEpoch;
    if (!_isEpochCurrent(wipeEpoch, profileEpoch)) return;
    final prefs = await SharedPreferences.getInstance();
    if (!_isEpochCurrent(wipeEpoch, profileEpoch)) return;
    final today = _ymd(DateTime.now());
    final storedDay = prefs.getString('challenge_unlock_day') ?? '';
    if (storedDay != today) {
      await prefs.setString('challenge_unlock_day', today);
      if (!_isEpochCurrent(wipeEpoch, profileEpoch)) return;
      await prefs.setInt('challenge_unlock_used', 1);
      if (!_isEpochCurrent(wipeEpoch, profileEpoch)) return;
      AwsBackupService.instance.scheduleSync(expectedWipeEpoch: wipeEpoch);
      return;
    }
    final storedUsed = prefs.getInt('challenge_unlock_used') ?? 0;
    await prefs.setInt('challenge_unlock_used', storedUsed + 1);
    if (!_isEpochCurrent(wipeEpoch, profileEpoch)) return;
    AwsBackupService.instance.scheduleSync(expectedWipeEpoch: wipeEpoch);
  }

  String _ymd(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  Future<void> _unlockLegacyWorkoutBadges({
    required List<TrainingSession> sessions,
    required int dailyStreak,
    required int weeklyStreak,
  }) async {
    // Keep legacy IDs so existing UI/progress logic stays meaningful.
    await _unlockIf(
      id: AppChallenges.streak_daily_5.id,
      shouldUnlock: dailyStreak >= 5,
      xpBonus: 80,
    );
    await _unlockIf(
      id: AppChallenges.streak_daily_7.id,
      shouldUnlock: dailyStreak >= 7,
      xpBonus: 90,
    );
    await _unlockIf(
      id: AppChallenges.streak_daily_30.id,
      shouldUnlock: dailyStreak >= 30,
      xpBonus: 150,
    );
    await _unlockIf(
      id: AppChallenges.streak_daily_365.id,
      shouldUnlock: dailyStreak >= 365,
      xpBonus: 500,
    );
    await _unlockIf(
      id: AppChallenges.streak_100.id,
      shouldUnlock: dailyStreak >= 100,
      xpBonus: 250,
    );
    await _unlockIf(
      id: AppChallenges.streak_weekly_4.id,
      shouldUnlock: weeklyStreak >= 4,
      xpBonus: 120,
    );
    await _unlockIf(
      id: AppChallenges.streak_weekly_12.id,
      shouldUnlock: weeklyStreak >= 12,
      xpBonus: 160,
    );
    await _unlockIf(
      id: AppChallenges.streak_weekly_52.id,
      shouldUnlock: weeklyStreak >= 52,
      xpBonus: 400,
    );

    final any5k = sessions.any((s) => s.distance >= 5.0);
    final any10k = sessions.any((s) => s.distance >= 10.0);
    final anyHalf = sessions.any((s) => s.distance >= 21.1);
    final anyFull = sessions.any((s) => s.distance >= 42.2);
    final anyUltra = sessions.any((s) => s.distance >= 50.0);
    await _unlockIf(
      id: AppChallenges.dist_5k.id,
      shouldUnlock: any5k,
      xpBonus: 70,
    );
    await _unlockIf(
      id: AppChallenges.dist_10k.id,
      shouldUnlock: any10k,
      xpBonus: 90,
    );
    await _unlockIf(
      id: AppChallenges.dist_21k.id,
      shouldUnlock: anyHalf,
      xpBonus: 120,
    );
    await _unlockIf(
      id: AppChallenges.dist_42k.id,
      shouldUnlock: anyFull,
      xpBonus: 150,
    );
    await _unlockIf(
      id: AppChallenges.ultra_50k.id,
      shouldUnlock: anyUltra,
      xpBonus: 200,
    );

    final any60 = sessions.any((s) => s.duration.inMinutes >= 60);
    final any120 = sessions.any((s) => s.duration.inMinutes >= 120);
    await _unlockIf(
      id: AppChallenges.dur_60.id,
      shouldUnlock: any60,
      xpBonus: 70,
    );
    await _unlockIf(
      id: AppChallenges.dur_120.id,
      shouldUnlock: any120,
      xpBonus: 120,
    );

    final anyElev100 = sessions.any((s) => (s.elevationGain ?? 0) >= 100);
    final anyElev500 = sessions.any((s) => (s.elevationGain ?? 0) >= 500);
    final anyElev1000 = sessions.any((s) => (s.elevationGain ?? 0) >= 1000);
    await _unlockIf(
      id: AppChallenges.elevation_100.id,
      shouldUnlock: anyElev100,
      xpBonus: 70,
    );
    await _unlockIf(
      id: AppChallenges.elevation_500.id,
      shouldUnlock: anyElev500,
      xpBonus: 120,
    );
    await _unlockIf(
      id: AppChallenges.elev_1000.id,
      shouldUnlock: anyElev1000,
      xpBonus: 170,
    );

    final totalDistance = sessions.fold<double>(
      0.0,
      (sum, s) => sum + s.distance,
    );
    final totalElevation = sessions.fold<double>(
      0.0,
      (sum, s) => sum + (s.elevationGain ?? 0),
    );
    await _unlockIf(
      id: AppChallenges.total_dist_100.id,
      shouldUnlock: totalDistance >= 100,
      xpBonus: 90,
    );
    await _unlockIf(
      id: AppChallenges.total_dist_500.id,
      shouldUnlock: totalDistance >= 500,
      xpBonus: 130,
    );
    await _unlockIf(
      id: AppChallenges.total_dist_1000.id,
      shouldUnlock: totalDistance >= 1000,
      xpBonus: 160,
    );
    await _unlockIf(
      id: AppChallenges.total_dist_2000.id,
      shouldUnlock: totalDistance >= 2000,
      xpBonus: 220,
    );
    await _unlockIf(
      id: AppChallenges.total_elev_8848.id,
      shouldUnlock: totalElevation >= 8848,
      xpBonus: 200,
    );

    // Calories (Estimated: dist * 60)
    await _unlockIf(
      id: AppChallenges.total_cal_100k.id,
      shouldUnlock: totalDistance * 60 >= 100000,
      xpBonus: 200,
    );

    final now = DateTime.now();
    final morningWorkouts = sessions.where((s) => s.dateTime.hour < 8).length;
    final dawnPatrolWorkouts = sessions
        .where((s) => s.dateTime.hour < 6)
        .length;
    final nightWorkouts = sessions.where((s) => s.dateTime.hour >= 21).length;
    await _unlockIf(
      id: AppChallenges.time_morning.id,
      shouldUnlock: morningWorkouts >= 5,
      xpBonus: 60,
    );
    await _unlockIf(
      id: AppChallenges.dawn_patrol.id,
      shouldUnlock: dawnPatrolWorkouts >= 10,
      xpBonus: 110,
    );
    await _unlockIf(
      id: AppChallenges.time_night.id,
      shouldUnlock: nightWorkouts >= 5,
      xpBonus: 60,
    );

    // Negative split & daily double etc (best-effort checks)
    final sameDayDouble =
        sessions
            .where(
              (s) =>
                  s.dateTime.year == now.year &&
                  s.dateTime.month == now.month &&
                  s.dateTime.day == now.day,
            )
            .map((s) => s.activityType)
            .toSet()
            .length >=
        2;
    await _unlockIf(
      id: AppChallenges.daily_double.id,
      shouldUnlock: sameDayDouble,
      xpBonus: 90,
    );

    final monthSessions = sessions
        .where(
          (s) => s.dateTime.month == now.month && s.dateTime.year == now.year,
        )
        .length;
    await _unlockIf(
      id: AppChallenges.volume_month_20.id,
      shouldUnlock: monthSessions >= 20,
      xpBonus: 90,
    );

    final sevenDaysAgo = now.subtract(const Duration(days: 7));
    final sessionsLast7Days = sessions
        .where((s) => s.dateTime.isAfter(sevenDaysAgo))
        .length;
    await _unlockIf(
      id: AppChallenges.volume_10.id,
      shouldUnlock: sessionsLast7Days >= 10,
      xpBonus: 90,
    );

    final startOfWeek = now.subtract(Duration(days: now.weekday - 1));
    final weekendSessions = sessions.where(
      (s) =>
          s.dateTime.isAfter(startOfWeek) &&
          (s.dateTime.weekday == DateTime.saturday ||
              s.dateTime.weekday == DateTime.sunday),
    );
    final hasSat = weekendSessions.any(
      (s) => s.dateTime.weekday == DateTime.saturday,
    );
    final hasSun = weekendSessions.any(
      (s) => s.dateTime.weekday == DateTime.sunday,
    );
    await _unlockIf(
      id: AppChallenges.consistency_weekend.id,
      shouldUnlock: hasSat && hasSun,
      xpBonus: 70,
    );

    final weekendDist = weekendSessions.fold<double>(
      0.0,
      (sum, s) => sum + s.distance,
    );
    await _unlockIf(
      id: AppChallenges.weekend_30k.id,
      shouldUnlock: weekendDist >= 30.0,
      xpBonus: 120,
    );

    final hasRunning = sessions.any(
      (s) =>
          s.dateTime.isAfter(startOfWeek) &&
          s.activityType == ActivityType.running,
    );
    final hasCycling = sessions.any(
      (s) =>
          s.dateTime.isAfter(startOfWeek) &&
          s.activityType == ActivityType.cycling,
    );
    await _unlockIf(
      id: AppChallenges.variety_2.id,
      shouldUnlock: hasRunning && hasCycling,
      xpBonus: 70,
    );

    final equipmentCount = sessions
        .map((s) => s.equipmentId)
        .where((id) => id != null)
        .toSet()
        .length;
    await _unlockIf(
      id: AppChallenges.variety_5.id,
      shouldUnlock: equipmentCount >= 3,
      xpBonus: 90,
    );

    final highIntensity = sessions
        .where((s) => s.perceivedExertion >= 8)
        .length;
    final maxIntensity = sessions
        .where((s) => s.perceivedExertion == 10)
        .length;
    await _unlockIf(
      id: AppChallenges.intensity_8.id,
      shouldUnlock: highIntensity >= 5,
      xpBonus: 70,
    );
    await _unlockIf(
      id: AppChallenges.intensity_10_10.id,
      shouldUnlock: maxIntensity >= 10,
      xpBonus: 150,
    );

    final recoverySessions = sessions
        .where((s) => s.duration.inMinutes >= 60 && s.heartRateZone == 1)
        .length;
    await _unlockIf(
      id: AppChallenges.recovery_z1_60.id,
      shouldUnlock: recoverySessions >= 5,
      xpBonus: 120,
    );

    // Pace (best-effort)
    final paces = sessions
        .map((s) => s.averagePaceMinutesPerKm)
        .whereType<double>()
        .toList();
    final bestPace = paces.isEmpty
        ? null
        : paces.reduce((a, b) => a < b ? a : b);
    await _unlockIf(
      id: AppChallenges.pace_400.id,
      shouldUnlock: bestPace != null && bestPace <= 4.0,
      xpBonus: 100,
    );
    await _unlockIf(
      id: AppChallenges.pace_330.id,
      shouldUnlock: bestPace != null && bestPace <= 3.5,
      xpBonus: 180,
    );
    await _unlockIf(
      id: AppChallenges.pace_430.id,
      shouldUnlock: sessions.any(
        (s) => s.distance >= 3.0 && (s.averagePaceMinutesPerKm ?? 99) <= 4.5,
      ),
      xpBonus: 90,
    );
    await _unlockIf(
      id: AppChallenges.pace_m_10.id,
      shouldUnlock: sessions.any(
        (s) => s.distance >= 10.0 && (s.averagePaceMinutesPerKm ?? 99) <= 4.25,
      ),
      xpBonus: 120,
    );

    final z5Time = sessions
        .map((s) => s.zoneBreakdown?.zoneTotals[5]?.inSeconds ?? 0)
        .fold<int>(0, (sum, value) => sum + value);
    await _unlockIf(
      id: AppChallenges.intensity_z5_10.id,
      shouldUnlock: z5Time >= 600,
      xpBonus: 120,
    );
    await _unlockIf(
      id: AppChallenges.dur_z4_90.id,
      shouldUnlock: sessions.any(
        (s) => s.duration.inMinutes >= 90 && s.heartRateZone == 4,
      ),
      xpBonus: 120,
    );

    // Negative split (keep as legacy: unlock if any session qualifies)
    final hasNegSplit = sessions.any((s) {
      if (s.splitsData == null || s.splitsData!.splits.length < 2) return false;
      final splits = s.splitsData!.splits;
      final mid = splits.length ~/ 2;
      if (mid == 0 || splits.length - mid == 0) return false;
      final firstHalfAvgPace =
          splits
              .take(mid)
              .fold<double>(
                0.0,
                (sum, item) => sum + (item.paceSecondsPerKm ?? 0),
              ) /
          mid;
      final secondHalfAvgPace =
          splits
              .skip(mid)
              .fold<double>(
                0.0,
                (sum, item) => sum + (item.paceSecondsPerKm ?? 0),
              ) /
          (splits.length - mid);
      return secondHalfAvgPace < firstHalfAvgPace * 0.98 &&
          secondHalfAvgPace > 0;
    });
    await _unlockIf(
      id: AppChallenges.neg_split.id,
      shouldUnlock: hasNegSplit,
      xpBonus: 120,
    );
  }

  Future<void> _unlockNextDisciplineTier(UserProfile profile) async {
    final batch = _activeBatch;
    if (batch != null) {
      if (batch.remainingUnlocksToday <= 0) return;
    } else if (await _remainingUnlocksToday() <= 0) {
      return;
    }

    String disciplineSlug(String raw) {
      final lower = raw.toLowerCase().trim();
      final cleaned = lower.replaceAll(_nonAlnumRegex, '_');
      return cleaned
          .replaceAll(_multiUnderscoreRegex, '_')
          .replaceAll(_edgeUnderscoreRegex, '');
    }

    final unlocked =
        batch?.unlockedChallenges ?? profile.unlockedChallenges.toSet();
    final candidates = <_DisciplineCandidate>[];

    for (final record in profile.disciplineRecords) {
      final entriesCount = record.entries.length;
      final slug = disciplineSlug(record.discipline);
      final tierTargets = <int>[1, 2, 3, 5, 8, 13, 21, 34];

      for (final target in tierTargets) {
        final id = 'discipline_${slug}_entries_$target';
        if (entriesCount < target) break;
        if (unlocked.contains(id)) continue;
        candidates.add(
          _DisciplineCandidate(
            id: id,
            tierTarget: target,
            entriesCount: entriesCount,
          ),
        );
        break; // only the next missing tier per discipline
      }
    }

    if (candidates.isEmpty) return;
    candidates.sort((a, b) {
      // Prefer the most “advanced” unlock (bigger target), then bigger count.
      if (a.tierTarget != b.tierTarget) {
        return b.tierTarget.compareTo(a.tierTarget);
      }
      return b.entriesCount.compareTo(a.entriesCount);
    });

    final chosen = candidates.first;
    final xp = 40 + chosen.tierTarget * 4;
    await _unlockChallengeById(id: chosen.id, xpBonus: xp);
  }

  Future<void> _unlockNutritionChallenges() async {
    final batch = _activeBatch;
    if (batch != null) {
      if (batch.remainingUnlocksToday <= 0) return;
    } else if (await _remainingUnlocksToday() <= 0) {
      return;
    }

    final nutrition = await NutritionService.init();
    final nutritionResults = await Future.wait([
      nutrition.getGoals(),
      nutrition.getNutritionChallengeSummary(),
    ]);
    final goals = nutritionResults[0] as List<NutritionGoal>;
    final summary =
        nutritionResults[1]
            as ({
              Map<String, ({double calories, double protein})> mealTotalsByDay,
              double totalHydrationMl,
              Set<String> supplementTakenDays,
            });

    final goalByMetric = {
      for (final goal in goals) goal.metric: goal.targetValue,
    };

    final daysWithMealsCount = summary.mealTotalsByDay.length;
    final totalHydrationMl = summary.totalHydrationMl;
    final daysSuppTakenCount = summary.supplementTakenDays.length;

    final proteinGoal = goalByMetric[MacroMetric.protein] ?? 150;
    final caloriesGoal = goalByMetric[MacroMetric.calories] ?? 2500;

    var proteinGoalDays = 0;
    var caloriesGoalDays = 0;
    for (final totals in summary.mealTotalsByDay.values) {
      if (totals.protein >= proteinGoal) proteinGoalDays += 1;
      final minCals = caloriesGoal * 0.90;
      final maxCals = caloriesGoal * 1.10;
      if (totals.calories >= minCals && totals.calories <= maxCals) {
        caloriesGoalDays += 1;
      }
    }

    await _unlockSeriesNextTier(
      seriesPrefix: 'nutrition_days_logged',
      currentValue: daysWithMealsCount,
      xpBase: 20,
      xpPerTier: 6,
    );
    await _unlockSeriesNextTier(
      seriesPrefix: 'hydration_total_l',
      currentValue: (totalHydrationMl / 1000).floor(),
      xpBase: 20,
      xpPerTier: 6,
    );
    await _unlockSeriesNextTier(
      seriesPrefix: 'supplement_days_taken',
      currentValue: daysSuppTakenCount,
      xpBase: 20,
      xpPerTier: 6,
    );
    await _unlockSeriesNextTier(
      seriesPrefix: 'protein_goal_days',
      currentValue: proteinGoalDays,
      xpBase: 25,
      xpPerTier: 7,
    );
    await _unlockSeriesNextTier(
      seriesPrefix: 'calories_goal_days',
      currentValue: caloriesGoalDays,
      xpBase: 25,
      xpPerTier: 7,
    );
  }

  int _calculateDailyStreak(List<TrainingSession> sessions) {
    if (sessions.isEmpty) return 0;

    final activeDays = <int>{};
    for (final s in sessions) {
      final d = s.dateTime;
      activeDays.add(d.year * 10000 + d.month * 100 + d.day);
    }

    final today = DateTime.now();
    var checkDate = DateTime(today.year, today.month, today.day);
    final todayKey =
        checkDate.year * 10000 + checkDate.month * 100 + checkDate.day;
    if (!activeDays.contains(todayKey)) {
      checkDate = DateTime(checkDate.year, checkDate.month, checkDate.day - 1);
      final yesterdayKey =
          checkDate.year * 10000 + checkDate.month * 100 + checkDate.day;
      if (!activeDays.contains(yesterdayKey)) {
        return 0;
      }
    }

    var streak = 0;
    while (true) {
      final key =
          checkDate.year * 10000 + checkDate.month * 100 + checkDate.day;
      if (!activeDays.contains(key)) break;
      streak++;
      checkDate = DateTime(checkDate.year, checkDate.month, checkDate.day - 1);
    }

    return streak;
  }

  int _calculateWeeklyStreak(List<TrainingSession> sessions) {
    if (sessions.isEmpty) return 0;

    final activeWeeks = <int>{};
    for (final s in sessions) {
      final d = s.dateTime;
      final ws = DateTime(d.year, d.month, d.day - (d.weekday - 1));
      activeWeeks.add(ws.year * 10000 + ws.month * 100 + ws.day);
    }

    final today = DateTime.now();
    var checkWeekStart = DateTime(
      today.year,
      today.month,
      today.day - (today.weekday - 1),
    );
    final thisWeekKey =
        checkWeekStart.year * 10000 +
        checkWeekStart.month * 100 +
        checkWeekStart.day;
    if (!activeWeeks.contains(thisWeekKey)) {
      checkWeekStart = DateTime(
        checkWeekStart.year,
        checkWeekStart.month,
        checkWeekStart.day - 7,
      );
      final lastWeekKey =
          checkWeekStart.year * 10000 +
          checkWeekStart.month * 100 +
          checkWeekStart.day;
      if (!activeWeeks.contains(lastWeekKey)) {
        return 0;
      }
    }

    var streak = 0;
    while (true) {
      final key =
          checkWeekStart.year * 10000 +
          checkWeekStart.month * 100 +
          checkWeekStart.day;
      if (!activeWeeks.contains(key)) break;
      streak++;
      checkWeekStart = DateTime(
        checkWeekStart.year,
        checkWeekStart.month,
        checkWeekStart.day - 7,
      );
    }

    return streak;
  }
}

class _DisciplineCandidate {
  final String id;
  final int tierTarget;
  final int entriesCount;

  const _DisciplineCandidate({
    required this.id,
    required this.tierTarget,
    required this.entriesCount,
  });
}
