import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../localization/app_strings.dart';
import '../../models/nutrition_models.dart';
import '../../models/training/exercise_models.dart';
import '../../models/training_plan.dart';
import '../../models/training_session.dart';
import '../../models/user_profile.dart';
import '../../services/app_refresh_service.dart';
import '../../services/native/widgetkit_sync_service.dart';
import '../../services/nutrition/nutrition_service.dart';
import '../../services/nutrition/race_fueling_service.dart';
import '../../services/preferences/unit_preferences_service.dart';
import '../../services/xp_service.dart';
import '../../services/training/adaptive_plan_companion_service.dart';
import '../../services/training/gym_workout_service.dart';
import '../../services/training/live_interval_controller.dart';
import '../../services/training/training_plan_service.dart';
import '../../services/training/training_service.dart';
import '../../services/training/volume_goal_service.dart';
import '../../widgets/common/light_surface_accents.dart';
import '../../widgets/cyra/cyra.dart';
import '../../widgets/whoop/today_whoop_dashboard_card.dart';
import '../../widgets/whoop/weekly_mileage_whoop_ring.dart';
import '../../widgets/today/whoop_strain_recovery_card.dart';
import '../../widgets/today/today_watch_ecosystem_card.dart';
import '../../widgets/today/today_shoe_wear_card.dart';
import '../../widgets/today/unified_muscle_readiness_card.dart';
import '../../widgets/training/garmin_race_predictor_card.dart';
import '../../widgets/training/pace_and_split_calculator_modal.dart';
import '../../services/wellness/whoop_biometrics_engine_service.dart';
import '../../services/crash_reporting_service.dart';
import '../../services/haptic_service.dart';
import '../../widgets/common/error_boundary.dart';
import '../../utils/formatters.dart';
import '../../services/streak_service.dart';
import '../../services/audio/ai_pace_audio_coach_service.dart';
import '../gamification/cyra_arena_screen.dart';
import '../training/activity_recording_screen.dart';
import '../training/add_edit_training_session_screen.dart';
import '../training/tactical_race_pacing_screen.dart';
import '../training/training_plan_screen.dart';
import '../training/training_session_detail_screen.dart';
import '../onboarding/apple_runner_onboarding_screen.dart';
import '../map/mapy_route_planner_screen.dart';
import '../nutrition/add_food_screen.dart';
import '../nutrition/barcode_scanner_screen.dart';
import '../profile/recovery_center_screen.dart';
import '../wellness/gym_anatomy_atlas_screen.dart';

/// Clean Apple Human Interface Guidelines (HIG) compliant Today Screen.
/// Minimalist modern athletic telemetry standard — zero fake data, graceful "nedostatek dat" states.
class AppleTodayScreen extends StatefulWidget {
  final ScrollController? scrollController;
  final VoidCallback? onOpenProfile;
  final VoidCallback? onStartWorkout;
  final VoidCallback? onOpenCommandDeck;
  final VoidCallback? onOpenTraining;
  final int refreshRevision;

  const AppleTodayScreen({
    super.key,
    this.scrollController,
    this.onOpenProfile,
    this.onStartWorkout,
    this.onOpenCommandDeck,
    this.onOpenTraining,
    this.refreshRevision = 0,
  });

  @override
  State<AppleTodayScreen> createState() => _AppleTodayScreenState();
}

class _AppleTodayScreenState extends State<AppleTodayScreen> {
  final TrainingService _trainingService = TrainingService();
  final TrainingPlanService _planService = TrainingPlanService();
  final UserProfileService _profileService = UserProfileService();

  bool _isLoading = true;
  UserProfile? _profile;
  List<TrainingSession> _allSessions = [];
  List<TrainingSession> _weekSessions = [];
  PlannedWorkout? _todayWorkout;
  WhoopBiometricsSnapshot? _biometricsSnapshot;
  ClosedLoopDailyDirective? _closedLoopDirective;
  MuscleFatigueSnapshot? _muscleFatigue;
  DailyFuelingAdjustment? _fuelingAdjustment;
  int _selectedInsightTab = 0;
  double? _weeklyGoalKm;
  int _todayIntensityMode = 0;
  double? _todayTargetKm;
  List<Food> _recentFoods = const [];
  final ValueNotifier<double?> _todayTargetKmDraftNotifier =
      ValueNotifier<double?>(null);

  void _onUnitsChanged() {
    if (mounted) setState(() {});
  }

  @override
  void didUpdateWidget(covariant AppleTodayScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshRevision != widget.refreshRevision) {
      unawaited(_loadDashboardData());
    }
  }

  @override
  void dispose() {
    UnitPreferencesService.instance.isImperialNotifier.removeListener(
      _onUnitsChanged,
    );
    _todayTargetKmDraftNotifier.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    UnitPreferencesService.instance.isImperialNotifier.addListener(
      _onUnitsChanged,
    );
    _loadDashboardData();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final shouldShow = await AppleRunnerOnboardingScreen.shouldShow();
      if (shouldShow && mounted) {
        Navigator.of(context).push(
          cyraPageRoute(
            routeName: '/apple_runner_onboarding_screen',
            title: 'Apple Runner Onboarding',
            fullscreenDialog: true,
            builder: (_) => AppleRunnerOnboardingScreen(
              onFinish: () {
                Navigator.of(context).pop();
                _loadDashboardData();
              },
            ),
          ),
        );
      }
    });
  }

  Future<void> _loadDashboardData() async {
    final now = DateTime.now();
    final startOfWeek = _getStartOfWeek(now);

    try {
      final endOfWeek = startOfWeek.add(const Duration(days: 7));
      final weekStartLocal = DateTime(
        startOfWeek.year,
        startOfWeek.month,
        startOfWeek.day,
      );
      final weekEndLocal = DateTime(
        endOfWeek.year,
        endOfWeek.month,
        endOfWeek.day,
      );
      final profileFuture = _profileService.getProfile();
      final allSessionsFuture = _trainingService.getAllTrainingSessions();
      final weekPlanFuture = _planService.getWeekPlan(now);
      final volumeGoalsFuture = const VolumeGoalService().load();
      final lifeModeFuture = AdaptivePlanCompanionService.instance
          .getLifeMode();
      final biometricsFuture = WhoopBiometricsEngineService.instance
          .buildLiveSnapshot()
          .then<WhoopBiometricsSnapshot?>((value) => value)
          .catchError((Object e, StackTrace st) {
            unawaited(
              CrashReportingService.instance.recordError(
                e,
                st,
                reason: 'today_screen_biometrics_failed',
              ),
            );
            return null;
          });

      final results = await Future.wait([
        profileFuture,
        allSessionsFuture,
        weekPlanFuture,
        volumeGoalsFuture,
        lifeModeFuture,
        biometricsFuture,
        GymWorkoutService.instance.getWorkoutHistory(),
      ]);

      final profile = results[0] as UserProfile;
      final allSessions = results[1] as List<TrainingSession>;
      final weekSessions = allSessions
          .where(
            (s) =>
                !s.dateTime.isBefore(weekStartLocal) &&
                s.dateTime.isBefore(weekEndLocal),
          )
          .toList(growable: false);
      final rawWeekPlan = results[2] as WeeklyPlan?;
      final volumeGoals = results[3] as VolumeGoalSettings;
      final lifeMode = results[4] as PlanLifeModeState;
      final biometrics = results[5] as WhoopBiometricsSnapshot?;
      final gymHistory = results[6] as List<ScannedGymWorkout>;
      final weekPlan = rawWeekPlan == null
          ? null
          : AdaptivePlanCompanionService.instance.applyLifeModeToWeekPlan(
              rawWeekPlan,
              lifeMode,
            );

      PlannedWorkout? todayWorkout;
      if (weekPlan != null) {
        final todayWeekday = WeekDay.values[(now.weekday - 1) % 7];
        final match = weekPlan.workouts.where(
          (w) => w.day == todayWeekday && !w.isCompleted,
        );
        if (match.isNotEmpty) {
          todayWorkout = match.first;
        }
      }

      final gymFatigue = await GymWorkoutService.instance.computeMuscleFatigue(
        runningSessions: allSessions,
        historyOverride: gymHistory,
      );
      final todaySessions = weekSessions.where((s) {
        return s.dateTime.year == now.year &&
            s.dateTime.month == now.month &&
            s.dateTime.day == now.day;
      }).toList();
      final fuelingAdjustment = RaceFuelingService.instance
          .computeDailyFuelingAdjustment(todaySessions: todaySessions);
      final int? validRecoveryScore =
          (biometrics != null && biometrics.hasSufficientData)
          ? biometrics.recoveryScore
          : null;
      final closedLoop = AdaptivePlanCompanionService.instance
          .evaluateClosedLoopDailyDirective(
            todayWorkout: todayWorkout,
            readinessScore: validRecoveryScore,
            lowerBodyFatigue: gymFatigue.lowerBodyFatigueIndex,
            lifeMode: lifeMode,
          );

      if (mounted) {
        setState(() {
          _profile = profile;
          _allSessions = allSessions;
          _weekSessions = weekSessions;
          _todayWorkout = todayWorkout;
          _biometricsSnapshot = biometrics;
          _closedLoopDirective = closedLoop;
          _muscleFatigue = gymFatigue;
          _fuelingAdjustment = fuelingAdjustment;
          _weeklyGoalKm = volumeGoals.weeklyGoalKm;
          _todayTargetKm = todayWorkout?.plannedDistance;
          _isLoading = false;
        });
        unawaited(
          WidgetKitSyncService.instance.syncFromLiveData(
            profile: profile,
            sessions: allSessions,
            recoveryScore: validRecoveryScore,
            weeklyGoalKm: volumeGoals.weeklyGoalKm,
          ),
        );
        unawaited(_loadRecentFoodsAsync());
      }
    } catch (e, st) {
      debugPrint('[AppleTodayScreen] Error loading real dashboard data: $e');
      unawaited(
        CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'today_screen_load_data_failed',
        ),
      );
      if (mounted) {
        setState(() => _isLoading = false);
        ErrorBoundary.of(context)?.catchError(e, st);
      }
    }
  }

  void _startPlannedWorkout(PlannedWorkout workout) {
    HapticFeedback.mediumImpact();
    final ActivityType activityType = switch (workout.type) {
      TrainingType.strength => ActivityType.strengthTraining,
      TrainingType.crossTraining => ActivityType.cycling,
      _ => ActivityType.running,
    };
    final intervalPreset = IntervalWorkoutPreset.fromPlannedWorkout(workout);
    Navigator.push(
      context,
      cyraPageRoute(
        routeName: '/activity_recording_screen',
        title: 'Activity Recording',
        builder: (_) => ActivityRecordingScreen(
          initialActivityType: activityType,
          initialTargetPace: workout.targetPaceSeconds?.toDouble(),
          plannedWorkoutId: workout.id,
          initialIntervalPreset: intervalPreset,
          openIntervalPickerOnStart:
              workout.type == TrainingType.intervals && intervalPreset == null,
        ),
      ),
    ).then((_) => _loadDashboardData());
  }

  Future<void> _switchToRecoveryJog() async {
    HapticFeedback.mediumImpact();
    final now = DateTime.now();
    final todayWeekday = WeekDay.values[(now.weekday - 1) % 7];
    final adaptedWorkout = PlannedWorkout(
      id:
          _todayWorkout?.id ??
          'adaptive_recovery_${now.millisecondsSinceEpoch}',
      title: 'Recovery jog Z1 (Smart Coach)'.tr(context),
      description:
          'Adapted from morning biometrics and muscle fatigue to restore parasympathetic recovery and clear lactate.'
              .tr(context),
      plannedDistance: 4.0,
      plannedDuration: const Duration(minutes: 30),
      targetPaceSeconds: 360, // 6:00 /km
      type: TrainingType.recovery,
      day: todayWeekday,
    );

    try {
      final weekPlan = await _planService.getWeekPlan(now);
      if (weekPlan != null) {
        final updatedWorkouts = List<PlannedWorkout>.from(weekPlan.workouts);
        final idx = updatedWorkouts.indexWhere(
          (w) => w.day == todayWeekday && !w.isCompleted,
        );
        if (idx >= 0) {
          updatedWorkouts[idx] = adaptedWorkout;
        } else {
          updatedWorkouts.add(adaptedWorkout);
        }
        final totalDist = updatedWorkouts.fold<double>(
          0.0,
          (sum, w) => sum + (w.plannedDistance ?? 0.0),
        );
        final totalDur = updatedWorkouts.fold<Duration>(
          Duration.zero,
          (sum, w) => sum + (w.plannedDuration ?? Duration.zero),
        );
        await _planService.saveWeeklyPlan(
          weekPlan.copyWith(
            workouts: updatedWorkouts,
            totalPlannedDistance: totalDist,
            totalPlannedDuration: totalDur,
          ),
        );
      }
    } catch (e) {
      debugPrint(
        '[AppleTodayScreen] Failed to persist adapted recovery workout: $e',
      );
    }

    if (!mounted) return;
    final fuelHint = _closedLoopDirective?.nutritionSyncHint;
    setState(() {
      _todayWorkout = adaptedWorkout;
      _closedLoopDirective = ClosedLoopDailyDirective(
        action: 'proceed',
        titleCzech: 'Today adapted for recovery'.tr(context),
        reasonCzech: 'Plan adjusted to an easy Z1 recovery jog.'.tr(context),
        recommendedIntensityFactor: 0.65,
        nutritionSyncHint:
            fuelHint ??
            'Electrolyte hydration and light recovery nutrition.'.tr(context),
      );
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          fuelHint != null
              ? 'Today\'s workout saved as an easy recovery jog. Fuel: {hint}'
                    .trWith({'hint': fuelHint}, context)
              : 'Today\'s workout saved as an easy recovery jog.'.tr(context),
        ),
        backgroundColor: const Color(0xFF1E1E22),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  Future<void> _updateTodayIntensityAndDistance({
    int? mode,
    double? distanceKm,
    bool persist = false,
  }) async {
    final nextMode = mode ?? _todayIntensityMode;
    final nextDistance =
        (distanceKm ?? _todayTargetKm ?? _todayWorkout?.plannedDistance ?? 8.0)
            .clamp(3.0, 25.0);
    final paceSecs = switch (nextMode) {
      2 => 360.0,
      1 => 315.0,
      _ => 275.0,
    };
    final trainingType = switch (nextMode) {
      2 => TrainingType.recovery,
      1 => TrainingType.easyRun,
      _ => TrainingType.tempoRun,
    };
    final now = DateTime.now();
    final todayWeekday = WeekDay.values[(now.weekday - 1) % 7];
    final current = _todayWorkout;
    final updatedWorkout = current != null
        ? current.copyWith(
            plannedDistance: nextDistance,
            plannedDuration: Duration(
              seconds: (nextDistance * paceSecs).round(),
            ),
            targetPaceSeconds: paceSecs,
            type: trainingType,
          )
        : PlannedWorkout(
            id: 'today_direct_${now.millisecondsSinceEpoch}',
            day: todayWeekday,
            type: trainingType,
            title: switch (nextMode) {
              2 => 'Easy recovery run Z1'.tr(context),
              1 => 'Steady endurance run Z2'.tr(context),
              _ => 'Tempo run Z3–Z4'.tr(context),
            },
            plannedDistance: nextDistance,
            plannedDuration: Duration(
              seconds: (nextDistance * paceSecs).round(),
            ),
            targetPaceSeconds: paceSecs,
          );

    if (mounted) {
      setState(() {
        _todayIntensityMode = nextMode;
        _todayTargetKm = nextDistance;
        _todayWorkout = updatedWorkout;
      });
    }

    if (!persist) return;
    try {
      final weekPlan = await _planService.getWeekPlan(now);
      if (weekPlan != null) {
        final updatedWorkouts = List<PlannedWorkout>.from(weekPlan.workouts);
        final idx = updatedWorkouts.indexWhere(
          (w) => w.day == todayWeekday && !w.isCompleted,
        );
        if (idx >= 0) {
          updatedWorkouts[idx] = updatedWorkout;
        } else {
          updatedWorkouts.add(updatedWorkout);
        }
        final totalDist = updatedWorkouts.fold<double>(
          0.0,
          (sum, w) => sum + (w.plannedDistance ?? 0.0),
        );
        final totalDur = updatedWorkouts.fold<Duration>(
          Duration.zero,
          (sum, w) => sum + (w.plannedDuration ?? Duration.zero),
        );
        await _planService.saveWeeklyPlan(
          weekPlan.copyWith(
            workouts: updatedWorkouts,
            totalPlannedDistance: totalDist,
            totalPlannedDuration: totalDur,
          ),
        );
      }
    } catch (e) {
      debugPrint('[AppleTodayScreen] Failed to save direct workout tweak: $e');
    }
  }

  Future<void> _activateRestDayShield() async {
    HapticFeedback.heavyImpact();
    final shieldService = StreakService();
    final messenger = ScaffoldMessenger.of(context);
    final customReason =
        'Morning coach adaptation: Low recovery / fatigue detected'.tr(context);
    final activatedText =
        'Recovery shield activated! Your streak is protected today.'.tr(
          context,
        );
    final alreadyUsedText =
        'Shield was already activated today or has been used.'.tr(context);
    final success = await shieldService.activateRestDayShield(
      customReason: customReason,
    );
    if (success) {
      try {
        final now = DateTime.now();
        final todayWeekday = WeekDay.values[(now.weekday - 1) % 7];
        final weekPlan = await _planService.getWeekPlan(now);
        if (weekPlan != null) {
          final updatedWorkouts = weekPlan.workouts
              .where((w) => w.day != todayWeekday || w.isCompleted)
              .toList();
          final totalDist = updatedWorkouts.fold<double>(
            0.0,
            (sum, w) => sum + (w.plannedDistance ?? 0.0),
          );
          final totalDur = updatedWorkouts.fold<Duration>(
            Duration.zero,
            (sum, w) => sum + (w.plannedDuration ?? Duration.zero),
          );
          await _planService.saveWeeklyPlan(
            weekPlan.copyWith(
              workouts: updatedWorkouts,
              totalPlannedDistance: totalDist,
              totalPlannedDuration: totalDur,
            ),
          );
        }
      } catch (e) {
        debugPrint('[AppleTodayScreen] Failed to persist rest shield day: $e');
      }
    }
    if (!mounted) return;
    if (success) {
      setState(() {
        _todayWorkout = null;
      });
      messenger.showSnackBar(
        SnackBar(
          content: Text(activatedText),
          backgroundColor: const Color(0xFF1E1E22),
          duration: const Duration(seconds: 5),
          showCloseIcon: true,
        ),
      );
    } else {
      messenger.showSnackBar(
        SnackBar(
          content: Text(alreadyUsedText),
          backgroundColor: const Color(0xFF1E1E22),
        ),
      );
    }
  }

  String? _defaultShoeId() {
    final activeShoes =
        _profile?.equipment
            .where(
              (e) =>
                  !e.isRetired &&
                  (e.category == EquipmentCategory.runningShoes ||
                      e.category == EquipmentCategory.spikes),
            )
            .toList() ??
        const <EquipmentItem>[];
    if (activeShoes.isEmpty) return null;
    return activeShoes
        .firstWhere((e) => e.isDefault, orElse: () => activeShoes.first)
        .id;
  }

  Future<void> _loadRecentFoodsAsync() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final foods = await NutritionService(
        prefs,
      ).getRecentFoods(category: NutritionCategory.meal);
      if (!mounted) return;
      setState(() {
        _recentFoods = foods.take(3).toList(growable: false);
      });
    } catch (e) {
      debugPrint('[AppleTodayScreen] Failed to load recent foods: $e');
    }
  }

  Future<void> _quickLogFoodFromToday(Food food) async {
    HapticService.selection();
    final prefs = await SharedPreferences.getInstance();
    final nutrition = NutritionService(prefs);
    final amount = (food.servingSize != null && food.servingSize! > 0)
        ? food.servingSize!
        : 100.0;
    final entry = FoodEntry(
      id: 'quick_${DateTime.now().microsecondsSinceEpoch}',
      food: food,
      amount: amount,
      timestamp: DateTime.now(),
      mealType: MealType.snack,
    );
    await nutrition.saveMealEntry(entry);
    AppRefreshService.instance.bump(domains: const {RefreshDomain.nutrition});
    unawaited(
      XpService(
        _profileService,
        _trainingService,
      ).updateGlobalChallenges(includeNutrition: true),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(days: 1),
        showCloseIcon: true,
        content: Text('Logged {name}'.trWith({'name': food.name}, context)),
        action: SnackBarAction(
          label: 'Undo'.tr(context),
          onPressed: () async {
            await nutrition.removeMealEntry(entry.id);
            AppRefreshService.instance.bump(
              domains: const {RefreshDomain.nutrition},
            );
          },
        ),
      ),
    );
  }

  void _showQuickRunLauncherSheet(BuildContext context) {
    HapticFeedback.lightImpact();
    final activeShoes =
        _profile?.equipment
            .where(
              (e) =>
                  !e.isRetired &&
                  (e.category == EquipmentCategory.runningShoes ||
                      e.category == EquipmentCategory.spikes),
            )
            .toList() ??
        [];
    EquipmentItem? selectedShoe = activeShoes.isNotEmpty
        ? (activeShoes.firstWhere(
            (e) => e.isDefault,
            orElse: () => activeShoes.first,
          ))
        : null;

    var launchedWorkout = false;

    showCyraModalBottomSheet<void>(
      context: context,
      semanticLabel: 'Pre-run setup'.tr(context),
      backgroundColor: Colors.white,
      barrierColor: Colors.black.withValues(alpha: 0.35),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        int selectedMode = 0; // 0: Volný běh, 1: Pacer, 2: Intervaly
        int selectedCadence = 0; // 0: Vypnuto, 1: 175, 2: 180, 3: 185

        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        const LightSurfaceTintedIconBox(
                          icon: Icons.bolt_rounded,
                          accent: AppTheme.trackOrange,
                          surface: AppTheme.shellSurface,
                          tintAlpha: 0.14,
                          size: 40,
                          iconSize: 24,
                          borderRadius: 12,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Semantics(
                                header: true,
                                headingLevel: 2,
                                child: Text(
                                  'Pre-run setup'.tr(ctx),
                                  style: const TextStyle(
                                    color: Color(0xFF1C1C1E),
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -0.3,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Choose footwear, pace, and options'.tr(ctx),
                                style: const TextStyle(
                                  color: Color(0xFF6C6C70),
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                        LightSurfaceAccentPill(
                          label: 'GPS ready'.tr(ctx),
                          accent: const Color(0xFF30D158),
                          surface: AppTheme.shellSurface,
                          tintAlpha: 0.12,
                          icon: Icons.gps_fixed_rounded,
                          iconSize: 12,
                          borderRadius: 20,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          textStyle: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                          ),
                          showBorder: true,
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),

                    // 1. Výběr obuvi Bento Card
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF2F2F7),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: Colors.black.withValues(alpha: 0.06),
                          width: 0.8,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'DEFAULT RUNNING SHOES'.tr(ctx),
                                style: const TextStyle(
                                  color: Color(0xFF6C6C70),
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.5,
                                ),
                              ),
                              if (activeShoes.length > 1)
                                CyraFocusableTap(
                                  semanticLabel: 'Change shoes'.tr(ctx),
                                  excludeSemantics: true,
                                  borderRadius: BorderRadius.circular(8),
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    final curIdx = activeShoes.indexOf(
                                      selectedShoe!,
                                    );
                                    final nextIdx =
                                        (curIdx + 1) % activeShoes.length;
                                    setSheetState(
                                      () => selectedShoe = activeShoes[nextIdx],
                                    );
                                  },
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      minWidth: 44,
                                      minHeight: 44,
                                    ),
                                    child: Center(
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 4,
                                        ),
                                        child: Text(
                                          'Change shoes'.tr(ctx),
                                          style: const TextStyle(
                                            color: Color(0xFF007AFF),
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: Colors.black.withValues(alpha: 0.06),
                                    width: 0.8,
                                  ),
                                ),
                                child: const Icon(
                                  Icons.snowshoeing_rounded,
                                  color: Color(0xFF1C1C1E),
                                  size: 20,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      selectedShoe?.name ??
                                          'Standard training shoes'.tr(ctx),
                                      style: const TextStyle(
                                        color: Color(0xFF1C1C1E),
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      selectedShoe != null
                                          ? (UnitPreferencesService
                                                    .instance
                                                    .isImperial
                                                ? 'Logged {dist} km / max {max} km'
                                                      .trWith({
                                                        'dist': UnitPreferencesService
                                                            .instance
                                                            .distanceInPreferredUnit(
                                                              selectedShoe!
                                                                  .totalDistance,
                                                            )
                                                            .toStringAsFixed(1),
                                                        'max': UnitPreferencesService
                                                            .instance
                                                            .distanceInPreferredUnit(
                                                              (selectedShoe!
                                                                      .maxDistanceKm ??
                                                                  600),
                                                            )
                                                            .toStringAsFixed(0),
                                                      }, ctx)
                                                      .replaceAll('km', 'mi')
                                                : 'Logged {dist} km / max {max} km'
                                                      .trWith({
                                                        'dist': selectedShoe!
                                                            .totalDistance
                                                            .toStringAsFixed(1),
                                                        'max':
                                                            (selectedShoe!
                                                                        .maxDistanceKm ??
                                                                    600)
                                                                .toStringAsFixed(
                                                                  0,
                                                                ),
                                                      }, ctx))
                                          : 'Ready to record'.tr(ctx),
                                      style: const TextStyle(
                                        color: Color(0xFF6C6C70),
                                        fontSize: 12,
                                        fontFeatures: [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    Text(
                      'WORKOUT TYPE'.tr(ctx),
                      style: const TextStyle(
                        color: Color(0xFF6C6C70),
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 8),
                    CyraSelectorGroup.radio(
                      child: Row(
                        children: [
                          _buildModeButton(
                            title: 'Free run'.tr(ctx),
                            glyph: IconlyGlyph.activity,
                            isSelected: selectedMode == 0,
                            onTap: () => setSheetState(() => selectedMode = 0),
                          ),
                          const SizedBox(width: 8),
                          _buildModeButton(
                            title: 'Pacer pace'.tr(ctx),
                            glyph: IconlyGlyph.stopwatch,
                            isSelected: selectedMode == 1,
                            onTap: () => setSheetState(() => selectedMode = 1),
                          ),
                          const SizedBox(width: 8),
                          _buildModeButton(
                            title: 'Intervals'.tr(ctx),
                            glyph: IconlyGlyph.bolt,
                            isSelected: selectedMode == 2,
                            onTap: () => setSheetState(() => selectedMode = 2),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF2F2F7),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: Colors.black.withValues(alpha: 0.06),
                          width: 0.8,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'CADENCE METRONOME (SPM)'.tr(ctx),
                                style: const TextStyle(
                                  color: Color(0xFF6C6C70),
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.5,
                                ),
                              ),
                              Text(
                                selectedCadence == 0
                                    ? 'OFF'.tr(ctx)
                                    : '{spm} SPM'.trWith({
                                        'spm':
                                            '${const [0, 175, 180, 185][selectedCadence]}',
                                      }, ctx),
                                style: TextStyle(
                                  color: selectedCadence == 0
                                      ? const Color(0xFF6C6C70)
                                      : const Color(0xFF007AFF),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          CyraSelectorGroup.radio(
                            child: Row(
                              children: [
                                _buildCadencePill(
                                  'Off'.tr(ctx),
                                  selectedCadence == 0,
                                  () {
                                    setSheetState(() => selectedCadence = 0);
                                    AiPaceAudioCoachService.instance
                                        .stopCadenceMetronome();
                                  },
                                ),
                                const SizedBox(width: 8),
                                _buildCadencePill(
                                  '175',
                                  selectedCadence == 1,
                                  () {
                                    setSheetState(() => selectedCadence = 1);
                                    AiPaceAudioCoachService.instance
                                        .startCadenceMetronome(targetSpm: 175);
                                  },
                                ),
                                const SizedBox(width: 8),
                                _buildCadencePill(
                                  '180',
                                  selectedCadence == 2,
                                  () {
                                    setSheetState(() => selectedCadence = 2);
                                    AiPaceAudioCoachService.instance
                                        .startCadenceMetronome(targetSpm: 180);
                                  },
                                ),
                                const SizedBox(width: 8),
                                _buildCadencePill(
                                  '185',
                                  selectedCadence == 3,
                                  () {
                                    setSheetState(() => selectedCadence = 3);
                                    AiPaceAudioCoachService.instance
                                        .startCadenceMetronome(targetSpm: 185);
                                  },
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    // 4. Hlavní spouštěcí tlačítko [VYBĚHNOUT TEĎ]
                    ConstrainedBox(
                      constraints: const BoxConstraints(
                        minWidth: double.infinity,
                        minHeight: 52,
                      ),
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFFF5E3A),
                          foregroundColor: AppTheme.onSurfaceForBackground(
                            const Color(0xFFFF5E3A),
                          ),
                          iconColor: AppTheme.onSurfaceForBackground(
                            const Color(0xFFFF5E3A),
                          ),
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ).withDualContrastFocus(),
                        onPressed: () {
                          HapticFeedback.heavyImpact();
                          launchedWorkout = true;
                          final spm = selectedCadence == 0
                              ? null
                              : const <int>[0, 175, 180, 185][selectedCadence];
                          Navigator.pop(ctx);
                          if (selectedMode == 1) {
                            if (spm == null) {
                              AiPaceAudioCoachService.instance
                                  .stopCadenceMetronome();
                            }
                            Navigator.push(
                              context,
                              cyraPageRoute(
                                routeName: '/tactical_race_pacing_screen',
                                title: 'Tactical Race Pacing',
                                builder: (_) =>
                                    const TacticalRacePacingScreen(),
                              ),
                            );
                          } else {
                            Navigator.push(
                              context,
                              cyraPageRoute(
                                routeName: '/activity_recording_screen',
                                title: 'Activity Recording',
                                builder: (_) => ActivityRecordingScreen(
                                  initialActivityType: ActivityType.running,
                                  initialEquipmentId: selectedShoe?.id,
                                  openIntervalPickerOnStart: selectedMode == 2,
                                  initialCadenceSpm: spm,
                                ),
                              ),
                            ).then((_) => _loadDashboardData());
                          }
                        },
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.directions_run_rounded, size: 22),
                            const SizedBox(width: 8),
                            Text(
                              'RUN NOW'.tr(ctx),
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.5,
                              ),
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
        );
      },
    ).whenComplete(() {
      if (!launchedWorkout) {
        AiPaceAudioCoachService.instance.stopCadenceMetronome();
      }
    });
  }

  Widget _buildModeButton({
    required String title,
    required IconlyGlyph glyph,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    final tint = isSelected ? const Color(0xFFFF5E3A) : const Color(0xFF1C1C1E);
    return Expanded(
      child: CyraFocusableTap(
        semanticLabel: title,
        selected: isSelected,
        excludeSemantics: true,
        borderRadius: BorderRadius.circular(12),
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 6),
          decoration: BoxDecoration(
            color: isSelected
                ? const Color(0xFFFF5E3A).withValues(alpha: 0.12)
                : const Color(0xFFF2F2F7),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected
                  ? const Color(0xFFFF5E3A).withValues(alpha: 0.55)
                  : Colors.black.withValues(alpha: 0.06),
              width: 0.8,
            ),
          ),
          alignment: Alignment.center,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconlyIcon(
                glyph: glyph,
                style: isSelected ? IconlyStyle.bulk : IconlyStyle.light,
                size: 14,
                color: tint,
              ),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  title,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: tint,
                    fontSize: 12,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCadencePill(String label, bool isSelected, VoidCallback onTap) {
    return Expanded(
      child: CyraFocusableTap(
        semanticLabel: label,
        selected: isSelected,
        excludeSemantics: true,
        borderRadius: BorderRadius.circular(10),
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: isSelected
                ? const Color(0xFF007AFF).withValues(alpha: 0.14)
                : Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isSelected
                  ? const Color(0xFF007AFF).withValues(alpha: 0.55)
                  : Colors.black.withValues(alpha: 0.06),
              width: 0.8,
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              color: isSelected
                  ? const Color(0xFF007AFF)
                  : const Color(0xFF3C3C43),
              fontSize: 12,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ),
    );
  }

  void _showAudioCoachSheet(BuildContext context) {
    HapticFeedback.mediumImpact();
    showCyraModalBottomSheet(
      context: context,
      semanticLabel: 'Audio coach'.tr(context),
      backgroundColor: Colors.white,
      barrierColor: Colors.black.withValues(alpha: 0.35),
      isScrollControlled: true,
      enableVerticalScroll: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        int selectedMetronome = 0;
        bool isSpeaking = false;
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: const Color(
                              0xFF007AFF,
                            ).withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.headphones_rounded,
                            color: Color(0xFF007AFF),
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Semantics(
                                header: true,
                                headingLevel: 2,
                                child: Text(
                                  'Audio Coach & Pacing'.tr(ctx),
                                  style: const TextStyle(
                                    color: Color(0xFF1C1C1E),
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -0.3,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Voice pace cues and cadence metronome'.tr(ctx),
                                style: const TextStyle(
                                  color: Color(0xFF6C6C70),
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF2F2F7),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: Colors.black.withValues(alpha: 0.06),
                          width: 0.8,
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.music_note_rounded,
                            color: Color(0xFF007AFF),
                            size: 20,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Smart Audio Ducking'.tr(ctx),
                                  style: const TextStyle(
                                    color: Color(0xFF1C1C1E),
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Music automatically lowers to 20% during split and pace alerts.'
                                      .tr(ctx),
                                  style: const TextStyle(
                                    color: Color(0xFF6C6C70),
                                    fontSize: 11,
                                    height: 1.3,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          LightSurfaceAccentPill(
                            label: 'Active'.tr(ctx),
                            accent: const Color(0xFF34C759),
                            surface: AppTheme.shellBackground,
                            tintAlpha: 0.14,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            borderRadius: 8,
                            textStyle: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'STEP CADENCE METRONOME (SPM)'.tr(ctx),
                      style: const TextStyle(
                        color: Color(0xFF6C6C70),
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 10),
                    CyraSelectorGroup.radio(
                      child: Row(
                        children: [
                          for (final spm in [0, 170, 175, 180, 185])
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 3,
                                ),
                                child: CyraFocusableTap(
                                  semanticLabel: spm > 0
                                      ? '$spm SPM metronome'
                                      : '${'Off'.tr(ctx)} — metronome',
                                  selected: selectedMetronome == spm,
                                  excludeSemantics: true,
                                  borderRadius: BorderRadius.circular(12),
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    setSheetState(
                                      () => selectedMetronome = spm,
                                    );
                                    if (spm > 0) {
                                      AiPaceAudioCoachService.instance
                                          .startCadenceMetronome(
                                            targetSpm: spm,
                                          );
                                    } else {
                                      AiPaceAudioCoachService.instance
                                          .stopCadenceMetronome();
                                    }
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      color: selectedMetronome == spm
                                          ? const Color(
                                              0xFF007AFF,
                                            ).withValues(alpha: 0.12)
                                          : const Color(0xFFF2F2F7),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: selectedMetronome == spm
                                            ? const Color(0xFF007AFF)
                                            : Colors.black.withValues(
                                                alpha: 0.06,
                                              ),
                                        width: selectedMetronome == spm
                                            ? 1.2
                                            : 0.8,
                                      ),
                                    ),
                                    child: Center(
                                      child: Text(
                                        spm == 0 ? 'Off'.tr(ctx) : '$spm',
                                        style: TextStyle(
                                          color: selectedMetronome == spm
                                              ? const Color(0xFF007AFF)
                                              : const Color(0xFF6C6C70),
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    ConstrainedBox(
                      constraints: const BoxConstraints(
                        minWidth: double.infinity,
                        minHeight: 48,
                      ),
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFF2F2F7),
                          foregroundColor: const Color(0xFF1C1C1E),
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                            side: BorderSide(
                              color: Colors.black.withValues(alpha: 0.08),
                              width: 0.8,
                            ),
                          ),
                        ).withDualContrastFocus(),
                        onPressed: isSpeaking
                            ? null
                            : () async {
                                HapticFeedback.mediumImpact();
                                setSheetState(() => isSpeaking = true);
                                await AiPaceAudioCoachService.instance
                                    .speakWithDucking(
                                      'Sample cue: Pace four fifty-five per kilometer, staying in zone two.'
                                          .tr(ctx),
                                      eventType: AudioCoachEventType.customCue,
                                    );
                                if (ctx.mounted) {
                                  setSheetState(() => isSpeaking = false);
                                }
                              },
                        icon: isSpeaking
                            ? SizedBox(
                                width: 16,
                                height: 16,
                                child: Semantics(
                                  liveRegion: true,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    semanticsLabel: 'Loading'.tr(),
                                    color: const Color(0xFF1C1C1E),
                                  ),
                                ),
                              )
                            : const Icon(Icons.volume_up_rounded, size: 20),
                        label: Text(
                          isSpeaking
                              ? 'Speaking...'.tr(ctx)
                              : 'Test voice cue (TTS)'.tr(ctx),
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  DateTime _getStartOfWeek(DateTime date) {
    final clean = DateTime(date.year, date.month, date.day);
    return clean.subtract(Duration(days: clean.weekday - 1));
  }

  String _formatHeaderDate(BuildContext context, DateTime date) {
    const dayKeys = [
      'MONDAY',
      'TUESDAY',
      'WEDNESDAY',
      'THURSDAY',
      'FRIDAY',
      'SATURDAY',
      'SUNDAY',
    ];
    const monthKeys = [
      'JANUARY',
      'FEBRUARY',
      'MARCH',
      'APRIL',
      'MAY',
      'JUNE',
      'JULY',
      'AUGUST',
      'SEPTEMBER',
      'OCTOBER',
      'NOVEMBER',
      'DECEMBER',
    ];
    final dayName = dayKeys[(date.weekday - 1) % 7].tr(context);
    final monthName = monthKeys[(date.month - 1) % 12].tr(context);
    return '$dayName ${date.day}. $monthName';
  }

  String _buildGreetingPhrase(
    BuildContext context,
    DateTime now,
    String? name,
  ) {
    final base = now.hour < 11
        ? 'Good morning'.tr(context)
        : (now.hour < 18
              ? 'Good afternoon'.tr(context)
              : 'Good evening'.tr(context));
    final trimmed = name?.trim() ?? '';
    if (trimmed.isEmpty) return base;
    final firstName = trimmed.split(RegExp(r'\s+')).first;
    final lower = firstName.toLowerCase();
    if (lower == 'athlete' || lower == 'runner' || lower == 'user') {
      return base;
    }
    return '$base, $firstName';
  }

  Widget _buildInsightsSwitcher({StateSetter? setModalState}) {
    final tabs = <String>[
      'Load'.tr(context),
      'Predictor'.tr(context),
      'Shoes'.tr(context),
      'Smartwatch'.tr(context),
    ];

    final Widget activeCard;
    switch (_selectedInsightTab) {
      case 0:
        activeCard = WhoopStrainRecoveryCard(
          biometrics: _biometricsSnapshot,
          onTap: () {
            final profile = _profile;
            if (profile != null) {
              Navigator.push(
                context,
                cyraPageRoute(
                  routeName: '/recovery_center_screen',
                  title: 'Recovery Center',
                  builder: (_) => RecoveryCenterScreen(profile: profile),
                ),
              );
            } else {
              widget.onOpenProfile?.call();
            }
          },
        );
        break;
      case 1:
        activeCard = GarminRacePredictorCard(
          allSessions: _allSessions,
          profile: _profile,
        );
        break;
      case 2:
        activeCard = TodayShoeWearCard(
          profile: _profile,
          allSessions: _allSessions,
          onOpenEquipment: () => widget.onOpenProfile?.call(),
        );
        break;
      case 3:
      default:
        activeCard = TodayWatchEcosystemCard(todayWorkout: _todayWorkout);
        break;
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: const Color(0xFF131315),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.09),
              width: 0.8,
            ),
          ),
          child: CyraSelectorGroup.tabBar(
            child: Row(
              children: List.generate(tabs.length, (i) {
                final selected = _selectedInsightTab == i;
                return Expanded(
                  child: CyraFocusableTap(
                    semanticLabel: tabs[i],
                    excludeSemantics: true,
                    selected: selected,
                    borderRadius: BorderRadius.circular(11),
                    onTap: () {
                      if (selected) return;
                      HapticFeedback.selectionClick();
                      setState(() => _selectedInsightTab = i);
                      setModalState?.call(() {});
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      curve: Curves.easeOutCubic,
                      constraints: const BoxConstraints(minHeight: 34),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 6,
                      ),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: selected
                            ? const Color(0xFF242428)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Text(
                        tabs[i],
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: selected
                              ? Colors.white
                              : const Color(0xFF8E8E93),
                          fontSize: 12.5,
                          fontWeight: selected
                              ? FontWeight.w700
                              : FontWeight.w600,
                          letterSpacing: -0.1,
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
        const SizedBox(height: 12),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 180),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          child: KeyedSubtree(
            key: ValueKey<int>(_selectedInsightTab),
            child: activeCard,
          ),
        ),
      ],
    );
  }

  void _showQuickToolsSheet(BuildContext context) {
    HapticFeedback.selectionClick();
    final tools = [
      (
        icon: Icons.directions_run_rounded,
        title: 'Run Setup'.tr(context),
        subtitle: 'Shoes, cadence, and interval options'.tr(context),
        onTap: () => _showQuickRunLauncherSheet(context),
      ),
      (
        icon: Icons.speed_rounded,
        title: 'Pacer & split calculator'.tr(context),
        subtitle: 'Convert splits and target race times'.tr(context),
        onTap: () => PaceAndSplitCalculatorModal.show(context),
      ),
      (
        icon: Icons.headphones_outlined,
        title: 'Audio coach'.tr(context),
        subtitle: 'Voice pace and heart-rate zone alerts'.tr(context),
        onTap: () => _showAudioCoachSheet(context),
      ),
      (
        icon: Icons.route_outlined,
        title: 'Route planner'.tr(context),
        subtitle: 'Maps and loops for today\'s run'.tr(context),
        onTap: () {
          Navigator.push(
            context,
            cyraPageRoute(
              routeName: '/mapy_route_planner_screen',
              title: 'Mapy Route Planner',
              builder: (_) => MapyRoutePlannerScreen(profile: _profile),
            ),
          );
        },
      ),
    ];

    showCyraModalBottomSheet<void>(
      context: context,
      semanticLabel: 'Running tools'.tr(context),
      isScrollControlled: true,
      backgroundColor: AppTheme.shellSurface,
      barrierColor: Colors.black.withValues(alpha: 0.35),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Semantics(
                  header: true,
                  headingLevel: 3,
                  child: Text(
                    'RUNNING TOOLS'.tr(sheetCtx),
                    style: const TextStyle(
                      color: AppTheme.blueAccent,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.4,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                const Divider(color: AppTheme.hairline, height: 1),
                for (final tool in tools) ...[
                  CyraFocusableTap(
                    useMaterialInk: true,
                    expand: true,
                    borderRadius: BorderRadius.circular(10),
                    onTap: () {
                      Navigator.of(sheetCtx).pop();
                      tool.onTap();
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      child: Row(
                        children: [
                          Icon(tool.icon, color: AppTheme.blueAccent, size: 20),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  tool.title,
                                  style: const TextStyle(
                                    color: AppTheme.shellText,
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  tool.subtitle,
                                  style: const TextStyle(
                                    color: AppTheme.shellMuted,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(
                            Icons.chevron_right_rounded,
                            color: AppTheme.shellMuted,
                            size: 20,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const Divider(color: AppTheme.hairline, height: 1),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  void _showMoreInsightsSheet(BuildContext context) {
    HapticFeedback.selectionClick();
    showCyraModalBottomSheet<void>(
      context: context,
      semanticLabel: 'More metrics & activity'.tr(context),
      isScrollControlled: true,
      backgroundColor: AppTheme.shellBackground,
      barrierColor: Colors.black.withValues(alpha: 0.35),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (sheetCtx, setModalState) {
            return FractionallySizedBox(
              heightFactor: 0.86,
              child: SafeArea(
                top: false,
                child: Column(
                  children: [
                    const SizedBox(height: 10),
                    Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 14, 12, 10),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Semantics(
                            header: true,
                            headingLevel: 2,
                            child: Text(
                              'More metrics & activity'.tr(sheetCtx),
                              style: const TextStyle(
                                color: AppTheme.shellText,
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.3,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Close'.tr(sheetCtx),
                            onPressed: () => Navigator.of(sheetCtx).pop(),
                            icon: const Icon(
                              Icons.close_rounded,
                              color: AppTheme.shellMuted,
                              size: 20,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Divider(color: AppTheme.hairline, height: 1),
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
                        children: [
                          _buildInsightsSwitcher(setModalState: setModalState),
                          const SizedBox(height: 16),
                          _RecentActivityCard(
                            latestSession: _allSessions.isNotEmpty
                                ? _allSessions.first
                                : null,
                            onTap: widget.onOpenTraining,
                            onStartWorkout: widget.onStartWorkout,
                            onRefresh: _loadDashboardData,
                          ),
                          if (widget.onOpenCommandDeck != null) ...[
                            const SizedBox(height: 14),
                            CyraFocusableTap(
                              borderRadius: BorderRadius.circular(18),
                              onTap: widget.onOpenCommandDeck,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 14,
                                ),
                                decoration: BoxDecoration(
                                  color: AppTheme.shellSurface,
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(
                                    color: AppTheme.shellBorder,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.science_rounded,
                                      color: AppTheme.blueAccent,
                                      size: 18,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Pro Lab & Tools'.tr(sheetCtx),
                                            style: const TextStyle(
                                              color: AppTheme.shellText,
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          Text(
                                            'Deep performance labs, biofeedback & command deck'
                                                .tr(sheetCtx),
                                            style: const TextStyle(
                                              color: AppTheme.shellMuted,
                                              fontSize: 11.5,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const Icon(
                                      Icons.chevron_right_rounded,
                                      color: AppTheme.shellMuted,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final headerDateStr = _formatHeaderDate(context, now);

    return CyraRefreshScope(
      onRefresh: _loadDashboardData,
      child: Scaffold(
        backgroundColor: AppTheme.shellBackground,
        body: SafeArea(
          bottom: false,
          child: RefreshIndicator(
            color: const Color(0xFFFF4D00),
            backgroundColor: AppTheme.shellSurface,
            onRefresh: _loadDashboardData,
            child: CustomScrollView(
              controller: widget.scrollController,
              physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics(),
              ),
              slivers: [
                // Editorial Apple + VitalSync Header
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 14),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                headerDateStr,
                                style: const TextStyle(
                                  color: Color(0xFF8E8E93),
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: 0.5,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.baseline,
                                textBaseline: TextBaseline.alphabetic,
                                children: [
                                  Flexible(
                                    child: Semantics(
                                      header: true,
                                      headingLevel: 1,
                                      child: Text(
                                        'Today'.tr(context),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: AppTheme.shellText,
                                          fontSize: 32,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: -0.6,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Flexible(
                                    child: Text(
                                      _buildGreetingPhrase(
                                        context,
                                        now,
                                        _profile?.name,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 15.5,
                                        fontWeight: FontWeight.w500,
                                        color: AppTheme.shellMuted,
                                        letterSpacing: -0.2,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CyraRefreshButton(
                              onRefresh: _loadDashboardData,
                              visualSize: 38,
                            ),
                            const SizedBox(width: 4),
                            CircularUtilityButton(
                              semanticLabel: 'Cyra Arena',
                              icon: const IconlyIcon(
                                glyph: IconlyGlyph.trophy,
                                style: IconlyStyle.light,
                                color: AppTheme.shellText,
                                size: 19,
                              ),
                              onTap: () {
                                Navigator.push(
                                  context,
                                  cyraPageRoute(
                                    routeName: '/cyra_arena_screen',
                                    title: 'Cyra Arena',
                                    builder: (_) =>
                                        CyraArenaScreen(profile: _profile),
                                  ),
                                ).then((_) => _loadDashboardData());
                              },
                            ),
                            const SizedBox(width: 4),
                            CircularUtilityButton(
                              semanticLabel: 'Profile'.tr(context),
                              icon: const IconlyIcon(
                                glyph: IconlyGlyph.user,
                                style: IconlyStyle.light,
                                color: AppTheme.shellText,
                                size: 19,
                              ),
                              onTap: () => widget.onOpenProfile?.call(),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),

                // Content Feed
                if (_isLoading && _profile == null)
                  const SliverPadding(
                    padding: EdgeInsets.fromLTRB(20, 4, 20, 124),
                    sliver: SliverToBoxAdapter(child: _TodayBentoSkeleton()),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 124),
                    sliver: SliverToBoxAdapter(
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final isDesktopBento = constraints.maxWidth >= 960;
                          final leftColumnChildren = <Widget>[
                            _TodayPrimaryActionBar(
                              onStartRun: () {
                                HapticFeedback.lightImpact();
                                Navigator.push(
                                  context,
                                  cyraPageRoute(
                                    routeName: '/activity_recording_screen',
                                    title: 'Activity Recording',
                                    builder: (_) => ActivityRecordingScreen(
                                      autoStart: true,
                                      initialActivityType: ActivityType.running,
                                      initialEquipmentId: _defaultShoeId(),
                                    ),
                                  ),
                                ).then((_) => _loadDashboardData());
                              },
                              onOpenTools: () => _showQuickToolsSheet(context),
                            ),
                            const SizedBox(height: 16),
                            CyraPulseDashboardCard(
                              initialSnapshot: _biometricsSnapshot,
                              skipInitialFetch: true,
                            ),
                            const SizedBox(height: 14),
                            _TodayQuickFuelCard(
                              recentFoods: _recentFoods,
                              onQuickLog: _quickLogFoodFromToday,
                              onScanBarcode: () async {
                                final result = await Navigator.push<Object?>(
                                  context,
                                  cyraPageRoute(
                                    routeName: '/barcode_scanner_screen',
                                    title: 'Barcode Scanner',
                                    builder: (_) => const BarcodeScannerScreen(
                                      category: NutritionCategory.meal,
                                      enableInlineLog: true,
                                    ),
                                  ),
                                );
                                if (result == true && mounted) {
                                  unawaited(_loadRecentFoodsAsync());
                                }
                              },
                              onOpenMore: () async {
                                await Navigator.push(
                                  context,
                                  cyraPageRoute(
                                    routeName: '/add_food_screen',
                                    title: 'Add Food',
                                    builder: (_) => AddFoodScreen(
                                      selectedDate: DateTime.now(),
                                      category: NutritionCategory.meal,
                                      initialTabIndex: 1,
                                    ),
                                  ),
                                );
                                if (mounted) {
                                  unawaited(_loadRecentFoodsAsync());
                                }
                              },
                            ),
                            const SizedBox(height: 14),
                            if (_closedLoopDirective != null &&
                                _closedLoopDirective!.action != 'proceed') ...[
                              _buildClosedLoopCoachCard(_closedLoopDirective!),
                              const SizedBox(height: 14),
                            ],
                            _HeroWorkoutCard(
                              workout: _todayWorkout,
                              biometrics: _biometricsSnapshot,
                              onSwitchToRecoveryJog: _switchToRecoveryJog,
                              onActivateShield: _activateRestDayShield,
                              onStart: _todayWorkout != null
                                  ? () => _startPlannedWorkout(_todayWorkout!)
                                  : widget.onStartWorkout,
                              onOpenPlan: () {
                                Navigator.push(
                                  context,
                                  cyraPageRoute(
                                    routeName: '/training_plan_screen',
                                    title: 'Training Plan',
                                    builder: (_) => const TrainingPlanScreen(),
                                  ),
                                ).then((_) => _loadDashboardData());
                              },
                            ),
                          ];
                          final rightColumnChildren = <Widget>[
                            _buildDirectLoadControlCard(context),
                            const SizedBox(height: 14),
                            _WeeklyVolumeCard(
                              weekSessions: _weekSessions,
                              targetKm: _weeklyGoalKm ?? 40.0,
                              onTap: widget.onOpenTraining,
                              onStartWorkout: widget.onStartWorkout,
                              onTargetKmChanged: (km) =>
                                  setState(() => _weeklyGoalKm = km),
                              onTargetKmChangeEnd: (km) {
                                HapticService.selection();
                                unawaited(
                                  const VolumeGoalService().saveWeeklyGoal(km),
                                );
                              },
                            ),
                            const SizedBox(height: 14),
                            UnifiedMuscleReadinessCard(
                              fatigue: _muscleFatigue,
                              fueling: _fuelingAdjustment,
                              onTap: () {
                                Navigator.push(
                                  context,
                                  cyraPageRoute(
                                    routeName: '/gym_anatomy_atlas_screen',
                                    title: 'Gym Anatomy Atlas',
                                    builder: (_) =>
                                        const GymAnatomyAtlasScreen(),
                                  ),
                                ).then((_) => _loadDashboardData());
                              },
                            ),
                            const SizedBox(height: 18),
                            CyraFocusableTap(
                              semanticLabel: cyraJoinSemanticParts([
                                'More metrics & recent activity'.tr(context),
                                'Load • Predictor • Shoes • Smartwatch'.tr(
                                  context,
                                ),
                              ]),
                              excludeSemantics: true,
                              borderRadius: BorderRadius.circular(18),
                              onTap: () => _showMoreInsightsSheet(context),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 14,
                                ),
                                decoration: BoxDecoration(
                                  color: AppTheme.shellSurface,
                                  borderRadius: BorderRadius.circular(18),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(
                                        alpha: 0.04,
                                      ),
                                      blurRadius: 10,
                                      offset: const Offset(0, 3),
                                    ),
                                  ],
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'More metrics & recent activity'.tr(
                                              context,
                                            ),
                                            style: const TextStyle(
                                              color: AppTheme.shellText,
                                              fontSize: 14,
                                              fontWeight: FontWeight.w700,
                                              letterSpacing: -0.2,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            'Load • Predictor • Shoes • Smartwatch'
                                                .tr(context),
                                            style: const TextStyle(
                                              color: AppTheme.shellMuted,
                                              fontSize: 12,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const Icon(
                                      Icons.chevron_right_rounded,
                                      color: AppTheme.shellMuted,
                                      size: 20,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ];

                          if (isDesktopBento) {
                            return Center(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 1280,
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      flex: 6,
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: leftColumnChildren,
                                      ),
                                    ),
                                    const SizedBox(width: 16),
                                    Expanded(
                                      flex: 6,
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: rightColumnChildren,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }

                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              ...leftColumnChildren,
                              const SizedBox(height: 14),
                              ...rightColumnChildren,
                            ],
                          );
                        },
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDirectLoadControlCard(BuildContext context) {
    final targetKm = (_todayTargetKm ?? _todayWorkout?.plannedDistance ?? 8.0)
        .clamp(3.0, 25.0);
    final modes = <({int id, String label, Color accent})>[
      (
        id: 0,
        label: 'Full effort'.tr(context),
        accent: const Color(0xFF0056CC),
      ),
      (
        id: 1,
        label: 'Maintenance'.tr(context),
        accent: const Color(0xFF15803D),
      ),
      (id: 2, label: 'Recovery'.tr(context), accent: const Color(0xFFC2410C)),
    ];
    final activeAccent = modes[_todayIntensityMode.clamp(0, 2)].accent;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.shellSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.shellBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Today\'s load & intensity'.tr(context),
                  style: const TextStyle(
                    color: AppTheme.shellText,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                  ),
                ),
              ),
              ValueListenableBuilder<double?>(
                valueListenable: _todayTargetKmDraftNotifier,
                builder: (context, draftKm, _) {
                  final displayKm = (draftKm ?? targetKm).clamp(3.0, 25.0);
                  return Text(
                    UnitPreferencesService.instance.formatDistance(
                      displayKm,
                      decimals: 1,
                    ),
                    style: TextStyle(
                      color: activeAccent,
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  );
                },
              ),
            ],
          ),
          const SizedBox(height: 10),
          CyraSelectorGroup.radio(
            child: Row(
              children: [
                for (final m in modes) ...[
                  if (m.id > 0) const SizedBox(width: 8),
                  Expanded(
                    child: CyraFocusableTap(
                      semanticLabel: m.label,
                      selected: _todayIntensityMode == m.id,
                      excludeSemantics: true,
                      borderRadius: BorderRadius.circular(10),
                      onTap: () {
                        HapticService.selection();
                        unawaited(
                          _updateTodayIntensityAndDistance(
                            mode: m.id,
                            persist: true,
                          ),
                        );
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 140),
                        padding: const EdgeInsets.symmetric(
                          vertical: 8,
                          horizontal: 6,
                        ),
                        decoration: BoxDecoration(
                          color: _todayIntensityMode == m.id
                              ? m.accent.withValues(alpha: 0.12)
                              : AppTheme.shellBackground,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: _todayIntensityMode == m.id
                                ? m.accent.withValues(alpha: 0.55)
                                : AppTheme.shellBorder,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          m.label,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: _todayIntensityMode == m.id
                                ? m.accent
                                : AppTheme.shellText,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 8),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 4,
              activeTrackColor: activeAccent,
              inactiveTrackColor: AppTheme.shellSurfaceAlt,
              thumbColor: activeAccent,
              overlayColor: activeAccent.withValues(alpha: 0.14),
            ),
            child: ValueListenableBuilder<double?>(
              valueListenable: _todayTargetKmDraftNotifier,
              builder: (context, draftKm, _) {
                final displayKm = (draftKm ?? targetKm).clamp(3.0, 25.0);
                return Semantics(
                  label: 'Today\'s target workout distance'.tr(context),
                  value: UnitPreferencesService.instance.formatDistance(
                    displayKm,
                    decimals: 1,
                  ),
                  child: Slider(
                    semanticFormatterCallback: (double v) =>
                        v == v.roundToDouble()
                        ? '${v.round()}'
                        : v.toStringAsFixed(1),
                    value: displayKm,
                    min: 3.0,
                    max: 25.0,
                    divisions: 44,
                    onChanged: (v) {
                      _todayTargetKmDraftNotifier.value = v;
                    },
                    onChangeEnd: (v) {
                      _todayTargetKmDraftNotifier.value = null;
                      HapticService.selection();
                      unawaited(
                        _updateTodayIntensityAndDistance(
                          distanceKm: v,
                          persist: true,
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildClosedLoopCoachCard(ClosedLoopDailyDirective directive) {
    final isWarning =
        directive.action == 'swap_recovery' ||
        directive.action == 'modify_easy';
    final accent = isWarning
        ? const Color(0xFFFF9F0A)
        : const Color(0xFF30D158);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isWarning ? Icons.auto_fix_high_rounded : Icons.bolt_rounded,
                color: accent,
                size: 18,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  directive.titleCzech,
                  style: const TextStyle(
                    color: Color(0xFF1C1C1E),
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (isWarning)
                TextButton(
                  onPressed: _switchToRecoveryJog,
                  child: Text(
                    'Adjust today'.tr(context),
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            directive.reasonCzech,
            style: const TextStyle(
              color: Color(0xFF3C3C43),
              fontSize: 12.5,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Fuel: {hint}'.trWith({
              'hint': directive.nutritionSyncHint,
            }, context),
            style: TextStyle(
              color: accent,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// Hero Workout Card — World-class Apple-style athletic card.
/// Automatically renders the real planned workout or a graceful "nedostatek dat" state.
class _HeroWorkoutCard extends StatelessWidget {
  final PlannedWorkout? workout;
  final WhoopBiometricsSnapshot? biometrics;
  final VoidCallback? onSwitchToRecoveryJog;
  final VoidCallback? onActivateShield;
  final VoidCallback? onStart;
  final VoidCallback? onOpenPlan;

  const _HeroWorkoutCard({
    this.workout,
    this.biometrics,
    this.onSwitchToRecoveryJog,
    this.onActivateShield,
    this.onStart,
    this.onOpenPlan,
  });

  @override
  Widget build(BuildContext context) {
    final w = workout;
    if (w != null) {
      return _buildActiveWorkoutCard(context, w);
    }
    return _buildNoWorkoutState(context);
  }

  Widget _buildActiveWorkoutCard(BuildContext context, PlannedWorkout w) {
    final units = UnitPreferencesService.instance;
    final paceStr = w.targetPaceSeconds != null
        ? units.formatPaceSecondsPerKm(w.targetPaceSeconds!)
        : '-- ${units.paceUnit}';
    final durationStr = w.plannedDuration != null
        ? '~${w.plannedDuration!.inMinutes} min'
        : '--';

    return TopLitSurface(
      borderRadius: 22,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Builder(
                builder: (_) {
                  final badgeFg = AppTheme.resolveLightForeground(
                    AppTheme.trackOrange,
                    AppTheme.shellSurface,
                    tintAlpha: 0.14,
                    minRatio: 4.5,
                  );
                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3.5,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.trackOrange.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconlyIcon(
                          glyph: IconlyGlyph.shoe,
                          style: IconlyStyle.bulk,
                          color: badgeFg,
                          size: 14,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          w.type.displayName.toUpperCase(),
                          style: TextStyle(
                            color: badgeFg,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.6,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
              Text(
                'On today\'s schedule'.tr(context),
                style: const TextStyle(
                  color: AppTheme.shellMuted,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            w.title,
            style: const TextStyle(
              color: Color(0xFF1C1C1E),
              fontSize: 24,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.5,
            ),
          ),
          if (w.description != null && w.description!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              w.description!,
              style: const TextStyle(
                color: Color(0xFF6C6C70),
                fontSize: 13.5,
                height: 1.3,
              ),
            ),
          ],
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
            decoration: BoxDecoration(
              color: const Color(0xFFF2F2F7),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: Colors.black.withValues(alpha: 0.06),
                width: 0.6,
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'DISTANCE'.tr(context),
                        style: const TextStyle(
                          color: Color(0xFF6C6C70),
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(height: 3),
                      w.plannedDistance != null
                          ? DimmedFractionMetric.fromNumber(
                              units.distanceInPreferredUnit(w.plannedDistance!),
                              fractionDigits: 1,
                              unit: ' ${units.distanceUnit}',
                              fontSize: 20,
                              dimmedScale: 0.72,
                            )
                          : DimmedFractionMetric(
                              integerPart: '--',
                              fractionOrUnitPart: ' ${units.distanceUnit}',
                              fontSize: 20,
                              dimmedScale: 0.72,
                            ),
                    ],
                  ),
                ),
                Container(
                  width: 0.8,
                  height: 32,
                  color: Colors.black.withValues(alpha: 0.08),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(left: 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'TARGET PACE'.tr(context),
                          style: const TextStyle(
                            color: Color(0xFF6C6C70),
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.5,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          paceStr,
                          style: const TextStyle(
                            color: Color(0xFF1C1C1E),
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Container(
                  width: 0.8,
                  height: 32,
                  color: Colors.black.withValues(alpha: 0.08),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(left: 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'EST. TIME'.tr(context),
                          style: const TextStyle(
                            color: Color(0xFF6C6C70),
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.5,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          durationStr,
                          style: const TextStyle(
                            color: Color(0xFF1C1C1E),
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Adaptive Smart Coach Recommendation (Triggered on suppressed recovery or sickness warning)
          if (biometrics != null &&
              (biometrics!.recoveryZone == WhoopRecoveryZone.red ||
                  biometrics!.isSicknessWarning)) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFF453A).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: const Color(0xFFFF453A).withValues(alpha: 0.35),
                  width: 0.8,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.health_and_safety_rounded,
                        color: Color(0xFFFF453A),
                        size: 16,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          biometrics!.isSicknessWarning
                              ? 'ALERT: ELEVATED NIGHTTIME RESPIRATION'.tr(
                                  context,
                                )
                              : 'COACH ADAPTATION: LOW RECOVERY ({score}%)'
                                    .trWith({
                                      'score': '${biometrics!.recoveryScore}',
                                    }, context),
                          style: const TextStyle(
                            color: Color(0xFFFF453A),
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.6,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    biometrics!.isSicknessWarning
                        ? 'Overnight respiratory rate suggests possible illness. Hard training is not recommended.'
                              .tr(context)
                        : 'Your autonomic nervous system shows high fatigue. We recommend an easy recovery jog or activating your Rest Shield today.'
                              .tr(context),
                    style: const TextStyle(
                      color: Color(0xFF3C3C43),
                      fontSize: 11.5,
                      height: 1.3,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      if (onSwitchToRecoveryJog != null)
                        Expanded(
                          child: CyraFocusableTap(
                            useMaterialInk: true,
                            expand: true,
                            onTap: onSwitchToRecoveryJog,
                            borderRadius: BorderRadius.circular(9),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF2F2F7),
                                borderRadius: BorderRadius.circular(9),
                                border: Border.all(
                                  color: Colors.black.withValues(alpha: 0.08),
                                  width: 0.6,
                                ),
                              ),
                              child: Center(
                                child: Text(
                                  'Switch to Z1 jog'.tr(context),
                                  style: const TextStyle(
                                    color: Color(0xFF1C1C1E),
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      if (onSwitchToRecoveryJog != null &&
                          onActivateShield != null)
                        const SizedBox(width: 8),
                      if (onActivateShield != null)
                        Expanded(
                          child: CyraFocusableTap(
                            useMaterialInk: true,
                            expand: true,
                            onTap: onActivateShield,
                            borderRadius: BorderRadius.circular(9),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              decoration: BoxDecoration(
                                color: const Color(
                                  0xFFFFB703,
                                ).withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(9),
                                border: Border.all(
                                  color: const Color(
                                    0xFFFFB703,
                                  ).withValues(alpha: 0.35),
                                  width: 0.6,
                                ),
                              ),
                              child: Center(
                                child: Text(
                                  'Activate rest shield'.tr(context),
                                  style: const TextStyle(
                                    color: Color(0xFFFFB703),
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 18),
          _TouchScale(
            onTap: onStart,
            child: Container(
              width: double.infinity,
              constraints: const BoxConstraints(minHeight: 48),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: AppTheme.trackOrange,
                borderRadius: BorderRadius.circular(13),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.play_arrow_rounded,
                    color: AppTheme.onSurfaceForBackground(
                      AppTheme.trackOrange,
                    ),
                    size: 22,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      'Start workout'.tr(context),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppTheme.onSurfaceForBackground(
                          AppTheme.trackOrange,
                        ),
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNoWorkoutState(BuildContext context) {
    return TopLitSurface(
      borderRadius: 22,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 6,
              children: [
                LightSurfaceAccentPill(
                  label: 'RECOVERY SHIELD'.tr(context),
                  accent: const Color(0xFF30D158),
                  surface: AppTheme.shellSurface,
                  tintAlpha: 0.14,
                  icon: Icons.shield_rounded,
                  iconSize: 13,
                  borderRadius: 8,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4.5,
                  ),
                  textStyle: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                  ),
                  showBorder: true,
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3.5,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF2F2F7),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: Colors.black.withValues(alpha: 0.06),
                      width: 0.6,
                    ),
                  ),
                  child: Text(
                    'SUPERCOMPENSATION'.tr(context),
                    style: const TextStyle(
                      color: Color(0xFF6C6C70),
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Your body is supercompensating fatigue and building mitochondria today.'
                .tr(context),
            style: const TextStyle(
              color: Color(0xFF1C1C1E),
              fontSize: 22,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.4,
              height: 1.25,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Recovery Shield active. Muscle fibers and cellular enzymes are adapting recent training load into higher fitness today. Take full rest or opt for an easy shakeout jog by feel.'
                .tr(context),
            style: const TextStyle(
              color: Color(0xFF6C6C70),
              fontSize: 13,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 16),
          _buildActionHint(
            number: '1',
            title: 'Recovery & Sleep'.tr(context),
            subtitle:
                'Quality protein, hydration, and deep sleep for anabolic restoration.'
                    .tr(context),
          ),
          const SizedBox(height: 8),
          _buildActionHint(
            number: '2',
            title: 'Easy recovery shakeout'.tr(context),
            subtitle:
                'Zone 1 (below 65% HRmax) to flush metabolites and stimulate blood flow.'
                    .tr(context),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: _TouchScale(
                  onTap: onStart,
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 48),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.accessibleGreen,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: AppTheme.accessibleGreen.withValues(
                            alpha: 0.22,
                          ),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.directions_run_rounded,
                          color: Colors.white,
                          size: 20,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'Start free run'.tr(context),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.2,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _TouchScale(
                  onTap: onOpenPlan,
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 48),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF2F2F7),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: Colors.black.withValues(alpha: 0.08),
                        width: 0.8,
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.calendar_month_rounded,
                          color: Color(0xFF1C1C1E),
                          size: 18,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'Training Plan'.tr(context),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Color(0xFF1C1C1E),
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              letterSpacing: -0.2,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildActionHint({
    required String number,
    required String title,
    required String subtitle,
  }) {
    return Row(
      children: [
        Container(
          width: 20,
          height: 20,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0xFF64D2FF).withValues(alpha: 0.14),
          ),
          child: Center(
            child: Text(
              number,
              style: const TextStyle(
                color: Color(0xFF64D2FF),
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '$title: ',
                  style: const TextStyle(
                    color: Color(0xFF1C1C1E),
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                TextSpan(
                  text: subtitle,
                  style: const TextStyle(
                    color: Color(0xFF6C6C70),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Weekly Target Volume Card — Clean Minimalist 7-Day Interactive Histogram with Day Preview.
class _WeeklyVolumeCard extends StatefulWidget {
  final List<TrainingSession> weekSessions;
  final double targetKm;
  final VoidCallback? onTap;
  final VoidCallback? onStartWorkout;
  final ValueChanged<double>? onTargetKmChanged;
  final ValueChanged<double>? onTargetKmChangeEnd;

  const _WeeklyVolumeCard({
    required this.weekSessions,
    required this.targetKm,
    this.onTap,
    this.onStartWorkout,
    this.onTargetKmChanged,
    this.onTargetKmChangeEnd,
  });

  @override
  State<_WeeklyVolumeCard> createState() => _WeeklyVolumeCardState();
}

class _WeeklyVolumeCardState extends State<_WeeklyVolumeCard> {
  late int _selectedDayIndex;
  double? _draftTargetKm;

  @override
  void didUpdateWidget(covariant _WeeklyVolumeCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.targetKm != widget.targetKm) {
      _draftTargetKm = null;
    }
  }

  @override
  void initState() {
    super.initState();
    _selectedDayIndex = (DateTime.now().weekday - 1) % 7;
  }

  @override
  Widget build(BuildContext context) {
    final days = [
      'Mon'.tr(context),
      'Tue'.tr(context),
      'Wed'.tr(context),
      'Thu'.tr(context),
      'Fri'.tr(context),
      'Sat'.tr(context),
      'Sun'.tr(context),
    ];
    final fullDayNames = [
      'Monday'.tr(context),
      'Tuesday'.tr(context),
      'Wednesday'.tr(context),
      'Thursday'.tr(context),
      'Friday'.tr(context),
      'Saturday'.tr(context),
      'Sunday'.tr(context),
    ];
    final now = DateTime.now();
    final currentDayIndex = (now.weekday - 1) % 7;

    // Calculate real km per day (0 = Monday, 6 = Sunday)
    final values = List<double>.filled(7, 0.0);
    for (final s in widget.weekSessions) {
      final dayIndex = (s.dateTime.weekday - 1) % 7;
      values[dayIndex] += s.distance;
    }

    final totalKm = values.reduce((a, b) => a + b);
    final hasAnyData = totalKm > 0;

    // Sessions for selected day
    final selectedDaySessions = widget.weekSessions
        .where((s) => ((s.dateTime.weekday - 1) % 7) == _selectedDayIndex)
        .toList();
    final selectedDayKm = values[_selectedDayIndex];
    final isSelectedDayToday = _selectedDayIndex == currentDayIndex;

    return TopLitSurface(
      borderRadius: 22,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _TouchScale(
            onTap: widget.onTap,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          'WEEKLY VOLUME'.tr(context),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFF8E8E93),
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.6,
                          ),
                        ),
                      ),
                      if (!hasAnyData) ...[
                        const SizedBox(width: 8),
                        Flexible(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF2F2F7),
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Text(
                              '0 RUNS'.tr(context),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Color(0xFF6C6C70),
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DimmedFractionMetric.fromNumber(
                      UnitPreferencesService.instance.distanceInPreferredUnit(
                        totalKm,
                      ),
                      fractionDigits: 1,
                      unit:
                          ' / ${UnitPreferencesService.instance.distanceInPreferredUnit(widget.targetKm).toStringAsFixed(0)} ${UnitPreferencesService.instance.distanceUnit}',
                      fontSize: 17,
                      dimmedScale: 0.72,
                    ),
                    const SizedBox(width: 6),
                    const IconlyIcon(
                      glyph: IconlyGlyph.arrowUpRight,
                      style: IconlyStyle.light,
                      color: Color(0xFF8E8E93),
                      size: 15,
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // CYRA PULSE Dial + ZIXO-inspired 7-Day Micro-Slat Bar Chart
          Row(
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 16),
                child: WeeklyMileageWhoopRing(
                  currentKm: totalKm,
                  targetKm: widget.targetKm,
                  size: 88.0,
                  label: 'WEEK'.tr(context),
                ),
              ),
              Expanded(
                child: MicroSlatBarChart(
                  values: values,
                  maxValue: 15.0,
                  labels: days,
                  selectedIndex: _selectedDayIndex,
                  highlightIndex: currentDayIndex,
                  onSelectIndex: (i) => setState(() => _selectedDayIndex = i),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Interactive Selected Day Bento Breakdown
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xFFF2F2F7),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: Colors.black.withValues(alpha: 0.06),
                width: 0.8,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Icon(
                            selectedDayKm > 0
                                ? Icons.directions_run_rounded
                                : Icons.spa_rounded,
                            size: 15,
                            color: selectedDayKm > 0
                                ? AppTheme.accessibleGreen
                                : AppTheme.shellMuted,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              '${fullDayNames[_selectedDayIndex]}${isSelectedDayToday ? ' (${'Today'.tr(context)})' : ''}'
                                  .toUpperCase(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Color(0xFF6C6C70),
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      UnitPreferencesService.instance.formatDistance(
                        selectedDayKm,
                        decimals: 1,
                      ),
                      style: TextStyle(
                        color: selectedDayKm > 0
                            ? const Color(0xFF1C1C1E)
                            : const Color(0xFF6C6C70),
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                if (selectedDaySessions.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  ...selectedDaySessions.map((s) {
                    return Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Row(
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: const BoxDecoration(
                              color: AppTheme.accessibleGreen,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              s.trainingTag ??
                                  s.activityTypeLabel ??
                                  s.activityType.displayName,
                              style: const TextStyle(
                                color: Color(0xFF1C1C1E),
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Text(
                            '${UnitPreferencesService.instance.formatDistance(s.distance, decimals: 1)} • ${_formatPace(s)}',
                            style: const TextStyle(
                              color: Color(0xFF6C6C70),
                              fontSize: 11.5,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ] else ...[
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          isSelectedDayToday
                              ? 'No run logged today yet. Recovery in progress.'
                                    .tr(context)
                              : 'No workout recorded on this day.'.tr(context),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFF6C6C70),
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      if (isSelectedDayToday &&
                          widget.onStartWorkout != null) ...[
                        const SizedBox(width: 10),
                        CyraFocusableTap(
                          semanticLabel: 'Go run'.tr(context),
                          excludeSemantics: true,
                          borderRadius: BorderRadius.circular(8),
                          onTap: widget.onStartWorkout,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(
                              minWidth: 44,
                              minHeight: 44,
                            ),
                            child: Center(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                child: Text(
                                  'Go run'.tr(context),
                                  style: const TextStyle(
                                    color: Color(0xFFC2410C),
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ],
            ),
          ),
          if (widget.onTargetKmChanged != null) ...[
            const SizedBox(height: 12),
            Builder(
              builder: (context) {
                final clampedTarget = (_draftTargetKm ?? widget.targetKm).clamp(
                  10.0,
                  140.0,
                );
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Weekly goal'.tr(context),
                          style: const TextStyle(
                            color: Color(0xFF6C6C70),
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          UnitPreferencesService.instance.formatDistance(
                            clampedTarget,
                            decimals: 0,
                          ),
                          style: const TextStyle(
                            color: Color(0xFF1C1C1E),
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        IconButton(
                          tooltip: 'Decrease'.tr(context),
                          constraints: const BoxConstraints(
                            minWidth: 40,
                            minHeight: 40,
                          ),
                          padding: EdgeInsets.zero,
                          icon: const Icon(
                            Icons.remove_circle_outline_rounded,
                            color: Color(0xFF3A3A3C),
                            size: 22,
                          ),
                          onPressed: clampedTarget <= 10.0
                              ? null
                              : () {
                                  final next = (clampedTarget - 5.0).clamp(
                                    10.0,
                                    140.0,
                                  );
                                  setState(() => _draftTargetKm = next);
                                  widget.onTargetKmChanged?.call(next);
                                  widget.onTargetKmChangeEnd?.call(next);
                                },
                        ),
                        Expanded(
                          child: Semantics(
                            label: 'Weekly distance goal'.tr(context),
                            value: UnitPreferencesService.instance
                                .formatDistance(clampedTarget, decimals: 0),
                            child: Slider.adaptive(
                              semanticFormatterCallback: (double v) =>
                                  v == v.roundToDouble()
                                  ? '${v.round()}'
                                  : v.toStringAsFixed(1),
                              value: clampedTarget,
                              min: 10.0,
                              max: 140.0,
                              divisions: 26,
                              activeColor: const Color(0xFFFF5E3A),
                              onChanged: (v) {
                                setState(() => _draftTargetKm = v);
                              },
                              onChangeEnd: (v) {
                                widget.onTargetKmChanged?.call(v);
                                widget.onTargetKmChangeEnd?.call(v);
                              },
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Increase'.tr(context),
                          constraints: const BoxConstraints(
                            minWidth: 40,
                            minHeight: 40,
                          ),
                          padding: EdgeInsets.zero,
                          icon: const Icon(
                            Icons.add_circle_outline_rounded,
                            color: Color(0xFF3A3A3C),
                            size: 22,
                          ),
                          onPressed: clampedTarget >= 140.0
                              ? null
                              : () {
                                  final next = (clampedTarget + 5.0).clamp(
                                    10.0,
                                    140.0,
                                  );
                                  setState(() => _draftTargetKm = next);
                                  widget.onTargetKmChanged?.call(next);
                                  widget.onTargetKmChangeEnd?.call(next);
                                },
                        ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  String _formatPace(TrainingSession s) {
    final avgPaceMin = s.averagePaceMinutesPerKm;
    if (avgPaceMin != null && avgPaceMin > 0) {
      return RunCyraFormatters.formatPaceSeconds(
        avgPaceMin * 60,
        includeUnit: true,
      );
    }
    if (s.distance > 0) {
      final paceSeconds = s.duration.inSeconds / s.distance;
      return RunCyraFormatters.formatPaceSeconds(
        paceSeconds,
        includeUnit: true,
      );
    }
    return '--:--';
  }
}

/// Recent Activity Card — Displays real last session or a graceful "nedostatek historie" state.
class _RecentActivityCard extends StatelessWidget {
  final TrainingSession? latestSession;
  final VoidCallback? onTap;
  final VoidCallback? onStartWorkout;
  final VoidCallback? onRefresh;

  const _RecentActivityCard({
    this.latestSession,
    this.onTap,
    this.onStartWorkout,
    this.onRefresh,
  });

  String _formatDuration(Duration duration) {
    return RunCyraFormatters.formatDuration(duration);
  }

  String _formatPace(TrainingSession s) {
    final units = UnitPreferencesService.instance;
    final avgPaceMin = s.averagePaceMinutesPerKm;
    if (avgPaceMin != null && avgPaceMin > 0) {
      return units.formatPaceSecondsPerKm(avgPaceMin * 60);
    }
    if (s.distance > 0) {
      final paceSeconds = s.duration.inSeconds / s.distance;
      return units.formatPaceSecondsPerKm(paceSeconds);
    }
    return '-- ${units.paceUnit}';
  }

  @override
  Widget build(BuildContext context) {
    final s = latestSession;
    if (s != null) {
      return _buildRealSessionCard(context, s);
    }
    return _buildNoHistoryState(context);
  }

  Widget _buildRealSessionCard(BuildContext context, TrainingSession s) {
    final title = s.displayTitle;
    final durStr = _formatDuration(s.duration);
    final paceStr = _formatPace(s);

    return _TouchScale(
      onTap: () {
        Navigator.push(
          context,
          cyraPageRoute(
            routeName: '/training_session_detail_screen',
            title: 'Training Session Detail',
            builder: (_) => TrainingSessionDetailScreen(session: s),
          ),
        ).then((_) => onRefresh?.call());
      },
      child: TopLitSurface(
        borderRadius: 22,
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'RECENT ACTIVITY'.tr(context),
                  style: const TextStyle(
                    color: Color(0xFF8E8E93),
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                  ),
                ),
                const IconlyIcon(
                  glyph: IconlyGlyph.arrowUpRight,
                  style: IconlyStyle.light,
                  color: Color(0xFF8E8E93),
                  size: 16,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              title,
              style: const TextStyle(
                color: Color(0xFF1C1C1E),
                fontSize: 17,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.2,
              ),
            ),
            const SizedBox(height: 6),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                DimmedFractionMetric.fromNumber(
                  UnitPreferencesService.instance.distanceInPreferredUnit(
                    s.distance,
                  ),
                  fractionDigits: 1,
                  unit: ' ${UnitPreferencesService.instance.distanceUnit}',
                  fontSize: 15,
                  primaryWeight: FontWeight.w600,
                  dimmedScale: 0.82,
                ),
                const SizedBox(width: 8),
                const Text('•', style: TextStyle(color: Color(0xFF8E8E93))),
                const SizedBox(width: 8),
                Text(
                  durStr,
                  style: const TextStyle(
                    color: Color(0xFF8E8E93),
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(width: 8),
                const Text('•', style: TextStyle(color: Color(0xFF8E8E93))),
                const SizedBox(width: 8),
                Text(
                  paceStr,
                  style: const TextStyle(
                    color: Color(0xFF8E8E93),
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _buildRecoveryCountdownBadge(context, s),
          ],
        ),
      ),
    );
  }

  Widget _buildRecoveryCountdownBadge(BuildContext context, TrainingSession s) {
    final dist = s.distance;
    final int totalRecoveryHours;
    if (dist >= 21.0) {
      totalRecoveryHours = 48;
    } else if (dist >= 12.0) {
      totalRecoveryHours = 24;
    } else if (dist >= 6.0) {
      totalRecoveryHours = 18;
    } else {
      totalRecoveryHours = 12;
    }

    final hoursPassed = DateTime.now().difference(s.dateTime).inHours;
    final isRecovered = hoursPassed >= totalRecoveryHours;
    final remainingHours = totalRecoveryHours - hoursPassed;

    final Color badgeColor = isRecovered
        ? const Color(0xFF30D158)
        : const Color(0xFFFF9F0A);
    final String label = isRecovered
        ? 'Fully recovered • Ready for load'.tr(context)
        : 'Post-run recovery: {hours}h remaining'.trWith({
            'hours': '${remainingHours > 0 ? remainingHours : 1}',
          }, context);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: badgeColor.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: badgeColor.withValues(alpha: 0.25),
          width: 0.8,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconlyIcon(
            glyph: isRecovered ? IconlyGlyph.heart : IconlyGlyph.moon,
            style: IconlyStyle.bulk,
            size: 13,
            color: badgeColor,
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: badgeColor,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNoHistoryState(BuildContext context) {
    return TopLitSurface(
      borderRadius: 22,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 3.5,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFFF5E3A).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const IconlyIcon(
                      glyph: IconlyGlyph.shoe,
                      style: IconlyStyle.bulk,
                      color: Color(0xFFFF5E3A),
                      size: 14,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      'FIRST RUN'.tr(context),
                      style: const TextStyle(
                        color: Color(0xFFFF5E3A),
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                'Ready'.tr(context),
                style: const TextStyle(
                  color: Color(0xFF8E8E93),
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            'Head out for your first run'.tr(context),
            style: const TextStyle(
              color: Color(0xFF1C1C1E),
              fontSize: 20,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Track your route, pace, and heart rate with Runcyra GPS or import past activities from Strava, Garmin, or GPX files.'
                .tr(context),
            style: const TextStyle(
              color: Color(0xFF6C6C70),
              fontSize: 13,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _TouchScale(
                  onTap: onStartWorkout,
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 44),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFF5E3A),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.play_arrow_rounded,
                          color: Colors.white,
                          size: 20,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'Start GPS run'.tr(context),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.2,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _TouchScale(
                  onTap: () {
                    Navigator.push(
                      context,
                      cyraPageRoute(
                        routeName: '/add_edit_training_session_screen',
                        title: 'Add Edit Training Session',
                        builder: (_) => const AddEditTrainingSessionScreen(),
                      ),
                    ).then((_) => onRefresh?.call());
                  },
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 44),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF2F2F7),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: Colors.black.withValues(alpha: 0.08),
                        width: 0.8,
                      ),
                    ),
                    child: Center(
                      child: Text(
                        'Log workout manually'.tr(context),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Color(0xFF1C1C1E),
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.2,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Emil Kowalski Tactile Touch Feedback Wrapper
class _TouchScale extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;

  const _TouchScale({required this.child, this.onTap});

  @override
  State<_TouchScale> createState() => _TouchScaleState();
}

class _TouchScaleState extends State<_TouchScale> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    if (widget.onTap == null) {
      return widget.child;
    }
    return CyraFocusableTap(
      onTapDown: (_) {
        setState(() => _pressed = true);
        HapticFeedback.lightImpact();
      },
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: widget.onTap,
      borderRadius: BorderRadius.circular(14),
      behavior: HitTestBehavior.opaque,
      child: AnimatedScale(
        scale: _pressed ? 0.96 : 1.0,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}

/// Compact Quick Fuel bento card for 1-tap recent food logging & 2-tap barcode scan.
class _TodayQuickFuelCard extends StatelessWidget {
  final List<Food> recentFoods;
  final ValueChanged<Food> onQuickLog;
  final VoidCallback onScanBarcode;
  final VoidCallback onOpenMore;

  const _TodayQuickFuelCard({
    required this.recentFoods,
    required this.onQuickLog,
    required this.onScanBarcode,
    required this.onOpenMore,
  });

  @override
  Widget build(BuildContext context) {
    if (recentFoods.isEmpty) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: AppTheme.shellSurface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppTheme.shellBorder),
        ),
        child: CyraResponsiveActionRow(
          spaceBetween: true,
          children: [
            TextButton.icon(
              onPressed: onOpenMore,
              icon: const Icon(Icons.restaurant_rounded, size: 18),
              label: Text('Log Meal'.tr(context)),
            ),
            OutlinedButton.icon(
              onPressed: onScanBarcode,
              icon: const Icon(Icons.qr_code_scanner_rounded, size: 18),
              label: Text('Scan'.tr(context)),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.shellSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.shellBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CyraResponsiveActionRow(
            spaceBetween: true,
            runSpacing: 4,
            children: [
              SemanticHeading(
                level: 3,
                child: Text(
                  'Quick Fuel'.tr(context),
                  style: const TextStyle(
                    color: AppTheme.shellText,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Wrap(
                spacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  TextButton.icon(
                    onPressed: onScanBarcode,
                    icon: const Icon(Icons.qr_code_scanner_rounded, size: 16),
                    label: Text('Scan'.tr(context)),
                  ),
                  TextButton(
                    onPressed: onOpenMore,
                    child: Text('More'.tr(context)),
                  ),
                ],
              ),
            ],
          ),
          for (final food in recentFoods)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      food.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppTheme.shellText,
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  Text(
                    '${((food.calories * ((food.servingSize != null && food.servingSize! > 0) ? food.servingSize! : 100.0)) / 100).round()} kcal',
                    style: const TextStyle(
                      color: AppTheme.shellMuted,
                      fontSize: 12.5,
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton(
                    icon: const Icon(Icons.add_circle_rounded),
                    color: AppTheme.trackOrange,
                    tooltip: '${'Log food'.tr(context)}: ${food.name}',
                    onPressed: () => onQuickLog(food),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Calm Primary Start CTA + Secondary Tools Trigger
class _TodayPrimaryActionBar extends StatelessWidget {
  final VoidCallback onStartRun;
  final VoidCallback onOpenTools;

  const _TodayPrimaryActionBar({
    required this.onStartRun,
    required this.onOpenTools,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _TouchScale(
            onTap: onStartRun,
            child: Container(
              constraints: const BoxConstraints(minHeight: 48),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: AppTheme.trackOrange,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.bolt_rounded, color: Colors.white, size: 19),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      'Start Run'.tr(context),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        _TouchScale(
          onTap: onOpenTools,
          child: Semantics(
            button: true,
            label: 'Tools'.tr(context),
            child: Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: AppTheme.shellSurface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppTheme.shellBorder),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: const Icon(
                Icons.tune_rounded,
                color: AppTheme.shellText,
                size: 20,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Dimension-matched Skeleton Loader (prevents CLS on initial dashboard load)
class _TodayBentoSkeleton extends StatelessWidget {
  const _TodayBentoSkeleton();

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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: _box(height: 48, radius: 14)),
            const SizedBox(width: 10),
            SizedBox(width: 48, child: _box(height: 48, radius: 14)),
          ],
        ),
        const SizedBox(height: 16),
        _box(height: 184, radius: 22),
        const SizedBox(height: 14),
        _box(height: 156, radius: 22),
        const SizedBox(height: 14),
        _box(height: 168, radius: 22),
      ],
    );
  }
}
