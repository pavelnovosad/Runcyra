import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/gamification/streak_shield_state.dart';
import '../models/training_session.dart';
import '../models/user_profile.dart';
import '../models/xp_transaction.dart';
import 'haptic_service.dart';
import 'monetization/athlete_wealth_service.dart';
import 'aws/aws_backup_service.dart';
import '../utils/calendar_date_utils.dart';

class StreakService {
  static const String _currentStreakKey = 'training_current_streak';
  static const String _longestStreakKey = 'training_longest_streak';
  static const String _shieldStateKey = 'training_streak_shield_state_v2';

  static int? _cachedCurrentStreak;
  static int? _cachedLongestStreak;
  static String? _cachedShieldRaw;
  static StreakShieldState? _cachedShieldState;
  static int _cacheEpoch = 0;

  static void clearCache() {
    _cacheEpoch++;
    _cachedCurrentStreak = null;
    _cachedLongestStreak = null;
    _cachedShieldRaw = null;
    _cachedShieldState = null;
  }

  /// Fetches current streak count (cached in memory).
  Future<int> getCurrentStreak() async {
    final cached = _cachedCurrentStreak;
    if (cached != null) return cached;
    final epoch = _cacheEpoch;
    final prefs = await SharedPreferences.getInstance();
    final value = prefs.getInt(_currentStreakKey) ?? 0;
    if (epoch == _cacheEpoch) {
      _cachedCurrentStreak = value;
    }
    return value;
  }

  /// Fetches longest streak count (cached in memory).
  Future<int> getLongestStreak() async {
    final cached = _cachedLongestStreak;
    if (cached != null) return cached;
    final epoch = _cacheEpoch;
    final prefs = await SharedPreferences.getInstance();
    final value = prefs.getInt(_longestStreakKey) ?? 0;
    if (epoch == _cacheEpoch) {
      _cachedLongestStreak = value;
    }
    return value;
  }

  /// Retrieves the current Rest Day Shield state, automatically checking
  /// for the Monday free grant.
  Future<StreakShieldState> getShieldState() async {
    final epoch = _cacheEpoch;
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_shieldStateKey);
    StreakShieldState state;

    if (raw != null && _cachedShieldState != null && _cachedShieldRaw == raw) {
      state = _cachedShieldState!;
    } else if (raw != null) {
      try {
        state = StreakShieldState.fromJson(
          jsonDecode(raw) as Map<String, dynamic>,
        );
        if (epoch == _cacheEpoch) {
          _cachedShieldRaw = raw;
          _cachedShieldState = state;
        }
      } catch (e) {
        debugPrint('[StreakService] Error decoding shield state: $e');
        state = StreakShieldState.initial();
      }
    } else {
      // Sync with AthleteWealthService if available
      final existingWealthShields = AthleteWealthService.instance.streakShields;
      state = StreakShieldState(
        shieldCount: existingWealthShields.clamp(
          1,
          StreakShieldState.maxCapacity,
        ),
        lastFreeShieldGrantedMonday: _currentMonday(DateTime.now()),
      );
    }

    // Check if a new week has started and Monday free shield should be awarded
    final updatedState = await _evaluateMondayFreeShield(state);
    if (updatedState != state) {
      await saveShieldState(updatedState);
      return updatedState;
    }

    return state;
  }

  /// Persists the Rest Day Shield state and syncs with wealth ledger.
  Future<void> saveShieldState(StreakShieldState state) async {
    final epoch = _cacheEpoch;
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(state.toJson());
    await prefs.setString(_shieldStateKey, encoded);
    if (epoch == _cacheEpoch) {
      _cachedShieldRaw = encoded;
      _cachedShieldState = state;
    }

    // Keep AthleteWealthService in sync
    final diff =
        state.shieldCount - AthleteWealthService.instance.streakShields;
    if (diff > 0) {
      await AthleteWealthService.instance.addStreakShields(
        diff,
        reason: 'Rest Day Shield sync',
      );
    } else if (diff < 0) {
      for (var i = 0; i < diff.abs(); i++) {
        await AthleteWealthService.instance.spendStreakShield(
          reason: 'Rest Day Shield consumption sync',
        );
      }
    }
  }

  /// Evaluates whether the runner is entitled to this week's free Monday shield (1x per week).
  Future<StreakShieldState> _evaluateMondayFreeShield(
    StreakShieldState state,
  ) async {
    final now = DateTime.now();
    final thisMonday = _currentMonday(now);

    if (!state.isFreeShieldClaimedForCurrentWeek(now)) {
      // Award 1 free shield, capped at maximum 3 to prevent abuse
      final nextCount = (state.shieldCount + 1).clamp(
        0,
        StreakShieldState.maxCapacity,
      );
      debugPrint(
        '[StreakService] Granting Monday FREE Rest Day Shield! ($nextCount/${StreakShieldState.maxCapacity})',
      );
      final newState = state.copyWith(
        shieldCount: nextCount,
        lastFreeShieldGrantedMonday: thisMonday,
      );
      return newState;
    }
    return state;
  }

  /// Manually activate a rest day shield for today (supercompensation day).
  /// Preserves streak and displays the ice crystal ❄️ for 24 hours.
  Future<bool> activateRestDayShield({String? customReason}) async {
    final state = await getShieldState();
    if (state.shieldCount <= 0) {
      HapticService.error();
      return false;
    }

    final currentStreak = await getCurrentStreak();
    final today = calendarDay(DateTime.now());

    final updatedState = state.copyWith(
      shieldCount: state.shieldCount - 1,
      activeProtectionDate: today,
      protectedStreakDay: currentStreak > 0 ? currentStreak : 1,
      protectionReason:
          customReason ?? StreakShieldState.defaultRecoveryDescription,
    );

    await saveShieldState(updatedState);
    HapticService.heavy();
    AwsBackupService.instance.scheduleSync();
    return true;
  }

  /// Purchases a reserve shield using XP (max 3 shields in inventory).
  Future<bool> purchaseReserveShield(UserProfileService profileService) async {
    final state = await getShieldState();
    if (state.isFull) {
      HapticService.warning();
      return false;
    }

    final profile = await profileService.getProfile();
    if (profile.totalXp < StreakShieldState.extraShieldXpCost) {
      HapticService.error();
      return false;
    }

    // Deduct XP via transaction
    await profileService.addXpTransaction(
      XpTransaction(
        id: '${DateTime.now().millisecondsSinceEpoch}_shield_purchase',
        amount: -StreakShieldState.extraShieldXpCost,
        title: 'Nákup regeneračního štítu',
        timestamp: DateTime.now(),
        type: XpTransactionType.other,
      ),
    );

    final updatedState = state.copyWith(
      shieldCount: (state.shieldCount + 1).clamp(
        0,
        StreakShieldState.maxCapacity,
      ),
    );
    await saveShieldState(updatedState);

    HapticService.success();
    return true;
  }

  /// Calculates streaks from list of training sessions.
  Future<({int currentStreak, int longestStreak})>
  computeAndSyncStreaksFromSessions(List<TrainingSession> sessions) async {
    final shieldState = await getShieldState();
    final normalizedDays = _uniqueSessionDays(sessions);

    final calculation = await _calculateCurrentStreakWithShield(
      normalizedDays,
      shieldState,
    );

    final currentStreak = calculation.streak;
    final longestStreak = _calculateLongestStreak(normalizedDays);

    final prefs = await SharedPreferences.getInstance();
    final prevCurrent = prefs.getInt(_currentStreakKey);
    final prevLongest = prefs.getInt(_longestStreakKey) ?? 0;
    final effectiveLongest = longestStreak > prevLongest
        ? longestStreak
        : prevLongest;
    var changed = false;

    final epoch = _cacheEpoch;
    if (prevCurrent != currentStreak) {
      await prefs.setInt(_currentStreakKey, currentStreak);
      if (epoch == _cacheEpoch) _cachedCurrentStreak = currentStreak;
      changed = true;
    } else if (epoch == _cacheEpoch) {
      _cachedCurrentStreak = currentStreak;
    }
    if (longestStreak > prevLongest) {
      await prefs.setInt(_longestStreakKey, longestStreak);
      if (epoch == _cacheEpoch) _cachedLongestStreak = longestStreak;
      changed = true;
    } else if (epoch == _cacheEpoch) {
      _cachedLongestStreak = prevLongest;
    }

    if (calculation.updatedShieldState != null) {
      await saveShieldState(calculation.updatedShieldState!);
      changed = true;
    }

    if (changed) {
      AwsBackupService.instance.scheduleSync();
    }

    return (currentStreak: currentStreak, longestStreak: effectiveLongest);
  }

  Future<void> calculateStreaksFromSessions(
    List<TrainingSession> sessions,
  ) async {
    await computeAndSyncStreaksFromSessions(sessions);
  }

  Future<void> incrementStreak() async {
    final epoch = _cacheEpoch;
    final prefs = await SharedPreferences.getInstance();
    final current = (prefs.getInt(_currentStreakKey) ?? 0) + 1;
    final longest = prefs.getInt(_longestStreakKey) ?? 0;

    await prefs.setInt(_currentStreakKey, current);
    if (epoch == _cacheEpoch) _cachedCurrentStreak = current;
    if (current > longest) {
      await prefs.setInt(_longestStreakKey, current);
      if (epoch == _cacheEpoch) _cachedLongestStreak = current;
    }
    AwsBackupService.instance.scheduleSync();
  }

  Future<void> resetStreak() async {
    final epoch = _cacheEpoch;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_currentStreakKey, 0);
    await prefs.setInt(_longestStreakKey, 0);
    if (epoch == _cacheEpoch) {
      _cachedCurrentStreak = 0;
      _cachedLongestStreak = 0;
    }
    AwsBackupService.instance.scheduleSync();
  }

  Set<DateTime> _uniqueSessionDays(List<TrainingSession> sessions) {
    return sessions.map((session) => calendarDay(session.dateTime)).toSet();
  }

  Future<_StreakCalculationResult> _calculateCurrentStreakWithShield(
    Set<DateTime> sessionDays,
    StreakShieldState shieldState,
  ) async {
    if (sessionDays.isEmpty && !shieldState.isProtectedToday) {
      return _StreakCalculationResult(streak: 0);
    }

    final today = calendarDay(DateTime.now());
    final yesterday = DateTime(today.year, today.month, today.day - 1);
    final twoDaysAgo = DateTime(today.year, today.month, today.day - 2);

    DateTime? anchor;
    StreakShieldState? updatedShieldState;

    if (sessionDays.contains(today)) {
      // Trained today! Normal active flame
      anchor = today;
    } else if (shieldState.isProtectedToday) {
      // Today is shielded by rest day!
      anchor = yesterday;
    } else if (sessionDays.contains(yesterday)) {
      // Trained yesterday; today is pending
      anchor = yesterday;
    } else if (sessionDays.contains(twoDaysAgo)) {
      // Missed yesterday! Auto-trigger shield if available
      if (shieldState.shieldCount > 0) {
        anchor = yesterday;
        updatedShieldState = shieldState.copyWith(
          shieldCount: shieldState.shieldCount - 1,
          activeProtectionDate: yesterday,
          protectionReason: 'Automatická ochrana včerejší regenerace',
        );
        debugPrint(
          '[StreakService] Auto-consumed Rest Day Shield to protect missed yesterday!',
        );
      } else {
        return _StreakCalculationResult(streak: 0);
      }
    } else {
      return _StreakCalculationResult(streak: 0);
    }

    var streak = 0;
    var cursor = anchor;
    while (sessionDays.contains(cursor) ||
        (updatedShieldState?.activeProtectionDate == cursor) ||
        (shieldState.activeProtectionDate == cursor)) {
      streak++;
      cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
    }

    return _StreakCalculationResult(
      streak: streak,
      updatedShieldState: updatedShieldState,
    );
  }

  int _calculateLongestStreak(Set<DateTime> sessionDays) {
    if (sessionDays.isEmpty) return 0;

    final sortedDays = sessionDays.toList()..sort();
    var longest = 1;
    var current = 1;

    for (var i = 1; i < sortedDays.length; i++) {
      final previous = sortedDays[i - 1];
      final currentDay = sortedDays[i];
      final difference =
          DateTime.utc(currentDay.year, currentDay.month, currentDay.day)
              .difference(
                DateTime.utc(previous.year, previous.month, previous.day),
              )
              .inDays;

      if (difference == 1) {
        current++;
      } else if (difference > 1) {
        if (current > longest) {
          longest = current;
        }
        current = 1;
      }
    }

    if (current > longest) {
      longest = current;
    }

    return longest;
  }

  static DateTime _currentMonday(DateTime dt) {
    final clean = DateTime(dt.year, dt.month, dt.day);
    return clean.subtract(Duration(days: clean.weekday - 1));
  }
}

class _StreakCalculationResult {
  final int streak;
  final StreakShieldState? updatedShieldState;

  _StreakCalculationResult({required this.streak, this.updatedShieldState});
}
