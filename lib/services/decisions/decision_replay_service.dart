import 'package:flutter/material.dart';

import '../../models/decision_replay_models.dart';
import '../../models/experiment_sprint_models.dart';
import '../../models/outcome_timeline_models.dart';
import '../../models/performance_center_snapshot.dart';
import '../../models/user_profile.dart';
import '../experiment/experiment_sprint_service.dart';
import '../habits/habit_service.dart';
import '../outcomes/outcome_timeline_service.dart';
import '../performance/performance_center_service.dart';

class DecisionReplayService {
  DecisionReplayService({
    OutcomeTimelineService? outcomeTimelineService,
    ExperimentSprintService? experimentSprintService,
    PerformanceCenterService? performanceService,
    HabitService? habitService,
  }) : _outcomeTimelineService =
           outcomeTimelineService ?? OutcomeTimelineService(),
       _experimentSprintService =
           experimentSprintService ?? ExperimentSprintService(),
       _performanceService = performanceService ?? PerformanceCenterService(),
       _habitService = habitService ?? HabitService();

  final OutcomeTimelineService _outcomeTimelineService;
  final ExperimentSprintService _experimentSprintService;
  final PerformanceCenterService _performanceService;
  final HabitService _habitService;

  static const Duration _cacheTtl = Duration(seconds: 60);
  static DecisionReplaySnapshot? _cachedSnapshot;
  static DateTime? _cachedAt;
  static String? _cachedProfileKey;
  static Future<DecisionReplaySnapshot>? _inFlightBuild;
  static String? _inFlightProfileKey;
  static int _cacheEpoch = 0;

  static void clearCache() {
    _cacheEpoch++;
    _cachedSnapshot = null;
    _cachedAt = null;
    _cachedProfileKey = null;
    _inFlightBuild = null;
    _inFlightProfileKey = null;
  }

  Future<DecisionReplaySnapshot> build({
    required UserProfile profile,
    bool forceRefresh = false,
  }) {
    final profileKey =
        '${profile.name}|${profile.totalXp}|${profile.unlockedChallenges.length}';
    if (!forceRefresh &&
        _cachedSnapshot != null &&
        _cachedAt != null &&
        _cachedProfileKey == profileKey &&
        DateTime.now().difference(_cachedAt!) < _cacheTtl) {
      return Future.value(_cachedSnapshot!);
    }
    if (!forceRefresh &&
        _inFlightBuild != null &&
        _inFlightProfileKey == profileKey) {
      return _inFlightBuild!;
    }
    final epoch = _cacheEpoch;
    final future = _computeBuild(profile: profile)
        .then((snapshot) {
          if (_cacheEpoch == epoch) {
            _cachedSnapshot = snapshot;
            _cachedAt = DateTime.now();
            _cachedProfileKey = profileKey;
          }
          return snapshot;
        })
        .whenComplete(() {
          if (_cacheEpoch == epoch && _inFlightProfileKey == profileKey) {
            _inFlightBuild = null;
            _inFlightProfileKey = null;
          }
        });
    _inFlightBuild = future;
    _inFlightProfileKey = profileKey;
    return future;
  }

  Future<DecisionReplaySnapshot> _computeBuild({
    required UserProfile profile,
  }) async {
    final outcomesFuture = _outcomeTimelineService.build(profile: profile);
    final sprintFuture = _experimentSprintService.build(profile: profile);
    final performanceFuture = _performanceService.build(profile: profile);
    final habitsFuture = _habitService.getDashboardSnapshot();
    await Future.wait([
      outcomesFuture,
      sprintFuture,
      performanceFuture,
      habitsFuture,
    ]);
    final outcomes = await outcomesFuture;
    final sprint = await sprintFuture;
    final performance = await performanceFuture;
    final habits = await habitsFuture;

    final activeSprint = sprint.activeSprint;
    final consistency = habits.completionRate;
    final confidenceBase =
        ((outcomes.commandScore + sprint.commandScore + performance.edgeScore) /
                300)
            .clamp(0.0, 1.0);

    final events = _buildEvents(
      activeSprint: activeSprint,
      outcomes: outcomes,
      performance: performance,
      consistency: consistency,
      confidenceBase: confidenceBase,
    );

    final positiveCount = events.where((item) => item.positive).length;
    final clarity =
        (events.map((item) => item.confidence).reduce((a, b) => a + b) /
                events.length)
            .clamp(0.0, 1.0);
    final score =
        ((outcomes.commandScore * 0.34) +
                (sprint.commandScore * 0.24) +
                (performance.edgeScore * 0.18) +
                (consistency * 100 * 0.12) +
                (clarity * 100 * 0.12))
            .round()
            .clamp(0, 100);

    return DecisionReplaySnapshot(
      commandScore: score,
      commandLabel: score >= 82
          ? 'Decision Replay Clear'
          : score >= 64
          ? 'Decision Replay Useful'
          : 'Decision Replay Early',
      commandSummary:
          'This layer is stronger than a normal recap because it reconstructs which decisions most likely bent the day or week, so the user learns from cause instead of only staring at outcome.',
      metrics: <DecisionReplayMetric>[
        DecisionReplayMetric(
          label: 'Causal clarity',
          value: '${(clarity * 100).round()}',
          unit: '/100',
          status: clarity >= 0.78
              ? 'Readable'
              : clarity >= 0.58
              ? 'Partial'
              : 'Fuzzy',
          summary:
              'A better system should explain what most likely drove the result, not just restate the result itself.',
          progress: clarity,
          accent: const Color(0xFF06B6D4),
        ),
        DecisionReplayMetric(
          label: 'Positive decisions',
          value: '$positiveCount',
          unit: '/${events.length}',
          status: positiveCount >= 2
              ? 'Recoverable'
              : positiveCount >= 1
              ? 'Mixed'
              : 'Thin',
          summary:
              'Shows how many meaningful decisions actually helped, which is more actionable than one blended score.',
          progress: positiveCount / events.length,
          accent: const Color(0xFF22C55E),
        ),
        DecisionReplayMetric(
          label: 'Execution carry',
          value: '${(consistency * 100).round()}',
          unit: '/100',
          status: consistency >= 0.75
              ? 'Holding'
              : consistency >= 0.55
              ? 'Uneven'
              : 'Breaking',
          summary:
              'Decisions become believable only when they survive enough friction to leave a behavioral trace.',
          progress: consistency,
          accent: const Color(0xFF8B5CF6),
        ),
      ],
      callouts: <DecisionReplayCallout>[
        DecisionReplayCallout(
          title: 'Most influential choice',
          summary: events.first.summary,
          status: events.first.effectLabel,
          accent: events.first.accent,
          progress: events.first.confidence,
        ),
        DecisionReplayCallout(
          title: 'What bent the result',
          summary: events.last.summary,
          status: events.last.effectLabel,
          accent: events.last.accent,
          progress: events.last.confidence,
        ),
        DecisionReplayCallout(
          title: 'What to repeat next',
          summary:
              'Replay is valuable only if it changes the next decision. The strongest positive choice should become the easiest one to repeat.',
          status: activeSprint?.title ?? 'Use strongest positive lane',
          accent: const Color(0xFF38BDF8),
          progress: confidenceBase,
        ),
      ],
      events: events,
    );
  }

  List<DecisionReplayEvent> _buildEvents({
    required ExperimentSprintBlueprint? activeSprint,
    required OutcomeTimelineSnapshot outcomes,
    required PerformanceCenterSnapshot performance,
    required double consistency,
    required double confidenceBase,
  }) {
    final primaryLane = outcomes.lanes.isNotEmpty
        ? outcomes.lanes.first
        : const OutcomeTimelineLane(
            title: 'Outcome lane',
            effectLabel: 'Loading',
            summary: 'No lane',
            stageLabel: 'No stage',
            progress: 0.0,
            accent: Color(0xFF38BDF8),
          );

    return <DecisionReplayEvent>[
      DecisionReplayEvent(
        title: activeSprint?.title ?? 'Chose a cleaner operating lane',
        timeLabel: 'Earlier decision',
        effectLabel: primaryLane.effectLabel,
        summary:
            'The decision to focus on ${activeSprint?.title.toLowerCase() ?? 'one cleaner lane'} most likely shaped the current result because it changed what the user protected first under pressure.',
        accent: primaryLane.accent,
        positive: primaryLane.progress >= 0.70,
        confidence: (primaryLane.progress * 0.72 + confidenceBase * 0.28).clamp(
          0.0,
          1.0,
        ),
      ),
      DecisionReplayEvent(
        title: 'Protected or leaked the friction window',
        timeLabel: 'Midday bend point',
        effectLabel: consistency >= 0.70 ? 'Protected' : 'Leaked',
        summary: consistency >= 0.70
            ? 'The day likely held because the user preserved enough structure during a friction window instead of letting one slip dissolve the whole line.'
            : 'The result probably bent when a friction window was left unprotected, causing the experiment to lose carry before it could compound.',
        accent: consistency >= 0.70
            ? const Color(0xFF22C55E)
            : const Color(0xFFF97316),
        positive: consistency >= 0.70,
        confidence: (consistency * 0.70 + confidenceBase * 0.30).clamp(
          0.0,
          1.0,
        ),
      ),
      DecisionReplayEvent(
        title: 'Converted recovery edge or spent it loosely',
        timeLabel: 'Late-day consequence',
        effectLabel: performance.edgeScore >= 75
            ? 'Converted'
            : 'Spent loosely',
        summary: performance.edgeScore >= 75
            ? 'Recovery edge appears to have been converted into useful output rather than wasted on scattered effort.'
            : 'The system had some usable edge, but the final output suggests it was probably spent too diffusely to create a clean result.',
        accent: performance.edgeScore >= 75
            ? const Color(0xFF38BDF8)
            : const Color(0xFFF59E0B),
        positive: performance.edgeScore >= 75,
        confidence:
            ((performance.edgeScore / 100) * 0.74 + confidenceBase * 0.26)
                .clamp(0.0, 1.0),
      ),
    ]..sort((a, b) => b.confidence.compareTo(a.confidence));
  }
}
