import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/habit_models.dart';
import '../../models/nutrition_models.dart';
import '../../models/performance_center_snapshot.dart';
import '../../models/training_session.dart';
import '../../models/user_profile.dart';
import '../../models/wellness_functional_age.dart';
import '../../models/wellness_snapshot.dart';
import '../habits/habit_service.dart';
import '../nutrition/nutrition_service.dart';
import '../training/training_load_model.dart';
import '../training/training_service.dart';
import '../training/vo2max_estimation_service.dart';
import '../wellness/wellness_functional_age_service.dart';
import '../wellness/wellness_service.dart';

typedef _PerformanceAnalyticsInput = ({
  UserProfile profile,
  WellnessSnapshot snapshot,
  List<TrainingSession> sessions,
  DateTime referenceDate,
});

typedef _PerformanceAnalyticsOutput = ({
  WellnessFunctionalAgeInsight? functionalAgeInsight,
  TrainingLoadSnapshot loadSnapshot,
});

_PerformanceAnalyticsOutput _computePerformanceAnalyticsIsolate(
  _PerformanceAnalyticsInput input,
) {
  final functionalAgeInsight = const WellnessFunctionalAgeService().build(
    profile: input.profile,
    snapshot: input.snapshot,
    sessions: input.sessions,
    referenceDate: input.referenceDate,
    vo2Service: Vo2MaxEstimationService(),
  );
  final loadSnapshot = TrainingLoadModel.build(
    sessions: input.sessions,
    referenceDate: input.referenceDate,
    zoneConfig: input.profile.zoneConfig,
  );
  return (
    functionalAgeInsight: functionalAgeInsight,
    loadSnapshot: loadSnapshot,
  );
}

class PerformanceCenterService {
  PerformanceCenterService({
    WellnessService? wellnessService,
    TrainingService? trainingService,
    WellnessFunctionalAgeService? functionalAgeService,
    HabitService? habitService,
  }) : _wellnessService = wellnessService ?? WellnessService.instance,
       _trainingService = trainingService ?? TrainingService(),
       _functionalAgeService =
           functionalAgeService ?? const WellnessFunctionalAgeService(),
       _habitService = habitService ?? HabitService();

  final WellnessService _wellnessService;
  final TrainingService _trainingService;
  final WellnessFunctionalAgeService _functionalAgeService;
  final HabitService _habitService;
  final Vo2MaxEstimationService _vo2Service = Vo2MaxEstimationService();

  static PerformanceCenterSnapshot? _cachedSnapshot;
  static String? _cachedProfileKey;
  static DateTime? _cachedAt;
  static Future<PerformanceCenterSnapshot>? _inFlightBuild;
  static int _cacheEpoch = 0;
  static const Duration _cacheTtl = Duration(seconds: 60);

  static void clearCache() {
    _cacheEpoch++;
    _cachedSnapshot = null;
    _cachedProfileKey = null;
    _cachedAt = null;
    _inFlightBuild = null;
  }

  Future<PerformanceCenterSnapshot> build({
    required UserProfile profile,
    bool forceRefresh = false,
  }) {
    final profileKey = '${profile.name}:${profile.level}:${profile.totalXp}';
    if (!forceRefresh &&
        _cachedSnapshot != null &&
        _cachedProfileKey == profileKey &&
        _cachedAt != null &&
        DateTime.now().difference(_cachedAt!) < _cacheTtl) {
      return Future.value(_cachedSnapshot!);
    }
    if (!forceRefresh &&
        _inFlightBuild != null &&
        _cachedProfileKey == profileKey) {
      return _inFlightBuild!;
    }
    final epoch = _cacheEpoch;
    _cachedProfileKey = profileKey;
    final future = _computeBuild(profile: profile)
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

  Future<PerformanceCenterSnapshot> _computeBuild({
    required UserProfile profile,
  }) async {
    final stage1 = await Future.wait([
      SharedPreferences.getInstance(),
      _wellnessService.getSnapshot(),
      _wellnessService.getSources(),
      _trainingService.getAllTrainingSessions(),
      _habitService.getDashboardSnapshot(),
    ]);
    final prefs = stage1[0] as SharedPreferences;
    final rawWellnessSnapshot = stage1[1] as WellnessSnapshot;
    final wellnessSources = stage1[2] as List<WellnessSourceInfo>;
    final sessions = stage1[3] as List<TrainingSession>;
    final habitsSnapshot = stage1[4] as HabitsDashboardSnapshot;
    final nutritionService = NutritionService(prefs);

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final stage2 = await Future.wait([
      nutritionService.getMealEntries(date: today),
      nutritionService.getHydrationEntries(date: today),
      nutritionService.getGoals(),
      _buildJournalPulses(
        referenceDate: today,
        summaries: rawWellnessSnapshot.dailySummaries,
      ),
    ]);
    final mealEntries = stage2[0] as List<FoodEntry>;
    final hydrationEntries = stage2[1] as List<HydrationEntry>;
    final goals = stage2[2] as List<NutritionGoal>;
    final recentJournalPulses =
        stage2[3] as List<PerformanceCenterJournalPulse>;

    final wellnessSnapshot = _applySubjectiveAndAnnotationContext(
      rawWellnessSnapshot,
      latestCheckIn: habitsSnapshot.latestCheckIn,
      journalPulses: recentJournalPulses,
      today: today,
    );

    final todayMeals = mealEntries
        .where((entry) => _isSameDay(entry.timestamp, today))
        .toList();
    final todayHydration = hydrationEntries
        .where((entry) => _isSameDay(entry.timestamp, today))
        .toList();

    final bool useIsolate =
        sessions.isNotEmpty || wellnessSnapshot.dailySummaries.isNotEmpty;
    final analytics = useIsolate
        ? await compute(_computePerformanceAnalyticsIsolate, (
            profile: profile,
            snapshot: wellnessSnapshot,
            sessions: sessions,
            referenceDate: now,
          ))
        : (
            functionalAgeInsight: _functionalAgeService.build(
              profile: profile,
              snapshot: wellnessSnapshot,
              sessions: sessions,
              referenceDate: now,
              vo2Service: _vo2Service,
            ),
            loadSnapshot: TrainingLoadModel.build(
              sessions: sessions,
              referenceDate: now,
              zoneConfig: profile.zoneConfig,
            ),
          );
    final functionalAgeInsight = analytics.functionalAgeInsight;
    final loadSnapshot = analytics.loadSnapshot;

    final todaysLoad = _sumTss(loadSnapshot, (date) => _isSameDay(date, today));
    final rollingLoad = _sumTss(
      loadSnapshot,
      (date) => date.isAfter(today.subtract(const Duration(days: 7))),
    );

    // The athlete's own normal *training* day, in the same TSS units as
    // todaysLoad.
    //
    // Everything below used to compare an sRPE-style number against a 0-21
    // strain target, so a single ordinary session pinned load alignment at its
    // floor and saturated the body-energy penalty. It has to be a per-training-
    // day figure, not a per-calendar-day one: CTL averages rest days in, so
    // scoring a session against it would report every normal training day as
    // overshooting.
    final referenceDailyLoad = _referenceTrainingDayLoad(loadSnapshot);

    final calorieGoal = _goalFor(goals, MacroMetric.calories, fallback: 2400);
    final proteinGoal = _goalFor(goals, MacroMetric.protein, fallback: 160);
    final carbGoal = _goalFor(goals, MacroMetric.carbs, fallback: 260);
    final waterGoal = _goalFor(goals, MacroMetric.water, fallback: 3000);

    final calorieCurrent = todayMeals.fold<double>(
      0,
      (sum, entry) => sum + entry.calories,
    );
    final proteinCurrent = todayMeals.fold<double>(
      0,
      (sum, entry) => sum + entry.protein,
    );
    final carbCurrent = todayMeals.fold<double>(
      0,
      (sum, entry) => sum + entry.carbs,
    );
    final hydrationCurrent = todayHydration.fold<double>(
      0,
      (sum, entry) => sum + entry.amountMl,
    );

    final calorieProgress = _goalProgress(calorieCurrent, calorieGoal);
    final proteinProgress = _goalProgress(proteinCurrent, proteinGoal);
    final carbProgress = _goalProgress(carbCurrent, carbGoal);
    final hydrationProgress = _goalProgress(hydrationCurrent, waterGoal);

    final fuelScore = _scoreFromProgresses(<double>[
      calorieProgress,
      proteinProgress,
      carbProgress,
      hydrationProgress,
    ]);

    final loadAlignment = _buildLoadAlignment(
      todaysLoad: todaysLoad,
      strainTarget: wellnessSnapshot.strainTarget.target,
      referenceDailyLoad: referenceDailyLoad,
    );

    final bodyEnergy = _buildBodyEnergy(
      readiness: wellnessSnapshot.readinessScore,
      hydrationProgress: hydrationProgress,
      fuelScore: fuelScore,
      todaysLoad: todaysLoad,
      referenceDailyLoad: referenceDailyLoad,
    );

    final edgeScore =
        ((wellnessSnapshot.readinessScore * 0.36) +
                (wellnessSnapshot.confidence.score * 0.22) +
                (fuelScore * 0.22) +
                (loadAlignment * 0.20))
            .round()
            .clamp(0, 100);

    final metrics = <PerformanceCenterMetric>[
      PerformanceCenterMetric(
        label: 'Recovery',
        value: '${wellnessSnapshot.readinessScore}',
        unit: '/100',
        status: wellnessSnapshot.readinessTitle,
        summary: wellnessSnapshot.recoverySummary,
        progress: wellnessSnapshot.readinessScore / 100,
      ),
      PerformanceCenterMetric(
        label: 'Body Energy',
        value: '$bodyEnergy',
        unit: '/100',
        status: bodyEnergy >= 75
            ? 'Primed'
            : bodyEnergy >= 55
            ? 'Stable'
            : 'Fragile',
        summary:
            'A blended live signal from recovery, fuel, hydration, and today\'s load instead of sleep data alone.',
        progress: bodyEnergy / 100,
      ),
      PerformanceCenterMetric(
        label: 'Fuel Readiness',
        value: '$fuelScore',
        unit: '/100',
        status: fuelScore >= 75
            ? 'On target'
            : fuelScore >= 55
            ? 'Close'
            : 'Needs work',
        summary:
            'Combines calories, protein, carbs, and hydration so under-fuelling is obvious before it costs you quality.',
        progress: fuelScore / 100,
      ),
      PerformanceCenterMetric(
        label: 'Load Match',
        value: '$loadAlignment',
        unit: '/100',
        status: loadAlignment >= 75
            ? 'Aligned'
            : loadAlignment >= 55
            ? 'Watch closely'
            : 'Off target',
        summary:
            'Shows how tightly today\'s load matches the readiness-based target, instead of leaving strain disconnected from action.',
        progress: loadAlignment / 100,
      ),
    ];

    final callouts = _buildCallouts(
      snapshot: wellnessSnapshot,
      fuelScore: fuelScore,
      hydrationProgress: hydrationProgress,
      proteinProgress: proteinProgress,
      loadAlignment: loadAlignment,
      journalPulses: recentJournalPulses,
    );

    return PerformanceCenterSnapshot(
      generatedAt: now,
      edgeScore: edgeScore,
      edgeLabel: _edgeLabel(edgeScore),
      edgeSummary: _edgeSummary(
        edgeScore: edgeScore,
        bodyEnergy: bodyEnergy,
        loadAlignment: loadAlignment,
        fuelScore: fuelScore,
      ),
      bodyEnergy: bodyEnergy,
      loadAlignment: loadAlignment,
      fuelScore: fuelScore,
      connectedSources: wellnessSources
          .where((source) => source.isConnected)
          .length,
      metrics: metrics,
      callouts: callouts,
      journalPulses: recentJournalPulses,
      todaysTrainingLoad: todaysLoad,
      rollingTrainingLoad: rollingLoad,
      hydrationProgress: hydrationProgress,
      proteinProgress: proteinProgress,
      carbProgress: carbProgress,
      calorieProgress: calorieProgress,
      wellnessSnapshot: wellnessSnapshot,
      functionalAgeInsight: functionalAgeInsight,
    );
  }

  WellnessSnapshot _applySubjectiveAndAnnotationContext(
    WellnessSnapshot snapshot, {
    required RecoveryCheckIn? latestCheckIn,
    required List<PerformanceCenterJournalPulse> journalPulses,
    required DateTime today,
  }) {
    final todayPulse = journalPulses
        .where((pulse) => _isSameDay(pulse.date, today))
        .firstOrNull;
    final tagDelta = _annotationTagAdjustment(todayPulse?.tags ?? const []);
    final hasLiveWearable =
        snapshot.isLive && snapshot.dailySummaries.isNotEmpty;

    if (!hasLiveWearable && latestCheckIn != null) {
      final adjustedScore = (latestCheckIn.readinessSignal + tagDelta).clamp(
        0,
        100,
      );
      final tagNote = todayPulse != null && todayPulse.tags.isNotEmpty
          ? ' Daily tags (${todayPulse.tags.take(3).join(', ')}) adjusted readiness by ${tagDelta >= 0 ? '+$tagDelta' : '$tagDelta'}.'
          : '';
      return WellnessSnapshot(
        readinessTitle: 'Subjective Readiness',
        readinessScore: adjustedScore,
        recoverySummary:
            'Estimated from your morning check-in (no wearable connected). Connect a health source for live biometrics.$tagNote',
        morningBrief:
            'Subjective readiness is $adjustedScore/100 based on your self-reported energy, mood, soreness, stress, and sleep quality.$tagNote',
        refreshedAt: snapshot.refreshedAt,
        metrics: snapshot.metrics,
        insights: snapshot.insights,
        highlights: snapshot.highlights,
        breakdown: snapshot.breakdown,
        dailySummaries: snapshot.dailySummaries,
        actionPlan: snapshot.actionPlan,
        confidence: WellnessConfidence(
          score: math.min(snapshot.confidence.score, 45),
          label: 'Subjective',
          summary:
              'Subjective check-in only — connect Apple Health or Health Connect for wearable HRV and sleep stages.',
          missingSignals: const ['Wearable HRV', 'Sleep timing'],
        ),
        alerts: snapshot.alerts,
        scoreDrivers: snapshot.scoreDrivers,
        weeklyReview: snapshot.weeklyReview,
        sleepCoach: snapshot.sleepCoach,
        sleepNeed: snapshot.sleepNeed,
        strainTarget: snapshot.strainTarget,
        isLive: false,
        recoveryDebt: snapshot.recoveryDebt,
      );
    }

    if (tagDelta == 0) {
      return snapshot;
    }

    final adjustedScore = (snapshot.readinessScore + tagDelta).clamp(0, 100);
    return WellnessSnapshot(
      readinessTitle: snapshot.readinessTitle,
      readinessScore: adjustedScore,
      recoverySummary:
          '${snapshot.recoverySummary} Today\'s tags (${todayPulse!.tags.take(3).join(', ')}) applied a ${tagDelta >= 0 ? '+$tagDelta' : '$tagDelta'} adjustment.',
      morningBrief: snapshot.morningBrief,
      refreshedAt: snapshot.refreshedAt,
      metrics: snapshot.metrics,
      insights: snapshot.insights,
      highlights: snapshot.highlights,
      breakdown: snapshot.breakdown,
      dailySummaries: snapshot.dailySummaries,
      actionPlan: snapshot.actionPlan,
      confidence: snapshot.confidence,
      alerts: snapshot.alerts,
      scoreDrivers: snapshot.scoreDrivers,
      weeklyReview: snapshot.weeklyReview,
      sleepCoach: snapshot.sleepCoach,
      sleepNeed: snapshot.sleepNeed,
      strainTarget: snapshot.strainTarget,
      isLive: snapshot.isLive,
      recoveryDebt: snapshot.recoveryDebt,
    );
  }

  int _annotationTagAdjustment(List<String> tags) {
    var delta = 0;
    for (final raw in tags) {
      final tag = raw.toLowerCase();
      if (tag.contains('ill') ||
          tag.contains('sick') ||
          tag.contains('injury') ||
          tag.contains('alcohol') ||
          tag.contains('poor sleep') ||
          tag.contains('travel')) {
        delta -= 3;
      } else if (tag.contains('great sleep') ||
          tag.contains('fresh') ||
          tag.contains('rest day') ||
          tag.contains('nap') ||
          tag.contains('hydration')) {
        delta += 2;
      }
    }
    return delta.clamp(-5, 5);
  }

  Future<List<PerformanceCenterJournalPulse>> _buildJournalPulses({
    required DateTime referenceDate,
    required List<WellnessDailySummary> summaries,
  }) async {
    final dates = List<DateTime>.generate(
      7,
      (offset) => referenceDate.subtract(Duration(days: offset)),
      growable: false,
    );
    final annotations = await Future.wait(
      dates.map(_wellnessService.loadDayAnnotation),
    );
    final readinessByDay = <int, int>{};
    for (final summary in summaries) {
      final d = summary.date;
      readinessByDay.putIfAbsent(
        d.year * 10000 + d.month * 100 + d.day,
        () => summary.readinessScore,
      );
    }

    final result = <PerformanceCenterJournalPulse>[];
    for (var i = 0; i < dates.length; i++) {
      final annotation = annotations[i];
      if (annotation.tags.isEmpty && annotation.note.trim().isEmpty) {
        continue;
      }
      final date = dates[i];
      final readiness =
          readinessByDay[date.year * 10000 + date.month * 100 + date.day] ?? 0;
      result.add(
        PerformanceCenterJournalPulse(
          date: date,
          tags: annotation.tags,
          note: annotation.note,
          readinessScore: readiness,
        ),
      );
    }
    return result;
  }

  List<PerformanceCenterCallout> _buildCallouts({
    required WellnessSnapshot snapshot,
    required int fuelScore,
    required double hydrationProgress,
    required double proteinProgress,
    required int loadAlignment,
    required List<PerformanceCenterJournalPulse> journalPulses,
  }) {
    final callouts = <PerformanceCenterCallout>[
      PerformanceCenterCallout(
        title: 'Readiness with confidence',
        body:
            '${snapshot.readinessTitle}: ${snapshot.morningBrief} Confidence is ${snapshot.confidence.score}/100, so you can see how trustworthy the score is before acting on it.',
        positive: snapshot.confidence.score >= 65,
      ),
      PerformanceCenterCallout(
        title: 'Sleep need with strain context',
        body:
            '${snapshot.sleepNeed.summary} Tonight\'s target is ${_formatMinutes(snapshot.sleepNeed.recommendedMinutes)}, which already includes strain and debt adjustments.',
        positive: snapshot.sleepNeed.debtAdjustmentMinutes <= 30,
      ),
      PerformanceCenterCallout(
        title: 'Fuel x load triangulation',
        body: fuelScore >= 70
            ? 'Fuel support is keeping up with training. Protein is at ${(proteinProgress * 100).round()}% and hydration is at ${(hydrationProgress * 100).round()}% of target.'
            : 'Recovery is being asked to solve a fuel problem. Tighten calories, carbs, or hydration before you add more load.',
        positive: fuelScore >= 70,
      ),
    ];

    if (snapshot.alerts.isNotEmpty) {
      final lead = snapshot.alerts.first;
      callouts.add(
        PerformanceCenterCallout(
          title: lead.title,
          body: lead.body,
          positive: false,
        ),
      );
    }

    if (loadAlignment < 55) {
      callouts.add(
        PerformanceCenterCallout(
          title: 'Training target drift',
          body:
              'Today\'s load is drifting away from the readiness-based target. That makes the app more actionable than a static score because it shows when execution stops matching capacity.',
          positive: false,
        ),
      );
    }

    if (journalPulses.isNotEmpty) {
      final latest = journalPulses.first;
      callouts.add(
        PerformanceCenterCallout(
          title: 'Journal context is live',
          body:
              'Recent tags like ${latest.tags.take(3).join(', ')} are now visible right next to recovery and fuel signals, so score shifts are easier to trust and explain.',
          positive: true,
        ),
      );
    }

    return callouts.take(5).toList();
  }

  int _buildBodyEnergy({
    required int readiness,
    required double hydrationProgress,
    required int fuelScore,
    required double todaysLoad,
    required double? referenceDailyLoad,
  }) {
    // Charged relative to a normal day: an average session costs about half
    // the maximum, a double day costs all of it. The old absolute curve hit
    // its ceiling on any real session, so the number never moved.
    final loadPenalty = referenceDailyLoad != null && referenceDailyLoad > 0
        ? math.min(28, (todaysLoad / referenceDailyLoad) * 14)
        : math.min(28, todaysLoad * 0.28);
    final hydrationBonus = (hydrationProgress * 12).round();
    final fuelBonus = ((fuelScore - 50) * 0.18).round();
    return (readiness + hydrationBonus + fuelBonus - loadPenalty.round()).clamp(
      0,
      100,
    );
  }

  /// Score used when there is nothing meaningful to align against.
  ///
  /// Sits just above the 'Watch closely' boundary so an unknown never renders
  /// as a negative verdict.
  static const int _neutralLoadAlignment = 60;

  /// How close today's training is to what today should have asked for.
  ///
  /// [strainTarget] is on the 0-21 readiness scale, where roughly 12 means "a
  /// normal day". It is turned into a TSS target by scaling the athlete's own
  /// average daily load, so the comparison is finally in one unit.
  int _buildLoadAlignment({
    required double todaysLoad,
    required double strainTarget,
    required double? referenceDailyLoad,
  }) {
    // Without a baseline there is nothing to align against; stay neutral
    // rather than inventing a verdict.
    //
    // The neutral value has to clear the 'Watch closely' threshold used where
    // this score is rendered, otherwise "we don't know yet" reads as
    // "off target" and pulls a red recovery action with it.
    if (referenceDailyLoad == null || referenceDailyLoad <= 0) {
      return _neutralLoadAlignment;
    }

    // A day with nothing logged yet is not a misaligned day — it is an
    // unfinished one. Scoring it against a full day's target would mark every
    // morning as a failure.
    if (todaysLoad <= 0) return _neutralLoadAlignment;

    const neutralStrain = 12.0;
    final targetTss =
        referenceDailyLoad * (strainTarget / neutralStrain).clamp(0.35, 1.6);
    if (targetTss <= 0) return 50;

    final ratio = ((todaysLoad - targetTss).abs() / targetTss).clamp(0.0, 1.4);
    return (100 - (ratio * 72)).round().clamp(20, 100);
  }

  int _scoreFromProgresses(List<double> progresses) {
    if (progresses.isEmpty) {
      return 0;
    }
    final average = progresses.reduce((a, b) => a + b) / progresses.length;
    return (average * 100).round().clamp(0, 100);
  }

  double _goalFor(
    List<NutritionGoal> goals,
    MacroMetric metric, {
    required double fallback,
  }) {
    for (final goal in goals) {
      if (goal.metric == metric) {
        return goal.targetValue;
      }
    }
    return fallback;
  }

  double _goalProgress(double current, double target) {
    if (target <= 0) {
      return 0;
    }
    final ratio = current / target;
    if (ratio <= 1) {
      return ratio.clamp(0.0, 1.0);
    }
    final spillPenalty = math.min(0.25, (ratio - 1) * 0.18);
    return (1 - spillPenalty).clamp(0.0, 1.0);
  }

  /// Average TSS of the athlete's training days over the last four weeks.
  ///
  /// Null when there is no baseline to compare against yet.
  double? _referenceTrainingDayLoad(TrainingLoadSnapshot snapshot) {
    if (!snapshot.hasAnyData) return null;

    final activeDays = snapshot.activeDaysLast28;
    if (activeDays > 0) {
      final monthlyTotal = snapshot.chronicDailyAverage * 28;
      if (monthlyTotal > 0) return monthlyTotal / activeDays;
    }

    // Nothing in the last four weeks; fall back to the long-run daily average
    // so a returning athlete is not scored against zero.
    return snapshot.ctl > 0 ? snapshot.ctl : null;
  }

  /// Total TSS of the sessions whose date matches [predicate].
  double _sumTss(
    TrainingLoadSnapshot snapshot,
    bool Function(DateTime) predicate,
  ) {
    var total = 0.0;
    for (final load in snapshot.sessionLoads) {
      if (predicate(load.date)) total += load.tss;
    }
    return total;
  }

  String _edgeLabel(int score) {
    if (score >= 82) {
      return 'Attack Window';
    }
    if (score >= 68) {
      return 'Build Smart';
    }
    if (score >= 55) {
      return 'Stabilise';
    }
    return 'Protect Recovery';
  }

  String _edgeSummary({
    required int edgeScore,
    required int bodyEnergy,
    required int loadAlignment,
    required int fuelScore,
  }) {
    if (edgeScore >= 82) {
      return 'Your system is aligned across readiness, fuel, and load. This is the moment to convert good data into decisive quality work.';
    }
    if (edgeScore >= 68) {
      return 'You are in a productive state, but the edge comes from precision: keep body energy near $bodyEnergy, load alignment near $loadAlignment, and fuel above $fuelScore.';
    }
    if (edgeScore >= 55) {
      return 'Today is not about proving fitness. Tight execution will outperform aggression while your signals reconnect.';
    }
    return 'Your next gain comes from reducing internal friction, not stacking more work. Reset sleep, hydration, and decision quality first.';
  }

  String _formatMinutes(int minutes) {
    final hours = minutes ~/ 60;
    final remainder = minutes % 60;
    return '${hours}h ${remainder.toString().padLeft(2, '0')}m';
  }

  bool _isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }
}
