import 'dart:convert';
import 'package:flutter/foundation.dart';
import '../../models/training_plan.dart';
import '../analytics/sovereign_master_sports_science_engine_service.dart';
import '../security/secure_storage_service.dart';
import '../sync/wearable_workout_sync_service.dart';

enum RunningInjuryType {
  runnersKnee,
  shinSplints,
  achillesTendinopathy,
  plantarFasciitis,
  generalSprain,
}

extension RunningInjuryTypeExtension on RunningInjuryType {
  String get displayName {
    switch (this) {
      case RunningInjuryType.runnersKnee:
        return 'Bolest kolene (Běžecké koleno)';
      case RunningInjuryType.shinSplints:
        return 'Holení okostice (MTSS)';
      case RunningInjuryType.achillesTendinopathy:
        return 'Zánět achillovy šlachy';
      case RunningInjuryType.plantarFasciitis:
        return 'Plantární fasciitida (pata)';
      case RunningInjuryType.generalSprain:
        return 'Návrat po pauze / obecné přetížení';
    }
  }

  String get shortTag {
    switch (this) {
      case RunningInjuryType.runnersKnee:
        return 'Koleno';
      case RunningInjuryType.shinSplints:
        return 'Okostice';
      case RunningInjuryType.achillesTendinopathy:
        return 'Achilovka';
      case RunningInjuryType.plantarFasciitis:
        return 'Fasciitida';
      case RunningInjuryType.generalSprain:
        return 'Rekonvalescence';
    }
  }

  String get biomechanicalAdvice {
    switch (this) {
      case RunningInjuryType.runnersKnee:
        return 'Zvyš kadenci na 180 SPM a zkrať krok. Minimalizuješ tím tlak na patelofemorální kloub.';
      case RunningInjuryType.shinSplints:
        return 'Dopadej měkce pod těžiště těla. Vyhni se tvrdému asfaltu a prudkým seběhům.';
      case RunningInjuryType.achillesTendinopathy:
        return 'Běž přes střed chodidla (ne špičky). Po běhu zařaď excentrické spouštění na schodu.';
      case RunningInjuryType.plantarFasciitis:
        return 'Používej boty s dostatečnou podporou klenby a po běhu masíruj plosku míčkem.';
      case RunningInjuryType.generalSprain:
        return 'Hlídej si lehkost kroku a tepovou frekvenci v Zóně 1-2.';
    }
  }
}

enum RehabPhase {
  phase1, // 1 min jog / 1 min walk (total 20 min)
  phase2, // 2 min jog / 1 min walk (total 24 min)
  phase3, // 4 min jog / 1 min walk (total 25 min)
  phase4, // Continuous Easy 20-30 min
}

extension RehabPhaseExtension on RehabPhase {
  String get title {
    switch (this) {
      case RehabPhase.phase1:
        return 'Fáze 1: Šetrný start (1 min klus / 1 min chůze)';
      case RehabPhase.phase2:
        return 'Fáze 2: Subakutní adaptace (2 min klus / 1 min chůze)';
      case RehabPhase.phase3:
        return 'Fáze 3: Progresivní zátěž (4 min klus / 1 min chůze)';
      case RehabPhase.phase4:
        return 'Fáze 4: Souvislý běh (20–30 min Zone 2)';
    }
  }

  int get jogSeconds {
    switch (this) {
      case RehabPhase.phase1:
        return 60;
      case RehabPhase.phase2:
        return 120;
      case RehabPhase.phase3:
        return 240;
      case RehabPhase.phase4:
        return 1500;
    }
  }

  int get walkSeconds {
    switch (this) {
      case RehabPhase.phase1:
        return 60;
      case RehabPhase.phase2:
        return 60;
      case RehabPhase.phase3:
        return 60;
      case RehabPhase.phase4:
        return 0;
    }
  }

  int get repetitions {
    switch (this) {
      case RehabPhase.phase1:
        return 10; // 10 x 2 min = 20 min
      case RehabPhase.phase2:
        return 8; // 8 x 3 min = 24 min
      case RehabPhase.phase3:
        return 5; // 5 x 5 min = 25 min
      case RehabPhase.phase4:
        return 1;
    }
  }

  int get totalMinutes {
    switch (this) {
      case RehabPhase.phase1:
        return 20;
      case RehabPhase.phase2:
        return 24;
      case RehabPhase.phase3:
        return 25;
      case RehabPhase.phase4:
        return 25;
    }
  }
}

enum RehabPainAction { run, gentleStretching, rest }

class PreRunPainCheckResult {
  final int painScore; // 0-10
  final bool isClearedToRun;
  final RehabPainAction action;
  final String statusText;
  final String recommendation;
  final DateTime timestamp;

  const PreRunPainCheckResult({
    required this.painScore,
    required this.isClearedToRun,
    required this.action,
    required this.statusText,
    required this.recommendation,
    required this.timestamp,
  });

  Map<String, dynamic> toJson() => {
    'painScore': painScore,
    'isClearedToRun': isClearedToRun,
    'action': action.name,
    'statusText': statusText,
    'recommendation': recommendation,
    'timestamp': timestamp.toIso8601String(),
  };

  factory PreRunPainCheckResult.fromJson(Map<String, dynamic> json) {
    return PreRunPainCheckResult(
      painScore: json['painScore'] as int? ?? 0,
      isClearedToRun: json['isClearedToRun'] as bool? ?? true,
      action: RehabPainAction.values.firstWhere(
        (e) => e.name == json['action'],
        orElse: () => RehabPainAction.run,
      ),
      statusText: json['statusText'] as String? ?? '',
      recommendation: json['recommendation'] as String? ?? '',
      timestamp: json['timestamp'] != null
          ? DateTime.tryParse(json['timestamp'] as String) ?? DateTime.now()
          : DateTime.now(),
    );
  }
}

class RehabState {
  final bool isInRehab;
  final RunningInjuryType injuryType;
  final RehabPhase currentPhase;
  final int completedSessionsInPhase;
  final double currentWeekVolumeKm;
  final double previousWeekVolumeKm;
  final double currentCoupledAcwr;
  final PreRunPainCheckResult? lastPainCheck;

  const RehabState({
    required this.isInRehab,
    required this.injuryType,
    required this.currentPhase,
    required this.completedSessionsInPhase,
    required this.currentWeekVolumeKm,
    required this.previousWeekVolumeKm,
    required this.currentCoupledAcwr,
    this.lastPainCheck,
  });

  Map<String, dynamic> toJson() => {
    'isInRehab': isInRehab,
    'injuryType': injuryType.name,
    'currentPhase': currentPhase.name,
    'completedSessionsInPhase': completedSessionsInPhase,
    'currentWeekVolumeKm': currentWeekVolumeKm,
    'previousWeekVolumeKm': previousWeekVolumeKm,
    'currentCoupledAcwr': currentCoupledAcwr,
    'lastPainCheck': lastPainCheck?.toJson(),
  };

  factory RehabState.fromJson(Map<String, dynamic> json) {
    return RehabState(
      isInRehab: json['isInRehab'] as bool? ?? false,
      injuryType: RunningInjuryType.values.firstWhere(
        (e) => e.name == json['injuryType'],
        orElse: () => RunningInjuryType.runnersKnee,
      ),
      currentPhase: RehabPhase.values.firstWhere(
        (e) => e.name == json['currentPhase'],
        orElse: () => RehabPhase.phase1,
      ),
      completedSessionsInPhase: json['completedSessionsInPhase'] as int? ?? 0,
      currentWeekVolumeKm:
          (json['currentWeekVolumeKm'] as num?)?.toDouble() ?? 8.0,
      previousWeekVolumeKm:
          (json['previousWeekVolumeKm'] as num?)?.toDouble() ?? 7.5,
      currentCoupledAcwr:
          (json['currentCoupledAcwr'] as num?)?.toDouble() ?? 0.95,
      lastPainCheck: json['lastPainCheck'] != null
          ? PreRunPainCheckResult.fromJson(
              json['lastPainCheck'] as Map<String, dynamic>,
            )
          : null,
    );
  }
}

/// Service governing the scientific "Return to Running" rehabilitation protocol.
/// Features:
/// 1. Run-Walk Intervals progression (Phase 1 to Phase 4).
/// 2. Strict Gabbett ACWR ceiling: Weekly mileage never increases by > 8%.
/// 3. Pre-run morning pain check (0-10): Pain >= 4 recommends rest or gentle stretching.
class RehabPlanService {
  RehabPlanService._internal();
  static final RehabPlanService instance = RehabPlanService._internal();

  factory RehabPlanService() => instance;

  static const String _storageKey = 'runcyra_rehab_state_v1';

  /// Maximum allowed week-over-week volume increase in rehab: +8% (0.08)
  static const double maxWeeklyVolumeIncreaseRatio = 0.08;

  /// Evaluates morning pre-run pain score (0-10)
  PreRunPainCheckResult evaluatePainCheck(int painScore) {
    final clamped = painScore.clamp(0, 10);
    final now = DateTime.now();

    if (clamped >= 7) {
      return PreRunPainCheckResult(
        painScore: clamped,
        isClearedToRun: false,
        action: RehabPainAction.rest,
        statusText: 'VYSOKÁ BOLEST (Stupeň $clamped/10)',
        recommendation:
            'Běh je dnes přísně zakázán. Doporučujeme klidový režim, ledování/chlazení postiženého místa a konzultaci s fyzioterapeutem.',
        timestamp: now,
      );
    } else if (clamped >= 4) {
      return PreRunPainCheckResult(
        painScore: clamped,
        isClearedToRun: false,
        action: RehabPainAction.gentleStretching,
        statusText: 'ZVÝŠENÁ BOLEST (Stupeň $clamped/10)',
        recommendation:
            'Dnes raději neběhej. Vyměň běh za 20 minut jemného protahování, fasciální masáž rollerem a lehké posilování středu těla (core).',
        timestamp: now,
      );
    } else if (clamped >= 2) {
      return PreRunPainCheckResult(
        painScore: clamped,
        isClearedToRun: true,
        action: RehabPainAction.run,
        statusText: 'MÍRNÁ REAKCE (Stupeň $clamped/10)',
        recommendation:
            'Schváleno k běžeckému protokolu s opatrností. Dbej na lehký měkký došlap, drž kadenci 180 SPM a při jakémkoli zhoršení přejdi ihned do chůze.',
        timestamp: now,
      );
    } else {
      return PreRunPainCheckResult(
        painScore: clamped,
        isClearedToRun: true,
        action: RehabPainAction.run,
        statusText: 'BEZ BOLESTI (Stupeň $clamped/10)',
        recommendation:
            'Vynikající! Tkáň je klidná a připravená na adaptaci. Můžeš bezpečně absolvovat dnešní Run-Walk trénink.',
        timestamp: now,
      );
    }
  }

  /// Calculates max allowed weekly volume protecting against ACWR injury spike
  double calculateMaxSafeVolumeKm(double previousWeekVolumeKm) {
    if (previousWeekVolumeKm <= 0) return 10.0;
    final maxKm = previousWeekVolumeKm * (1.0 + maxWeeklyVolumeIncreaseRatio);
    return double.parse(maxKm.toStringAsFixed(1));
  }

  /// Calculates ACWR index using Sovereign Science Engine
  double calculateRehabAcwr({
    required double currentWeekMileage,
    required double previousWeeksAverageMileage,
  }) {
    if (previousWeeksAverageMileage <= 0) return 1.0;
    final stressResult =
        SovereignMasterSportsScienceEngineService.computeComprehensiveTrainingStress(
          durationSeconds: currentWeekMileage * 330.0,
          averageHeartRateBpm: 138.0,
          restingHeartRateBpm: 55.0,
          maxHeartRateBpm: 188.0,
          historicalCtl: previousWeeksAverageMileage * 10.0,
          historicalAtl: currentWeekMileage * 10.0,
        );
    return (stressResult['coupledAcwr'] as num).toDouble();
  }

  /// Generates a structured wearable workout for the current rehab phase
  WearableStructuredWorkout buildRehabWearableWorkout({
    required RunningInjuryType injuryType,
    required RehabPhase phase,
    DateTime? date,
  }) {
    final workoutDate = date ?? DateTime.now();
    final List<StructuredWorkoutStep> steps = [];

    // 1. Warm-up: 3 min walking (Zóna 1)
    steps.add(
      const StructuredWorkoutStep(
        id: 'rehab_warmup_walk',
        stepType: WorkoutStepType.warmup,
        name: 'Rozcvička chůzí',
        durationSeconds: 180,
        targetType: TargetType.heartRateZone,
        targetLow: 90,
        targetHigh: 120,
      ),
    );

    // 2. Run-Walk Intervals
    if (phase == RehabPhase.phase4) {
      // Continuous easy run
      steps.add(
        const StructuredWorkoutStep(
          id: 'rehab_continuous_jog',
          stepType: WorkoutStepType.interval,
          name: 'Souvislý klus (Zone 2)',
          durationSeconds: 1500, // 25 min
          targetType: TargetType.heartRateZone,
          targetLow: 120,
          targetHigh: 142,
          repeatCount: 1,
        ),
      );
    } else {
      final jogSec = phase.jogSeconds;
      final walkSec = phase.walkSeconds;
      final reps = phase.repetitions;

      steps.add(
        StructuredWorkoutStep(
          id: 'rehab_jog_step',
          stepType: WorkoutStepType.interval,
          name: 'Lehký klus (${jogSec ~/ 60}m)',
          durationSeconds: jogSec,
          targetType: TargetType.heartRateZone,
          targetLow: 125,
          targetHigh: 144,
          repeatCount: reps,
        ),
      );

      steps.add(
        StructuredWorkoutStep(
          id: 'rehab_walk_step',
          stepType: WorkoutStepType.recovery,
          name: 'Chůze regenerace (${walkSec}s)',
          durationSeconds: walkSec,
          targetType: TargetType.heartRateZone,
          targetLow: 95,
          targetHigh: 125,
          repeatCount: reps,
        ),
      );
    }

    // 3. Cool-down: 3 min gentle walking
    steps.add(
      const StructuredWorkoutStep(
        id: 'rehab_cooldown_walk',
        stepType: WorkoutStepType.cooldown,
        name: 'Závěrečná chůze & zklidnění',
        durationSeconds: 180,
        targetType: TargetType.heartRateZone,
        targetLow: 90,
        targetHigh: 115,
      ),
    );

    return WearableStructuredWorkout(
      id: 'rehab_${DateTime.now().millisecondsSinceEpoch}',
      title: 'Rehab Run-Walk: ${injuryType.shortTag}',
      description:
          '${phase.title}. Šetrný návrat po zranění. Důraz na techniku, kadenci 180 SPM a nulovou bolest.',
      sportType: TrainingType.recovery,
      scheduledDate: workoutDate,
      steps: steps,
    );
  }

  /// Loads persisted rehab state
  Future<RehabState> loadRehabState() async {
    try {
      await SecureStorageService.instance.init();
      final raw = SecureStorageService.instance.getString(_storageKey);
      if (raw != null) {
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        return RehabState.fromJson(decoded);
      }
    } catch (e) {
      debugPrint('[RehabPlanService] Failed to load rehab state: $e');
    }

    // Default starting state
    return const RehabState(
      isInRehab: false,
      injuryType: RunningInjuryType.runnersKnee,
      currentPhase: RehabPhase.phase1,
      completedSessionsInPhase: 0,
      currentWeekVolumeKm: 8.0,
      previousWeekVolumeKm: 7.5,
      currentCoupledAcwr: 0.94,
      lastPainCheck: null,
    );
  }

  /// Saves updated rehab state
  Future<void> saveRehabState(RehabState state) async {
    try {
      await SecureStorageService.instance.init();
      final jsonStr = jsonEncode(state.toJson());
      await SecureStorageService.instance.put(_storageKey, jsonStr);
    } catch (e) {
      debugPrint('[RehabPlanService] Failed to save rehab state: $e');
    }
  }

  /// Records pain check and persists
  Future<RehabState> recordPainCheck(int painScore) async {
    final currentState = await loadRehabState();
    final result = evaluatePainCheck(painScore);

    final updated = RehabState(
      isInRehab: currentState.isInRehab,
      injuryType: currentState.injuryType,
      currentPhase: currentState.currentPhase,
      completedSessionsInPhase: currentState.completedSessionsInPhase,
      currentWeekVolumeKm: currentState.currentWeekVolumeKm,
      previousWeekVolumeKm: currentState.previousWeekVolumeKm,
      currentCoupledAcwr: currentState.currentCoupledAcwr,
      lastPainCheck: result,
    );

    await saveRehabState(updated);
    return updated;
  }

  /// Activates a new rehabilitation journey
  Future<RehabState> activateRehabProgram({
    required RunningInjuryType injuryType,
    double initialStartingWeeklyVolumeKm = 6.0,
  }) async {
    final newState = RehabState(
      isInRehab: true,
      injuryType: injuryType,
      currentPhase: RehabPhase.phase1,
      completedSessionsInPhase: 0,
      currentWeekVolumeKm: initialStartingWeeklyVolumeKm,
      previousWeekVolumeKm: initialStartingWeeklyVolumeKm * 0.93,
      currentCoupledAcwr: 0.90,
      lastPainCheck: null,
    );

    await saveRehabState(newState);
    return newState;
  }
}
