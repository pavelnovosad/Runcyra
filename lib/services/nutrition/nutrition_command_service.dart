import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';

import '../../models/nutrition_command_models.dart';
import '../../models/nutrition_models.dart';
import '../../models/training_session.dart';
import '../../models/training_plan.dart';
import '../training/training_service.dart';
import '../training/training_plan_service.dart';
import 'nutrition_service.dart';

class NutritionCommandService {
  NutritionCommandService({TrainingService? trainingService})
    : _trainingService = trainingService ?? TrainingService();

  final TrainingService _trainingService;

  static NutritionCommandSnapshot? _cachedSnapshot;
  static DateTime? _cachedAt;
  static Future<NutritionCommandSnapshot>? _inFlightBuild;
  static const Duration _cacheTtl = Duration(seconds: 60);
  static int _cacheEpoch = 0;

  static void clearCache() {
    _cacheEpoch++;
    _cachedSnapshot = null;
    _cachedAt = null;
    _inFlightBuild = null;
  }

  Future<NutritionCommandSnapshot> build({bool forceRefresh = false}) {
    if (!forceRefresh &&
        _cachedSnapshot != null &&
        _cachedAt != null &&
        DateTime.now().difference(_cachedAt!) < _cacheTtl) {
      return Future.value(_cachedSnapshot!);
    }
    if (!forceRefresh && _inFlightBuild != null) {
      return _inFlightBuild!;
    }
    final epoch = _cacheEpoch;
    final future = _computeBuild()
        .then((snapshot) {
          if (epoch == _cacheEpoch) {
            _cachedSnapshot = snapshot;
            _cachedAt = DateTime.now();
          }
          return snapshot;
        })
        .whenComplete(() {
          if (epoch == _cacheEpoch) {
            _inFlightBuild = null;
          }
        });
    _inFlightBuild = future;
    return future;
  }

  Future<NutritionCommandSnapshot> _computeBuild() async {
    final now = DateTime.now();
    final today = _day(now);
    final tomorrowDate = today.add(const Duration(days: 1));
    final sameWeek = _startOfWeek(today) == _startOfWeek(tomorrowDate);
    final planService = TrainingPlanService();

    final prefsFuture = SharedPreferences.getInstance();
    final sessionsFuture = _trainingService.getAllTrainingSessions();
    final coachProfileFuture = planService.getCoachProfile();
    final todayPlanFuture = planService.getWeekPlan(today);
    final tomorrowPlanFuture = sameWeek
        ? todayPlanFuture
        : planService.getWeekPlan(tomorrowDate);
    await Future.wait([
      prefsFuture,
      sessionsFuture,
      coachProfileFuture,
      todayPlanFuture,
      if (!sameWeek) tomorrowPlanFuture,
    ]);
    final prefs = await prefsFuture;
    final sessions = await sessionsFuture;
    final coachProfile = await coachProfileFuture;
    final todayPlan = await todayPlanFuture;
    final tomorrowPlan = await tomorrowPlanFuture;

    final weekStart = _startOfWeek(now);
    final rangeEnd = tomorrowDate.isAfter(now) ? tomorrowDate : now;
    final nutritionService = NutritionService(prefs);
    final mealsFuture = nutritionService.getMealEntries(
      start: weekStart,
      end: rangeEnd,
    );
    final hydrationFuture = nutritionService.getHydrationEntries(
      start: weekStart,
      end: rangeEnd,
    );
    final supplementsFuture = nutritionService.getSupplementEntries(
      start: weekStart,
      end: rangeEnd,
    );
    final goalsFuture = nutritionService.getGoals();
    await Future.wait([
      mealsFuture,
      hydrationFuture,
      supplementsFuture,
      goalsFuture,
    ]);
    final meals = await mealsFuture;
    final hydration = await hydrationFuture;
    final supplements = await supplementsFuture;
    final goals = await goalsFuture;

    final todaysMeals =
        meals.where((entry) => _isSameDay(entry.timestamp, today)).toList()
          ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
    final todaysHydration = hydration
        .where((entry) => _isSameDay(entry.timestamp, today))
        .toList();
    final todaysSupplements = supplements
        .where((entry) => _isSameDay(entry.timestamp, today) && entry.isTaken)
        .toList();
    final todaysSessions =
        sessions
            .where((session) => _isSameDay(session.dateTime, today))
            .toList()
          ..sort((a, b) => a.dateTime.compareTo(b.dateTime));

    final proteinGoal = _goalValue(goals, MacroMetric.protein, 150);
    final carbGoal = _goalValue(goals, MacroMetric.carbs, 300);
    final calorieGoal = _goalValue(goals, MacroMetric.calories, 2500);
    final hydrationGoal = _goalValue(goals, MacroMetric.water, 3000);

    final currentProtein = todaysMeals.fold<double>(
      0,
      (sum, entry) => sum + entry.protein,
    );
    final currentCarbs = todaysMeals.fold<double>(
      0,
      (sum, entry) => sum + entry.carbs,
    );
    final currentCalories = todaysMeals.fold<double>(
      0,
      (sum, entry) => sum + entry.calories,
    );
    final hydrationMl = todaysHydration.fold<double>(
      0,
      (sum, entry) => sum + entry.amountMl,
    );

    final proteinProgress = _progress(currentProtein, proteinGoal);
    final carbProgress = _progress(currentCarbs, carbGoal);
    final calorieProgress = _progress(currentCalories, calorieGoal);
    final hydrationProgress = _progress(hydrationMl, hydrationGoal);

    final upcomingWorkouts = <Map<String, dynamic>>[];

    void addUpcoming(WeeklyPlan plan, DateTime dayDate) {
      for (final w in plan.workouts) {
        final wDate = DateTime(
          plan.weekStartDate.year,
          plan.weekStartDate.month,
          plan.weekStartDate.day,
        ).add(Duration(days: w.day.index));
        if (_isSameDay(wDate, dayDate) && !w.isCompleted) {
          final isTarget =
              w.type == TrainingType.intervals ||
              w.type == TrainingType.tempoRun ||
              w.type == TrainingType.race ||
              w.type == TrainingType.longRun;
          if (isTarget) {
            int hour = 17;
            if (w.type == TrainingType.longRun) {
              hour = 8;
            } else {
              final dayAvailability = coachProfile.weeklyAvailability
                  .firstWhere(
                    (a) => a.day.index == w.day.index,
                    orElse: () =>
                        CoachDayAvailability(day: w.day, parts: const []),
                  );
              if (dayAvailability.parts.isNotEmpty) {
                final part = dayAvailability.parts.first;
                switch (part) {
                  case CoachDayPart.morning:
                    hour = 8;
                    break;
                  case CoachDayPart.midday:
                    hour = 12;
                    break;
                  case CoachDayPart.afternoon:
                    hour = 16;
                    break;
                  case CoachDayPart.evening:
                    hour = 19;
                    break;
                }
              }
            }
            final workoutTime = DateTime(
              wDate.year,
              wDate.month,
              wDate.day,
              hour,
              0,
            );
            upcomingWorkouts.add({'workout': w, 'dateTime': workoutTime});
          }
        }
      }
    }

    if (todayPlan != null) {
      addUpcoming(todayPlan, today);
    }
    if (tomorrowPlan != null) {
      addUpcoming(tomorrowPlan, tomorrowDate);
    }

    final timingWindows = _buildTimingWindows(
      now: now,
      todaysMeals: todaysMeals,
      allMeals: meals,
      sessions: todaysSessions,
      currentProtein: currentProtein,
      currentCarbs: currentCarbs,
      upcomingWorkouts: upcomingWorkouts,
    );

    final complianceLanes = _buildComplianceLanes(
      meals: meals,
      hydration: hydration,
      supplements: supplements,
      weekStart: weekStart,
      proteinGoal: proteinGoal,
      calorieGoal: calorieGoal,
      hydrationGoal: hydrationGoal,
    );

    final timingScore = timingWindows.isEmpty
        ? 70
        : ((timingWindows.where((window) => window.covered).length /
                      timingWindows.length) *
                  100)
              .round();
    final supplementBonus = todaysSupplements.isNotEmpty ? 6 : 0;
    final fuelScore =
        ((proteinProgress * 100) * 0.24 +
                (carbProgress * 100) * 0.24 +
                (calorieProgress * 100) * 0.20 +
                (hydrationProgress * 100) * 0.20 +
                timingScore * 0.12 +
                supplementBonus)
            .round()
            .clamp(0, 100);

    final metrics = <NutritionCommandMetric>[
      NutritionCommandMetric(
        label: 'Fuel readiness',
        value: '$fuelScore',
        unit: '/100',
        status: fuelScore >= 80
            ? 'Race ready'
            : fuelScore >= 65
            ? 'Productive'
            : 'Under-supported',
        summary:
            'A combined score from macros, hydration, and timing coverage so food logging becomes decision support instead of raw data.',
        progress: fuelScore / 100,
        accent: const Color(0xFFF59E0B),
      ),
      NutritionCommandMetric(
        label: 'Hydration runway',
        value: _hydrationRunwayLabel(
          currentMl: hydrationMl,
          targetMl: hydrationGoal,
        ),
        unit: '',
        status: hydrationProgress >= 0.8
            ? 'Protected'
            : hydrationProgress >= 0.55
            ? 'Catch up'
            : 'Low reserve',
        summary:
            'Shows how much usable hydration support is left before the day becomes fragile.',
        progress: hydrationProgress,
        accent: const Color(0xFF38BDF8),
      ),
      NutritionCommandMetric(
        label: 'Protein distribution',
        value: currentProtein.toStringAsFixed(0),
        unit: 'g',
        status: _proteinDistributionLabel(todaysMeals, proteinGoal),
        summary:
            'Protein is judged by distribution and daily target support, not just one late shake.',
        progress: proteinProgress,
        accent: const Color(0xFF22C55E),
      ),
      NutritionCommandMetric(
        label: 'Carb support',
        value: currentCarbs.toStringAsFixed(0),
        unit: 'g',
        status: carbProgress >= 0.9
            ? 'Backed'
            : carbProgress >= 0.65
            ? 'Close'
            : 'Thin',
        summary:
            'Keeps high-output training tied to actual glycogen support instead of wishful recovery.',
        progress: carbProgress,
        accent: const Color(0xFF8B5CF6),
      ),
    ];

    return NutritionCommandSnapshot(
      fuelScore: fuelScore,
      fuelLabel: fuelScore >= 80
          ? 'High Support'
          : fuelScore >= 65
          ? 'Stable Support'
          : 'Fragile Support',
      fuelSummary: _fuelSummary(
        fuelScore: fuelScore,
        timingWindows: timingWindows,
        hydrationProgress: hydrationProgress,
        proteinProgress: proteinProgress,
      ),
      hydrationRunwayHours: _hydrationRunwayHours(
        currentMl: hydrationMl,
        targetMl: hydrationGoal,
      ),
      hydrationProgress: hydrationProgress,
      proteinProgress: proteinProgress,
      carbProgress: carbProgress,
      calorieProgress: calorieProgress,
      todayMealsCount: todaysMeals.length,
      todayHydrationMl: hydrationMl,
      metrics: metrics,
      timingWindows: timingWindows,
      complianceLanes: complianceLanes,
    );
  }

  List<NutritionTimingWindow> _buildTimingWindows({
    required DateTime now,
    required List<FoodEntry> todaysMeals,
    required List<FoodEntry> allMeals,
    required List<TrainingSession> sessions,
    required double currentProtein,
    required double currentCarbs,
    required List<Map<String, dynamic>> upcomingWorkouts,
  }) {
    final windows = <NutritionTimingWindow>[];
    final latestSession = sessions.isEmpty ? null : sessions.last;

    if (latestSession != null) {
      final preWorkoutCovered = todaysMeals.any((entry) {
        final diff = latestSession.dateTime
            .difference(entry.timestamp)
            .inMinutes;
        return diff >= 30 && diff <= 240 && entry.carbs >= 20;
      });
      windows.add(
        NutritionTimingWindow(
          title: 'Pre-session fuel',
          covered: preWorkoutCovered,
          summary: preWorkoutCovered
              ? 'Training had visible carbohydrate support before the session.'
              : 'No solid pre-session fuel signal was found in the 30-240 minute window.',
          detail:
              'Best-in-class UX means timing is explicit, not buried inside meal timestamps.',
          accent: const Color(0xFFF59E0B),
        ),
      );

      final postWorkoutCovered = todaysMeals.any((entry) {
        final diff = entry.timestamp
            .difference(latestSession.dateTime)
            .inMinutes;
        return diff >= 0 && diff <= 120 && entry.protein >= 20;
      });
      windows.add(
        NutritionTimingWindow(
          title: 'Post-session recovery',
          covered: postWorkoutCovered,
          summary: postWorkoutCovered
              ? 'Recovery nutrition landed inside the two-hour rebuild window.'
              : 'No clear protein-backed recovery meal appeared after training.',
          detail:
              'This makes recovery actionable by calling out the rebuild window directly.',
          accent: const Color(0xFF22C55E),
        ),
      );
    }

    for (final item in upcomingWorkouts) {
      final w = item['workout'] as PlannedWorkout;
      final workoutTime = item['dateTime'] as DateTime;
      final isTomorrow = workoutTime.day != now.day;
      final dayLabel = isTomorrow ? 'zítra v' : 'dnes v';

      final preWorkoutCovered = allMeals.any((entry) {
        final diff = workoutTime.difference(entry.timestamp).inMinutes;
        return diff >= 30 && diff <= 240 && entry.carbs >= 20;
      });

      final fuelingTime = workoutTime.subtract(const Duration(hours: 2));

      windows.add(
        NutritionTimingWindow(
          title: 'Sacharidy před tréninkem (${w.title})',
          covered: preWorkoutCovered,
          summary: preWorkoutCovered
              ? 'Předtréninkové sacharidy jsou zajištěny pro váš blížící se trénink ${w.title}.'
              : 'Trénink ${w.title} ($dayLabel ${DateFormat('H:mm').format(workoutTime)}) vyžaduje 30-60g sacharidů kolem ${DateFormat('H:mm').format(fuelingTime)}.',
          detail:
              'Včasný příjem sacharidů před tréninkem o vysoké intenzitě nebo dlouhém běhu doplňuje zásoby glykogenu a předchází únavě.',
          accent: const Color(0xFFF59E0B),
        ),
      );
    }

    final breakfastProteinCovered = todaysMeals.any(
      (entry) => entry.timestamp.hour < 11 && entry.protein >= 25,
    );
    windows.add(
      NutritionTimingWindow(
        title: 'Morning protein anchor',
        covered: breakfastProteinCovered,
        summary: breakfastProteinCovered
            ? 'The day started with a meaningful protein anchor.'
            : 'Breakfast is still light on protein, which weakens recovery distribution.',
        detail:
            'Unlike normal trackers, this judges how you opened the day, not only the final daily total.',
        accent: const Color(0xFF38BDF8),
      ),
    );

    final eveningFuelCovered = todaysMeals.any(
      (entry) => entry.timestamp.hour >= 18 && entry.protein >= 25,
    );
    windows.add(
      NutritionTimingWindow(
        title: 'Evening rebuild support',
        covered: eveningFuelCovered,
        summary: eveningFuelCovered
            ? 'Late-day recovery support is in place.'
            : 'The evening window is still under-fuelled for overnight repair.',
        detail:
            'This helps the app guide recovery quality across the whole day instead of only around workouts.',
        accent: const Color(0xFF8B5CF6),
      ),
    );

    return windows;
  }

  List<WeeklyComplianceLane> _buildComplianceLanes({
    required List<FoodEntry> meals,
    required List<HydrationEntry> hydration,
    required List<SupplementRoutineEntry> supplements,
    required DateTime weekStart,
    required double proteinGoal,
    required double calorieGoal,
    required double hydrationGoal,
  }) {
    final dayTotals = <DateTime, _DayTotals>{};
    for (final meal in meals.where(
      (entry) => !entry.timestamp.isBefore(weekStart),
    )) {
      final day = _day(meal.timestamp);
      dayTotals.putIfAbsent(day, _DayTotals.new).addMeal(meal);
    }
    for (final drink in hydration.where(
      (entry) => !entry.timestamp.isBefore(weekStart),
    )) {
      final day = _day(drink.timestamp);
      dayTotals.putIfAbsent(day, _DayTotals.new).hydrationMl += drink.amountMl;
    }
    for (final supplement in supplements.where(
      (entry) => !entry.timestamp.isBefore(weekStart) && entry.isTaken,
    )) {
      final day = _day(supplement.timestamp);
      dayTotals.putIfAbsent(day, _DayTotals.new).supplementTaken = true;
    }

    var proteinDays = 0;
    var calorieDays = 0;
    var hydrationDays = 0;
    var supplementDays = 0;

    for (final totals in dayTotals.values) {
      if (totals.protein >= proteinGoal) proteinDays++;
      if (totals.calories >= calorieGoal * 0.9 &&
          totals.calories <= calorieGoal * 1.1) {
        calorieDays++;
      }
      if (totals.hydrationMl >= hydrationGoal * 0.85) hydrationDays++;
      if (totals.supplementTaken) supplementDays++;
    }

    return <WeeklyComplianceLane>[
      WeeklyComplianceLane(
        label: 'Protein days',
        current: proteinDays,
        target: 5,
        progress: _progress(proteinDays.toDouble(), 5),
        summary: 'Days where protein support fully matched the demand curve.',
        accent: const Color(0xFF22C55E),
      ),
      WeeklyComplianceLane(
        label: 'Calorie control',
        current: calorieDays,
        target: 5,
        progress: _progress(calorieDays.toDouble(), 5),
        summary:
            'Days that stayed inside a useful energy range instead of swinging wildly.',
        accent: const Color(0xFFF59E0B),
      ),
      WeeklyComplianceLane(
        label: 'Hydration coverage',
        current: hydrationDays,
        target: 6,
        progress: _progress(hydrationDays.toDouble(), 6),
        summary:
            'Days where hydration was good enough to protect output and recovery.',
        accent: const Color(0xFF38BDF8),
      ),
      WeeklyComplianceLane(
        label: 'Supplement adherence',
        current: supplementDays,
        target: 5,
        progress: _progress(supplementDays.toDouble(), 5),
        summary:
            'Turns supplementation into a visible adherence lane instead of a forgotten checklist.',
        accent: const Color(0xFF8B5CF6),
      ),
    ];
  }

  String _fuelSummary({
    required int fuelScore,
    required List<NutritionTimingWindow> timingWindows,
    required double hydrationProgress,
    required double proteinProgress,
  }) {
    final covered = timingWindows.where((window) => window.covered).length;
    if (fuelScore >= 80) {
      return 'Fuel is backing performance across totals and timing. Coverage is $covered/${timingWindows.length} and hydration is already ${(hydrationProgress * 100).round()}% of target.';
    }
    if (fuelScore >= 65) {
      return 'The structure is mostly there, but one or two weak windows are still leaving performance on the table.';
    }
    return 'Recovery is doing too much of the work alone. Tighten protein, hydration, and timing before trying to add more training stress.';
  }

  String _hydrationRunwayLabel({
    required double currentMl,
    required double targetMl,
  }) {
    final hours = _hydrationRunwayHours(
      currentMl: currentMl,
      targetMl: targetMl,
    );
    if (hours >= 10) return 'All day';
    if (hours <= 0) return 'Critical';
    return '${hours.toStringAsFixed(1)}h';
  }

  double _hydrationRunwayHours({
    required double currentMl,
    required double targetMl,
  }) {
    final remaining = (targetMl - currentMl).clamp(0, targetMl);
    final liters = remaining / 1000;
    return (12 - liters * 2.5).clamp(0.0, 12.0);
  }

  String _proteinDistributionLabel(List<FoodEntry> meals, double proteinGoal) {
    final anchors = meals
        .where((entry) => entry.protein >= proteinGoal * 0.18)
        .length;
    if (anchors >= 3) return 'Distributed';
    if (anchors == 2) return 'Adequate';
    return 'Clustered';
  }

  double _goalValue(
    List<NutritionGoal> goals,
    MacroMetric metric,
    double fallback,
  ) {
    for (final goal in goals) {
      if (goal.metric == metric) return goal.targetValue;
    }
    return fallback;
  }

  double _progress(double current, double target) {
    if (target <= 0) return 0;
    return (current / target).clamp(0.0, 1.0);
  }

  DateTime _day(DateTime date) => DateTime(date.year, date.month, date.day);

  DateTime _startOfWeek(DateTime date) {
    return DateTime(date.year, date.month, date.day - (date.weekday - 1));
  }

  bool _isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }
}

class _DayTotals {
  double calories = 0;
  double protein = 0;
  double hydrationMl = 0;
  bool supplementTaken = false;

  void addMeal(FoodEntry meal) {
    calories += meal.calories;
    protein += meal.protein;
  }
}
