import 'dart:math' as math;
import '../../models/training_plan.dart';
import '../analytics/sovereign_master_sports_science_engine_service.dart';
import 'training_plan_service.dart';

enum QuickPlanGoal { fiveK, tenK, halfMarathon, marathon, fitnessSpeed }

extension QuickPlanGoalExtension on QuickPlanGoal {
  String get title {
    switch (this) {
      case QuickPlanGoal.fiveK:
        return '5 km';
      case QuickPlanGoal.tenK:
        return '10 km';
      case QuickPlanGoal.halfMarathon:
        return 'Půlmaraton';
      case QuickPlanGoal.marathon:
        return 'Maraton';
      case QuickPlanGoal.fitnessSpeed:
        return 'Zlepšit kondici a rychlost';
    }
  }

  String get subtitle {
    switch (this) {
      case QuickPlanGoal.fiveK:
        return 'Rychlost, VO2max & osobní rekord na 5 km';
      case QuickPlanGoal.tenK:
        return 'Vytrvalostní rychlost & laktátový práh';
      case QuickPlanGoal.halfMarathon:
        return 'Aerobní kapacita & tempo 21.1 km';
      case QuickPlanGoal.marathon:
        return 'Královská vytrvalost & tukový metabolismus';
      case QuickPlanGoal.fitnessSpeed:
        return 'Dynamika, lehkost kroku & vitální energie';
    }
  }

  double get raceDistanceKm {
    switch (this) {
      case QuickPlanGoal.fiveK:
        return 5.0;
      case QuickPlanGoal.tenK:
        return 10.0;
      case QuickPlanGoal.halfMarathon:
        return 21.0975;
      case QuickPlanGoal.marathon:
        return 42.195;
      case QuickPlanGoal.fitnessSpeed:
        return 5.0;
    }
  }
}

enum PlanTrainingPhase { base, build, peak, taper }

extension PlanTrainingPhaseExtension on PlanTrainingPhase {
  String get displayName {
    switch (this) {
      case PlanTrainingPhase.base:
        return 'Základ (Base)';
      case PlanTrainingPhase.build:
        return 'Budování (Build)';
      case PlanTrainingPhase.peak:
        return 'Špička (Peak)';
      case PlanTrainingPhase.taper:
        return 'Vyladění (Taper)';
    }
  }

  String get description {
    switch (this) {
      case PlanTrainingPhase.base:
        return 'Budování aerobní báze, mitochondrií a svalové odolnosti';
      case PlanTrainingPhase.build:
        return 'Posun laktátového prahu a tempové vytrvalosti';
      case PlanTrainingPhase.peak:
        return 'Maximální VO2max stimul a závodní specifika';
      case PlanTrainingPhase.taper:
        return 'Superkompenzace, regenerace a vyladění na Den D';
    }
  }
}

class CalculatedPaceZone {
  final String name;
  final String code;
  final double paceSecondsPerKm;
  final int minHrBpm;
  final int maxHrBpm;
  final String physiologicalPurpose;

  const CalculatedPaceZone({
    required this.name,
    required this.code,
    required this.paceSecondsPerKm,
    required this.minHrBpm,
    required this.maxHrBpm,
    required this.physiologicalPurpose,
  });

  String get formattedPace {
    final mins = paceSecondsPerKm ~/ 60;
    final secs = (paceSecondsPerKm % 60).round();
    return '$mins:${secs.toString().padLeft(2, '0')} /km';
  }
}

class CalculatedTrainingPaces {
  final CalculatedPaceZone easy;
  final CalculatedPaceZone longRun;
  final CalculatedPaceZone marathon;
  final CalculatedPaceZone tempo;
  final CalculatedPaceZone intervals;
  final CalculatedPaceZone sprints;
  final double estimatedVo2Max;
  final double vVo2MaxKmh;

  const CalculatedTrainingPaces({
    required this.easy,
    required this.longRun,
    required this.marathon,
    required this.tempo,
    required this.intervals,
    required this.sprints,
    required this.estimatedVo2Max,
    required this.vVo2MaxKmh,
  });

  List<CalculatedPaceZone> get allZones => [
    easy,
    longRun,
    marathon,
    tempo,
    intervals,
    sprints,
  ];
}

class QuickPlanSummaryWeek {
  final int weekNumber;
  final PlanTrainingPhase phase;
  final bool isDeloadWeek;
  final double targetVolumeKm;
  final int workoutCount;

  const QuickPlanSummaryWeek({
    required this.weekNumber,
    required this.phase,
    required this.isDeloadWeek,
    required this.targetVolumeKm,
    required this.workoutCount,
  });
}

class QuickPlanGeneratedSummary {
  final String planId;
  final QuickPlanGoal goal;
  final int totalWeeks;
  final int daysPerWeek;
  final DateTime startDate;
  final DateTime targetDate;
  final CalculatedTrainingPaces paces;
  final List<QuickPlanSummaryWeek> weeks;
  final List<WeeklyPlan> weeklyPlans;

  const QuickPlanGeneratedSummary({
    required this.planId,
    required this.goal,
    required this.totalWeeks,
    required this.daysPerWeek,
    required this.startDate,
    required this.targetDate,
    required this.paces,
    required this.weeks,
    required this.weeklyPlans,
  });

  double get totalVolumeKm =>
      weeks.fold(0.0, (acc, w) => acc + w.targetVolumeKm);
}

/// Service generating tailored multi-week training plans in 60 seconds
/// powered by SovereignMasterSportsScienceEngineService calculations.
class QuickPlanGeneratorService {
  QuickPlanGeneratorService._internal();
  static final QuickPlanGeneratorService instance =
      QuickPlanGeneratorService._internal();

  factory QuickPlanGeneratorService() => instance;

  final TrainingPlanService _planService = TrainingPlanService();

  /// Calculates the 6 scientific training paces based on current 5k time
  CalculatedTrainingPaces calculate6TrainingPaces({
    required double current5kTimeSeconds,
    double restingHr = 55.0,
    double maxHr = 188.0,
  }) {
    // 5k pace in sec/km
    final pace5k = current5kTimeSeconds / 5.0;

    // Use sports science engine VO2max consensus
    final vo2Result =
        SovereignMasterSportsScienceEngineService.computeUltraPreciseVo2MaxConsensus(
          durationSeconds: current5kTimeSeconds,
          distanceMeters: 5000,
          averageHeartRateBpm: maxHr * 0.94,
          restingHeartRateBpm: restingHr,
          maxHeartRateBpm: maxHr,
        );

    final vo2max = (vo2Result['consensusVo2MaxMlKgMin'] as num).toDouble();
    final vVo2max = (vo2Result['vVo2MaxKmh'] as num).toDouble();

    // 1. Easy Pace (68-72% vVO2max, 5k pace + 80 s/km)
    final easySec = pace5k + 80.0;
    // 2. Long Run Pace (72-76% vVO2max, 5k pace + 65 s/km)
    final longSec = pace5k + 65.0;
    // 3. Marathon Pace (78-83% vVO2max, 5k pace + 40 s/km)
    final marathonSec = pace5k + 40.0;
    // 4. Tempo / Threshold Pace (85-88% vVO2max, 5k pace + 18 s/km)
    final tempoSec = pace5k + 18.0;
    // 5. Intervals (95-100% vVO2max, 5k pace)
    final intervalSec = pace5k;
    // 6. Sprints / Repetitions (105-115% vVO2max, 5k pace - 24 s/km)
    final sprintSec = math.max(120.0, pace5k - 24.0);

    return CalculatedTrainingPaces(
      estimatedVo2Max: vo2max,
      vVo2MaxKmh: vVo2max,
      easy: CalculatedPaceZone(
        name: 'Easy Run',
        code: 'EASY',
        paceSecondsPerKm: easySec,
        minHrBpm: (maxHr * 0.65).round(),
        maxHrBpm: (maxHr * 0.75).round(),
        physiologicalPurpose: 'Aerobní báze, hustota kapilár a regenerace',
      ),
      longRun: CalculatedPaceZone(
        name: 'Long Run',
        code: 'LONG',
        paceSecondsPerKm: longSec,
        minHrBpm: (maxHr * 0.70).round(),
        maxHrBpm: (maxHr * 0.78).round(),
        physiologicalPurpose:
            'Oxidace tuků, glykogenová kapacita a mentální odolnost',
      ),
      marathon: CalculatedPaceZone(
        name: 'Marathon Pace',
        code: 'MARA',
        paceSecondsPerKm: marathonSec,
        minHrBpm: (maxHr * 0.78).round(),
        maxHrBpm: (maxHr * 0.84).round(),
        physiologicalPurpose: 'Ustálený aerobní stav a energetická efektivita',
      ),
      tempo: CalculatedPaceZone(
        name: 'Tempo (LT2)',
        code: 'TEMPO',
        paceSecondsPerKm: tempoSec,
        minHrBpm: (maxHr * 0.85).round(),
        maxHrBpm: (maxHr * 0.89).round(),
        physiologicalPurpose:
            'Posun laktátového prahu (MLSS) a clearance laktátu',
      ),
      intervals: CalculatedPaceZone(
        name: 'Intervaly (VO2max)',
        code: 'INT',
        paceSecondsPerKm: intervalSec,
        minHrBpm: (maxHr * 0.90).round(),
        maxHrBpm: (maxHr * 0.96).round(),
        physiologicalPurpose:
            'Maximální spotřeba kyslíku a minutový objem srdeční',
      ),
      sprints: CalculatedPaceZone(
        name: 'Sprinty / Repetice',
        code: 'SPRINT',
        paceSecondsPerKm: sprintSec,
        minHrBpm: (maxHr * 0.95).round(),
        maxHrBpm: maxHr.round(),
        physiologicalPurpose:
            'Neuromuskulární koordinace, rekrutace rychlých vláken',
      ),
    );
  }

  /// Generates and persists the full multi-week plan
  Future<QuickPlanGeneratedSummary> generateAndSavePlan({
    required QuickPlanGoal goal,
    required int totalWeeks, // 8, 12, or 16
    required int daysPerWeek, // 3, 4, or 5
    double? current5kTimeSeconds, // e.g. 1470s = 24:30
    double? startingWeeklyKm,
    double restingHr = 55.0,
    bool scheduleTestRunWeek1 = false,
    DateTime? startDate,
  }) async {
    final effectiveStartDate = startDate ?? DateTime.now();
    final startMonday = effectiveStartDate.subtract(
      Duration(days: effectiveStartDate.weekday - 1),
    );
    final targetDate = startMonday.add(Duration(days: totalWeeks * 7));

    // Default baseline 5k time is 25:00 (1500s) if test run is scheduled
    final baseline5kSec =
        (current5kTimeSeconds != null && current5kTimeSeconds > 0)
        ? current5kTimeSeconds
        : 1500.0;

    final paces = calculate6TrainingPaces(
      current5kTimeSeconds: baseline5kSec,
      restingHr: restingHr,
    );

    // Calculate phase distribution
    final int baseWeeks = (totalWeeks * 0.35).round();
    final int buildWeeks = (totalWeeks * 0.35).round();
    final int taperWeeks = totalWeeks >= 12 ? 2 : 1;

    final List<QuickPlanSummaryWeek> summaryWeeks = [];
    final List<WeeklyPlan> generatedPlans = [];

    // Calibrated weekly volume from user slider when supplied, else goal default
    double currentWeeklyMileage =
        (startingWeeklyKm != null && startingWeeklyKm > 0)
        ? startingWeeklyKm.clamp(10.0, 140.0)
        : _calculateStartingMileage(goal, daysPerWeek);

    for (int w = 1; w <= totalWeeks; w++) {
      final weekStart = startMonday.add(Duration(days: (w - 1) * 7));

      // Phase determination
      final PlanTrainingPhase phase;
      if (w <= baseWeeks) {
        phase = PlanTrainingPhase.base;
      } else if (w <= baseWeeks + buildWeeks) {
        phase = PlanTrainingPhase.build;
      } else if (w <= totalWeeks - taperWeeks) {
        phase = PlanTrainingPhase.peak;
      } else {
        phase = PlanTrainingPhase.taper;
      }

      // Deload week rule: every 4th week is Deload (-25% volume)
      final bool isDeload = (w % 4 == 0) && (phase != PlanTrainingPhase.taper);

      // Volume calculation
      if (phase == PlanTrainingPhase.taper) {
        final taperProgress = (w - (totalWeeks - taperWeeks)) / taperWeeks;
        currentWeeklyMileage *= (1.0 - (0.25 * taperProgress));
      } else if (isDeload) {
        currentWeeklyMileage *= 0.75; // -25% volume for recovery
      } else if (w > 1) {
        currentWeeklyMileage *=
            1.07; // Safe progressive overload (+7% per week)
      }

      final weekVolume = double.parse(currentWeeklyMileage.toStringAsFixed(1));

      // Generate the workouts for this week
      final workouts = _generateWeekWorkouts(
        weekNumber: w,
        weekStartDate: weekStart,
        goal: goal,
        phase: phase,
        isDeload: isDeload,
        daysPerWeek: daysPerWeek,
        weeklyVolumeKm: weekVolume,
        paces: paces,
        isWeek1TestRun: (w == 1 && scheduleTestRunWeek1),
      );

      final weeklyPlan = WeeklyPlan(
        id: 'quick_plan_${goal.name}_w$w',
        name: '${phase.displayName}${isDeload ? " • Deload (-25%)" : ""}',
        weekStartDate: weekStart,
        workouts: workouts,
        totalPlannedDistance: weekVolume,
        totalPlannedDuration: Duration(minutes: (weekVolume * 5.5).round()),
      );

      generatedPlans.add(weeklyPlan);
      summaryWeeks.add(
        QuickPlanSummaryWeek(
          weekNumber: w,
          phase: phase,
          isDeloadWeek: isDeload,
          targetVolumeKm: weekVolume,
          workoutCount: workouts.length,
        ),
      );
    }

    // Save all generated weeks in a single Hive write
    await _planService.saveWeeklyPlansBatch(generatedPlans);

    return QuickPlanGeneratedSummary(
      planId: 'plan_${DateTime.now().millisecondsSinceEpoch}',
      goal: goal,
      totalWeeks: totalWeeks,
      daysPerWeek: daysPerWeek,
      startDate: startMonday,
      targetDate: targetDate,
      paces: paces,
      weeks: summaryWeeks,
      weeklyPlans: generatedPlans,
    );
  }

  double _calculateStartingMileage(QuickPlanGoal goal, int days) {
    switch (goal) {
      case QuickPlanGoal.fiveK:
        return days == 3 ? 18.0 : (days == 4 ? 24.0 : 30.0);
      case QuickPlanGoal.tenK:
        return days == 3 ? 24.0 : (days == 4 ? 32.0 : 40.0);
      case QuickPlanGoal.halfMarathon:
        return days == 3 ? 30.0 : (days == 4 ? 40.0 : 48.0);
      case QuickPlanGoal.marathon:
        return days == 3 ? 42.0 : (days == 4 ? 52.0 : 64.0);
      case QuickPlanGoal.fitnessSpeed:
        return days == 3 ? 15.0 : (days == 4 ? 22.0 : 28.0);
    }
  }

  List<PlannedWorkout> _generateWeekWorkouts({
    required int weekNumber,
    required DateTime weekStartDate,
    required QuickPlanGoal goal,
    required PlanTrainingPhase phase,
    required bool isDeload,
    required int daysPerWeek,
    required double weeklyVolumeKm,
    required CalculatedTrainingPaces paces,
    required bool isWeek1TestRun,
  }) {
    final List<PlannedWorkout> result = [];

    // Long run proportion: ~35% of weekly volume
    final longRunDist = double.parse(
      (weeklyVolumeKm * (goal == QuickPlanGoal.marathon ? 0.38 : 0.32))
          .clamp(5.0, 36.0)
          .toStringAsFixed(1),
    );
    final remainingVolume = math.max(4.0, weeklyVolumeKm - longRunDist);
    final perWorkoutVolume = double.parse(
      (remainingVolume / (daysPerWeek - 1)).clamp(3.0, 18.0).toStringAsFixed(1),
    );

    if (daysPerWeek == 3) {
      // 3 Days: Tue (Quality), Thu (Tempo/Easy), Sun (Long Run)
      // 1. Tuesday: Intervals / Benchmark
      if (isWeek1TestRun) {
        result.add(
          _buildTestRunWorkout(weekStartDate.add(const Duration(days: 1))),
        );
      } else {
        result.add(
          _buildIntervalWorkout(
            date: weekStartDate.add(const Duration(days: 1)),
            phase: phase,
            isDeload: isDeload,
            distKm: perWorkoutVolume,
            paces: paces,
          ),
        );
      }

      // 2. Thursday: Tempo / Threshold
      result.add(
        _buildTempoWorkout(
          date: weekStartDate.add(const Duration(days: 3)),
          distKm: perWorkoutVolume,
          paces: paces,
          isDeload: isDeload,
        ),
      );

      // 3. Sunday: Long Run
      result.add(
        _buildLongRunWorkout(
          date: weekStartDate.add(const Duration(days: 6)),
          distKm: longRunDist,
          paces: paces,
          isDeload: isDeload,
        ),
      );
    } else if (daysPerWeek == 4) {
      // 4 Days: Tue (Easy), Wed (Intervals), Fri (Tempo), Sun (Long)
      // 1. Tuesday: Easy Run
      result.add(
        _buildEasyWorkout(
          date: weekStartDate.add(const Duration(days: 1)),
          distKm: perWorkoutVolume,
          paces: paces,
        ),
      );

      // 2. Wednesday: Intervals
      if (isWeek1TestRun) {
        result.add(
          _buildTestRunWorkout(weekStartDate.add(const Duration(days: 2))),
        );
      } else {
        result.add(
          _buildIntervalWorkout(
            date: weekStartDate.add(const Duration(days: 2)),
            phase: phase,
            isDeload: isDeload,
            distKm: perWorkoutVolume,
            paces: paces,
          ),
        );
      }

      // 3. Friday: Tempo
      result.add(
        _buildTempoWorkout(
          date: weekStartDate.add(const Duration(days: 4)),
          distKm: perWorkoutVolume,
          paces: paces,
          isDeload: isDeload,
        ),
      );

      // 4. Sunday: Long Run
      result.add(
        _buildLongRunWorkout(
          date: weekStartDate.add(const Duration(days: 6)),
          distKm: longRunDist,
          paces: paces,
          isDeload: isDeload,
        ),
      );
    } else {
      // 5 Days: Mon (Recovery), Tue (Intervals), Thu (Tempo), Sat (Easy), Sun (Long)
      result.add(
        _buildRecoveryWorkout(
          date: weekStartDate,
          distKm: perWorkoutVolume * 0.8,
          paces: paces,
        ),
      );

      if (isWeek1TestRun) {
        result.add(
          _buildTestRunWorkout(weekStartDate.add(const Duration(days: 1))),
        );
      } else {
        result.add(
          _buildIntervalWorkout(
            date: weekStartDate.add(const Duration(days: 1)),
            phase: phase,
            isDeload: isDeload,
            distKm: perWorkoutVolume,
            paces: paces,
          ),
        );
      }

      result.add(
        _buildTempoWorkout(
          date: weekStartDate.add(const Duration(days: 3)),
          distKm: perWorkoutVolume,
          paces: paces,
          isDeload: isDeload,
        ),
      );

      result.add(
        _buildEasyWorkout(
          date: weekStartDate.add(const Duration(days: 5)),
          distKm: perWorkoutVolume,
          paces: paces,
        ),
      );

      result.add(
        _buildLongRunWorkout(
          date: weekStartDate.add(const Duration(days: 6)),
          distKm: longRunDist,
          paces: paces,
          isDeload: isDeload,
        ),
      );
    }

    return result;
  }

  PlannedWorkout _buildTestRunWorkout(DateTime date) {
    return PlannedWorkout(
      id: 'test_run_${date.millisecondsSinceEpoch}',
      day: WeekDay.values[date.weekday - 1],
      type: TrainingType.race,
      title: '5 km Benchmark Test',
      description:
          'Rozklus 1.5 km, poté ostrý test na 5 km pro kalibraci všech tréninkových temp, výklus 1 km.',
      plannedDistance: 7.5,
      targetPaceSeconds: 300.0,
      intervals: [
        IntervalSegment(distance: 1.5, paceSeconds: 360, restSeconds: 120),
        IntervalSegment(distance: 5.0, paceSeconds: 280, restSeconds: 0),
        IntervalSegment(distance: 1.0, paceSeconds: 380, restSeconds: 0),
      ],
    );
  }

  PlannedWorkout _buildIntervalWorkout({
    required DateTime date,
    required PlanTrainingPhase phase,
    required bool isDeload,
    required double distKm,
    required CalculatedTrainingPaces paces,
  }) {
    final reps = isDeload ? 4 : (phase == PlanTrainingPhase.peak ? 6 : 5);
    final workDist = 1.0; // 1000m
    final pace = paces.intervals.paceSecondsPerKm;

    final List<IntervalSegment> segments = [];
    for (int i = 0; i < reps; i++) {
      segments.add(
        IntervalSegment(
          distance: workDist,
          paceSeconds: pace.round(),
          restSeconds: 90,
        ),
      );
    }

    return PlannedWorkout(
      id: 'interval_${date.millisecondsSinceEpoch}',
      day: WeekDay.values[date.weekday - 1],
      type: TrainingType.intervals,
      title: '$reps× 1000m VO2max úseky',
      description:
          'Rozklus 1.5 km + $reps× 1000m v tempu ${paces.intervals.formattedPace} (meziklus 90s) + výklus 1.2 km.',
      plannedDistance: (reps * 1.0) + 2.7,
      targetPaceSeconds: pace,
      intervals: segments,
    );
  }

  PlannedWorkout _buildTempoWorkout({
    required DateTime date,
    required double distKm,
    required CalculatedTrainingPaces paces,
    required bool isDeload,
  }) {
    final tempoDist = isDeload ? (distKm * 0.6) : (distKm * 0.7);
    return PlannedWorkout(
      id: 'tempo_${date.millisecondsSinceEpoch}',
      day: WeekDay.values[date.weekday - 1],
      type: TrainingType.tempoRun,
      title: 'Prahové tempo (Threshold LT2)',
      description:
          'Rozklus 1.5 km, poté ${tempoDist.toStringAsFixed(1)} km v prahovém tempu ${paces.tempo.formattedPace}, výklus 1.5 km.',
      plannedDistance: distKm,
      targetPaceSeconds: paces.tempo.paceSecondsPerKm,
    );
  }

  PlannedWorkout _buildEasyWorkout({
    required DateTime date,
    required double distKm,
    required CalculatedTrainingPaces paces,
  }) {
    return PlannedWorkout(
      id: 'easy_${date.millisecondsSinceEpoch}',
      day: WeekDay.values[date.weekday - 1],
      type: TrainingType.easyRun,
      title: 'Regenerační lehký běh (Zone 2)',
      description:
          '${distKm.toStringAsFixed(1)} km plynulý běh v konverzačním tempu ${paces.easy.formattedPace}.',
      plannedDistance: distKm,
      targetPaceSeconds: paces.easy.paceSecondsPerKm,
    );
  }

  PlannedWorkout _buildRecoveryWorkout({
    required DateTime date,
    required double distKm,
    required CalculatedTrainingPaces paces,
  }) {
    return PlannedWorkout(
      id: 'rec_${date.millisecondsSinceEpoch}',
      day: WeekDay.values[date.weekday - 1],
      type: TrainingType.recovery,
      title: 'Aktivní regenerace & výklus',
      description:
          '${distKm.toStringAsFixed(1)} km velmi lehký klus pro vyplavení únavy.',
      plannedDistance: distKm,
      targetPaceSeconds: paces.easy.paceSecondsPerKm + 30.0,
    );
  }

  PlannedWorkout _buildLongRunWorkout({
    required DateTime date,
    required double distKm,
    required CalculatedTrainingPaces paces,
    required bool isDeload,
  }) {
    return PlannedWorkout(
      id: 'long_${date.millisecondsSinceEpoch}',
      day: WeekDay.values[date.weekday - 1],
      type: TrainingType.longRun,
      title: 'Vytrvalostní dlouhý běh (Aerobic Base)',
      description:
          '${distKm.toStringAsFixed(1)} km v rovnoměrném tempu ${paces.longRun.formattedPace}. Důraz na tukový metabolismus a doplňování tekutin.',
      plannedDistance: distKm,
      targetPaceSeconds: paces.longRun.paceSecondsPerKm,
    );
  }
}
