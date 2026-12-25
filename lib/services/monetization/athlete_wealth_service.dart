import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../models/user_profile.dart';
import '../aws/aws_backup_service.dart';

/// Models the athlete's in-app wealth and monetization counters.
class AthleteWealthState {
  final int diamondGems;
  final int energyCredits;
  final int freeAiQuestionsUsedToday;
  final int rewardedAdsWatchedToday;
  final String lastResetDate;
  final int streakShields;
  final bool isStarterPackClaimed;

  const AthleteWealthState({
    required this.diamondGems,
    required this.energyCredits,
    required this.freeAiQuestionsUsedToday,
    required this.rewardedAdsWatchedToday,
    required this.lastResetDate,
    this.streakShields = 1,
    this.isStarterPackClaimed = false,
  });

  factory AthleteWealthState.initial() {
    final today = _formatDate(DateTime.now());
    return AthleteWealthState(
      diamondGems: 120, // Starting bonus for new athletes
      energyCredits: 48500, // Initial game balance
      freeAiQuestionsUsedToday: 0,
      rewardedAdsWatchedToday: 0,
      lastResetDate: today,
      streakShields: 1, // 1 free shield to protect initial streak
      isStarterPackClaimed: false,
    );
  }

  static String _formatDate(DateTime dt) =>
      '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';

  AthleteWealthState copyWith({
    int? diamondGems,
    int? energyCredits,
    int? freeAiQuestionsUsedToday,
    int? rewardedAdsWatchedToday,
    String? lastResetDate,
    int? streakShields,
    bool? isStarterPackClaimed,
  }) {
    return AthleteWealthState(
      diamondGems: diamondGems ?? this.diamondGems,
      energyCredits: energyCredits ?? this.energyCredits,
      freeAiQuestionsUsedToday:
          freeAiQuestionsUsedToday ?? this.freeAiQuestionsUsedToday,
      rewardedAdsWatchedToday:
          rewardedAdsWatchedToday ?? this.rewardedAdsWatchedToday,
      lastResetDate: lastResetDate ?? this.lastResetDate,
      streakShields: streakShields ?? this.streakShields,
      isStarterPackClaimed: isStarterPackClaimed ?? this.isStarterPackClaimed,
    );
  }

  Map<String, dynamic> toJson() => {
    'diamondGems': diamondGems,
    'energyCredits': energyCredits,
    'freeAiQuestionsUsedToday': freeAiQuestionsUsedToday,
    'rewardedAdsWatchedToday': rewardedAdsWatchedToday,
    'lastResetDate': lastResetDate,
    'streakShields': streakShields,
    'isStarterPackClaimed': isStarterPackClaimed,
  };

  factory AthleteWealthState.fromJson(Map<String, dynamic> json) {
    return AthleteWealthState(
      diamondGems: json['diamondGems'] as int? ?? 120,
      energyCredits: json['energyCredits'] as int? ?? 48500,
      freeAiQuestionsUsedToday: json['freeAiQuestionsUsedToday'] as int? ?? 0,
      rewardedAdsWatchedToday: json['rewardedAdsWatchedToday'] as int? ?? 0,
      lastResetDate:
          json['lastResetDate'] as String? ?? _formatDate(DateTime.now()),
      streakShields: json['streakShields'] as int? ?? 1,
      isStarterPackClaimed: json['isStarterPackClaimed'] as bool? ?? false,
    );
  }
}

/// Service managing virtual currency (Gems, Energy Credits), daily free trial quotas,
/// and rewarded video ad bonuses.
class AthleteWealthService {
  AthleteWealthService._internal();
  static final AthleteWealthService instance = AthleteWealthService._internal();

  static const String _keyGems = 'athlete_wealth_diamond_gems';
  static const String _keyCredits = 'athlete_wealth_energy_credits';
  static const String _keyAiQuestions = 'athlete_wealth_ai_questions_today';
  static const String _keyAdsWatched = 'athlete_wealth_ads_watched_today';
  static const String _keyResetDate = 'athlete_wealth_reset_date';
  static const String _keyStreakShields = 'athlete_wealth_streak_shields';
  static const String _keyStarterPackClaimed =
      'athlete_wealth_starter_pack_claimed';

  static const int dailyFreeAiQuestionsLimit = 3;
  static const int dailyRewardedAdsMax = 10;
  static const int streakShieldGemCost = 25;

  final ValueNotifier<AthleteWealthState> stateNotifier =
      ValueNotifier<AthleteWealthState>(AthleteWealthState.initial());

  AthleteWealthState get state => stateNotifier.value;
  int get gems => state.diamondGems;
  int get energyCredits => state.energyCredits;
  int get remainingFreeAiQuestions => 999;
  int get streakShields => state.streakShields;
  bool get isStarterPackClaimed => state.isStarterPackClaimed;

  bool _initialized = false;
  int _stateEpoch = 0;
  int get stateEpoch => _stateEpoch;

  /// Clears in-memory wealth balances and initialization flag on sign-out so a
  /// subsequent account never inherits the previous user's balances.
  void resetInMemoryState() {
    _stateEpoch++;
    _initialized = false;
    stateNotifier.value = AthleteWealthState.initial();
  }

  Future<void> initialize() async {
    if (_initialized) return;
    final epoch = _stateEpoch;
    final wipeEpoch = AwsBackupService.instance.wipeEpoch;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (epoch != _stateEpoch ||
          wipeEpoch != AwsBackupService.instance.wipeEpoch) {
        return;
      }
      final today = AthleteWealthState._formatDate(DateTime.now());
      final storedResetDate = prefs.getString(_keyResetDate) ?? today;

      int gems = prefs.getInt(_keyGems) ?? 120;
      int credits = prefs.getInt(_keyCredits) ?? 48500;
      int aiQuestions = prefs.getInt(_keyAiQuestions) ?? 0;
      int adsWatched = prefs.getInt(_keyAdsWatched) ?? 0;
      int shields = prefs.getInt(_keyStreakShields) ?? 1;
      bool starterPack = prefs.getBool(_keyStarterPackClaimed) ?? false;

      // Reset daily counters on a new calendar day
      if (storedResetDate != today) {
        aiQuestions = 0;
        adsWatched = 0;
        await Future.wait([
          prefs.setString(_keyResetDate, today),
          prefs.setInt(_keyAiQuestions, 0),
          prefs.setInt(_keyAdsWatched, 0),
        ]);
        if (epoch != _stateEpoch ||
            wipeEpoch != AwsBackupService.instance.wipeEpoch) {
          return;
        }
      }

      stateNotifier.value = AthleteWealthState(
        diamondGems: gems,
        energyCredits: credits,
        freeAiQuestionsUsedToday: aiQuestions,
        rewardedAdsWatchedToday: adsWatched,
        lastResetDate: today,
        streakShields: shields,
        isStarterPackClaimed: starterPack,
      );
      _initialized = true;
    } catch (e) {
      debugPrint('[AthleteWealthService] Initialization error: $e');
    }
  }

  /// Adds diamond gems (e.g., from an IAP purchase or rewarded video).
  Future<void> addGems(int amount, {String? reason}) async {
    if (amount <= 0) return;
    final epoch = _stateEpoch;
    final wipeEpoch = AwsBackupService.instance.wipeEpoch;
    final nextGems = state.diamondGems + amount;
    await _commitState(
      state.copyWith(diamondGems: nextGems),
      expectedEpoch: epoch,
      expectedWipeEpoch: wipeEpoch,
    );
    debugPrint(
      '[AthleteWealthService] Added $amount gems ($reason). Total: $nextGems',
    );
  }

  /// Atomically grants diamond gems and optional bonus energy credits in a
  /// single notification, prefs write batch, and backup sync registration.
  Future<void> grantCurrencyBundle({
    int gems = 0,
    int credits = 0,
    String? reason,
    int? expectedEpoch,
    int? expectedWipeEpoch,
  }) async {
    if (gems <= 0 && credits <= 0) return;
    final epoch = expectedEpoch ?? _stateEpoch;
    final wipeEpoch = expectedWipeEpoch ?? AwsBackupService.instance.wipeEpoch;
    if (_stateEpoch != epoch ||
        AwsBackupService.instance.wipeEpoch != wipeEpoch) {
      return;
    }
    final next = state.copyWith(
      diamondGems: gems > 0 ? state.diamondGems + gems : state.diamondGems,
      energyCredits: credits > 0
          ? state.energyCredits + credits
          : state.energyCredits,
    );
    await _commitState(
      next,
      expectedEpoch: epoch,
      expectedWipeEpoch: wipeEpoch,
    );
    debugPrint(
      '[AthleteWealthService] Granted +$gems gems, +$credits credits ($reason).',
    );
  }

  /// Attempts to spend diamond gems. Returns true if balance was sufficient.
  Future<bool> spendGems(int amount) async {
    if (amount <= 0) return true;
    if (state.diamondGems < amount) return false;

    final epoch = _stateEpoch;
    final wipeEpoch = AwsBackupService.instance.wipeEpoch;
    final nextGems = state.diamondGems - amount;
    await _commitState(
      state.copyWith(diamondGems: nextGems),
      expectedEpoch: epoch,
      expectedWipeEpoch: wipeEpoch,
    );
    debugPrint('[AthleteWealthService] Spent $amount gems. Total: $nextGems');
    return true;
  }

  /// Adds Energy Credits (e.g., converted from gems or earned from real workouts).
  Future<void> addEnergyCredits(int amount, {String? reason}) async {
    if (amount <= 0) return;
    final epoch = _stateEpoch;
    final wipeEpoch = AwsBackupService.instance.wipeEpoch;
    final nextCredits = state.energyCredits + amount;
    await _commitState(
      state.copyWith(energyCredits: nextCredits),
      expectedEpoch: epoch,
      expectedWipeEpoch: wipeEpoch,
    );
    debugPrint(
      '[AthleteWealthService] Added $amount credits ($reason). Total: $nextCredits',
    );
  }

  /// Attempts to spend Energy Credits. Returns true if balance was sufficient.
  Future<bool> spendEnergyCredits(int amount) async {
    if (amount <= 0) return true;
    if (state.energyCredits < amount) return false;

    final epoch = _stateEpoch;
    final wipeEpoch = AwsBackupService.instance.wipeEpoch;
    final nextCredits = state.energyCredits - amount;
    await _commitState(
      state.copyWith(energyCredits: nextCredits),
      expectedEpoch: epoch,
      expectedWipeEpoch: wipeEpoch,
    );
    debugPrint(
      '[AthleteWealthService] Spent $amount credits. Total: $nextCredits',
    );
    return true;
  }

  /// Converts Diamond Gems into Energy Credits at standard exchange rate (1 Gem = 1,500 EC).
  Future<bool> convertGemsToCredits(int gemsToConvert) async {
    if (gemsToConvert <= 0) return false;
    if (state.diamondGems < gemsToConvert) return false;

    final epoch = _stateEpoch;
    final wipeEpoch = AwsBackupService.instance.wipeEpoch;
    final creditsGained = gemsToConvert * 1500;
    await _commitState(
      state.copyWith(
        diamondGems: state.diamondGems - gemsToConvert,
        energyCredits: state.energyCredits + creditsGained,
      ),
      expectedEpoch: epoch,
      expectedWipeEpoch: wipeEpoch,
    );
    debugPrint(
      '[AthleteWealthService] Converted $gemsToConvert gems to $creditsGained credits.',
    );
    return true;
  }

  /// AI Coach is 100% free and unlimited for all athletes. Always succeeds.
  Future<bool> consumeAiQuestion({required bool isPro}) async {
    return true;
  }

  /// Grants a bonus after watching a rewarded video ad.
  Future<bool> grantRewardedAdBonus(String rewardType) async {
    final epoch = _stateEpoch;
    final wipeEpoch = AwsBackupService.instance.wipeEpoch;
    final today = AthleteWealthState._formatDate(DateTime.now());
    final base = state.lastResetDate != today
        ? state.copyWith(
            freeAiQuestionsUsedToday: 0,
            rewardedAdsWatchedToday: 0,
            lastResetDate: today,
          )
        : state;
    if (base.rewardedAdsWatchedToday >= dailyRewardedAdsMax) {
      if (!identical(base, state)) {
        await _commitState(
          base,
          expectedEpoch: epoch,
          expectedWipeEpoch: wipeEpoch,
        );
      }
      return false;
    }

    final nextAds = base.rewardedAdsWatchedToday + 1;
    final AthleteWealthState next = switch (rewardType) {
      'gems' => base.copyWith(
        diamondGems: base.diamondGems + 5,
        rewardedAdsWatchedToday: nextAds,
      ),
      'credits' => base.copyWith(
        energyCredits: base.energyCredits + 2500,
        rewardedAdsWatchedToday: nextAds,
      ),
      'ai_question' => base.copyWith(
        freeAiQuestionsUsedToday: (base.freeAiQuestionsUsedToday - 2).clamp(
          0,
          999,
        ),
        rewardedAdsWatchedToday: nextAds,
      ),
      _ => base.copyWith(
        diamondGems: base.diamondGems + 3,
        rewardedAdsWatchedToday: nextAds,
      ),
    };

    await _commitState(
      next,
      expectedEpoch: epoch,
      expectedWipeEpoch: wipeEpoch,
    );
    return true;
  }

  /// Adds Streak Shields to protect training consistency.
  Future<void> addStreakShields(int count, {String? reason}) async {
    if (count <= 0) return;
    final epoch = _stateEpoch;
    final wipeEpoch = AwsBackupService.instance.wipeEpoch;
    final nextShields = state.streakShields + count;
    await _commitState(
      state.copyWith(streakShields: nextShields),
      expectedEpoch: epoch,
      expectedWipeEpoch: wipeEpoch,
    );
    debugPrint(
      '[AthleteWealthService] Added $count streak shield(s) ($reason). Total: $nextShields',
    );
  }

  /// Consumes [count] Streak Shields in a single atomic write. Returns true if available.
  Future<bool> spendStreakShields(int count, {String? reason}) async {
    if (count <= 0) return true;
    if (state.streakShields < count) return false;
    final epoch = _stateEpoch;
    final wipeEpoch = AwsBackupService.instance.wipeEpoch;
    final nextShields = state.streakShields - count;
    await _commitState(
      state.copyWith(streakShields: nextShields),
      expectedEpoch: epoch,
      expectedWipeEpoch: wipeEpoch,
    );
    debugPrint(
      '[AthleteWealthService] Consumed $count streak shield(s) ($reason). Remaining: $nextShields',
    );
    return true;
  }

  /// Consumes 1 Streak Shield when a training day is missed. Returns true if available.
  Future<bool> spendStreakShield({String? reason}) =>
      spendStreakShields(1, reason: reason);

  /// Purchases a Streak Shield with Diamond Gems (25 gems).
  Future<bool> buyStreakShieldWithGems() async {
    if (state.diamondGems < streakShieldGemCost) return false;
    final epoch = _stateEpoch;
    final wipeEpoch = AwsBackupService.instance.wipeEpoch;
    await _commitState(
      state.copyWith(
        diamondGems: state.diamondGems - streakShieldGemCost,
        streakShields: state.streakShields + 1,
      ),
      expectedEpoch: epoch,
      expectedWipeEpoch: wipeEpoch,
    );
    debugPrint(
      '[AthleteWealthService] Bought 1 streak shield for $streakShieldGemCost gems.',
    );
    return true;
  }

  /// Claims the Starter Pack bonus (150 gems, 35,000 EC, 1 Streak Shield).
  Future<void> claimStarterPack({
    int? expectedEpoch,
    int? expectedWipeEpoch,
  }) async {
    final epoch = expectedEpoch ?? _stateEpoch;
    final wipeEpoch = expectedWipeEpoch ?? AwsBackupService.instance.wipeEpoch;
    if (_stateEpoch != epoch ||
        AwsBackupService.instance.wipeEpoch != wipeEpoch) {
      return;
    }
    final next = state.copyWith(
      diamondGems: state.diamondGems + 150,
      energyCredits: state.energyCredits + 35000,
      streakShields: state.streakShields + 1,
      isStarterPackClaimed: true,
    );
    await _commitState(
      next,
      expectedEpoch: epoch,
      expectedWipeEpoch: wipeEpoch,
    );
    debugPrint('[AthleteWealthService] Starter pack claimed successfully!');
  }

  /// Grants recurring PRO (weekly: +50 gems, +25,000 EC) or ELITE VIP
  /// (monthly: +500 gems, +50,000 EC) sponsor dividends when due.
  static const String _lastDividendKey = 'athlete_wealth_last_dividend_ms';

  Future<bool> claimSponsorDividendIfEligible(
    SubscriptionTier tier, {
    DateTime? now,
    int? expectedEpoch,
    int? expectedWipeEpoch,
  }) async {
    if (!tier.isProOrHigher) return false;
    final epoch = expectedEpoch ?? _stateEpoch;
    final wipeEpoch = expectedWipeEpoch ?? AwsBackupService.instance.wipeEpoch;
    if (epoch != _stateEpoch ||
        wipeEpoch != AwsBackupService.instance.wipeEpoch) {
      return false;
    }
    final currentTime = now ?? DateTime.now();
    final prefs = await SharedPreferences.getInstance();
    if (epoch != _stateEpoch ||
        wipeEpoch != AwsBackupService.instance.wipeEpoch) {
      return false;
    }
    final lastMs = prefs.getInt(_lastDividendKey);
    final requiredInterval = tier.isElite
        ? const Duration(days: 30)
        : const Duration(days: 7);
    if (lastMs != null) {
      final elapsed = currentTime.difference(
        DateTime.fromMillisecondsSinceEpoch(lastMs),
      );
      if (elapsed < requiredInterval) return false;
    }

    final gemsGain = tier.isElite ? 500 : 50;
    final creditsGain = tier.isElite ? 50000 : 25000;
    await _commitState(
      state.copyWith(
        diamondGems: state.diamondGems + gemsGain,
        energyCredits: state.energyCredits + creditsGain,
      ),
      expectedEpoch: epoch,
      expectedWipeEpoch: wipeEpoch,
      extraWrites: (p) => [
        p.setInt(_lastDividendKey, currentTime.millisecondsSinceEpoch),
      ],
    );
    return epoch == _stateEpoch &&
        wipeEpoch == AwsBackupService.instance.wipeEpoch;
  }

  Future<void> _commitState(
    AthleteWealthState next, {
    List<Future<bool>> Function(SharedPreferences prefs)? extraWrites,
    int? expectedEpoch,
    int? expectedWipeEpoch,
  }) async {
    final epoch = expectedEpoch ?? _stateEpoch;
    final wipeEpoch = expectedWipeEpoch ?? AwsBackupService.instance.wipeEpoch;
    if (_stateEpoch != epoch ||
        AwsBackupService.instance.wipeEpoch != wipeEpoch) {
      return;
    }
    final prev = state;
    stateNotifier.value = next;
    await _persistDelta(
      prev,
      next,
      extraWrites: extraWrites,
      expectedEpoch: epoch,
      expectedWipeEpoch: wipeEpoch,
    );
  }

  Future<void> _persistDelta(
    AthleteWealthState prev,
    AthleteWealthState next, {
    List<Future<bool>> Function(SharedPreferences prefs)? extraWrites,
    int? expectedEpoch,
    int? expectedWipeEpoch,
  }) async {
    final epoch = expectedEpoch ?? _stateEpoch;
    final wipeEpoch = expectedWipeEpoch ?? AwsBackupService.instance.wipeEpoch;
    if (_stateEpoch != epoch ||
        AwsBackupService.instance.wipeEpoch != wipeEpoch) {
      return;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_stateEpoch != epoch ||
          AwsBackupService.instance.wipeEpoch != wipeEpoch) {
        return;
      }
      final writes = <Future<bool>>[];
      if (prev.diamondGems != next.diamondGems) {
        writes.add(prefs.setInt(_keyGems, next.diamondGems));
      }
      if (prev.energyCredits != next.energyCredits) {
        writes.add(prefs.setInt(_keyCredits, next.energyCredits));
      }
      if (prev.freeAiQuestionsUsedToday != next.freeAiQuestionsUsedToday) {
        writes.add(
          prefs.setInt(_keyAiQuestions, next.freeAiQuestionsUsedToday),
        );
      }
      if (prev.rewardedAdsWatchedToday != next.rewardedAdsWatchedToday) {
        writes.add(prefs.setInt(_keyAdsWatched, next.rewardedAdsWatchedToday));
      }
      if (prev.lastResetDate != next.lastResetDate) {
        writes.add(prefs.setString(_keyResetDate, next.lastResetDate));
      }
      if (prev.streakShields != next.streakShields) {
        writes.add(prefs.setInt(_keyStreakShields, next.streakShields));
      }
      if (prev.isStarterPackClaimed != next.isStarterPackClaimed) {
        writes.add(
          prefs.setBool(_keyStarterPackClaimed, next.isStarterPackClaimed),
        );
      }
      if (extraWrites != null) {
        writes.addAll(extraWrites(prefs));
      }
      if (writes.isEmpty) return;
      await Future.wait(writes);
      if (_stateEpoch != epoch ||
          AwsBackupService.instance.wipeEpoch != wipeEpoch) {
        return;
      }
      AwsBackupService.instance.scheduleSync(expectedWipeEpoch: wipeEpoch);
    } catch (e) {
      debugPrint('[AthleteWealthService] Persist error: $e');
    }
  }
}
