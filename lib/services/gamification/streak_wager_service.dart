import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/gamification/streak_wager_models.dart';
import '../../models/training_session.dart';
import '../../models/user_profile.dart';
import '../../models/xp_transaction.dart';
import '../effects/celebration_service.dart';
import '../haptic_service.dart';
import '../aws/aws_backup_service.dart';
import '../training/training_service.dart';

/// Service managing discipline streak wagers (Loss Aversion commitment device).
class StreakWagerService {
  StreakWagerService._internal();
  static final StreakWagerService instance = StreakWagerService._internal();

  static const String _activeWagerKey = 'streak_wager_active_v2';
  static const String _wagerHistoryKey = 'streak_wager_history_v2';

  StreakWager? _cachedWager;
  String? _cachedWagerRaw;
  int _cacheEpoch = 0;

  void clearCache() {
    _cacheEpoch++;
    _cachedWager = null;
    _cachedWagerRaw = null;
  }

  /// Fetches the currently active discipline wager for the week, if any.
  Future<StreakWager?> getActiveWager() async {
    final epoch = _cacheEpoch;
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_activeWagerKey);
    if (raw == null) {
      if (epoch == _cacheEpoch) {
        _cachedWager = null;
        _cachedWagerRaw = null;
      }
      return null;
    }
    if (_cachedWager != null && _cachedWagerRaw == raw) {
      return _cachedWager;
    }

    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final wager = StreakWager.fromJson(decoded);
      if (epoch == _cacheEpoch) {
        _cachedWager = wager;
        _cachedWagerRaw = raw;
      }
      return wager;
    } catch (e) {
      debugPrint('[StreakWagerService] Error reading active wager: $e');
      return null;
    }
  }

  /// Places a new weekly discipline wager.
  ///
  /// Deducts [amount] XP upfront. If the runner completes [targetWorkouts] by
  /// Sunday 23:59, they receive back 2x [amount] XP.
  Future<bool> placeWager({
    required int amount,
    required int targetWorkouts,
    required UserProfileService profileService,
    List<TrainingSession>? existingSessions,
    DateTime? now,
  }) async {
    if (amount <= 0 || targetWorkouts <= 0) return false;

    final epoch = _cacheEpoch;
    final wipeEpoch = AwsBackupService.instance.wipeEpoch;
    final currentTime = now ?? DateTime.now();

    // Check if there is already an active wager for this week.
    // Auto-resolve expired wagers from previous weeks so they never block new ones.
    var existing = await getActiveWager();
    if (_cacheEpoch != epoch ||
        AwsBackupService.instance.wipeEpoch != wipeEpoch) {
      return false;
    }
    if (existing != null &&
        existing.isActive &&
        currentTime.isAfter(existing.endDate)) {
      final sessions =
          existingSessions ?? await TrainingService().getAllTrainingSessions();
      if (_cacheEpoch != epoch ||
          AwsBackupService.instance.wipeEpoch != wipeEpoch) {
        return false;
      }
      await syncWagerProgress(
        sessions: sessions,
        profileService: profileService,
        now: currentTime,
      );
      if (_cacheEpoch != epoch ||
          AwsBackupService.instance.wipeEpoch != wipeEpoch) {
        return false;
      }
      existing = await getActiveWager();
      if (_cacheEpoch != epoch ||
          AwsBackupService.instance.wipeEpoch != wipeEpoch) {
        return false;
      }
    }
    if (existing != null && existing.isActive) {
      debugPrint('[StreakWagerService] Active wager already in progress.');
      HapticService.warning();
      return false;
    }

    final profile = await profileService.getProfile();
    if (_cacheEpoch != epoch ||
        AwsBackupService.instance.wipeEpoch != wipeEpoch) {
      return false;
    }
    if (profile.totalXp < amount) {
      debugPrint('[StreakWagerService] Insufficient XP ($amount required).');
      HapticService.error();
      return false;
    }

    final monday = _getWeekStartMonday(currentTime);
    final sunday = _getWeekEndSunday(currentTime);
    final wagerId = 'wager_${currentTime.millisecondsSinceEpoch}';

    // 1. Deduct XP transaction
    await profileService.addXpTransaction(
      XpTransaction(
        id: '${wagerId}_stake',
        amount: -amount,
        title: 'Sázka na disciplínu: $targetWorkouts tréninků',
        timestamp: currentTime,
        type: XpTransactionType.other,
      ),
    );
    if (_cacheEpoch != epoch ||
        AwsBackupService.instance.wipeEpoch != wipeEpoch) {
      return false;
    }

    // 2. Create wager record
    final wager = StreakWager(
      id: wagerId,
      wagerAmount: amount,
      targetWorkouts: targetWorkouts,
      completedWorkouts: 0,
      startDate: monday,
      endDate: sunday,
      status: StreakWagerStatus.active,
      createdAt: currentTime,
    );

    final prefs = await SharedPreferences.getInstance();
    if (_cacheEpoch != epoch ||
        AwsBackupService.instance.wipeEpoch != wipeEpoch) {
      return false;
    }
    final encoded = jsonEncode(wager.toJson());
    await prefs.setString(_activeWagerKey, encoded);
    if (_cacheEpoch != epoch ||
        AwsBackupService.instance.wipeEpoch != wipeEpoch) {
      return false;
    }
    _cachedWager = wager;
    _cachedWagerRaw = encoded;

    HapticService.heavy();
    AwsBackupService.instance.scheduleSync(expectedWipeEpoch: wipeEpoch);
    return true;
  }

  /// Evaluates and syncs current workout progress with the active wager.
  Future<StreakWager?> syncWagerProgress({
    required List<TrainingSession> sessions,
    required UserProfileService profileService,
    DateTime? now,
  }) async {
    final epoch = _cacheEpoch;
    final wipeEpoch = AwsBackupService.instance.wipeEpoch;
    final wager = await getActiveWager();
    if (wager == null ||
        _cacheEpoch != epoch ||
        AwsBackupService.instance.wipeEpoch != wipeEpoch) {
      return null;
    }

    final currentTime = now ?? DateTime.now();

    // Count qualifying sessions completed inclusively from Monday 00:00:00 to Sunday 23:59:59
    final weekWorkouts = sessions.where((s) {
      return !s.dateTime.isBefore(wager.startDate) &&
          !s.dateTime.isAfter(wager.endDate);
    }).length;

    var updatedWager = wager.copyWith(completedWorkouts: weekWorkouts);

    // If wager is still active but the week period has concluded (Sunday 23:59:59 passed)
    if (wager.isActive && currentTime.isAfter(wager.endDate)) {
      if (weekWorkouts >= wager.targetWorkouts) {
        // WON! Double the XP returned!
        updatedWager = updatedWager.copyWith(
          status: StreakWagerStatus.won,
          resolvedAt: currentTime,
        );
        final payout = wager.potentialReward;
        await profileService.addXpTransaction(
          XpTransaction(
            id: '${wager.id}_payout',
            amount: payout,
            title:
                'Výhra ze sázky na disciplínu (${wager.targetWorkouts}/${wager.targetWorkouts})!',
            timestamp: currentTime,
            type: XpTransactionType.other,
          ),
        );
        if (_cacheEpoch != epoch ||
            AwsBackupService.instance.wipeEpoch != wipeEpoch) {
          return null;
        }
        CelebrationService.instance.trigger(CelebrationType.streakMilestone);
        HapticService.success();
      } else {
        // LOST! Forfeited
        updatedWager = updatedWager.copyWith(
          status: StreakWagerStatus.lost,
          resolvedAt: currentTime,
        );
        HapticService.error();
      }

      await _archiveWager(
        updatedWager,
        expectedEpoch: epoch,
        expectedWipeEpoch: wipeEpoch,
      );
      return (_cacheEpoch == epoch &&
              AwsBackupService.instance.wipeEpoch == wipeEpoch)
          ? updatedWager
          : null;
    }

    // Still ongoing in active week: skip redundant write when progress is unchanged.
    if (updatedWager.completedWorkouts == wager.completedWorkouts) {
      return wager;
    }
    final prefs = await SharedPreferences.getInstance();
    if (_cacheEpoch != epoch ||
        AwsBackupService.instance.wipeEpoch != wipeEpoch) {
      return null;
    }
    final encoded = jsonEncode(updatedWager.toJson());
    await prefs.setString(_activeWagerKey, encoded);
    if (_cacheEpoch != epoch ||
        AwsBackupService.instance.wipeEpoch != wipeEpoch) {
      return null;
    }
    _cachedWager = updatedWager;
    _cachedWagerRaw = encoded;
    return updatedWager;
  }

  /// Cancels an active wager before any workouts start (emergency refund).
  Future<bool> cancelActiveWager(UserProfileService profileService) async {
    final epoch = _cacheEpoch;
    final wipeEpoch = AwsBackupService.instance.wipeEpoch;
    final wager = await getActiveWager();
    if (_cacheEpoch != epoch ||
        AwsBackupService.instance.wipeEpoch != wipeEpoch) {
      return false;
    }
    if (wager == null || !wager.isActive || wager.completedWorkouts > 0) {
      return false;
    }

    // Refund staked XP
    await profileService.addXpTransaction(
      XpTransaction(
        id: '${wager.id}_refund',
        amount: wager.wagerAmount,
        title: 'Vrácení sázky na disciplínu',
        timestamp: DateTime.now(),
        type: XpTransactionType.other,
      ),
    );
    if (_cacheEpoch != epoch ||
        AwsBackupService.instance.wipeEpoch != wipeEpoch) {
      return false;
    }

    final prefs = await SharedPreferences.getInstance();
    if (_cacheEpoch != epoch ||
        AwsBackupService.instance.wipeEpoch != wipeEpoch) {
      return false;
    }
    await prefs.remove(_activeWagerKey);
    if (_cacheEpoch == epoch) {
      _cachedWager = null;
      _cachedWagerRaw = null;
    }
    HapticService.medium();
    return true;
  }

  Future<void> _archiveWager(
    StreakWager wager, {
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
    await prefs.remove(_activeWagerKey);
    if (_cacheEpoch != epoch ||
        AwsBackupService.instance.wipeEpoch != wipeEpoch) {
      return;
    }
    _cachedWager = null;
    _cachedWagerRaw = null;

    final historyRaw = prefs.getStringList(_wagerHistoryKey) ?? <String>[];
    historyRaw.add(jsonEncode(wager.toJson()));
    await prefs.setStringList(_wagerHistoryKey, historyRaw);
  }

  static DateTime _getWeekStartMonday(DateTime dt) {
    final d = DateTime(dt.year, dt.month, dt.day);
    return d.subtract(Duration(days: d.weekday - 1));
  }

  static DateTime _getWeekEndSunday(DateTime dt) {
    final monday = _getWeekStartMonday(dt);
    return DateTime(monday.year, monday.month, monday.day + 6, 23, 59, 59);
  }
}
