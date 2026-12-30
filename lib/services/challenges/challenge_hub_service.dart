import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/challenge_hub_models.dart';
import '../../models/habit_models.dart';
import '../../models/nutrition_models.dart';
import '../../models/training_session.dart';
import '../../models/user_profile.dart';
import '../habits/habit_service.dart';
import '../nutrition/nutrition_service.dart';
import '../streak_service.dart';
import '../training/training_service.dart';

class ChallengeHubService {
  ChallengeHubService({
    TrainingService? trainingService,
    HabitService? habitService,
    StreakService? streakService,
  }) : _trainingService = trainingService ?? TrainingService(),
       _habitService = habitService ?? HabitService(),
       _streakService = streakService ?? StreakService();

  final TrainingService _trainingService;
  final HabitService _habitService;
  final StreakService _streakService;
  static const String _forgeKey = 'challenge_hub_forge_cards_v1';
  static const Duration _cacheTtl = Duration(minutes: 5);
  static ChallengeHubSnapshot? _cachedSnapshot;
  static DateTime? _cacheTimestamp;
  static String? _cachedProfileKey;
  static Future<ChallengeHubSnapshot>? _inFlightBuild;
  static String? _inFlightProfileKey;
  static int _cacheEpoch = 0;

  static void clearCache() {
    _cacheEpoch++;
    _cachedSnapshot = null;
    _cacheTimestamp = null;
    _cachedProfileKey = null;
    _inFlightBuild = null;
    _inFlightProfileKey = null;
  }

  static String _profileKey(UserProfile profile) =>
      '${profile.name}:${profile.unlockedChallenges.length}:${profile.pinnedChallenges.length}';

  Future<ChallengeHubSnapshot> build({
    required UserProfile profile,
    bool forceRefresh = false,
  }) {
    final key = _profileKey(profile);
    if (!forceRefresh) {
      if (_cachedSnapshot != null &&
          _cacheTimestamp != null &&
          _cachedProfileKey == key &&
          DateTime.now().difference(_cacheTimestamp!) < _cacheTtl) {
        return Future.value(_cachedSnapshot!);
      }
      if (_inFlightBuild != null && _inFlightProfileKey == key) {
        return _inFlightBuild!;
      }
    }

    final epoch = _cacheEpoch;
    final future =
        _computeSnapshot(
          profile: profile,
          profileKey: key,
          epoch: epoch,
        ).whenComplete(() {
          if (_cacheEpoch == epoch && _inFlightProfileKey == key) {
            _inFlightBuild = null;
            _inFlightProfileKey = null;
          }
        });
    _inFlightBuild = future;
    _inFlightProfileKey = key;
    return future;
  }

  Future<ChallengeHubSnapshot> _computeSnapshot({
    required UserProfile profile,
    required String profileKey,
    required int epoch,
  }) async {
    final topResults = await Future.wait([
      _habitService.getDashboardSnapshot(),
      _trainingService.getAllTrainingSessions(),
      SharedPreferences.getInstance(),
      _streakService.getCurrentStreak(),
      _loadForgeCards(),
    ]);
    final habitsSnapshot = topResults[0] as HabitsDashboardSnapshot;
    final trainingSessions = topResults[1] as List<TrainingSession>;
    final prefs = topResults[2] as SharedPreferences;
    final currentStreak = topResults[3] as int;
    final forgeDefinitions = topResults[4] as List<ChallengeForgeCard>;
    final nutritionService = NutritionService(prefs);
    final now = DateTime.now();
    final weekStart = _startOfWeek(now);
    final nutResults = await Future.wait([
      nutritionService.getMealEntries(start: weekStart, end: now),
      nutritionService.getHydrationEntries(start: weekStart, end: now),
      nutritionService.getSupplementEntries(start: weekStart, end: now),
      nutritionService.getGoals(),
    ]);
    final mealEntries = nutResults[0] as List<FoodEntry>;
    final hydrationEntries = nutResults[1] as List<HydrationEntry>;
    final supplementEntries = nutResults[2] as List<SupplementRoutineEntry>;
    final goals = nutResults[3] as List<NutritionGoal>;

    final nutritionStats = _buildNutritionStats(
      mealEntries: mealEntries,
      hydrationEntries: hydrationEntries,
      supplementEntries: supplementEntries,
      goals: goals,
    );
    final weeklyTrainingDays = _weeklyTrainingDays(trainingSessions);
    final pinnedChallenges = profile.pinnedChallenges
        .map((id) => AppChallenges.byId[id])
        .whereType<Challenge>()
        .toList();
    final unlockedSet = profile.unlockedChallenges.toSet();
    final totalChallenges = AppChallenges.all.length;
    final totalUnlocked = unlockedSet.length;
    final unlockedDensity = totalChallenges == 0
        ? 0.0
        : totalUnlocked / totalChallenges;

    final activeMissions = <ChallengeHubMission>[
      ChallengeHubMission(
        id: 'mission_streak',
        title: 'Keep the streak alive',
        category: ChallengeCategory.streak,
        current: currentStreak,
        target: _nextMilestone(currentStreak, const <int>[5, 7, 30, 100, 365]),
        progress: _ratio(
          currentStreak,
          _nextMilestone(currentStreak, const <int>[5, 7, 30, 100, 365]),
        ),
        summary:
            'Your consistency engine is already running. The next visible unlock should feel within reach, not abstract.',
        accent: _categoryColor(ChallengeCategory.streak),
        icon: Icons.local_fire_department_rounded,
      ),
      ChallengeHubMission(
        id: 'mission_habits',
        title: 'Close today cleanly',
        category: ChallengeCategory.lifestyle,
        current: (habitsSnapshot.completionRate * 100).round(),
        target: 100,
        progress: habitsSnapshot.completionRate,
        summary:
            'Habits are shown as execution quality, not hidden in a coach note. Finish the day with full behavioural closure.',
        accent: _categoryColor(ChallengeCategory.lifestyle),
        icon: Icons.checklist_rounded,
      ),
      ChallengeHubMission(
        id: 'mission_training',
        title: 'Weekly training rhythm',
        category: ChallengeCategory.distance,
        current: weeklyTrainingDays,
        target: 4,
        progress: _ratio(weeklyTrainingDays, 4),
        summary:
            'This keeps the challenge system tied to real weekly rhythm instead of random badge hunting.',
        accent: _categoryColor(ChallengeCategory.distance),
        icon: Icons.calendar_month_rounded,
      ),
      ChallengeHubMission(
        id: 'mission_protein',
        title: 'Protein compliance days',
        category: ChallengeCategory.nutrition,
        current: nutritionStats.proteinGoalDays,
        target: 5,
        progress: _ratio(nutritionStats.proteinGoalDays, 5),
        summary:
            'Recovery gets stronger when nutrition goals are measured as repeatable compliance, not one-off logging.',
        accent: _categoryColor(ChallengeCategory.nutrition),
        icon: Icons.restaurant_rounded,
      ),
      ChallengeHubMission(
        id: 'mission_hydration',
        title: 'Hydration volume this week',
        category: ChallengeCategory.nutrition,
        current: nutritionStats.hydrationLiters,
        target: 14,
        progress: _ratio(nutritionStats.hydrationLiters, 14),
        summary:
            'Hydration is turned into a visible score lane, so it can compete for attention with training volume.',
        accent: _categoryColor(ChallengeCategory.nutrition),
        icon: Icons.water_drop_rounded,
      ),
    ];

    final lanes = ChallengeCategory.values.map((category) {
      final categoryChallenges = AppChallenges.all
          .where((challenge) => challenge.category == category)
          .toList();
      final unlocked = categoryChallenges
          .where((challenge) => unlockedSet.contains(challenge.id))
          .length;
      final nextChallenge = categoryChallenges.firstWhere(
        (challenge) => !unlockedSet.contains(challenge.id),
        orElse: () => const Challenge(
          id: '',
          title: '',
          description: '',
          icon: Icons.lock_open_rounded,
          color: Colors.transparent,
          gradient: <Color>[],
          category: ChallengeCategory.speed,
        ),
      );
      return ChallengeHubLane(
        category: category,
        unlocked: unlocked,
        total: categoryChallenges.length,
        progress: categoryChallenges.isEmpty
            ? 0
            : unlocked / categoryChallenges.length,
        momentumLabel: _laneMomentumLabel(
          category: category,
          habitsSnapshot: habitsSnapshot,
          trainingDays: weeklyTrainingDays,
          nutritionStats: nutritionStats,
          currentStreak: currentStreak,
        ),
        nextChallenge: nextChallenge.id.isEmpty ? null : nextChallenge,
        accent: _categoryColor(category),
      );
    }).toList();

    final nearUnlocks = activeMissions
        .map((mission) => _mapMissionToChallenge(mission, unlockedSet))
        .whereType<Challenge>()
        .take(4)
        .toList();

    final forgeCards = forgeDefinitions
        .map(
          (card) => _hydrateForgeCard(
            card: card,
            currentStreak: currentStreak,
            weeklyTrainingDays: weeklyTrainingDays,
            nutritionStats: nutritionStats,
            habitsSnapshot: habitsSnapshot,
          ),
        )
        .toList(growable: false);

    final squadBattles = _buildSquadBattles(
      forgeCards: forgeCards,
      activeMissions: activeMissions,
    );

    final momentumScore = _computeMomentumScore(
      unlockedDensity: unlockedDensity,
      activeMissions: activeMissions,
      habitsSnapshot: habitsSnapshot,
      currentStreak: currentStreak,
    );

    final snapshot = ChallengeHubSnapshot(
      totalUnlocked: totalUnlocked,
      totalChallenges: totalChallenges,
      momentumScore: momentumScore,
      momentumLabel: momentumScore >= 82
          ? 'Runaway Momentum'
          : momentumScore >= 68
          ? 'Strong Control'
          : momentumScore >= 55
          ? 'Building'
          : 'Needs Friction Removal',
      unlockedDensity: unlockedDensity,
      activeMissions: activeMissions,
      lanes: lanes,
      pinnedChallenges: pinnedChallenges,
      nearUnlocks: nearUnlocks,
      forgeCards: forgeCards,
      squadBattles: squadBattles,
    );
    if (_cacheEpoch == epoch) {
      _cachedSnapshot = snapshot;
      _cacheTimestamp = DateTime.now();
      _cachedProfileKey = profileKey;
    }
    return snapshot;
  }

  Future<void> createForgeCard({
    required String title,
    required String focusArea,
    required int target,
    required int participants,
    required String windowLabel,
    required String consistencyRule,
  }) async {
    final cards = await _loadForgeCards();
    final visual = _visualForFocusArea(focusArea);
    cards.insert(
      0,
      ChallengeForgeCard(
        id: 'forge_${DateTime.now().millisecondsSinceEpoch}',
        title: title,
        focusArea: focusArea,
        summary: _summaryForFocusArea(focusArea),
        windowLabel: windowLabel,
        consistencyRule: consistencyRule,
        current: 0,
        target: target,
        progress: 0,
        participants: participants,
        momentumLabel: 'Fresh launch',
        accent: visual.accent,
        icon: visual.icon,
      ),
    );
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _forgeKey,
      jsonEncode(cards.map((card) => card.toJson()).toList(growable: false)),
    );
    clearCache();
  }

  Future<List<ChallengeForgeCard>> _loadForgeCards() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_forgeKey);
    if (raw == null || raw.isEmpty) {
      return _defaultForgeCards;
    }
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .map(
            (item) => ChallengeForgeCard.fromJson(item as Map<String, dynamic>),
          )
          .toList(growable: false);
    } catch (_) {
      return _defaultForgeCards;
    }
  }

  _ChallengeNutritionStats _buildNutritionStats({
    required List<FoodEntry> mealEntries,
    required List<HydrationEntry> hydrationEntries,
    required List<SupplementRoutineEntry> supplementEntries,
    required List<NutritionGoal> goals,
  }) {
    final now = DateTime.now();
    final weekStart = _startOfWeek(now);
    final recentMeals = mealEntries
        .where((entry) => !entry.timestamp.isBefore(weekStart))
        .toList();
    final recentHydration = hydrationEntries
        .where((entry) => !entry.timestamp.isBefore(weekStart))
        .toList();
    final recentSupps = supplementEntries
        .where((entry) => !entry.timestamp.isBefore(weekStart) && entry.isTaken)
        .toList();

    final proteinGoal = _goalValue(goals, MacroMetric.protein, 140);
    final caloriesGoal = _goalValue(goals, MacroMetric.calories, 2200);

    final byDay = <DateTime, _MacroTotals>{};
    for (final entry in recentMeals) {
      final day = _day(entry.timestamp);
      byDay.putIfAbsent(day, () => _MacroTotals()).addEntry(entry);
    }

    var proteinGoalDays = 0;
    var calorieGoalDays = 0;
    for (final totals in byDay.values) {
      if (totals.protein >= proteinGoal) {
        proteinGoalDays += 1;
      }
      if (totals.calories >= caloriesGoal * 0.9 &&
          totals.calories <= caloriesGoal * 1.1) {
        calorieGoalDays += 1;
      }
    }

    final liters =
        (recentHydration.fold<double>(0, (sum, entry) => sum + entry.amountMl) /
                1000)
            .floor();

    return _ChallengeNutritionStats(
      proteinGoalDays: proteinGoalDays,
      calorieGoalDays: calorieGoalDays,
      hydrationLiters: liters,
      supplementDays: recentSupps
          .map((entry) => _day(entry.timestamp))
          .toSet()
          .length,
    );
  }

  int _weeklyTrainingDays(List<TrainingSession> sessions) {
    final weekStart = _startOfWeek(DateTime.now());
    return sessions
        .where((session) => !session.dateTime.isBefore(weekStart))
        .map((session) => _day(session.dateTime))
        .toSet()
        .length;
  }

  int _computeMomentumScore({
    required double unlockedDensity,
    required List<ChallengeHubMission> activeMissions,
    required HabitsDashboardSnapshot habitsSnapshot,
    required int currentStreak,
  }) {
    final averageMissionProgress = activeMissions.isEmpty
        ? 0.0
        : activeMissions
                  .map((mission) => mission.progress)
                  .reduce((a, b) => a + b) /
              activeMissions.length;
    final streakScore = (currentStreak.clamp(0, 14) / 14) * 100;
    return ((unlockedDensity * 100) * 0.20 +
            averageMissionProgress * 100 * 0.34 +
            habitsSnapshot.completionRate * 100 * 0.24 +
            streakScore * 0.22)
        .round()
        .clamp(0, 100);
  }

  Challenge? _mapMissionToChallenge(
    ChallengeHubMission mission,
    Set<String> unlocked,
  ) {
    final preferredIds = switch (mission.id) {
      'mission_streak' => <String>[
        AppChallenges.streak_daily_5.id,
        AppChallenges.streak_daily_7.id,
        AppChallenges.streak_daily_30.id,
      ],
      'mission_protein' => <String>[
        'nutrition_protein_3',
        'nutrition_protein_7',
      ],
      'mission_hydration' => <String>[
        'nutrition_hydration_20',
        'nutrition_hydration_50',
      ],
      _ => <String>[],
    };

    for (final id in preferredIds) {
      final challenge = AppChallenges.byId[id];
      if (challenge != null && !unlocked.contains(challenge.id)) {
        return challenge;
      }
    }
    return null;
  }

  int _nextMilestone(int current, List<int> milestones) {
    for (final milestone in milestones) {
      if (current < milestone) {
        return milestone;
      }
    }
    return milestones.isEmpty ? current : milestones.last;
  }

  String _laneMomentumLabel({
    required ChallengeCategory category,
    required HabitsDashboardSnapshot habitsSnapshot,
    required int trainingDays,
    required _ChallengeNutritionStats nutritionStats,
    required int currentStreak,
  }) {
    switch (category) {
      case ChallengeCategory.streak:
        return currentStreak >= 5 ? 'Streak engine on' : 'One more day matters';
      case ChallengeCategory.distance:
        return trainingDays >= 4
            ? 'Weekly rhythm locked'
            : 'Volume runway building';
      case ChallengeCategory.speed:
        return trainingDays >= 3 ? 'Speed window open' : 'Need sharper rhythm';
      case ChallengeCategory.elevation:
        return trainingDays >= 3 ? 'Load tolerance rising' : 'Durability first';
      case ChallengeCategory.nutrition:
        return nutritionStats.proteinGoalDays >= 4
            ? 'Fuel support strong'
            : 'Compliance can climb fast';
      case ChallengeCategory.elite:
        return habitsSnapshot.activeStreaks >= 3
            ? 'Discipline supports ambition'
            : 'Base discipline before heroics';
      case ChallengeCategory.lifestyle:
        return habitsSnapshot.completionRate >= 0.75
            ? 'Lifestyle momentum strong'
            : 'Small routines create edge';
    }
  }

  double _ratio(int current, int target) {
    if (target <= 0) {
      return 0;
    }
    return (current / target).clamp(0.0, 1.0);
  }

  double _goalValue(
    List<NutritionGoal> goals,
    MacroMetric metric,
    double fallback,
  ) {
    for (final goal in goals) {
      if (goal.metric == metric) {
        return goal.targetValue;
      }
    }
    return fallback;
  }

  DateTime _day(DateTime date) => DateTime(date.year, date.month, date.day);

  DateTime _startOfWeek(DateTime date) {
    final normalized = _day(date);
    return normalized.subtract(Duration(days: normalized.weekday - 1));
  }

  Color _categoryColor(ChallengeCategory category) {
    switch (category) {
      case ChallengeCategory.streak:
        return const Color(0xFF2155F5);
      case ChallengeCategory.distance:
        return const Color(0xFF2ECC71);
      case ChallengeCategory.speed:
        return const Color(0xFFFF5A5F);
      case ChallengeCategory.elevation:
        return const Color(0xFF6F42C1);
      case ChallengeCategory.nutrition:
        return const Color(0xFF157347);
      case ChallengeCategory.elite:
        return const Color(0xFFFFB703);
      case ChallengeCategory.lifestyle:
        return const Color(0xFFAA00FF);
    }
  }

  ChallengeForgeCard _hydrateForgeCard({
    required ChallengeForgeCard card,
    required int currentStreak,
    required int weeklyTrainingDays,
    required _ChallengeNutritionStats nutritionStats,
    required HabitsDashboardSnapshot habitsSnapshot,
  }) {
    final current = switch (card.focusArea) {
      'streak' => currentStreak,
      'protein_days' => nutritionStats.proteinGoalDays,
      'hydration_liters' => nutritionStats.hydrationLiters,
      'habit_completion' => (habitsSnapshot.completionRate * 100).round(),
      _ => weeklyTrainingDays,
    };
    final progress = _ratio(current, card.target);
    final momentumLabel = progress >= 0.9
        ? 'Closing'
        : progress >= 0.65
        ? 'On attack'
        : progress >= 0.35
        ? 'Building traction'
        : 'Needs ignition';
    return ChallengeForgeCard(
      id: card.id,
      title: card.title,
      focusArea: card.focusArea,
      summary: card.summary,
      windowLabel: card.windowLabel,
      consistencyRule: card.consistencyRule,
      current: current,
      target: card.target,
      progress: progress,
      participants: card.participants,
      momentumLabel: momentumLabel,
      accent: card.accent,
      icon: card.icon,
    );
  }

  List<SquadBattleCard> _buildSquadBattles({
    required List<ChallengeForgeCard> forgeCards,
    required List<ChallengeHubMission> activeMissions,
  }) {
    final cards = <SquadBattleCard>[];
    for (final card in forgeCards.take(3)) {
      final rivalScore = (card.target * 0.55).round() + (card.id.length % 4);
      final leftScore = card.current;
      final progressBase = card.target <= 0 ? 0 : leftScore / card.target;
      cards.add(
        SquadBattleCard(
          id: 'battle_${card.id}',
          title: '${card.title} Squad Push',
          focusArea: card.focusArea,
          leftName: 'You',
          leftScore: leftScore,
          rightName: 'Squad Avg',
          rightScore: rivalScore,
          leadLabel: leftScore >= rivalScore ? 'You lead' : 'Squad leads',
          summary:
              'This battle keeps the challenge alive between check-ins by comparing your live pace against the shared squad baseline.',
          progress: progressBase.clamp(0.0, 1.0).toDouble(),
          accent: card.accent,
        ),
      );
    }

    if (cards.isEmpty && activeMissions.isNotEmpty) {
      final mission = activeMissions.first;
      cards.add(
        SquadBattleCard(
          id: 'battle_default_${mission.id}',
          title: 'Momentum Ladder',
          focusArea: mission.id,
          leftName: 'You',
          leftScore: mission.current,
          rightName: 'Peer pace',
          rightScore: (mission.target * 0.6).round(),
          leadLabel: mission.current >= (mission.target * 0.6).round()
              ? 'You lead'
              : 'Peer pace leads',
          summary:
              'Even without custom forged missions, the system can still make progress feel social and immediate.',
          progress: mission.progress,
          accent: mission.accent,
        ),
      );
    }
    return cards;
  }

  _FocusVisual _visualForFocusArea(String focusArea) {
    switch (focusArea) {
      case 'streak':
        return const _FocusVisual(
          accent: Color(0xFF2155F5),
          icon: Icons.local_fire_department_rounded,
        );
      case 'protein_days':
        return const _FocusVisual(
          accent: Color(0xFF157347),
          icon: Icons.restaurant_rounded,
        );
      case 'hydration_liters':
        return const _FocusVisual(
          accent: Color(0xFF38BDF8),
          icon: Icons.water_drop_rounded,
        );
      case 'habit_completion':
        return const _FocusVisual(
          accent: Color(0xFFAA00FF),
          icon: Icons.check_circle_rounded,
        );
      default:
        return const _FocusVisual(
          accent: Color(0xFF2ECC71),
          icon: Icons.fitness_center_rounded,
        );
    }
  }

  String _summaryForFocusArea(String focusArea) {
    switch (focusArea) {
      case 'streak':
        return 'Forge a streak mission that keeps consistency emotionally visible, not hidden in background stats.';
      case 'protein_days':
        return 'Protein compliance becomes a squad-visible performance mission instead of a silent nutrition detail.';
      case 'hydration_liters':
        return 'Hydration becomes a real race lane with visible pacing instead of a forgotten checkbox.';
      case 'habit_completion':
        return 'Behaviour quality is translated into a mission your squad can actually rally around.';
      default:
        return 'Weekly training rhythm turns into a live mission with clearer urgency and shared pace.';
    }
  }

  List<ChallengeForgeCard> get _defaultForgeCards => <ChallengeForgeCard>[
    const ChallengeForgeCard(
      id: 'forge_training_rhythm',
      title: '4-Day Training Rhythm',
      focusArea: 'training_days',
      summary:
          'A forged mission is stronger than a generic badge because it creates a named push the user can own this week.',
      windowLabel: '7-day sprint',
      consistencyRule: 'No two inactive days in a row',
      current: 0,
      target: 4,
      progress: 0,
      participants: 3,
      momentumLabel: 'Building',
      accent: Color(0xFF2ECC71),
      icon: Icons.fitness_center_rounded,
    ),
    const ChallengeForgeCard(
      id: 'forge_protein_lock',
      title: 'Protein Lock Week',
      focusArea: 'protein_days',
      summary:
          'Fuel missions should feel competitive and social, not like buried macro compliance math.',
      windowLabel: '7-day sprint',
      consistencyRule: 'Hit the target on five separate days',
      current: 0,
      target: 5,
      progress: 0,
      participants: 4,
      momentumLabel: 'Building',
      accent: Color(0xFF157347),
      icon: Icons.restaurant_rounded,
    ),
  ];
}

class _ChallengeNutritionStats {
  const _ChallengeNutritionStats({
    required this.proteinGoalDays,
    required this.calorieGoalDays,
    required this.hydrationLiters,
    required this.supplementDays,
  });

  final int proteinGoalDays;
  final int calorieGoalDays;
  final int hydrationLiters;
  final int supplementDays;
}

class _MacroTotals {
  double calories = 0;
  double protein = 0;

  void addEntry(FoodEntry entry) {
    calories += entry.calories;
    protein += entry.protein;
  }
}

class _FocusVisual {
  const _FocusVisual({required this.accent, required this.icon});

  final Color accent;
  final IconData icon;
}
