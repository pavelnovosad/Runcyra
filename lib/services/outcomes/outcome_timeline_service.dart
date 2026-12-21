import 'package:flutter/material.dart';

import '../../models/experiment_sprint_models.dart';
import '../../models/outcome_timeline_models.dart';
import '../../models/user_profile.dart';
import '../experiment/experiment_sprint_service.dart';
import '../habits/habit_service.dart';
import '../performance/performance_center_service.dart';
import '../wellness/sleep_command_service.dart';

class OutcomeTimelineService {
  OutcomeTimelineService({
    ExperimentSprintService? experimentSprintService,
    PerformanceCenterService? performanceService,
    SleepCommandService? sleepService,
    HabitService? habitService,
  }) : _experimentSprintService =
           experimentSprintService ?? ExperimentSprintService(),
       _performanceService = performanceService ?? PerformanceCenterService(),
       _sleepService = sleepService ?? SleepCommandService(),
       _habitService = habitService ?? HabitService();

  final ExperimentSprintService _experimentSprintService;
  final PerformanceCenterService _performanceService;
  final SleepCommandService _sleepService;
  final HabitService _habitService;

  static const Duration _cacheTtl = Duration(seconds: 60);
  static OutcomeTimelineSnapshot? _cachedSnapshot;
  static DateTime? _cachedAt;
  static String? _cachedProfileKey;
  static Future<OutcomeTimelineSnapshot>? _inFlightBuild;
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

  Future<OutcomeTimelineSnapshot> build({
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

  Future<OutcomeTimelineSnapshot> _computeBuild({
    required UserProfile profile,
  }) async {
    final sprintFuture = _experimentSprintService.build(profile: profile);
    final performanceFuture = _performanceService.build(profile: profile);
    final sleepFuture = _sleepService.build();
    final habitsFuture = _habitService.getDashboardSnapshot();
    await Future.wait([
      sprintFuture,
      performanceFuture,
      sleepFuture,
      habitsFuture,
    ]);
    final sprint = await sprintFuture;
    final performance = await performanceFuture;
    final sleep = await sleepFuture;
    final habits = await habitsFuture;

    final active = sprint.activeSprint;
    final experimentProgress = active?.progress ?? 0.0;
    final recoveryCarry = performance.edgeScore / 100;
    final sleepCarry = sleep.nextDayProtectionScore / 100;
    final consistencyCarry = habits.completionRate;
    final score =
        ((sprint.commandScore * 0.38) +
                (performance.edgeScore * 0.22) +
                (sleep.nextDayProtectionScore * 0.16) +
                (consistencyCarry * 100 * 0.14) +
                (experimentProgress * 100 * 0.10))
            .round()
            .clamp(0, 100);

    final lanes = _buildLanes(
      active: active,
      recoveryCarry: recoveryCarry,
      sleepCarry: sleepCarry,
      consistencyCarry: consistencyCarry,
    );
    final shifts = _buildShifts(
      active: active,
      recoveryCarry: recoveryCarry,
      sleepCarry: sleepCarry,
      consistencyCarry: consistencyCarry,
    );

    return OutcomeTimelineSnapshot(
      commandScore: score,
      commandLabel: score >= 82
          ? 'Outcome Signal Clear'
          : score >= 64
          ? 'Outcome Signal Building'
          : 'Outcome Signal Early',
      commandSummary:
          'This layer is stronger than standard progress tracking because it shows when effects start appearing, where they are compounding, and where the experiment is still too weak to trust.',
      metrics: <OutcomeTimelineMetric>[
        OutcomeTimelineMetric(
          label: 'Signal emergence',
          value: '${(experimentProgress * 100).round()}',
          unit: '/100',
          status: experimentProgress >= 0.66
              ? 'Visible'
              : experimentProgress >= 0.33
              ? 'Forming'
              : 'Early',
          summary:
              'The app should show when an intervention starts producing visible movement instead of making the user guess whether anything is changing yet.',
          progress: experimentProgress,
          accent: const Color(0xFF06B6D4),
        ),
        OutcomeTimelineMetric(
          label: 'Recovery translation',
          value: '${(recoveryCarry * 100).round()}',
          unit: '/100',
          status: recoveryCarry >= 0.78
              ? 'Carrying'
              : recoveryCarry >= 0.58
              ? 'Responsive'
              : 'Soft',
          summary:
              'If the experiment is real, some of its effect should translate into better readiness and cleaner energy carry.',
          progress: recoveryCarry,
          accent: const Color(0xFF38BDF8),
        ),
        OutcomeTimelineMetric(
          label: 'Consistency imprint',
          value: '${(consistencyCarry * 100).round()}',
          unit: '/100',
          status: consistencyCarry >= 0.75
              ? 'Sticky'
              : consistencyCarry >= 0.55
              ? 'Landing'
              : 'Thin',
          summary:
              'Real outcomes become trustworthy only when the change leaves a trace in daily behavior, not just in one good session.',
          progress: consistencyCarry,
          accent: const Color(0xFF8B5CF6),
        ),
      ],
      lanes: lanes,
      shifts: shifts,
    );
  }

  List<OutcomeTimelineLane> _buildLanes({
    required ExperimentSprintBlueprint? active,
    required double recoveryCarry,
    required double sleepCarry,
    required double consistencyCarry,
  }) {
    final sprintStage = active == null
        ? 'No live sprint'
        : active.progress >= 0.99
        ? 'Verification'
        : active.progress >= 0.5
        ? 'Mid-test'
        : 'Early test';
    return <OutcomeTimelineLane>[
      OutcomeTimelineLane(
        title: 'Recovery lane',
        effectLabel: recoveryCarry >= 0.75 ? 'Effect visible' : 'Still loading',
        summary:
            'Shows whether the current change is starting to create usable recovery lift instead of remaining theoretical.',
        stageLabel: sprintStage,
        progress: recoveryCarry,
        accent: const Color(0xFF38BDF8),
      ),
      OutcomeTimelineLane(
        title: 'Sleep lane',
        effectLabel: sleepCarry >= 0.75
            ? 'Protection rising'
            : 'Protection soft',
        summary:
            'Tracks whether the intervention is making the next day easier to protect, which is one of the earliest high-value signals.',
        stageLabel: sprintStage,
        progress: sleepCarry,
        accent: const Color(0xFF8B5CF6),
      ),
      OutcomeTimelineLane(
        title: 'Consistency lane',
        effectLabel: consistencyCarry >= 0.72
            ? 'Becoming sticky'
            : 'Not sticky yet',
        summary:
            'Measures whether the change is becoming repeatable enough to survive friction and therefore deserves more trust.',
        stageLabel: sprintStage,
        progress: consistencyCarry,
        accent: const Color(0xFF22C55E),
      ),
    ];
  }

  List<OutcomeTimelineShift> _buildShifts({
    required ExperimentSprintBlueprint? active,
    required double recoveryCarry,
    required double sleepCarry,
    required double consistencyCarry,
  }) {
    final activeTitle = active?.title ?? 'No active experiment';
    return <OutcomeTimelineShift>[
      OutcomeTimelineShift(
        title: '0-24h response',
        windowLabel: 'Earliest signal',
        directionLabel: sleepCarry >= 0.72 ? 'Lifting' : 'Muted',
        summary:
            '$activeTitle is most likely to show its first real signal through next-day protection and reduced friction, not through a dramatic score jump everywhere at once.',
        accent: const Color(0xFF8B5CF6),
        positive: sleepCarry >= 0.72,
      ),
      OutcomeTimelineShift(
        title: '24-72h response',
        windowLabel: 'Carry window',
        directionLabel: recoveryCarry >= 0.72 ? 'Compounding' : 'Unclear',
        summary:
            'This is where a useful intervention should begin to translate into stronger edge and cleaner daily execution.',
        accent: const Color(0xFF38BDF8),
        positive: recoveryCarry >= 0.72,
      ),
      OutcomeTimelineShift(
        title: '3-7 day imprint',
        windowLabel: 'Trust window',
        directionLabel: consistencyCarry >= 0.70 ? 'Landing' : 'Fragile',
        summary:
            'The change becomes believable only when it leaves a consistency imprint instead of depending on one isolated good day.',
        accent: const Color(0xFF22C55E),
        positive: consistencyCarry >= 0.70,
      ),
    ];
  }
}
