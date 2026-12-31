import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../models/nutrition_models.dart';
import '../../models/training_plan.dart';
import '../../models/training_session.dart';
import '../../models/training/exercise_models.dart';
import '../../services/training/gym_workout_service.dart';
import '../../services/training/training_plan_service.dart';
import '../../services/training/training_service.dart';
import '../../services/nutrition/nutrition_service.dart';
import '../../services/nutrition/recommendation_service.dart';
import '../../utils/calorie_calculator.dart';
import '../../utils/numeric_form_validators.dart';
import '../../services/aws/aws_backup_service.dart';
import '../../services/xp_service.dart';
import '../../services/haptic_service.dart';
import '../../widgets/nutrition/nutrition_summary_card.dart';
import '../../widgets/nutrition/food_entry_tile.dart';
import '../../widgets/nutrition/premium_hydration_card.dart';
import '../../utils/calendar_date_utils.dart';
import '../../widgets/calendar/activity_calendar.dart';
import '../../widgets/common/light_surface_accents.dart';
import '../../widgets/cyra/cyra.dart';
import '../training/add_edit_training_session_screen.dart';
import '../training/training_session_detail_screen.dart';
import 'recommendation_screen.dart';
import 'recipe_hub_screen.dart';
import 'add_food_screen.dart';
import 'nutrition_tips_screen.dart';
import 'barcode_scanner_screen.dart';
import 'nutrition_command_center_screen.dart';
import 'race_fueling_strategy_screen.dart';
import '../../localization/app_strings.dart';

class NutritionScreen extends StatefulWidget {
  final int refreshRevision;

  const NutritionScreen({super.key, this.refreshRevision = 0});

  @override
  State<NutritionScreen> createState() => _NutritionScreenState();
}

class _NutritionScreenState extends State<NutritionScreen> {
  late NutritionService _nutritionService;
  bool _serviceInitialized = false;
  final TrainingService _trainingService = TrainingService();
  bool _isLoading = true;
  bool _isPerformanceMode = false;
  bool _creditWorkoutCalories = true;
  bool _isDateOverrideActive = false;
  double _selectedDayBurnedCalories = 0;
  DateTime _selectedDate = DateTime.now();
  DateTime _focusedMonth = DateTime.now();

  List<FoodEntry> _todaysEntries = [];
  List<NutritionGoal> _goals = [];
  List<HydrationEntry> _hydrationEntries = [];
  Map<DateTime, List<FoodEntry>> _mealEntriesByDate = {};
  Map<DateTime, List<HydrationEntry>> _hydrationEntriesByDate = {};
  Map<DateTime, List<SupplementRoutineEntry>> _supplementEntriesByDate = {};
  Map<DateTime, List<TrainingSession>> _trainingSessionsByDate = {};
  List<FoodEntry> _cachedAllMealEntries = [];
  List<HydrationEntry> _cachedAllHydrationEntries = [];
  List<TrainingSession> _cachedMonthTrainingSessions = [];
  UserNutritionProfile? _cachedNutritionProfile;
  MuscleFatigueSnapshot? _cachedMuscleFatigue;
  DateTime? _loadedMonth;
  DynamicNutritionDirective? _dynamicDirective;
  EnergyAvailabilityAssessment? _energyAvailability;

  @override
  void initState() {
    super.initState();
    _initService();
  }

  @override
  void didUpdateWidget(covariant NutritionScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshRevision != widget.refreshRevision &&
        _serviceInitialized) {
      unawaited(_refreshOnRevision());
    }
  }

  Future<void> _refreshOnRevision() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    final nextPerformanceMode = prefs.getBool('isPerformanceMode') ?? false;
    if (_isPerformanceMode != nextPerformanceMode) {
      setState(() {
        _isPerformanceMode = nextPerformanceMode;
      });
    }
    await _loadData();
  }

  void _syncChallenges() {
    XpService.scheduleNutritionChallengeSync();
  }

  Future<void> _initService() async {
    final prefsFuture = SharedPreferences.getInstance();
    final serviceFuture = NutritionService.init();
    final prefs = await prefsFuture;
    _nutritionService = await serviceFuture;
    _serviceInitialized = true;
    setState(() {
      _isPerformanceMode = prefs.getBool('isPerformanceMode') ?? false;
      _creditWorkoutCalories =
          prefs.getBool('nutrition_credit_workout_calories') ?? true;
    });
    await _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = _goals.isEmpty);

    final monthStart = DateTime(_focusedMonth.year, _focusedMonth.month, 1);
    final monthEnd = DateTime(_focusedMonth.year, _focusedMonth.month + 1, 0);
    final nutritionWindowStart = monthStart.subtract(const Duration(days: 7));
    final nutritionWindowEnd = _selectedDate.isAfter(monthEnd)
        ? _selectedDate
        : monthEnd;

    final results = await Future.wait([
      _nutritionService.getMealEntries(
        start: nutritionWindowStart,
        end: nutritionWindowEnd,
      ),
      _nutritionService.getHydrationEntries(
        start: nutritionWindowStart,
        end: nutritionWindowEnd,
      ),
      _nutritionService.getSupplementEntries(
        start: nutritionWindowStart,
        end: nutritionWindowEnd,
      ),
      _trainingService.getSessionsForMonth(
        _focusedMonth.year,
        _focusedMonth.month,
      ),
      _nutritionService.getGoalsForDate(_selectedDate),
      _nutritionService.hasDailyGoalsOverride(_selectedDate),
      _nutritionService.getProfile(),
      TrainingPlanService().getWeekPlan(_selectedDate),
      GymWorkoutService.instance.getWorkoutHistory(),
    ]);

    final allMealEntries = results[0] as List<FoodEntry>;
    final allHydrationEntries = results[1] as List<HydrationEntry>;
    final allSupplementEntries = results[2] as List<SupplementRoutineEntry>;
    final trainingSessions = results[3] as List<TrainingSession>;
    final goals = results[4] as List<NutritionGoal>;
    final isDateOverrideActive = results[5] as bool;
    final loadedNutritionProfile = results[6] as UserNutritionProfile?;
    final weekPlan = results[7] as WeeklyPlan?;
    final gymHistory = results[8] as List<ScannedGymWorkout>;

    final selectedDate = calendarDay(_selectedDate);
    final selectedMealEntries = allMealEntries
        .where((e) => isSameCalendarDay(e.timestamp, selectedDate))
        .toList();
    final selectedHydrationEntries = allHydrationEntries
        .where((e) => isSameCalendarDay(e.timestamp, selectedDate))
        .toList();

    final monthMealEntries = allMealEntries
        .where(
          (e) =>
              e.timestamp.year == _focusedMonth.year &&
              e.timestamp.month == _focusedMonth.month,
        )
        .toList();
    final monthHydrationEntries = allHydrationEntries
        .where(
          (e) =>
              e.timestamp.year == _focusedMonth.year &&
              e.timestamp.month == _focusedMonth.month,
        )
        .toList();
    final monthSupplementEntries = allSupplementEntries
        .where(
          (e) =>
              e.timestamp.year == _focusedMonth.year &&
              e.timestamp.month == _focusedMonth.month,
        )
        .toList();

    final mealEntriesByDate = groupByCalendarDay(
      monthMealEntries,
      (e) => e.timestamp,
    );
    final hydrationEntriesByDate = groupByCalendarDay(
      monthHydrationEntries,
      (e) => e.timestamp,
    );
    final supplementEntriesByDate = groupByCalendarDay(
      monthSupplementEntries,
      (e) => e.timestamp,
    );
    final trainingSessionsByDate = groupByCalendarDay(
      trainingSessions,
      (e) => e.dateTime,
    );

    final nutritionProfile =
        loadedNutritionProfile ??
        UserNutritionProfile(
          gender: 'male',
          age: 28,
          weightKg: 72.0,
          heightCm: 178.0,
          activityLevel: 'active',
          goal: 'maintain',
        );
    PlannedWorkout? plannedForDay;
    if (weekPlan != null) {
      for (final w in weekPlan.workouts) {
        if (w.day.index == _selectedDate.weekday - 1) {
          plannedForDay = w;
          break;
        }
      }
    }
    final fatigue = await GymWorkoutService.instance.computeMuscleFatigue(
      runningSessions: trainingSessions,
      historyOverride: gymHistory,
    );
    final selectedDaySessions =
        trainingSessionsByDate[selectedDate] ?? const [];
    final selectedDayBurnedCalories = selectedDaySessions.fold<double>(
      0.0,
      (sum, session) =>
          sum +
          CalorieCalculator.estimate(
            session,
            weightKg: nutritionProfile.weightKg,
          ),
    );
    final recService = RecommendationService();
    final dynamicDirective = recService.calculateDynamicTrainingTargets(
      nutritionProfile,
      todayPlanned: plannedForDay,
      todaySessions: selectedDaySessions,
      lowerBodyFatigue: fatigue.lowerBodyFatigueIndex,
    );

    final eaAssessment = _computeEnergyAvailability(
      recService: recService,
      selectedDate: selectedDate,
      allMealEntries: allMealEntries,
      trainingSessions: trainingSessions,
      weightKg: nutritionProfile.weightKg,
    );

    if (!mounted) return;
    setState(() {
      _todaysEntries = selectedMealEntries;
      _goals = goals;
      _isDateOverrideActive = isDateOverrideActive;
      _selectedDayBurnedCalories = selectedDayBurnedCalories;
      _hydrationEntries = selectedHydrationEntries;
      _mealEntriesByDate = mealEntriesByDate;
      _hydrationEntriesByDate = hydrationEntriesByDate;
      _supplementEntriesByDate = supplementEntriesByDate;
      _trainingSessionsByDate = trainingSessionsByDate;
      _cachedAllMealEntries = allMealEntries;
      _cachedAllHydrationEntries = allHydrationEntries;
      _cachedMonthTrainingSessions = trainingSessions;
      _cachedNutritionProfile = nutritionProfile;
      _cachedMuscleFatigue = fatigue;
      _loadedMonth = DateTime(_focusedMonth.year, _focusedMonth.month);
      _dynamicDirective = dynamicDirective;
      _energyAvailability = eaAssessment;
      _isLoading = false;
    });
  }

  EnergyAvailabilityAssessment? _computeEnergyAvailability({
    required RecommendationService recService,
    required DateTime selectedDate,
    required List<FoodEntry> allMealEntries,
    required List<TrainingSession> trainingSessions,
    required double weightKg,
  }) {
    final sevenDaysAgo = selectedDate.subtract(const Duration(days: 6));
    final recentMeals = allMealEntries
        .where((e) => !calendarDay(e.timestamp).isBefore(sevenDaysAgo))
        .toList();
    if (recentMeals.isEmpty) return null;
    final recentTrainings = trainingSessions
        .where((s) => !calendarDay(s.dateTime).isBefore(sevenDaysAgo))
        .toList();
    final avgIntake =
        recentMeals.fold<double>(0.0, (s, e) => s + e.calories) / 7.0;
    final avgExercise =
        recentTrainings.fold<double>(
          0.0,
          (s, t) => s + CalorieCalculator.estimate(t, weightKg: weightKg),
        ) /
        7.0;
    return recService.evaluateEnergyAvailabilityRisk(
      avgDailyIntakeKcal: avgIntake,
      avgDailyExerciseKcal: avgExercise,
      weightKg: weightKg,
    );
  }

  Future<void> _refreshSelectedDayOnly(DateTime selectedDate) async {
    final nutritionProfile = _cachedNutritionProfile!;
    final fatigue = _cachedMuscleFatigue!;
    final weekPlan = await TrainingPlanService().getWeekPlan(selectedDate);
    PlannedWorkout? plannedForDay;
    if (weekPlan != null) {
      for (final w in weekPlan.workouts) {
        if (w.day.index == selectedDate.weekday - 1) {
          plannedForDay = w;
          break;
        }
      }
    }
    final selectedMealEntries = _cachedAllMealEntries
        .where((e) => isSameCalendarDay(e.timestamp, selectedDate))
        .toList();
    final selectedHydrationEntries = _cachedAllHydrationEntries
        .where((e) => isSameCalendarDay(e.timestamp, selectedDate))
        .toList();
    final selectedDaySessions =
        _trainingSessionsByDate[selectedDate] ?? const [];
    final selectedDayBurnedCalories = selectedDaySessions.fold<double>(
      0.0,
      (sum, session) =>
          sum +
          CalorieCalculator.estimate(
            session,
            weightKg: nutritionProfile.weightKg,
          ),
    );
    final dayGoalsResults = await Future.wait([
      _nutritionService.getGoalsForDate(selectedDate),
      _nutritionService.hasDailyGoalsOverride(selectedDate),
    ]);
    final dayGoals = dayGoalsResults[0] as List<NutritionGoal>;
    final isDateOverrideActive = dayGoalsResults[1] as bool;
    final recService = RecommendationService();
    final dynamicDirective = recService.calculateDynamicTrainingTargets(
      nutritionProfile,
      todayPlanned: plannedForDay,
      todaySessions: selectedDaySessions,
      lowerBodyFatigue: fatigue.lowerBodyFatigueIndex,
    );
    final eaAssessment = _computeEnergyAvailability(
      recService: recService,
      selectedDate: selectedDate,
      allMealEntries: _cachedAllMealEntries,
      trainingSessions: _cachedMonthTrainingSessions,
      weightKg: nutritionProfile.weightKg,
    );
    if (!mounted) return;
    setState(() {
      _todaysEntries = selectedMealEntries;
      _goals = dayGoals;
      _isDateOverrideActive = isDateOverrideActive;
      _selectedDayBurnedCalories = selectedDayBurnedCalories;
      _hydrationEntries = selectedHydrationEntries;
      _dynamicDirective = dynamicDirective;
      _energyAvailability = eaAssessment;
    });
  }

  Future<void> _onDaySelected(DateTime date) async {
    await _updateSelectedDate(date);
    await _showDayDetail(date);
  }

  Future<void> _updateSelectedDate(DateTime date) async {
    final normalized = calendarDay(date);
    final nextMonth = monthStart(date);
    setState(() {
      _selectedDate = normalized;
      _focusedMonth = nextMonth;
    });
    if (_loadedMonth != null &&
        _loadedMonth!.year == nextMonth.year &&
        _loadedMonth!.month == nextMonth.month &&
        _cachedNutritionProfile != null &&
        _cachedMuscleFatigue != null) {
      await _refreshSelectedDayOnly(normalized);
      return;
    }
    await _loadData();
  }

  Future<void> _showDayDetail(DateTime date) async {
    final normalized = calendarDay(date);
    final trainingSessions = _trainingSessionsByDate[normalized] ?? const [];
    final mealEntries = _mealEntriesByDate[normalized] ?? const [];
    final hydrationEntries = _hydrationEntriesByDate[normalized] ?? const [];
    final supplementEntries = _supplementEntriesByDate[normalized] ?? const [];

    await showCyraModalBottomSheet(
      context: context,
      semanticLabel: 'Day details'.tr(context),
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => DayActivitySheet(
        date: normalized,
        trainingSessions: trainingSessions,
        mealEntries: mealEntries,
        hydrationEntries: hydrationEntries,
        supplementEntries: supplementEntries,
        onTrainingTap: (session) async {
          Navigator.pop(ctx);
          final result = await Navigator.push<bool>(
            context,
            cyraPageRoute(
              routeName: '/training_session_detail_screen',
              title: 'Training Session Detail',
              builder: (context) =>
                  TrainingSessionDetailScreen(session: session),
            ),
          );
          if (result == true) _loadData();
        },
        onMealTap: (entry) async {
          Navigator.pop(ctx);
          _showEditEntryDialog(entry);
        },
        onMealDelete: (entry) async {
          final confirmed = await showDialog<bool>(
            context: ctx,
            builder: (dialogCtx) => AlertDialog(
              scrollable: true,
              title: Semantics(
                header: true,
                headingLevel: 2,
                child: Text('Delete meal?'.tr(dialogCtx)),
              ),
              content: Text(entry.food.name),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogCtx).pop(false),
                  child: Text('Cancel'.tr(dialogCtx)),
                ),
                TextButton(
                  onPressed: () => Navigator.of(dialogCtx).pop(true),
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFFFF3B30),
                  ),
                  child: Text('Delete'.tr(dialogCtx)),
                ),
              ],
            ),
          );
          if (confirmed != true) return;
          if (ctx.mounted) Navigator.pop(ctx);
          await _nutritionService.removeMealEntry(entry.id);
          if (mounted) _loadData();
        },
        onAddTraining: () async {
          Navigator.pop(ctx);
          final result = await Navigator.push(
            context,
            cyraPageRoute(
              routeName: '/add_edit_training_session_screen',
              title: 'Add Edit Training Session',
              builder: (context) =>
                  AddEditTrainingSessionScreen(initialDate: normalized),
            ),
          );
          if (result == true) _loadData();
        },
        onAddNutrition: () {
          Navigator.pop(ctx);
          _navigateToCategorySelector(preSelectedMeal: null);
        },
      ),
    );
  }

  double _getMetricCurrent(MacroMetric metric) {
    switch (metric) {
      case MacroMetric.calories:
        if (_todaysEntries.isEmpty) return 0;
        return _todaysEntries.fold(0, (sum, e) => sum + e.calories);
      case MacroMetric.protein:
        if (_todaysEntries.isEmpty) return 0;
        return _todaysEntries.fold(0, (sum, e) => sum + e.protein);
      case MacroMetric.carbs:
        if (_todaysEntries.isEmpty) return 0;
        return _todaysEntries.fold(0, (sum, e) => sum + e.carbs);
      case MacroMetric.fat:
        if (_todaysEntries.isEmpty) return 0;
        return _todaysEntries.fold(0, (sum, e) => sum + e.fat);
      case MacroMetric.water:
        return _hydrationEntries.fold(0, (sum, e) => sum + e.amountMl);
    }
  }

  double _getMetricTarget(MacroMetric metric) {
    final goal = _goals.firstWhere(
      (g) => g.metric == metric,
      orElse: () =>
          NutritionGoal(metric: metric, targetValue: _getDefaultTarget(metric)),
    );
    return goal.targetValue;
  }

  double _getDefaultTarget(MacroMetric metric) {
    switch (metric) {
      case MacroMetric.calories:
        return 2500;
      case MacroMetric.protein:
        return 150;
      case MacroMetric.carbs:
        return 300;
      case MacroMetric.fat:
        return 80;
      case MacroMetric.water:
        return 3000;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        backgroundColor: AppTheme.shellBackground,
        body: SafeArea(child: _NutritionBentoSkeleton()),
      );
    }

    return Theme(
      data: _isPerformanceMode
          ? _buildPerformanceTheme()
          : _buildStandardTheme(),
      child: Builder(
        builder: (context) {
          return CyraScaffold(
            routeTitle: 'Nutrition',
            onRefresh: _loadData,
            body: RefreshIndicator(
              onRefresh: _loadData,
              edgeOffset: MediaQuery.paddingOf(context).top + 108.0,
              child: CustomScrollView(
                physics: AppMotion.bouncingScroll,
                slivers: [
                  CyraSliverNavigationBar(
                    largeTitle: 'Nutrition'.tr(context),
                    eyebrow: DateFormat(
                      'EEEE, d. MMMM',
                      Localizations.localeOf(context).languageCode,
                    ).format(_selectedDate).toUpperCase(),
                    onRefresh: _loadData,
                    actions: [
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: _buildAppleHeaderAction(
                          icon: Icons.add_rounded,
                          tooltip: 'Add meal'.tr(context),
                          isPrimary: true,
                          onTap: () => _navigateToCategorySelector(),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(right: 12),
                        child: _buildAppleHeaderAction(
                          icon: Icons.more_horiz_rounded,
                          tooltip: 'Options'.tr(context),
                          onTap: () => _showNutritionOptionsMenu(context),
                        ),
                      ),
                    ],
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 8, bottom: 124),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildDateSelector(),
                          const SizedBox(height: 14),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            child: NutritionSummaryCard(
                              currentCalories: _getMetricCurrent(
                                MacroMetric.calories,
                              ),
                              targetCalories: _getMetricTarget(
                                MacroMetric.calories,
                              ),
                              currentProtein: _getMetricCurrent(
                                MacroMetric.protein,
                              ),
                              targetProtein: _getMetricTarget(
                                MacroMetric.protein,
                              ),
                              currentCarbs: _getMetricCurrent(
                                MacroMetric.carbs,
                              ),
                              targetCarbs: _getMetricTarget(MacroMetric.carbs),
                              currentFat: _getMetricCurrent(MacroMetric.fat),
                              targetFat: _getMetricTarget(MacroMetric.fat),
                              burnedCalories: _selectedDayBurnedCalories,
                              includeExerciseCalories: _creditWorkoutCalories,
                              isDateOverrideActive: _isDateOverrideActive,
                              onToggleExerciseCalories: (next) {
                                unawaited(_setCreditWorkoutCalories(next));
                              },
                            ),
                          ),
                          const SizedBox(height: 14),
                          _buildAppleQuickActionsBar(),
                          const SizedBox(height: 14),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            child: PremiumHydrationCard(
                              currentMl: _getMetricCurrent(MacroMetric.water),
                              targetMl: _getMetricTarget(MacroMetric.water),
                              onAddWater: (amount) async {
                                await _nutritionService.addHydration(
                                  amount,
                                  timestamp: _selectedDate,
                                );
                                _syncChallenges();
                                _loadData();
                              },
                            ),
                          ),
                          const SizedBox(height: 14),
                          _buildDynamicFuelingCard(),
                          const SizedBox(height: 14),
                          _buildRaceFuelingCard(),
                          if (_hydrationEntries.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                              child: TopLitSurface(
                                borderRadius: 18,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 12,
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        const IconlyIcon(
                                          glyph: IconlyGlyph.droplet,
                                          style: IconlyStyle.bulk,
                                          size: 14,
                                          color: Color(0xFF5AC8FA),
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          "TODAY'S HYDRATION".tr(context),
                                          style: const TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w700,
                                            letterSpacing: 0.8,
                                            color: AppTheme.shellMuted,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 6,
                                      children: _hydrationEntries
                                          .map(
                                            (e) => Container(
                                              padding: const EdgeInsets.only(
                                                left: 10,
                                              ),
                                              decoration: BoxDecoration(
                                                color: AppTheme.blueAccent
                                                    .withValues(alpha: 0.08),
                                                borderRadius:
                                                    BorderRadius.circular(10),
                                                border: Border.all(
                                                  color: AppTheme.blueAccent
                                                      .withValues(alpha: 0.20),
                                                  width: 0.6,
                                                ),
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  const IconlyIcon(
                                                    glyph: IconlyGlyph.droplet,
                                                    style: IconlyStyle.bulk,
                                                    size: 13,
                                                    color: AppTheme.blueAccent,
                                                  ),
                                                  const SizedBox(width: 5),
                                                  Text(
                                                    '${e.amountMl.toStringAsFixed(0)} ml',
                                                    style: const TextStyle(
                                                      color: AppTheme.shellText,
                                                      fontSize: 12,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      fontFeatures: [
                                                        FontFeature.tabularFigures(),
                                                      ],
                                                    ),
                                                  ),
                                                  const SizedBox(width: 6),
                                                  Text(
                                                    DateFormat(
                                                      'HH:mm',
                                                    ).format(e.timestamp),
                                                    style: const TextStyle(
                                                      fontSize: 10,
                                                      color:
                                                          AppTheme.shellMuted,
                                                    ),
                                                  ),
                                                  const SizedBox(width: 4),
                                                  Tooltip(
                                                    message:
                                                        'Remove hydration log'
                                                            .tr(context),
                                                    excludeFromSemantics: true,
                                                    child: CyraFocusableTap(
                                                      semanticLabel:
                                                          'Remove hydration log'
                                                              .tr(context),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            22,
                                                          ),
                                                      onTap: () async {
                                                        final confirmed = await showDialog<bool>(
                                                          context: context,
                                                          builder: (dialogContext) => AlertDialog(
                                                            title: Text(
                                                              'Remove hydration entry?'
                                                                  .tr(
                                                                    dialogContext,
                                                                  ),
                                                            ),
                                                            actions: [
                                                              TextButton(
                                                                onPressed: () =>
                                                                    Navigator.of(
                                                                      dialogContext,
                                                                    ).pop(
                                                                      false,
                                                                    ),
                                                                child: Text(
                                                                  'Cancel'.tr(
                                                                    dialogContext,
                                                                  ),
                                                                ),
                                                              ),
                                                              TextButton(
                                                                onPressed: () =>
                                                                    Navigator.of(
                                                                      dialogContext,
                                                                    ).pop(true),
                                                                style: TextButton.styleFrom(
                                                                  foregroundColor:
                                                                      const Color(
                                                                        0xFFFF453A,
                                                                      ),
                                                                ),
                                                                child: Text(
                                                                  'Remove'.tr(
                                                                    dialogContext,
                                                                  ),
                                                                ),
                                                              ),
                                                            ],
                                                          ),
                                                        );
                                                        if (confirmed != true) {
                                                          return;
                                                        }
                                                        HapticService.selection();
                                                        await _nutritionService
                                                            .removeHydration(
                                                              e.id,
                                                            );
                                                        _loadData();
                                                      },
                                                      child: const SizedBox(
                                                        width: 44,
                                                        height: 44,
                                                        child: Center(
                                                          child: Icon(
                                                            Icons.close_rounded,
                                                            size: 16,
                                                            color: AppTheme
                                                                .shellMuted,
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          )
                                          .toList(),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          const SizedBox(height: 20),
                          ...MealType.values.map(
                            (type) => _buildMealSection(type),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildAppleQuickActionsBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          Expanded(
            child: _buildQuickActionButton(
              icon: Icons.qr_code_scanner_rounded,
              iconlyGlyph: IconlyGlyph.search,
              label: 'Skenovat',
              accent: const Color(0xFF30D158),
              onTap: () async {
                final food = await Navigator.push<Food?>(
                  context,
                  cyraPageRoute(
                    routeName: '/barcode_scanner_screen',
                    title: 'Barcode Scanner',
                    builder: (_) => const BarcodeScannerScreen(
                      category: NutritionCategory.meal,
                    ),
                  ),
                );
                if (food == null || !mounted) return;
                await Navigator.push(
                  context,
                  cyraPageRoute(
                    routeName: '/add_food_screen',
                    title: 'Add Food',
                    builder: (_) => AddFoodScreen(
                      initialFood: food,
                      selectedDate: _selectedDate,
                      category: food.category,
                    ),
                  ),
                );
                if (mounted) {
                  await _loadData();
                }
              },
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _buildQuickActionButton(
              icon: Icons.add_rounded,
              iconlyGlyph: IconlyGlyph.flame,
              label: 'Meal'.tr(context),
              accent: const Color(0xFFFF9F0A),
              onTap: () => _navigateToCategorySelector(),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _buildQuickActionButton(
              icon: Icons.restaurant_menu_rounded,
              iconlyGlyph: IconlyGlyph.compass,
              label: 'Recipes'.tr(context),
              accent: const Color(0xFF0A84FF),
              onTap: () {
                Navigator.push(
                  context,
                  cyraPageRoute(
                    routeName: '/recipe_hub_screen',
                    title: 'Recipe Hub',
                    builder: (_) =>
                        RecipeHubScreen(selectedDate: _selectedDate),
                  ),
                ).then((_) {
                  if (mounted) _loadData();
                });
              },
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _buildQuickActionButton(
              icon: Icons.calculate_outlined,
              iconlyGlyph: IconlyGlyph.chart,
              label: 'Targets'.tr(context),
              accent: const Color(0xFFBF5AF2),
              onTap: () {
                Navigator.push(
                  context,
                  cyraPageRoute(
                    routeName: '/recommendation_screen',
                    title: 'Recommendation',
                    builder: (_) => const RecommendationScreen(),
                  ),
                ).then((_) {
                  if (mounted) _loadData();
                });
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActionButton({
    required IconData icon,
    IconlyGlyph? iconlyGlyph,
    required String label,
    required Color accent,
    required VoidCallback onTap,
  }) {
    return Semantics(
      button: true,
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: () {
            HapticService.selection();
            onTap();
          },
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE5E5EA), width: 0.8),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, color: const Color(0xFF111111), size: 20),
                const SizedBox(height: 6),
                Text(
                  label,
                  style: const TextStyle(
                    color: Color(0xFF111111),
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.1,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRaceFuelingCard() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Semantics(
        button: true,
        label: cyraJoinSemanticParts([
          'RACE NUTRITION & STRATEGY'.tr(context),
          'SGLT1+GLUT5',
          'Carb, gel & hydration calculator'.tr(context),
          '${'TARGET INTAKE'.tr(context)}: 60–90 g/h',
          '${'SWEAT SODIUM'.tr(context)}: ${'Individual'.tr(context)}',
          '${'CARB LOADING'.tr(context)}: ${'3 days'.tr(context)}',
        ]),
        child: TopLitSurface(
          borderRadius: 20,
          padding: const EdgeInsets.all(16),
          onTap: () {
            HapticService.selection();
            Navigator.push(
              context,
              cyraPageRoute(
                routeName: '/race_fueling_strategy_screen',
                title: 'Race Fueling Strategy',
                builder: (_) => const RaceFuelingStrategyScreen(),
              ),
            );
          },
          child: ExcludeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const IconlySquircleBadge(
                      glyph: IconlyGlyph.flame,
                      style: IconlyStyle.bulk,
                      color: Color(0xFFFF9500),
                      size: 32,
                      iconSize: 16,
                      radius: 9,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                'RACE NUTRITION & STRATEGY'.tr(context),
                                style: const TextStyle(
                                  color: AppTheme.accessibleAmber,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.8,
                                ),
                              ),
                              const LightSurfaceAccentPill(
                                label: 'SGLT1+GLUT5',
                                accent: Color(0xFFFF9500),
                                surface: AppTheme.shellSurface,
                                tintAlpha: 0.14,
                                padding: EdgeInsets.symmetric(
                                  horizontal: 5,
                                  vertical: 1.5,
                                ),
                                borderRadius: 4,
                                textStyle: TextStyle(
                                  fontSize: 8.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 1),
                          Text(
                            'Carb, gel & hydration calculator'.tr(context),
                            style: const TextStyle(
                              color: AppTheme.shellText,
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.2,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.arrow_forward_ios_rounded,
                      color: Color(0xFFAEAEB2),
                      size: 13,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.shellBackground,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: Colors.black.withValues(alpha: 0.05),
                      width: 0.6,
                    ),
                  ),
                  child: Row(
                    children: [
                      _buildRaceMetricChip(
                        'TARGET INTAKE'.tr(context),
                        '60–90 g/h',
                      ),
                      Container(
                        width: 1,
                        height: 18,
                        margin: const EdgeInsets.symmetric(horizontal: 8),
                        color: Colors.black.withValues(alpha: 0.08),
                      ),
                      _buildRaceMetricChip(
                        'SWEAT SODIUM'.tr(context),
                        'Individual'.tr(context),
                      ),
                      Container(
                        width: 1,
                        height: 18,
                        margin: const EdgeInsets.symmetric(horizontal: 8),
                        color: Colors.black.withValues(alpha: 0.08),
                      ),
                      _buildRaceMetricChip(
                        'CARB LOADING'.tr(context),
                        '3 days'.tr(context),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRaceMetricChip(String label, String value) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppTheme.shellMuted,
              fontSize: 8.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.4,
            ),
          ),
          const SizedBox(height: 1),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppTheme.shellText,
              fontSize: 12,
              fontWeight: FontWeight.w800,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAppleHeaderAction({
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
    bool isPrimary = false,
  }) {
    return Tooltip(
      message: tooltip,
      excludeFromSemantics: true,
      child: TactileScaleTap(
        semanticLabel: tooltip,
        onTap: () {
          HapticService.selection();
          onTap();
        },
        pressedScale: 0.92,
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: isPrimary ? const Color(0xFF111111) : Colors.white,
            shape: BoxShape.circle,
            border: Border.all(
              color: isPrimary
                  ? const Color(0xFF111111)
                  : Colors.black.withValues(alpha: 0.08),
              width: 0.8,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Icon(
            icon,
            color: isPrimary ? Colors.white : AppTheme.shellText,
            size: isPrimary ? 21 : 18,
          ),
        ),
      ),
    );
  }

  Future<void> _showNutritionOptionsMenu(BuildContext context) async {
    HapticService.selection();
    final navigator = Navigator.of(context);
    final selected = await CyraModal.showActionSheet<String>(
      context: context,
      title: 'Nutrition Tools'.tr(),
      message: 'Calculators, meal targets, and nutrition insights'.tr(),
      actions: [
        CyraActionSheetItem(
          value: 'race_fueling',
          label: 'Race strategy & carbs'.tr(),
          icon: Icons.sports_score_rounded,
        ),
        CyraActionSheetItem(
          value: 'calculator',
          label: 'Intake Calculator'.tr(),
          icon: Icons.calculate_outlined,
        ),
        CyraActionSheetItem(
          value: 'command',
          label: 'Nutrition Dashboard'.tr(),
          icon: Icons.dashboard_outlined,
        ),
        CyraActionSheetItem(
          value: 'tips',
          label: 'Performance Nutrition Guide'.tr(),
          icon: Icons.menu_book_outlined,
        ),
        CyraActionSheetItem(
          value: 'workout_credit',
          label: _creditWorkoutCalories
              ? 'Pause workout calories'.tr(context)
              : 'Include workout calories'.tr(context),
          icon: _creditWorkoutCalories
              ? Icons.local_fire_department_rounded
              : Icons.local_fire_department_outlined,
        ),
        CyraActionSheetItem(
          value: 'theme',
          label: _isPerformanceMode
              ? 'Standard Dark Theme'.tr()
              : 'Performance Dark Theme'.tr(),
          icon: _isPerformanceMode
              ? Icons.dark_mode_outlined
              : Icons.bolt_outlined,
        ),
      ],
    );

    if (selected == null || !mounted) return;
    switch (selected) {
      case 'race_fueling':
        navigator.push(
          cyraPageRoute(
            routeName: '/race_fueling_strategy_screen',
            title: 'Race Fueling Strategy',
            builder: (_) => const RaceFuelingStrategyScreen(),
          ),
        );
        break;
      case 'calculator':
        navigator
            .push(
              cyraPageRoute(
                routeName: '/recommendation_screen',
                title: 'Recommendation',
                builder: (_) => const RecommendationScreen(),
              ),
            )
            .then((_) {
              if (mounted) _loadData();
            });
        break;
      case 'command':
        navigator.push(
          cyraPageRoute(
            routeName: '/nutrition_command_center_screen',
            title: 'Nutrition Command Center',
            builder: (_) =>
                NutritionCommandCenterScreen(onOpenLog: () => navigator.pop()),
          ),
        );
        break;
      case 'tips':
        navigator.push(
          cyraPageRoute(
            routeName: '/nutrition_tips_screen',
            title: 'Nutrition Tips',
            builder: (_) => const NutritionTipsScreen(),
          ),
        );
        break;
      case 'workout_credit':
        await _setCreditWorkoutCalories(!_creditWorkoutCalories);
        break;
      case 'theme':
        final next = !_isPerformanceMode;
        setState(() => _isPerformanceMode = next);
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool('isPerformanceMode', next);
        AwsBackupService.instance.scheduleSync();
        break;
    }
  }

  ThemeData _buildStandardTheme() {
    final base = AppTheme.getTheme();
    return base.copyWith(
      primaryColor: AppTheme.greenAccent,
      scaffoldBackgroundColor: AppTheme.shellBackground,
      colorScheme: base.colorScheme.copyWith(
        primary: AppTheme.greenAccent,
        secondary: AppTheme.blueAccent,
        surface: Colors.white,
        onSurface: AppTheme.shellText,
      ),
    );
  }

  ThemeData _buildPerformanceTheme() {
    final base = AppTheme.getTheme();
    return base.copyWith(
      primaryColor: AppTheme.blueAccent,
      scaffoldBackgroundColor: AppTheme.shellBackground,
      colorScheme: base.colorScheme.copyWith(
        primary: AppTheme.blueAccent,
        secondary: AppTheme.greenAccent,
        surface: Colors.white,
        onSurface: AppTheme.shellText,
      ),
    );
  }

  Widget _buildDateSelector() {
    final isToday = DateUtils.isSameDay(_selectedDate, DateTime.now());
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE5E5EA), width: 0.8),
        ),
        child: Row(
          children: [
            _buildDateNavButton(
              icon: Icons.chevron_left_rounded,
              label: 'Previous day'.tr(context),
              onTap: () => _shiftSelectedDay(-1),
            ),
            Expanded(
              child: CyraFocusableTap(
                useMaterialInk: true,
                expand: true,
                onTap: () async {
                  HapticService.selection();
                  final date = await showDatePicker(
                    context: context,
                    initialDate: _selectedDate,
                    firstDate: DateTime(2023),
                    lastDate: DateTime.now().add(const Duration(days: 365)),
                  );
                  if (date != null) {
                    await _onDaySelected(date);
                  }
                },
                borderRadius: BorderRadius.circular(10),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    isToday
                        ? 'Today'.tr(context)
                        : DateFormat(
                            'EEE, d. MMMM',
                            Localizations.localeOf(context).languageCode,
                          ).format(_selectedDate),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                      color: Color(0xFF111111),
                      letterSpacing: -0.2,
                    ),
                  ),
                ),
              ),
            ),
            _buildDateNavButton(
              icon: Icons.chevron_right_rounded,
              label: 'Next day'.tr(context),
              onTap: isToday ? null : () => _shiftSelectedDay(1),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDateNavButton({
    required IconData icon,
    required String label,
    required VoidCallback? onTap,
  }) {
    return Semantics(
      container: true,
      button: true,
      enabled: onTap != null,
      label: label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap != null
              ? () {
                  HapticService.selection();
                  onTap();
                }
              : null,
          borderRadius: BorderRadius.circular(14),
          child: SizedBox(
            width: 44,
            height: 44,
            child: Center(
              child: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: onTap == null
                      ? Colors.transparent
                      : AppTheme.shellBackground,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  icon,
                  size: 20,
                  color: onTap == null
                      ? const Color(0xFFC7C7CC)
                      : AppTheme.shellText,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _shiftSelectedDay(int deltaDays) async {
    final nextDate = _selectedDate.add(Duration(days: deltaDays));
    await _updateSelectedDate(nextDate);
  }

  Widget _buildMealSection(MealType type) {
    final entries = _todaysEntries.where((e) => e.mealType == type).toList();
    final totalCals = entries.fold(0.0, (sum, e) => sum + e.calories);
    final accent = _isPerformanceMode
        ? AppTheme.cyanAccent
        : AppTheme.greenAccent;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: Colors.black.withValues(alpha: 0.06),
            width: 0.8,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: accent.withValues(alpha: 0.25),
                      width: 0.6,
                    ),
                  ),
                  child: Icon(type.icon, color: accent, size: 18),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    type.displayName.tr(),
                    style: const TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.shellText,
                      letterSpacing: -0.2,
                    ),
                  ),
                ),
                if (totalCals > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.goldAccent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppTheme.goldAccent.withValues(alpha: 0.25),
                        width: 0.6,
                      ),
                    ),
                    child: Text(
                      '${totalCals.toStringAsFixed(0)} kcal',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.goldAccent,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                const SizedBox(width: 8),
                Tooltip(
                  message: 'Add meal'.tr(context),
                  excludeFromSemantics: true,
                  child: CyraFocusableTap(
                    useMaterialInk: true,
                    semanticLabel: 'Add meal'.tr(context),
                    onTap: () {
                      HapticService.selection();
                      _navigateToCategorySelector(preSelectedMeal: type);
                    },
                    borderRadius: BorderRadius.circular(14),
                    child: SizedBox(
                      width: 44,
                      height: 44,
                      child: Center(
                        child: Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: AppTheme.shellBackground,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: Colors.black.withValues(alpha: 0.06),
                              width: 0.6,
                            ),
                          ),
                          child: const Icon(
                            Icons.add_rounded,
                            color: AppTheme.shellText,
                            size: 18,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            if (entries.isNotEmpty) ...[
              const SizedBox(height: 14),
              ...entries.map(
                (e) => FoodEntryTile(
                  entry: e,
                  onDelete: () async {
                    await _nutritionService.removeMealEntry(e.id);
                    _loadData();
                  },
                  onTap: () => _showEditEntryDialog(e),
                ),
              ),
            ] else ...[
              const SizedBox(height: 12),
              _buildAddEntryRow(type),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildAddEntryRow(MealType type) {
    final accent = _isPerformanceMode
        ? AppTheme.blueAccent
        : AppTheme.greenAccent;
    final yesterday = DateTime(
      _selectedDate.year,
      _selectedDate.month,
      _selectedDate.day,
    ).subtract(const Duration(days: 1));
    final hasYesterdayEntries = _cachedAllMealEntries.any(
      (e) => e.mealType == type && isSameCalendarDay(e.timestamp, yesterday),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CyraFocusableTap(
          useMaterialInk: true,
          expand: true,
          onTap: () => _navigateToCategorySelector(preSelectedMeal: type),
          borderRadius: BorderRadius.circular(14),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
            decoration: BoxDecoration(
              color: AppTheme.shellBackground,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: accent.withValues(alpha: 0.22),
                width: 0.7,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.add_circle_outline_rounded, color: accent, size: 16),
                const SizedBox(width: 8),
                Text(
                  'Add to {meal}'.trWith(<String, Object?>{
                    'meal': type.displayName.tr(context),
                  }, context),
                  style: TextStyle(
                    color: accent,
                    fontWeight: FontWeight.w700,
                    fontSize: 12.5,
                    letterSpacing: 0.2,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (hasYesterdayEntries)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: AppTheme.shellMuted,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: () async {
                final copied = await _nutritionService
                    .copyMealSlotFromPreviousDay(_selectedDate, type);
                if (!mounted) return;
                if (copied > 0) {
                  await _loadData();
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Copied {n} items from yesterday.'.trWith({
                          'n': copied,
                        }, context),
                      ),
                    ),
                  );
                }
              },
              icon: const Icon(Icons.copy_rounded, size: 14),
              label: Text(
                'Copy yesterday'.tr(context),
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
      ],
    );
  }

  void _showEditEntryDialog(FoodEntry entry) {
    double tempAmount = entry.amount;
    String amountText = entry.amount.toStringAsFixed(0);
    String? amountError;
    final amountFocus = FocusNode();
    MealType tempMealType = entry.mealType;
    final accent = _isPerformanceMode
        ? AppTheme.blueAccent
        : AppTheme.greenAccent;

    showCyraModalBottomSheet(
      context: context,
      semanticLabel: 'Edit meal'.tr(context),
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => Container(
          padding: EdgeInsets.only(
            top: 24,
            left: 20,
            right: 20,
            bottom: 24 + MediaQuery.of(context).viewInsets.bottom,
          ),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Semantics(
                header: true,
                headingLevel: 2,
                child: Text(
                  'Edit {food}'.trWith({'food': entry.food.name}),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.shellText,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Meal type'.tr(context).toUpperCase(),
                style: const TextStyle(
                  color: AppTheme.shellMuted,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                ),
              ),
              const SizedBox(height: 8),
              Semantics(
                role: SemanticsRole.radioGroup,
                container: true,
                explicitChildNodes: true,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: MealType.values.map((t) {
                    final selected = tempMealType == t;
                    return CyraFocusableTap(
                      selected: selected,
                      inMutuallyExclusiveGroup: true,
                      onTap: () {
                        if (selected) return;
                        HapticService.selection();
                        setDialogState(() => tempMealType = t);
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 140),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: selected
                              ? accent.withValues(alpha: 0.14)
                              : AppTheme.shellBackground,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: selected
                                ? accent
                                : Colors.black.withValues(alpha: 0.08),
                            width: selected ? 1.2 : 0.8,
                          ),
                        ),
                        child: Text(
                          t.displayName.tr(),
                          style: TextStyle(
                            color: selected ? accent : AppTheme.shellText,
                            fontSize: 12.5,
                            fontWeight: selected
                                ? FontWeight.w700
                                : FontWeight.w500,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 14),
              TextFormField(
                initialValue: amountText,
                focusNode: amountFocus,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                style: const TextStyle(color: AppTheme.shellText, fontSize: 15),
                decoration: InputDecoration(
                  labelText:
                      '${'Quantity'.tr(context)} (${entry.food.servingUnit})',
                  errorText: amountError,
                  labelStyle: const TextStyle(color: AppTheme.shellMuted),
                  suffixText: entry.food.servingUnit,
                  suffixStyle: const TextStyle(color: AppTheme.shellMuted),
                  filled: true,
                  fillColor: AppTheme.shellBackground,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: AppTheme.inputBorderColor),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: AppTheme.inputBorderColor),
                  ),
                  focusedBorder: AppTheme.lightFocusedBorder(borderRadius: 14),
                ),
                onChanged: (v) => setDialogState(() {
                  amountText = v;
                  final parsed = NumericFormValidators.parseDecimal(v);
                  if (parsed != null && parsed > 0) {
                    tempAmount = parsed;
                    amountError = null;
                  } else {
                    amountError = NumericFormValidators.positiveDecimal(
                      v,
                      fieldLabel: 'Quantity'.tr(context),
                      unit: entry.food.servingUnit,
                      context: context,
                    );
                  }
                }),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: accent.withValues(alpha: 0.25)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Recalculated calories:'.tr(context),
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppTheme.shellMuted,
                      ),
                    ),
                    Text(
                      '${(entry.food.calories * tempAmount / 100).toStringAsFixed(0)} kcal',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        color: accent,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: () async {
                  final navigator = Navigator.of(context);
                  final messenger = ScaffoldMessenger.of(context);
                  final dupMsg = 'Entry duplicated.'.tr(context);
                  await _nutritionService.duplicateMealEntry(
                    entry,
                    _selectedDate,
                  );
                  if (!mounted) return;
                  navigator.pop();
                  await _loadData();
                  messenger.showSnackBar(SnackBar(content: Text(dupMsg)));
                },
                icon: const Icon(Icons.copy_rounded, size: 16),
                label: Text('Duplicate'.tr(context)),
              ),
              const SizedBox(height: 8),
              ElevatedButton(
                style: AppTheme.elevatedButtonStyleFor(
                  accent,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: () async {
                  final err = NumericFormValidators.positiveDecimal(
                    amountText,
                    fieldLabel: 'Quantity'.tr(context),
                    unit: entry.food.servingUnit,
                    context: context,
                  );
                  if (err != null) {
                    setDialogState(() => amountError = err);
                    NumericFormValidators.reportError(
                      context,
                      err,
                      focusNode: amountFocus,
                    );
                    return;
                  }
                  final validAmount = NumericFormValidators.parseDecimal(
                    amountText,
                  )!;
                  HapticService.success();
                  final navigator = Navigator.of(context);
                  final updated = FoodEntry(
                    id: entry.id,
                    food: entry.food,
                    amount: validAmount,
                    timestamp: entry.timestamp,
                    mealType: tempMealType,
                  );
                  await _nutritionService.updateMealEntry(updated);
                  if (!mounted) return;
                  navigator.pop();
                  _loadData();
                },
                child: Text(
                  'Save changes'.tr(context),
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14.5,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _navigateToCategorySelector({
    MealType? preSelectedMeal,
    int initialTabIndex = 1,
  }) {
    Navigator.push(
      context,
      cyraPageRoute(
        routeName: '/add_food_screen',
        title: 'Add Food',
        builder: (_) => AddFoodScreen(
          selectedDate: _selectedDate,
          initialMealType: preSelectedMeal,
          category: NutritionCategory.meal,
          initialTabIndex: initialTabIndex,
        ),
      ),
    ).then((_) => _loadData());
  }

  Widget _buildDynamicFuelingCard() {
    final directive = _dynamicDirective;
    if (directive == null) return const SizedBox.shrink();
    final ea = _energyAvailability;
    final targetKcal = directive.targets[MacroMetric.calories]?.round() ?? 2400;
    final targetCarbs = directive.targets[MacroMetric.carbs]?.round() ?? 280;
    final targetProt = directive.targets[MacroMetric.protein]?.round() ?? 150;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: TopLitSurface(
        borderRadius: 18,
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.bolt_rounded,
                  color: AppTheme.accessibleGreen,
                  size: 16,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'SPORTS FUEL • {type}'.trWith(<String, Object?>{
                      'type': directive.dayTypeLabel.tr(context).toUpperCase(),
                    }, context),
                    style: const TextStyle(
                      color: AppTheme.accessibleGreen,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.6,
                    ),
                  ),
                ),
                Text(
                  '$targetKcal kcal • S ${targetCarbs}g • B ${targetProt}g',
                  style: const TextStyle(
                    color: AppTheme.shellText,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              directive.fuelingWindowTip,
              style: const TextStyle(
                color: AppTheme.shellMuted,
                fontSize: 12.5,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: directive.micronutrientTargets.entries.map((e) {
                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.shellBackground,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${e.key}: ${e.value}',
                    style: const TextStyle(
                      color: AppTheme.shellText,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: Wrap(
                spacing: 6,
                runSpacing: 4,
                alignment: WrapAlignment.end,
                children: [
                  if (_isDateOverrideActive)
                    TextButton.icon(
                      onPressed: _resetSelectedDayTargets,
                      icon: const Icon(Icons.restore_rounded, size: 15),
                      label: Text(
                        'Reset day to defaults'.tr(context),
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 12,
                        ),
                      ),
                      style: TextButton.styleFrom(
                        foregroundColor: AppTheme.shellMuted,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    ),
                  TextButton.icon(
                    onPressed: () => _applyDynamicSportTargets(directive),
                    icon: const Icon(
                      Icons.check_circle_outline_rounded,
                      size: 15,
                    ),
                    label: Text(
                      'Apply for {date}'.trWith({
                        'date': DateFormat('d. M.').format(_selectedDate),
                      }, context),
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                    style: TextButton.styleFrom(
                      foregroundColor: AppTheme.accessibleGreen,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ),
                ],
              ),
            ),
            if (ea != null && ea.isAtRisk) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFFF3B30).withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: const Color(0xFFFF3B30).withValues(alpha: 0.25),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.warning_amber_rounded,
                      color: Color(0xFFFF3B30),
                      size: 16,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        ea.messageCzech,
                        style: const TextStyle(
                          color: AppTheme.shellText,
                          fontSize: 11.5,
                          height: 1.3,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _setCreditWorkoutCalories(bool enabled) async {
    setState(() => _creditWorkoutCalories = enabled);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('nutrition_credit_workout_calories', enabled);
  }

  Future<void> _resetSelectedDayTargets() async {
    HapticService.selection();
    await _nutritionService.clearDailyGoalsOverride(_selectedDate);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Daily targets reset to defaults.'.tr(context))),
    );
    await _loadData();
  }

  Future<void> _applyDynamicSportTargets(
    DynamicNutritionDirective directive,
  ) async {
    HapticService.success();
    final targetsBatch = directive.targets.entries
        .map(
          (entry) => NutritionGoal(metric: entry.key, targetValue: entry.value),
        )
        .toList(growable: false);
    await _nutritionService.saveDailyGoalsOverride(_selectedDate, targetsBatch);
    if (!mounted) return;
    final formattedDate = DateFormat('d. M.').format(_selectedDate);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Sports targets applied for {date}.'.trWith({
            'date': formattedDate,
          }, context),
        ),
      ),
    );
    await _loadData();
  }
}

class _NutritionBentoSkeleton extends StatelessWidget {
  const _NutritionBentoSkeleton();

  Widget _box({required double height, double radius = 18}) {
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: AppTheme.shellSurface,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: AppTheme.shellBorder),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _box(height: 46, radius: 14),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: _box(height: 82)),
              const SizedBox(width: 10),
              Expanded(child: _box(height: 82)),
            ],
          ),
          const SizedBox(height: 14),
          _box(height: 210, radius: 22),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: _box(height: 70)),
              const SizedBox(width: 8),
              Expanded(child: _box(height: 70)),
              const SizedBox(width: 8),
              Expanded(child: _box(height: 70)),
            ],
          ),
          const SizedBox(height: 14),
          _box(height: 150, radius: 22),
        ],
      ),
    );
  }
}
