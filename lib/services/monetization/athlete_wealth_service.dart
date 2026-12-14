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

  Future<void> initialize() async {
    if (_initialized) return;
    try {
      final prefs = await SharedPreferences.getInstance();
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
        await prefs.setString(_keyResetDate, today);
        await prefs.setInt(_keyAiQuestions, 0);
        await prefs.setInt(_keyAdsWatched, 0);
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
    final nextGems = state.diamondGems + amount;
    stateNotifier.value = state.copyWith(diamondGems: nextGems);
    await _persist();
    debugPrint(
      '[AthleteWealthService] Added $amount gems ($reason). Total: $nextGems',
    );
  }

  /// Attempts to spend diamond gems. Returns true if balance was sufficient.
  Future<bool> spendGems(int amount) async {
    if (amount <= 0) return true;
    if (state.diamondGems < amount) return false;

    final nextGems = state.diamondGems - amount;
    stateNotifier.value = state.copyWith(diamondGems: nextGems);
    await _persist();
    debugPrint('[AthleteWealthService] Spent $amount gems. Total: $nextGems');
    return true;
  }

  /// Adds Energy Credits (e.g., converted from gems or earned from real workouts).
  Future<void> addEnergyCredits(int amount, {String? reason}) async {
    if (amount <= 0) return;
    final nextCredits = state.energyCredits + amount;
    stateNotifier.value = state.copyWith(energyCredits: nextCredits);
    await _persist();
    debugPrint(
      '[AthleteWealthService] Added $amount credits ($reason). Total: $nextCredits',
    );
  }

  /// Attempts to spend Energy Credits. Returns true if balance was sufficient.
  Future<bool> spendEnergyCredits(int amount) async {
    if (amount <= 0) return true;
    if (state.energyCredits < amount) return false;

    final nextCredits = state.energyCredits - amount;
    stateNotifier.value = state.copyWith(energyCredits: nextCredits);
    await _persist();
    debugPrint(
      '[AthleteWealthService] Spent $amount credits. Total: $nextCredits',
    );
    return true;
  }

  /// Converts Diamond Gems into Energy Credits at standard exchange rate (1 Gem = 1,500 EC).
  Future<bool> convertGemsToCredits(int gemsToConvert) async {
    if (gemsToConvert <= 0) return false;
    final success = await spendGems(gemsToConvert);
    if (!success) return false;

    final creditsGained = gemsToConvert * 1500;
    await addEnergyCredits(
      creditsGained,
      reason: 'Exchange booth conversion: $gemsToConvert gems',
    );
    return true;
  }

  /// AI Coach is 100% free and unlimited for all athletes. Always succeeds.
  Future<bool> consumeAiQuestion({required bool isPro}) async {
    return true;
  }

  /// Grants a bonus after watching a rewarded video ad.
  Future<bool> grantRewardedAdBonus(String rewardType) async {
    _checkDailyReset();
    if (state.rewardedAdsWatchedToday >= dailyRewardedAdsMax) {
      return false;
    }

    final nextAds = state.rewardedAdsWatchedToday + 1;

    switch (rewardType) {
      case 'gems':
        await addGems(5, reason: 'Rewarded Ad bonus');
        break;
      case 'credits':
        await addEnergyCredits(2500, reason: 'Rewarded Ad bonus');
        break;
      case 'ai_question':
        // Grant extra questions by reducing the used counter (minimum 0)
        final nextUsed = (state.freeAiQuestionsUsedToday - 2).clamp(0, 999);
        stateNotifier.value = state.copyWith(
          freeAiQuestionsUsedToday: nextUsed,
        );
        break;
      default:
        await addGems(3, reason: 'Generic rewarded bonus');
        break;
    }

    stateNotifier.value = state.copyWith(rewardedAdsWatchedToday: nextAds);
    await _persist();
    return true;
  }

  /// Adds Streak Shields to protect training consistency.
  Future<void> addStreakShields(int count, {String? reason}) async {
    if (count <= 0) return;
    final nextShields = state.streakShields + count;
    stateNotifier.value = state.copyWith(streakShields: nextShields);
    await _persist();
    debugPrint(
      '[AthleteWealthService] Added $count streak shield(s) ($reason). Total: $nextShields',
    );
  }

  /// Consumes 1 Streak Shield when a training day is missed. Returns true if available.
  Future<bool> spendStreakShield({String? reason}) async {
    if (state.streakShields <= 0) return false;
    final nextShields = state.streakShields - 1;
    stateNotifier.value = state.copyWith(streakShields: nextShields);
    await _persist();
    debugPrint(
      '[AthleteWealthService] Consumed 1 streak shield ($reason). Remaining: $nextShields',
    );
    return true;
  }

  /// Purchases a Streak Shield with Diamond Gems (25 gems).
  Future<bool> buyStreakShieldWithGems() async {
    if (state.diamondGems < streakShieldGemCost) return false;
    final success = await spendGems(streakShieldGemCost);
    if (!success) return false;
    await addStreakShields(
      1,
      reason: 'Purchased with $streakShieldGemCost gems',
    );
    return true;
  }

  /// Claims the Starter Pack bonus (150 gems, 35,000 EC, 1 Streak Shield).
  Future<void> claimStarterPack() async {
    final nextGems = state.diamondGems + 150;
    final nextCredits = state.energyCredits + 35000;
    final nextShields = state.streakShields + 1;
    stateNotifier.value = state.copyWith(
      diamondGems: nextGems,
      energyCredits: nextCredits,
      streakShields: nextShields,
      isStarterPackClaimed: true,
    );
    await _persist();
    debugPrint('[AthleteWealthService] Starter pack claimed successfully!');
  }

  void _checkDailyReset() {
    final today = AthleteWealthState._formatDate(DateTime.now());
    if (state.lastResetDate != today) {
      stateNotifier.value = state.copyWith(
        freeAiQuestionsUsedToday: 0,
        rewardedAdsWatchedToday: 0,
        lastResetDate: today,
      );
      unawaited(_persist());
    }
  }

  /// Grants recurring PRO (weekly: +50 gems, +25,000 EC) or ELITE VIP
  /// (monthly: +500 gems, +50,000 EC) sponsor dividends when due.
  static const String _lastDividendKey = 'athlete_wealth_last_dividend_ms';

  Future<bool> claimSponsorDividendIfEligible(
    SubscriptionTier tier, {
    DateTime? now,
  }) async {
    if (!tier.isProOrHigher) return false;
    final currentTime = now ?? DateTime.now();
    final prefs = await SharedPreferences.getInstance();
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

    if (tier.isElite) {
      await addGems(500, reason: 'Monthly ELITE sponsor dividend');
      await addEnergyCredits(50000, reason: 'Monthly ELITE sponsor dividend');
    } else {
      await addGems(50, reason: 'Weekly PRO sponsor dividend');
      await addEnergyCredits(25000, reason: 'Weekly PRO sponsor dividend');
    }
    await prefs.setInt(_lastDividendKey, currentTime.millisecondsSinceEpoch);
    return true;
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_keyGems, state.diamondGems);
      await prefs.setInt(_keyCredits, state.energyCredits);
      await prefs.setInt(_keyAiQuestions, state.freeAiQuestionsUsedToday);
      await prefs.setInt(_keyAdsWatched, state.rewardedAdsWatchedToday);
      await prefs.setString(_keyResetDate, state.lastResetDate);
      await prefs.setInt(_keyStreakShields, state.streakShields);
      await prefs.setBool(_keyStarterPackClaimed, state.isStarterPackClaimed);
      AwsBackupService.instance.scheduleSync();
    } catch (e) {
      debugPrint('[AthleteWealthService] Persist error: $e');
    }
  }
}
