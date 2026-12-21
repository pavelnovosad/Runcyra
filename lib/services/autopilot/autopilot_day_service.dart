import 'package:flutter/material.dart';

import '../../models/autopilot_day_models.dart';
import '../../models/day_planner_command_models.dart';
import '../../models/rule_engine_models.dart';
import '../../models/user_profile.dart';
import '../day_planner/day_planner_command_service.dart';
import '../rules/rule_engine_service.dart';
import '../wellness/wellness_service.dart';

class AutopilotDayService {
  AutopilotDayService({
    RuleEngineService? ruleEngineService,
    DayPlannerCommandService? dayPlannerService,
    WellnessService? wellnessService,
  }) : _ruleEngineService = ruleEngineService ?? RuleEngineService(),
       _dayPlannerService = dayPlannerService ?? DayPlannerCommandService(),
       _wellnessService = wellnessService ?? WellnessService.instance;

  final RuleEngineService _ruleEngineService;
  final DayPlannerCommandService _dayPlannerService;
  final WellnessService _wellnessService;

  static const Duration _cacheTtl = Duration(seconds: 60);
  static AutopilotDaySnapshot? _cachedSnapshot;
  static DateTime? _cachedAt;
  static String? _cachedProfileKey;
  static Future<AutopilotDaySnapshot>? _inFlightBuild;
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

  Future<AutopilotDaySnapshot> build({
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

  Future<AutopilotDaySnapshot> _computeBuild({
    required UserProfile profile,
  }) async {
    final rulesFuture = _ruleEngineService.build(profile: profile);
    final plannerFuture = _dayPlannerService.build(profile: profile);
    final wellnessFuture = _wellnessService.getSnapshot();
    await Future.wait([rulesFuture, plannerFuture, wellnessFuture]);
    final rules = await rulesFuture;
    final planner = await plannerFuture;
    final wellness = await wellnessFuture;

    final activeRules = rules.rules.where((rule) => rule.enabled).toList();
    final lockRate = rules.rules.isEmpty
        ? 0.0
        : activeRules.length / rules.rules.length;
    final coverageDays = wellness.dailySummaries
        .where(
          (day) =>
              day.sleepMinutes > 0 || day.hrv != null || day.restingHr != null,
        )
        .length
        .clamp(0, 7);
    final coverageScore = ((coverageDays / 7) * 100).round().clamp(0, 100);
    final score =
        ((rules.commandScore * 0.34) +
                (planner.plannerScore * 0.34) +
                (wellness.confidence.score * 0.18) +
                (coverageScore * 0.08) +
                ((wellness.isLive ? 100 : 30) * 0.06))
            .round()
            .clamp(0, 100);

    return AutopilotDaySnapshot(
      commandScore: score,
      commandLabel: score >= 82
          ? 'Autopilot Ready'
          : score >= 64
          ? 'Autopilot Usable'
          : 'Autopilot Thin',
      commandSummary:
          'This layer is stronger than a planner because it translates proven rules into default day settings before the user starts making expensive improvisations.',
      metrics: <AutopilotDayMetric>[
        AutopilotDayMetric(
          label: 'Defaults locked',
          value: '${activeRules.length}',
          unit: '/${rules.rules.length}',
          status: activeRules.length >= 3
              ? 'Loaded'
              : activeRules.isNotEmpty
              ? 'Partial'
              : 'Open',
          summary:
              'A stronger product reduces decision cost by loading defaults before friction shows up.',
          progress: lockRate,
          accent: const Color(0xFF22C55E),
        ),
        AutopilotDayMetric(
          label: 'Data trust',
          value: '${wellness.confidence.score}',
          unit: '/100',
          status: wellness.confidence.label,
          summary:
              'Autopilot should rely harder on defaults only when recent synced physiology is deep enough to justify that confidence.',
          progress: wellness.confidence.score / 100,
          accent: const Color(0xFF06B6D4),
        ),
        AutopilotDayMetric(
          label: 'Planner fit',
          value: '${planner.plannerScore}',
          unit: '/100',
          status: planner.plannerLabel,
          summary:
              'Autopilot matters only if the defaults fit the real day structure and not just generic ideals.',
          progress: planner.plannerScore / 100,
          accent: const Color(0xFF38BDF8),
        ),
        AutopilotDayMetric(
          label: 'Decision cost saved',
          value: '$score',
          unit: '/100',
          status: score >= 82
              ? 'Reduced'
              : score >= 64
              ? 'Managed'
              : 'High',
          summary:
              'This shows how much of the day can start from personal defaults instead of being rebuilt manually every morning.',
          progress: score / 100,
          accent: const Color(0xFF8B5CF6),
        ),
      ],
      modes: _buildModes(rules: rules, planner: planner, lockRate: lockRate),
      defaults: _buildDefaults(rules: activeRules, planner: planner),
    );
  }

  List<AutopilotModeCard> _buildModes({
    required RuleEngineSnapshot rules,
    required DayPlannerCommandSnapshot planner,
    required double lockRate,
  }) {
    return <AutopilotModeCard>[
      AutopilotModeCard(
        title: 'Opening mode',
        status: lockRate >= 0.5 ? 'Preloaded' : 'Manual',
        summary:
            'The day should open with a default first move so the user does not waste early edge deciding what kind of day this is.',
        progress: lockRate,
        accent: const Color(0xFF22C55E),
      ),
      AutopilotModeCard(
        title: 'Friction mode',
        status: rules.commandScore >= 72 ? 'Guarded' : 'Reactive',
        summary:
            'Autopilot is most valuable when pressure rises. This mode shows whether known bend points are already protected by rules.',
        progress: rules.commandScore / 100,
        accent: const Color(0xFFF59E0B),
      ),
      AutopilotModeCard(
        title: 'Closeout mode',
        status: planner.plannerScore >= 72 ? 'Structured' : 'Loose',
        summary:
            'The end of the day should not be improvised. Good defaults keep the closeout from leaking tomorrow.',
        progress: planner.plannerScore / 100,
        accent: const Color(0xFF38BDF8),
      ),
    ];
  }

  List<AutopilotDefaultCard> _buildDefaults({
    required List<PersonalRuleCard> rules,
    required DayPlannerCommandSnapshot planner,
  }) {
    final timeline = planner.timeline;
    return <AutopilotDefaultCard>[
      AutopilotDefaultCard(
        title: 'Morning default',
        windowLabel: timeline.isNotEmpty
            ? timeline.first.windowLabel
            : 'Opening window',
        defaultAction: rules.isNotEmpty
            ? rules.first.action
            : 'Start with one protected lane before broad effort.',
        reason: rules.isNotEmpty
            ? rules.first.reason
            : 'The strongest mornings waste less edge when the first move is already chosen.',
        accent: const Color(0xFF22C55E),
        locked: rules.isNotEmpty,
      ),
      AutopilotDefaultCard(
        title: 'Midday default',
        windowLabel: timeline.length > 1
            ? timeline[1].windowLabel
            : 'Friction window',
        defaultAction: rules.length > 1
            ? rules[1].action
            : 'Reduce spread and protect the known bend point.',
        reason: rules.length > 1
            ? rules[1].reason
            : 'Most drift happens when friction arrives and there is no preloaded response.',
        accent: const Color(0xFFF59E0B),
        locked: rules.length > 1,
      ),
      AutopilotDefaultCard(
        title: 'Evening default',
        windowLabel: timeline.isNotEmpty
            ? timeline.last.windowLabel
            : 'Closeout window',
        defaultAction:
            'Close the day in a way that protects tomorrow before chasing extra output.',
        reason:
            'A premium system should pre-decide how the day closes so tomorrow is not taxed by tonight’s loose finish.',
        accent: const Color(0xFF8B5CF6),
        locked: planner.plannerScore >= 68,
      ),
    ];
  }
}
