import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../localization/app_strings.dart';
import '../../models/training_plan.dart';
import '../../models/training_session.dart';
import '../security/secure_storage_service.dart';

/// Runna-inspired life modes that safely adapt a weekly plan without losing structure.
enum PlanLifeMode {
  normal,
  illness,
  injury,
  vacation,
  taperBoost;

  String get czechLabel {
    switch (this) {
      case PlanLifeMode.normal:
        return 'Normální';
      case PlanLifeMode.illness:
        return 'Nemoc';
      case PlanLifeMode.injury:
        return 'Zranění';
      case PlanLifeMode.vacation:
        return 'Dovolená';
      case PlanLifeMode.taperBoost:
        return 'Ladění (Taper)';
    }
  }

  String get czechDescription {
    switch (this) {
      case PlanLifeMode.normal:
        return 'Standardní progrese podle cílového závodu.';
      case PlanLifeMode.illness:
        return 'Vypne intenzitu, nastaví klid a bezpečný návrat.';
      case PlanLifeMode.injury:
        return 'Nahradí dopadové běhy šetrnou regenerací a mobilitou.';
      case PlanLifeMode.vacation:
        return 'Zkrátí objem o 30 % pro udržení kondice na cestách.';
      case PlanLifeMode.taperBoost:
        return 'Sníží objem o 25 % při zachování krátkých rovinek.';
    }
  }

  String get localizedLabel {
    switch (this) {
      case PlanLifeMode.normal:
        return 'Normal'.tr();
      case PlanLifeMode.illness:
        return 'Illness'.tr();
      case PlanLifeMode.injury:
        return 'Injury'.tr();
      case PlanLifeMode.vacation:
        return 'Vacation'.tr();
      case PlanLifeMode.taperBoost:
        return 'Taper'.tr();
    }
  }

  String get localizedDescription {
    switch (this) {
      case PlanLifeMode.normal:
        return 'Standard progression toward your goal race.'.tr();
      case PlanLifeMode.illness:
        return 'Disables intensity, prioritizes rest and safe return.'.tr();
      case PlanLifeMode.injury:
        return 'Replaces impact runs with gentle recovery and mobility.'.tr();
      case PlanLifeMode.vacation:
        return 'Reduces volume by 30% to maintain fitness while traveling.'
            .tr();
      case PlanLifeMode.taperBoost:
        return 'Reduces volume by 25% while keeping short strides.'.tr();
    }
  }
}

@immutable
class PlanLifeModeState {
  final PlanLifeMode mode;
  final DateTime startedAt;
  final DateTime? untilDate;
  final String? note;

  const PlanLifeModeState({
    required this.mode,
    required this.startedAt,
    this.untilDate,
    this.note,
  });

  factory PlanLifeModeState.normal() =>
      PlanLifeModeState(mode: PlanLifeMode.normal, startedAt: DateTime.now());

  Map<String, dynamic> toJson() => {
    'mode': mode.name,
    'startedAt': startedAt.toIso8601String(),
    if (untilDate != null) 'untilDate': untilDate!.toIso8601String(),
    if (note != null) 'note': note,
  };

  factory PlanLifeModeState.fromJson(Map<String, dynamic> json) {
    return PlanLifeModeState(
      mode: PlanLifeMode.values.firstWhere(
        (m) => m.name == json['mode'],
        orElse: () => PlanLifeMode.normal,
      ),
      startedAt: json['startedAt'] != null
          ? DateTime.parse(json['startedAt'] as String)
          : DateTime.now(),
      untilDate: json['untilDate'] != null
          ? DateTime.tryParse(json['untilDate'] as String)
          : null,
      note: json['note'] as String?,
    );
  }
}

@immutable
class PaceInsightRecommendation {
  final bool shouldAdjust;
  final int suggestedDeltaSecPerKm;
  final String headlineCzech;
  final String reasonCzech;
  final String? _localizedHeadlineOverride;
  final String? _localizedReasonOverride;
  final double confidence;

  const PaceInsightRecommendation({
    required this.shouldAdjust,
    required this.suggestedDeltaSecPerKm,
    required this.headlineCzech,
    required this.reasonCzech,
    required this.confidence,
    String? localizedHeadlineOverride,
    String? localizedReasonOverride,
  }) : _localizedHeadlineOverride = localizedHeadlineOverride,
       _localizedReasonOverride = localizedReasonOverride;

  String get localizedHeadline => _localizedHeadlineOverride ?? headlineCzech;
  String get localizedReason => _localizedReasonOverride ?? reasonCzech;
}

@immutable
class ClosedLoopDailyDirective {
  final String action; // proceed | modify_easy | swap_recovery | push_harder
  final String titleCzech;
  final String reasonCzech;
  final double recommendedIntensityFactor;
  final String nutritionSyncHint;

  const ClosedLoopDailyDirective({
    required this.action,
    required this.titleCzech,
    required this.reasonCzech,
    required this.recommendedIntensityFactor,
    required this.nutritionSyncHint,
  });
}

/// Companion service unifying Runna-style Life Modes & Pace Insights with
/// RunCyra's Closed-Loop Recovery, Gym Fatigue, and RED-S Nutrition signals.
class AdaptivePlanCompanionService {
  AdaptivePlanCompanionService._();
  static final AdaptivePlanCompanionService instance =
      AdaptivePlanCompanionService._();

  static const String _lifeModePrefKey = 'runcyra_plan_life_mode_v1';
  static const String _paceAdjustmentPrefKey = 'runcyra_pace_insight_state_v1';

  String? _cachedLifeModeRaw;
  PlanLifeModeState? _cachedLifeMode;
  String? _cachedPaceStateRaw;
  Map<String, dynamic>? _cachedPaceState;

  void clearCache() {
    _cachedLifeModeRaw = null;
    _cachedLifeMode = null;
    _cachedPaceStateRaw = null;
    _cachedPaceState = null;
  }

  Future<PlanLifeModeState> getLifeMode() async {
    final epoch = SecureStorageService.instance.clearEpoch;
    final raw = await SecureStorageService.instance.getStringMigrated(
      _lifeModePrefKey,
    );
    if (epoch != SecureStorageService.instance.clearEpoch) {
      return PlanLifeModeState.normal();
    }
    if (raw == null || raw.isEmpty) {
      _cachedLifeModeRaw = null;
      _cachedLifeMode = null;
      return PlanLifeModeState.normal();
    }
    if (_cachedLifeMode != null && _cachedLifeModeRaw == raw) {
      return _cachedLifeMode!;
    }
    try {
      final parsed = PlanLifeModeState.fromJson(
        Map<String, dynamic>.from(jsonDecode(raw) as Map),
      );
      _cachedLifeModeRaw = raw;
      _cachedLifeMode = parsed;
      return parsed;
    } catch (_) {
      return PlanLifeModeState.normal();
    }
  }

  Future<void> setLifeMode(PlanLifeModeState state) async {
    final epoch = SecureStorageService.instance.clearEpoch;
    final encoded = jsonEncode(state.toJson());
    await SecureStorageService.instance.putAndPurgeLegacy(
      _lifeModePrefKey,
      encoded,
      expectedEpoch: epoch,
    );
    if (epoch != SecureStorageService.instance.clearEpoch) return;
    _cachedLifeModeRaw = encoded;
    _cachedLifeMode = state;
  }

  Future<Map<String, dynamic>> _readPaceInsightState({
    SharedPreferences? prefs,
  }) async {
    final resolvedPrefs = prefs ?? await SharedPreferences.getInstance();
    final raw = resolvedPrefs.getString(_paceAdjustmentPrefKey);
    if (raw == null || raw.isEmpty) {
      _cachedPaceStateRaw = null;
      _cachedPaceState = const <String, dynamic>{};
      return <String, dynamic>{};
    }
    if (_cachedPaceState != null && _cachedPaceStateRaw == raw) {
      return Map<String, dynamic>.from(_cachedPaceState!);
    }
    try {
      final parsed = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      _cachedPaceStateRaw = raw;
      _cachedPaceState = Map<String, dynamic>.from(parsed);
      return parsed;
    } catch (_) {
      return <String, dynamic>{};
    }
  }

  Future<int> getAppliedPaceDeltaSecPerKm() async {
    final state = await _readPaceInsightState();
    return (state['appliedDeltaSecPerKm'] as num?)?.toInt() ?? 0;
  }

  Future<int?> getDismissedPaceDeltaSecPerKm() async {
    final state = await _readPaceInsightState();
    return (state['dismissedDeltaSecPerKm'] as num?)?.toInt();
  }

  Future<void> applyPaceInsightDelta(int deltaSecPerKm) async {
    final prefs = await SharedPreferences.getInstance();
    final state = await _readPaceInsightState(prefs: prefs);
    state['appliedDeltaSecPerKm'] = deltaSecPerKm;
    state.remove('dismissedDeltaSecPerKm');
    state['updatedAt'] = DateTime.now().toIso8601String();
    final encoded = jsonEncode(state);
    await prefs.setString(_paceAdjustmentPrefKey, encoded);
    _cachedPaceStateRaw = encoded;
    _cachedPaceState = Map<String, dynamic>.from(state);
  }

  Future<void> dismissPaceInsightDelta(int deltaSecPerKm) async {
    final prefs = await SharedPreferences.getInstance();
    final state = await _readPaceInsightState(prefs: prefs);
    state['dismissedDeltaSecPerKm'] = deltaSecPerKm;
    state['updatedAt'] = DateTime.now().toIso8601String();
    final encoded = jsonEncode(state);
    await prefs.setString(_paceAdjustmentPrefKey, encoded);
    _cachedPaceStateRaw = encoded;
    _cachedPaceState = Map<String, dynamic>.from(state);
  }

  /// Applies a persisted pace calibration delta (in sec/km) across unfinished
  /// running workouts in [plan] without mutating already-completed sessions.
  WeeklyPlan applyPaceDeltaToWeekPlan(WeeklyPlan plan, int deltaSecPerKm) {
    if (deltaSecPerKm == 0) return plan;

    final sign = deltaSecPerKm > 0 ? '+' : '';
    final paceTag = '[Pace calibration: {sign}{delta} s/km]'.trWith({
      'sign': sign,
      'delta': deltaSecPerKm.toString(),
    });
    final tagPattern = RegExp(
      r'\s*\[(?:Pace calibration|Kalibrace tempa|Tempo-Kalibrierung|Calibración de ritmo):[^\]]*\]',
    );

    final adaptedWorkouts = plan.workouts.map((w) {
      if (w.isCompleted ||
          w.type == TrainingType.rest ||
          w.type == TrainingType.strength) {
        return w;
      }
      final isRunning =
          w.type == TrainingType.easyRun ||
          w.type == TrainingType.tempoRun ||
          w.type == TrainingType.intervals ||
          w.type == TrainingType.longRun ||
          w.type == TrainingType.recovery;
      if (!isRunning) return w;

      final distKm = w.plannedDistance;
      final Duration? adjustedDuration;
      if (distKm != null && distKm > 0) {
        final baseDuration =
            w.plannedDuration ?? Duration(minutes: (distKm * 5.5).round());
        final nextSec =
            (baseDuration.inSeconds + (distKm * deltaSecPerKm).round()).clamp(
              600,
              86400,
            );
        adjustedDuration = Duration(seconds: nextSec);
      } else {
        adjustedDuration = w.plannedDuration;
      }

      final cleanedDescription = (w.description ?? '')
          .replaceAll(tagPattern, '')
          .trim();
      final updatedDescription = cleanedDescription.isEmpty
          ? paceTag
          : '$cleanedDescription $paceTag';
      final nextTargetPace = w.targetPaceSeconds != null
          ? (w.targetPaceSeconds! + deltaSecPerKm).clamp(150.0, 600.0)
          : null;

      return w.copyWith(
        plannedDuration: adjustedDuration,
        targetPaceSeconds: nextTargetPace,
        description: updatedDescription,
      );
    }).toList();

    final newDur = adaptedWorkouts.fold<Duration>(
      Duration.zero,
      (sum, w) => sum + (w.plannedDuration ?? Duration.zero),
    );

    return plan.copyWith(
      workouts: adaptedWorkouts,
      totalPlannedDuration: newDur,
    );
  }

  /// Adapts [plan] cleanly according to [state] without mutating the original plan.
  WeeklyPlan applyLifeModeToWeekPlan(WeeklyPlan plan, PlanLifeModeState state) {
    if (state.mode == PlanLifeMode.normal) return plan;

    final adaptedWorkouts = plan.workouts.map((w) {
      if (w.isCompleted || w.type == TrainingType.rest) return w;

      switch (state.mode) {
        case PlanLifeMode.illness:
          return w.copyWith(
            type: TrainingType.rest,
            title: 'Rest & Recovery (Illness)'.tr(),
            plannedDistance: 0.0,
            plannedDuration: Duration.zero,
            description:
                'Illness mode: skip training, hydrate, and return after 48 h symptom-free.'
                    .tr(),
          );
        case PlanLifeMode.injury:
          final isRun =
              w.type == TrainingType.easyRun ||
              w.type == TrainingType.tempoRun ||
              w.type == TrainingType.intervals ||
              w.type == TrainingType.longRun;
          if (!isRun) return w;
          return w.copyWith(
            type: TrainingType.recovery,
            title: 'Gentle Mobility / Cycling'.tr(),
            plannedDistance: (w.plannedDistance ?? 5.0) * 0.4,
            plannedDuration: Duration(
              minutes: math.max(
                20,
                ((w.plannedDuration?.inMinutes ?? 40) * 0.6).round(),
              ),
            ),
            description:
                'Injury mode: no impact running — pain-free range of motion only.'
                    .tr(),
          );
        case PlanLifeMode.vacation:
          final trimmedDist = w.plannedDistance != null
              ? double.parse((w.plannedDistance! * 0.7).toStringAsFixed(1))
              : null;
          final trimmedDur = w.plannedDuration != null
              ? Duration(
                  minutes: math.max(
                    20,
                    (w.plannedDuration!.inMinutes * 0.7).round(),
                  ),
                )
              : null;
          final softenedType =
              (w.type == TrainingType.intervals ||
                  w.type == TrainingType.tempoRun)
              ? TrainingType.easyRun
              : w.type;
          return w.copyWith(
            type: softenedType,
            title: softenedType != w.type
                ? 'Maintenance Run (Vacation)'.tr()
                : w.title,
            plannedDistance: trimmedDist,
            plannedDuration: trimmedDur,
            description:
                '${w.description ?? ''} ${'[Vacation: -30% volume]'.tr()}'
                    .trim(),
          );
        case PlanLifeMode.taperBoost:
          final trimmedDist = w.plannedDistance != null
              ? double.parse((w.plannedDistance! * 0.75).toStringAsFixed(1))
              : null;
          return w.copyWith(
            plannedDistance: trimmedDist,
            description:
                '${w.description ?? ''} ${'[Taper: pre-race freshness]'.tr()}'
                    .trim(),
          );
        case PlanLifeMode.normal:
          return w;
      }
    }).toList();

    final newDist = adaptedWorkouts.fold<double>(
      0.0,
      (sum, w) => sum + (w.plannedDistance ?? 0.0),
    );
    final newDur = adaptedWorkouts.fold<Duration>(
      Duration.zero,
      (sum, w) => sum + (w.plannedDuration ?? Duration.zero),
    );

    return plan.copyWith(
      name: '${plan.name} (${state.mode.localizedLabel})',
      workouts: adaptedWorkouts,
      totalPlannedDistance: newDist,
      totalPlannedDuration: newDur,
    );
  }

  /// Adapts a full [CoachPlanBlueprint] in memory according to [state] without
  /// mutating baseline stored plans, so returning to [PlanLifeMode.normal]
  /// preserves the original schedule intact.
  CoachPlanBlueprint applyLifeModeToCoachPlan(
    CoachPlanBlueprint plan,
    PlanLifeModeState state,
  ) {
    if (state.mode == PlanLifeMode.normal) return plan;

    final adaptedWeeks = plan.weeks
        .map((week) => _applyLifeModeToCoachWeek(week, state))
        .toList();

    return CoachPlanBlueprint(
      generatedAt: plan.generatedAt,
      profile: plan.profile,
      snapshot: plan.snapshot,
      headline: '${plan.headline} (${state.mode.localizedLabel})',
      subheadline: plan.subheadline,
      currentPhase: plan.currentPhase,
      phaseSummary: '${plan.phaseSummary} • ${state.mode.localizedDescription}',
      insights: plan.insights,
      guardrails: plan.guardrails,
      knowledgeNotes: plan.knowledgeNotes,
      proUpgradeBuckets: plan.proUpgradeBuckets,
      weeks: adaptedWeeks,
    );
  }

  CoachWeek _applyLifeModeToCoachWeek(CoachWeek week, PlanLifeModeState state) {
    final adaptedDays = week.days.map((day) {
      final adaptedWorkouts = day.workouts
          .map((w) => _adaptCoachWorkout(w, state.mode))
          .toList();
      final adaptedSlots = day.slots
          .map(
            (slot) => CoachWorkoutSlot(
              partOfDay: slot.partOfDay,
              workout: _adaptCoachWorkout(slot.workout, state.mode),
            ),
          )
          .toList();
      final dayStrain = state.mode == PlanLifeMode.illness
          ? CoachStrain.off
          : (state.mode == PlanLifeMode.injury && day.strain != CoachStrain.off
                ? CoachStrain.low
                : day.strain);
      return CoachDayPlan(
        date: day.date,
        title: day.title,
        subtitle: day.subtitle,
        strain: dayStrain,
        workouts: adaptedWorkouts,
        slots: adaptedSlots,
        checkpoints: day.checkpoints,
      );
    }).toList();

    final runningKmTarget = state.mode == PlanLifeMode.illness
        ? 0.0
        : adaptedDays.fold<double>(0.0, (sum, day) {
            final workouts = day.slots.isEmpty
                ? day.workouts
                : day.slots.map((s) => s.workout).toList();
            return sum +
                workouts.fold<double>(
                  0.0,
                  (daySum, w) => daySum + (w.distanceKm ?? 0.0),
                );
          });

    return CoachWeek(
      startDate: week.startDate,
      phase: week.phase,
      theme: '${week.theme} (${state.mode.localizedLabel})',
      runningKmTarget: double.parse(runningKmTarget.toStringAsFixed(1)),
      cyclingHoursTarget: week.cyclingHoursTarget,
      strengthSessionsTarget: week.strengthSessionsTarget,
      intensityDistribution: week.intensityDistribution,
      adaptationTargets: week.adaptationTargets,
      days: adaptedDays,
    );
  }

  CoachWorkout _adaptCoachWorkout(CoachWorkout w, PlanLifeMode mode) {
    if (w.type == TrainingType.rest || mode == PlanLifeMode.normal) {
      return w;
    }

    switch (mode) {
      case PlanLifeMode.illness:
        return CoachWorkout(
          id: w.id,
          title: 'Rest & Recovery (Illness)'.tr(),
          sport: 'Recovery'.tr(),
          type: TrainingType.rest,
          duration: Duration.zero,
          distanceKm: 0.0,
          intensityLabel: 'Rest'.tr(),
          strain: CoachStrain.off,
          isKeySession: false,
          objective:
              'Illness mode: skip training, hydrate, and return after 48 h symptom-free.'
                  .tr(),
          structure: 'Full rest and hydration'.tr(),
          executionCue: w.executionCue,
          fueling: w.fueling,
          fallback: w.fallback,
        );
      case PlanLifeMode.injury:
        final isRun =
            w.type == TrainingType.easyRun ||
            w.type == TrainingType.tempoRun ||
            w.type == TrainingType.intervals ||
            w.type == TrainingType.longRun;
        if (!isRun) return w;
        final scaledDist = w.distanceKm != null
            ? double.parse((w.distanceKm! * 0.4).toStringAsFixed(1))
            : null;
        return CoachWorkout(
          id: w.id,
          title: 'Gentle Mobility / Cycling'.tr(),
          sport: 'Mobility / Recovery'.tr(),
          type: TrainingType.recovery,
          duration: Duration(
            minutes: math.max(20, (w.duration.inMinutes * 0.6).round()),
          ),
          distanceKm: scaledDist,
          intensityLabel: 'Recovery'.tr(),
          strain: CoachStrain.low,
          isKeySession: false,
          objective:
              'Injury mode: no impact running — pain-free range of motion only.'
                  .tr(),
          structure: '20–35 min mobility or easy pain-free cycling'.tr(),
          executionCue: w.executionCue,
          fueling: w.fueling,
          fallback: w.fallback,
        );
      case PlanLifeMode.vacation:
        final scaledDist = w.distanceKm != null
            ? double.parse((w.distanceKm! * 0.7).toStringAsFixed(1))
            : null;
        final scaledDur = Duration(
          minutes: math.max(20, (w.duration.inMinutes * 0.7).round()),
        );
        final softened =
            w.type == TrainingType.intervals || w.type == TrainingType.tempoRun;
        return CoachWorkout(
          id: w.id,
          title: softened ? 'Maintenance Run (Vacation)'.tr() : w.title,
          sport: w.sport,
          type: softened ? TrainingType.easyRun : w.type,
          duration: scaledDur,
          distanceKm: scaledDist,
          intensityLabel: softened ? 'Z2 Easy'.tr() : w.intensityLabel,
          strain: softened ? CoachStrain.low : w.strain,
          isKeySession: softened ? false : w.isKeySession,
          objective: '${w.objective} ${'[Vacation: -30% volume]'.tr()}'.trim(),
          structure: w.structure,
          executionCue: w.executionCue,
          fueling: w.fueling,
          fallback: w.fallback,
        );
      case PlanLifeMode.taperBoost:
        final scaledDist = w.distanceKm != null
            ? double.parse((w.distanceKm! * 0.75).toStringAsFixed(1))
            : null;
        final scaledDur = Duration(
          minutes: math.max(20, (w.duration.inMinutes * 0.8).round()),
        );
        return CoachWorkout(
          id: w.id,
          title: w.title,
          sport: w.sport,
          type: w.type,
          duration: scaledDur,
          distanceKm: scaledDist,
          intensityLabel: w.intensityLabel,
          strain: w.strain,
          isKeySession: w.isKeySession,
          objective: '${w.objective} ${'[Taper: pre-race freshness]'.tr()}'
              .trim(),
          structure: w.structure,
          executionCue: w.executionCue,
          fueling: w.fueling,
          fallback: w.fallback,
        );
      case PlanLifeMode.normal:
        return w;
    }
  }

  /// Evaluates running sessions to detect sustained pace progression or overload.
  PaceInsightRecommendation evaluatePaceInsights(
    List<TrainingSession> sessions,
  ) {
    final runs =
        sessions
            .where(
              (s) =>
                  s.activityType.isRunningLike &&
                  s.distance >= 3.0 &&
                  s.averagePaceSecondsPerKm != null &&
                  s.averagePaceSecondsPerKm! > 150 &&
                  s.averagePaceSecondsPerKm! < 600,
            )
            .toList()
          ..sort((a, b) => b.dateTime.compareTo(a.dateTime));

    if (runs.length < 6) {
      return PaceInsightRecommendation(
        shouldAdjust: false,
        suggestedDeltaSecPerKm: 0,
        headlineCzech: 'Sbíráme data pro kalibraci tempa',
        reasonCzech:
            'Potřebuješ alespoň 6 běhů nad 3 km pro vyhodnocení trendu.',
        localizedHeadlineOverride: 'Collecting data for pace calibration'.tr(),
        localizedReasonOverride:
            'You need at least 6 runs over 3 km to evaluate the trend.'.tr(),
        confidence: 0.2,
      );
    }

    final recent = runs.take(3).toList();
    final baseline = runs.skip(3).take(4).toList();

    final recentAvgPace =
        recent.map((s) => s.averagePaceSecondsPerKm!).reduce((a, b) => a + b) /
        recent.length;
    final baseAvgPace =
        baseline
            .map((s) => s.averagePaceSecondsPerKm!)
            .reduce((a, b) => a + b) /
        baseline.length;

    final recentHrList = recent
        .where((s) => s.averageHeartRate != null)
        .map((s) => s.averageHeartRate!)
        .toList();
    final baseHrList = baseline
        .where((s) => s.averageHeartRate != null)
        .map((s) => s.averageHeartRate!)
        .toList();

    final recentHr = recentHrList.isEmpty
        ? null
        : recentHrList.reduce((a, b) => a + b) / recentHrList.length;
    final baseHr = baseHrList.isEmpty
        ? null
        : baseHrList.reduce((a, b) => a + b) / baseHrList.length;

    final paceDelta = recentAvgPace - baseAvgPace; // negative = faster

    if (paceDelta <= -6.0 &&
        (recentHr == null || baseHr == null || recentHr <= baseHr + 3.0)) {
      final speedUpSec = math.min(12, (-paceDelta * 0.7).round());
      return PaceInsightRecommendation(
        shouldAdjust: true,
        suggestedDeltaSecPerKm: -speedUpSec,
        headlineCzech: 'Forma roste: zrychli plán o $speedUpSec s/km',
        reasonCzech:
            'Poslední 3 běhy byly v průměru o ${(-paceDelta).round()} s/km rychlejší bez nárůstu tepu.',
        localizedHeadlineOverride: 'Fitness rising: speed up plan by {sec} s/km'
            .trWith({'sec': speedUpSec.toString()}),
        localizedReasonOverride:
            'Last 3 runs were on average {delta} s/km faster without heart rate drift.'
                .trWith({'delta': (-paceDelta).round().toString()}),
        confidence: 0.85,
      );
    }

    if (paceDelta >= 10.0 &&
        recentHr != null &&
        baseHr != null &&
        recentHr >= baseHr + 4.0) {
      return PaceInsightRecommendation(
        shouldAdjust: true,
        suggestedDeltaSecPerKm: 8,
        headlineCzech: 'Signál únavy: zpomal tempa o 8 s/km',
        reasonCzech:
            'Tempo zpomalilo a tepová frekvence vzrostla — doporučujeme odlehčit zóny.',
        localizedHeadlineOverride: 'Fatigue signal: slow paces by 8 s/km'.tr(),
        localizedReasonOverride:
            'Pace slowed while heart rate rose — we recommend easing zones.'
                .tr(),
        confidence: 0.8,
      );
    }

    return PaceInsightRecommendation(
      shouldAdjust: false,
      suggestedDeltaSecPerKm: 0,
      headlineCzech: 'Cílová tempa jsou v rovnováze',
      reasonCzech:
          'Tvé aktuální tempo i tepová odezva přesně odpovídají plánu.',
      localizedHeadlineOverride: 'Target paces are balanced'.tr(),
      localizedReasonOverride:
          'Your current pace and heart rate response match the plan.'.tr(),
      confidence: 0.75,
    );
  }

  /// Combines Life Mode + HRV Readiness + Gym Lower-Body Fatigue + RED-S into one daily decision.
  ClosedLoopDailyDirective evaluateClosedLoopDailyDirective({
    PlannedWorkout? todayWorkout,
    int? readinessScore,
    double lowerBodyFatigue = 0.0,
    bool isRedsRisk = false,
    PlanLifeModeState? lifeMode,
  }) {
    final activeMode = lifeMode?.mode ?? PlanLifeMode.normal;

    if (activeMode == PlanLifeMode.illness ||
        activeMode == PlanLifeMode.injury) {
      return ClosedLoopDailyDirective(
        action: 'swap_recovery',
        titleCzech: 'Active mode: {mode}'.trWith({
          'mode': activeMode.localizedLabel,
        }),
        reasonCzech: activeMode.localizedDescription,
        recommendedIntensityFactor: 0.3,
        nutritionSyncHint:
            'Keep protein high (1.8 g/kg) and stay hydrated for fast recovery.'
                .tr(),
      );
    }

    final isHardRunPlanned =
        todayWorkout != null &&
        (todayWorkout.type == TrainingType.intervals ||
            todayWorkout.type == TrainingType.tempoRun ||
            todayWorkout.type == TrainingType.longRun);

    if (isRedsRisk && isHardRunPlanned) {
      return ClosedLoopDailyDirective(
        action: 'modify_easy',
        titleCzech: 'Watch for energy deficit (RED-S)'.tr(),
        reasonCzech:
            'Top up carbs before today\'s quality session, or cut volume by 25%.'
                .tr(),
        recommendedIntensityFactor: 0.75,
        nutritionSyncHint: '+60 g complex carbs before training.'.tr(),
      );
    }

    if (lowerBodyFatigue >= 0.65 && isHardRunPlanned) {
      return ClosedLoopDailyDirective(
        action: 'swap_recovery',
        titleCzech: 'Heavy legs from strength training ({pct}%)'.trWith({
          'pct': (lowerBodyFatigue * 100).round().toString(),
        }),
        reasonCzech:
            'Swap today\'s {workout} for a 35–45 min easy Z2 jog and move quality to tomorrow.'
                .trWith({'workout': todayWorkout.title}),
        recommendedIntensityFactor: 0.65,
        nutritionSyncHint:
            'Prioritize 2.1 g/kg protein and magnesium for recovery.'.tr(),
      );
    }

    if (readinessScore != null && readinessScore < 45 && isHardRunPlanned) {
      return ClosedLoopDailyDirective(
        action: 'modify_easy',
        titleCzech: 'Low morning readiness ({score}%)'.trWith({
          'score': readinessScore.toString(),
        }),
        reasonCzech:
            'HRV and sleep indicate fatigue — lower today\'s intensity to easy Z2.'
                .tr(),
        recommendedIntensityFactor: 0.7,
        nutritionSyncHint:
            'Focus on electrolyte hydration and an early bedtime.'.tr(),
      );
    }

    if (readinessScore != null &&
        readinessScore >= 85 &&
        lowerBodyFatigue < 0.35 &&
        !isRedsRisk) {
      return ClosedLoopDailyDirective(
        action: 'push_harder',
        titleCzech: 'Green wave ({score}% readiness)'.trWith({
          'score': readinessScore.toString(),
        }),
        reasonCzech:
            'Legs are fresh and recovery is peak — ideal day for target paces or a PR.'
                .tr(),
        recommendedIntensityFactor: 1.05,
        nutritionSyncHint: 'Top up fast carbs 60–90 min before your session.'
            .tr(),
      );
    }

    return ClosedLoopDailyDirective(
      action: 'proceed',
      titleCzech: 'Plan is running on optimal track'.tr(),
      reasonCzech: 'Strength load, sleep, and energy intake are in balance.'
          .tr(),
      recommendedIntensityFactor: 1.0,
      nutritionSyncHint: 'Standard sports macros matched to today\'s workout.'
          .tr(),
    );
  }
}
