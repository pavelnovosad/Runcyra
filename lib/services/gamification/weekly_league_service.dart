import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/gamification/weekly_league_models.dart';
import '../../models/training_session.dart';
import '../../models/user_profile.dart';
import '../../models/xp_transaction.dart';
import '../haptic_service.dart';
import '../streak_service.dart';
import '../aws/aws_backup_service.dart';
import '../training/training_service.dart';

/// Service managing the weekly cohort league system.
class WeeklyLeagueService {
  WeeklyLeagueService._internal();
  static final WeeklyLeagueService instance = WeeklyLeagueService._internal();

  /// Zero fake competitors by default. Simulated bots only generated when explicitly enabled in unit tests.
  static bool enableSimulatedCompetitors = false;

  static const String _cohortKey = 'weekly_league_cohort_v2';
  static const String _userTierKey = 'weekly_league_user_tier_v2';
  static const String _lastResolvedWeekKey =
      'weekly_league_last_resolved_week_v2';

  LeagueCohort? _cachedCohort;
  String? _cachedCohortRaw;
  int _cacheEpoch = 0;

  void clearCache() {
    _cacheEpoch++;
    _cachedCohort = null;
    _cachedCohortRaw = null;
  }

  /// Retrieves the runner's current tier (default: Bronze for newcomers).
  Future<LeagueTier> getCurrentTier() async {
    final prefs = await SharedPreferences.getInstance();
    final rawIndex = prefs.getInt(_userTierKey) ?? 0;
    return LeagueTier.values[rawIndex.clamp(0, LeagueTier.values.length - 1)];
  }

  /// Sets the runner's tier.
  Future<void> setCurrentTier(
    LeagueTier tier, {
    int? expectedEpoch,
    int? expectedWipeEpoch,
  }) async {
    final epoch = expectedEpoch ?? _cacheEpoch;
    final wipeEpoch = expectedWipeEpoch ?? AwsBackupService.instance.wipeEpoch;
    if (_cacheEpoch != epoch ||
        AwsBackupService.instance.wipeEpoch != wipeEpoch) {
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    if (_cacheEpoch != epoch ||
        AwsBackupService.instance.wipeEpoch != wipeEpoch) {
      return;
    }
    await prefs.setInt(_userTierKey, tier.index);
    if (_cacheEpoch == epoch) {
      _cachedCohort = null;
    }
  }

  /// Builds or loads the current 30-member cohort for the ongoing week.
  Future<LeagueCohort> getCohort({required UserProfile profile}) async {
    final epoch = _cacheEpoch;
    final wipeEpoch = AwsBackupService.instance.wipeEpoch;
    final now = DateTime.now();
    final monday = _getWeekStartMonday(now);
    final sunday = _getWeekEndSunday(now);
    final weekId = _formatWeekId(monday);

    final prefs = await SharedPreferences.getInstance();
    if (_cacheEpoch != epoch ||
        AwsBackupService.instance.wipeEpoch != wipeEpoch) {
      return _generateCohort(
        weekId: weekId,
        tier: LeagueTier.bronze,
        weekStart: monday,
        weekEnd: sunday,
        profile: profile,
      );
    }
    final raw = prefs.getString(_cohortKey);
    if (raw != _cachedCohortRaw) {
      _cachedCohort = null;
      _cachedCohortRaw = null;
    }

    // Check if Sunday cutoff needs evaluation for a previously unresolved week
    await checkAndResolveSundayCut(profile: profile);
    if (_cacheEpoch != epoch ||
        AwsBackupService.instance.wipeEpoch != wipeEpoch) {
      return _generateCohort(
        weekId: weekId,
        tier: LeagueTier.bronze,
        weekStart: monday,
        weekEnd: sunday,
        profile: profile,
      );
    }

    final sessionsFuture = TrainingService().getSessionsForWeek(monday);
    final streakFuture = StreakService().getCurrentStreak();
    final sessions = await sessionsFuture;
    final streakDays = await streakFuture;
    final weeklyKm = double.parse(
      sessions
          .fold<double>(0.0, (sum, s) => sum + s.distance)
          .toStringAsFixed(1),
    );
    final workoutsCount = sessions.length;
    String? paceSnippet;
    final runningSessions = sessions
        .where(
          (s) =>
              s.activityType == ActivityType.running &&
              s.distance > 0 &&
              s.duration.inSeconds > 0,
        )
        .toList();
    if (runningSessions.isNotEmpty) {
      final totalSec = runningSessions.fold<int>(
        0,
        (sum, s) => sum + s.duration.inSeconds,
      );
      final totalDist = runningSessions.fold<double>(
        0.0,
        (sum, s) => sum + s.distance,
      );
      if (totalDist > 0) {
        final paceSec = (totalSec / totalDist).round();
        final m = paceSec ~/ 60;
        final s = (paceSec % 60).toString().padLeft(2, '0');
        paceSnippet = '$m:$s /km';
      }
    }

    if (_cachedCohort != null && _cachedCohort!.id == weekId) {
      final updated = _syncUserPoints(
        _cachedCohort!,
        profile,
        now,
        weeklyKm: weeklyKm,
        workoutsCount: workoutsCount,
        streakDays: streakDays,
        paceSnippet: paceSnippet,
      );
      _cachedCohort = updated;
      return updated;
    }

    // Check if we have cached cohort for the active week
    if (raw != null) {
      try {
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        final cohort = LeagueCohort.fromJson(decoded);
        if (cohort.id == weekId) {
          // Update user's current points in cohort
          final updated = _syncUserPoints(
            cohort,
            profile,
            now,
            weeklyKm: weeklyKm,
            workoutsCount: workoutsCount,
            streakDays: streakDays,
            paceSnippet: paceSnippet,
          );
          _cachedCohort = updated;
          _cachedCohortRaw = raw;
          return updated;
        }
      } catch (e) {
        debugPrint('[WeeklyLeagueService] Error restoring cohort: $e');
      }
    }

    // Otherwise, generate a cohort for this week
    final userTier = await getCurrentTier();
    if (_cacheEpoch != epoch ||
        AwsBackupService.instance.wipeEpoch != wipeEpoch) {
      return _generateCohort(
        weekId: weekId,
        tier: userTier,
        weekStart: monday,
        weekEnd: sunday,
        profile: profile,
      );
    }
    final newCohort = _generateCohort(
      weekId: weekId,
      tier: userTier,
      weekStart: monday,
      weekEnd: sunday,
      profile: profile,
      weeklyKm: weeklyKm,
      workoutsCount: workoutsCount,
      streakDays: streakDays,
      paceSnippet: paceSnippet,
    );

    final encoded = jsonEncode(newCohort.toJson());
    await prefs.setString(_cohortKey, encoded);
    if (_cacheEpoch == epoch &&
        AwsBackupService.instance.wipeEpoch == wipeEpoch) {
      _cachedCohort = newCohort;
      _cachedCohortRaw = encoded;
    }
    return newCohort;
  }

  /// Calculates user's weekly XP earned since Monday 00:00:00.
  int calculateUserWeeklyXp(UserProfile profile, DateTime monday) {
    var points = 0;
    for (final tx in profile.xpHistory) {
      if (tx.timestamp.isAfter(monday) && tx.amount > 0) {
        points += tx.amount;
      }
    }
    return points;
  }

  /// Synchronizes the user's real points into the cohort and re-sorts ranks.
  LeagueCohort _syncUserPoints(
    LeagueCohort cohort,
    UserProfile profile,
    DateTime now, {
    double weeklyKm = 0.0,
    int workoutsCount = 0,
    int streakDays = 0,
    String? paceSnippet,
  }) {
    final userWeeklyXp = calculateUserWeeklyXp(profile, cohort.weekStartDate);
    final updatedParticipants = <LeagueParticipant>[];

    for (final p in cohort.participants) {
      if (p.isCurrentUser) {
        updatedParticipants.add(
          p.copyWith(
            weeklyPoints: userWeeklyXp,
            name: profile.name.isNotEmpty ? profile.name : 'Ty (Runcyra)',
            weeklyKm: weeklyKm > 0 ? weeklyKm : p.weeklyKm,
            workoutsCount: workoutsCount > 0 ? workoutsCount : p.workoutsCount,
            streakDays: streakDays > 0 ? streakDays : p.streakDays,
            paceSnippet: paceSnippet ?? p.paceSnippet,
          ),
        );
      } else {
        updatedParticipants.add(p);
      }
    }

    // Sort descending by points
    updatedParticipants.sort(
      (a, b) => b.weeklyPoints.compareTo(a.weeklyPoints),
    );

    // Re-assign 1..30 ranks
    final ranked = <LeagueParticipant>[];
    for (var i = 0; i < updatedParticipants.length; i++) {
      ranked.add(updatedParticipants[i].copyWith(rank: i + 1));
    }

    return LeagueCohort(
      id: cohort.id,
      tier: cohort.tier,
      weekStartDate: cohort.weekStartDate,
      weekEndDate: cohort.weekEndDate,
      participants: ranked,
    );
  }

  /// Minimum weekly XP required to promote from [tier] when competing solo
  /// without a live multi-runner cohort.
  static int soloPromotionXpThreshold(LeagueTier tier) {
    switch (tier) {
      case LeagueTier.bronze:
        return 150;
      case LeagueTier.silver:
        return 250;
      case LeagueTier.gold:
        return 400;
      case LeagueTier.tartan:
        return 600;
      case LeagueTier.diamond:
        return 800;
    }
  }

  /// Evaluates promotion, retention, or relegation if a week has ended.
  Future<bool> checkAndResolveSundayCut({
    required UserProfile profile,
    DateTime? now,
  }) async {
    final epoch = _cacheEpoch;
    final wipeEpoch = AwsBackupService.instance.wipeEpoch;
    final prefs = await SharedPreferences.getInstance();
    if (_cacheEpoch != epoch ||
        AwsBackupService.instance.wipeEpoch != wipeEpoch) {
      return false;
    }
    final raw = prefs.getString(_cohortKey);
    if (raw == null) return false;

    final currentTime = now ?? DateTime.now();
    if (_cachedCohort != null &&
        _cachedCohortRaw == raw &&
        currentTime.isBefore(_cachedCohort!.weekEndDate)) {
      return false;
    }

    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final cohort = LeagueCohort.fromJson(decoded);

      // If week hasn't ended yet, nothing to resolve
      if (currentTime.isBefore(cohort.weekEndDate)) {
        _cachedCohort = cohort;
        _cachedCohortRaw = raw;
        return false;
      }

      final lastResolved = prefs.getString(_lastResolvedWeekKey);
      if (lastResolved == cohort.id) return false;

      final user = cohort.currentUser;
      if (user == null) return false;

      final currentTier = cohort.tier;
      var newTier = currentTier;
      final profileService = UserProfileService();
      final resolvedXp = math.max(
        user.weeklyPoints,
        calculateUserWeeklyXp(profile, cohort.weekStartDate),
      );
      final isSoloCohort = cohort.participants.length <= 1;

      final shouldPromote = isSoloCohort
          ? resolvedXp >= soloPromotionXpThreshold(currentTier)
          : resolvedXp > 0 && user.rank <= LeagueCohort.promotionCutoff;
      final shouldRelegate =
          !isSoloCohort &&
          cohort.participants.length >= LeagueCohort.relegationCutoff &&
          user.rank >= LeagueCohort.relegationCutoff;

      if (shouldPromote) {
        // PROMOTION!
        if (currentTier.nextTier != null) {
          newTier = currentTier.nextTier!;
          await setCurrentTier(
            newTier,
            expectedEpoch: epoch,
            expectedWipeEpoch: wipeEpoch,
          );
          if (_cacheEpoch != epoch ||
              AwsBackupService.instance.wipeEpoch != wipeEpoch) {
            return false;
          }
        }
        final bonusXp = currentTier.promotionXpBonus;
        await profileService.addXpTransaction(
          XpTransaction(
            id: '${currentTime.millisecondsSinceEpoch}_league_promotion',
            amount: bonusXp,
            title: 'Postup do ${newTier.displayName}!',
            timestamp: currentTime,
            type: XpTransactionType.other,
          ),
        );
        if (_cacheEpoch != epoch ||
            AwsBackupService.instance.wipeEpoch != wipeEpoch) {
          return false;
        }
        HapticService.success();
      } else if (shouldRelegate) {
        // RELEGATION (with Bronze rookie protection)
        if (currentTier != LeagueTier.bronze &&
            currentTier.previousTier != null) {
          newTier = currentTier.previousTier!;
          await setCurrentTier(
            newTier,
            expectedEpoch: epoch,
            expectedWipeEpoch: wipeEpoch,
          );
          if (_cacheEpoch != epoch ||
              AwsBackupService.instance.wipeEpoch != wipeEpoch) {
            return false;
          }
        }
        HapticService.warning();
      }

      if (_cacheEpoch != epoch ||
          AwsBackupService.instance.wipeEpoch != wipeEpoch) {
        return false;
      }
      await prefs.setString(_lastResolvedWeekKey, cohort.id);
      if (_cacheEpoch != epoch ||
          AwsBackupService.instance.wipeEpoch != wipeEpoch) {
        return false;
      }
      await prefs.remove(_cohortKey); // Ready for new week
      if (_cacheEpoch == epoch) {
        _cachedCohort = null;
      }
      AwsBackupService.instance.scheduleSync(expectedWipeEpoch: wipeEpoch);
      return true;
    } catch (e) {
      debugPrint('[WeeklyLeagueService] Sunday cut resolution error: $e');
      return false;
    }
  }

  /// Generates a cohort with real user data, and optional test competitors.
  LeagueCohort _generateCohort({
    required String weekId,
    required LeagueTier tier,
    required DateTime weekStart,
    required DateTime weekEnd,
    required UserProfile profile,
    double weeklyKm = 0.0,
    int workoutsCount = 0,
    int streakDays = 0,
    String? paceSnippet,
  }) {
    final random = math.Random(weekId.hashCode);
    final userXp = calculateUserWeeklyXp(profile, weekStart);

    final participants = <LeagueParticipant>[];

    if (enableSimulatedCompetitors) {
      // Base point distribution tuned to the tier
      int tierBase;
      int tierSpread;
      switch (tier) {
        case LeagueTier.bronze:
          tierBase = 120;
          tierSpread = 90;
          break;
        case LeagueTier.silver:
          tierBase = 220;
          tierSpread = 140;
          break;
        case LeagueTier.gold:
          tierBase = 380;
          tierSpread = 200;
          break;
        case LeagueTier.tartan:
          tierBase = 580;
          tierSpread = 260;
          break;
        case LeagueTier.diamond:
          tierBase = 850;
          tierSpread = 350;
          break;
      }

      final names = [
        'Tereza Novotná',
        'Matěj Dvořák',
        'Lucie Černá',
        'Jan Procházka',
        'Jakub Kučera',
        'Eliška Veselá',
        'Martin Horák',
        'Anna Němcová',
        'Tomáš Marek',
        'Karolína Pospíšilová',
        'David Hájek',
        'Veronika Králová',
        'Filip Jelínek',
        'Adéla Růžičková',
        'Ondřej Fiala',
        'Barbora Benešová',
        'Lukáš Sedláček',
        'Kristýna Machová',
        'Adam Holub',
        'Viktorie Sýkorová',
        'Vojtěch Kříž',
        'Natálie Kolářová',
        'Daniel Šimek',
        'Klára Bartošová',
        'Michal Urban',
        'Zuzana Malá',
        'Petr Vlček',
        'Simona Dostálová',
        'Richard Dušek',
      ];

      final pacePresets = [
        '3:48 /km',
        '4:12 /km',
        '4:25 /km',
        '4:38 /km',
        '4:52 /km',
        '5:05 /km',
        '5:18 /km',
        '5:35 /km',
        '5:50 /km',
      ];

      for (var i = 0; i < 29; i++) {
        final name = names[i % names.length];
        final positionFactor = (29 - i) / 29.0;
        final noise = (random.nextDouble() - 0.5) * tierSpread * 0.4;
        final pts = (tierBase * (0.4 + 1.2 * positionFactor) + noise)
            .round()
            .clamp(10, 2500);
        final km = (pts * 0.08 + random.nextDouble() * 5.0).clamp(3.0, 110.0);
        final pace = pacePresets[random.nextInt(pacePresets.length)];

        participants.add(
          LeagueParticipant(
            id: 'competitor_${weekId}_$i',
            name: name,
            weeklyPoints: pts,
            rank: 1,
            isCurrentUser: false,
            weeklyKm: double.parse(km.toStringAsFixed(1)),
            paceSnippet: pace,
            workoutsCount: (pts / 40).round().clamp(1, 7),
            streakDays: random.nextInt(45) + 2,
          ),
        );
      }
    }

    // Add current user with strictly authentic data
    participants.add(
      LeagueParticipant(
        id: 'current_user_${profile.name}',
        name: profile.name.isNotEmpty ? profile.name : 'Ty (Runcyra)',
        weeklyPoints: userXp,
        rank: 1,
        isCurrentUser: true,
        weeklyKm: weeklyKm,
        paceSnippet: paceSnippet,
        workoutsCount: workoutsCount,
        streakDays: streakDays,
      ),
    );

    // Sort descending by points
    participants.sort((a, b) => b.weeklyPoints.compareTo(a.weeklyPoints));

    // Assign final ranks
    final ranked = <LeagueParticipant>[];
    for (var i = 0; i < participants.length; i++) {
      ranked.add(participants[i].copyWith(rank: i + 1));
    }

    return LeagueCohort(
      id: weekId,
      tier: tier,
      weekStartDate: weekStart,
      weekEndDate: weekEnd,
      participants: ranked,
    );
  }

  static DateTime _getWeekStartMonday(DateTime dt) {
    final d = DateTime(dt.year, dt.month, dt.day);
    return d.subtract(Duration(days: d.weekday - 1));
  }

  static DateTime _getWeekEndSunday(DateTime dt) {
    final monday = _getWeekStartMonday(dt);
    return DateTime(monday.year, monday.month, monday.day + 6, 23, 59, 59);
  }

  static String _formatWeekId(DateTime monday) {
    return 'cohort_${monday.year}_W${((monday.day + monday.month * 31) / 7).ceil()}';
  }
}
