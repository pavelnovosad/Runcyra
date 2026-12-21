import 'package:flutter/material.dart';

import '../../models/autopilot_day_models.dart';
import '../../models/data_truth_models.dart';
import '../../models/user_profile.dart';
import '../../models/weekly_autopilot_models.dart';
import '../../models/weekly_os_models.dart';
import '../truth/data_truth_service.dart';
import '../weekly/weekly_os_service.dart';
import 'autopilot_day_service.dart';

class WeeklyAutopilotService {
  WeeklyAutopilotService({
    WeeklyOsService? weeklyOsService,
    AutopilotDayService? autopilotDayService,
    DataTruthService? dataTruthService,
  }) : _weeklyOsService = weeklyOsService ?? WeeklyOsService(),
       _autopilotDayService = autopilotDayService ?? AutopilotDayService(),
       _dataTruthService = dataTruthService ?? DataTruthService();

  final WeeklyOsService _weeklyOsService;
  final AutopilotDayService _autopilotDayService;
  final DataTruthService _dataTruthService;

  static const Duration _cacheTtl = Duration(seconds: 60);
  static WeeklyAutopilotSnapshot? _cachedSnapshot;
  static DateTime? _cachedAt;
  static String? _cachedProfileKey;
  static Future<WeeklyAutopilotSnapshot>? _inFlightBuild;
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

  Future<WeeklyAutopilotSnapshot> build({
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

  Future<WeeklyAutopilotSnapshot> _computeBuild({
    required UserProfile profile,
  }) async {
    final results = await Future.wait([
      _weeklyOsService.build(profile: profile),
      _autopilotDayService.build(profile: profile),
      _dataTruthService.build(profile: profile),
    ]);
    final weekly = results[0] as WeeklyOsSnapshot;
    final autopilotDay = results[1] as AutopilotDaySnapshot;
    final dataTruth = results[2] as DataTruthSnapshot;

    final truthProgress = dataTruth.commandScore / 100;
    final dayProgress = autopilotDay.commandScore / 100;
    final weeklyProgress = weekly.weekScore / 100;
    final score =
        ((weekly.weekScore * 0.42) +
                (autopilotDay.commandScore * 0.28) +
                (dataTruth.commandScore * 0.20) +
                ((truthProgress * dayProgress) * 100 * 0.10))
            .round()
            .clamp(0, 100);

    return WeeklyAutopilotSnapshot(
      commandScore: score,
      commandLabel: score >= 82
          ? 'Weekly Autopilot Ready'
          : score >= 64
          ? 'Weekly Autopilot Usable'
          : 'Weekly Autopilot Thin',
      commandSummary:
          'This layer is stronger than a weekly planner because it preloads the week from real synced signal depth, day defaults, and weekly rhythm instead of rebuilding the whole week manually.',
      metrics: <WeeklyAutopilotMetric>[
        WeeklyAutopilotMetric(
          label: 'Week lock',
          value: '${weekly.weekScore}',
          unit: '/100',
          status: weekly.weekLabel,
          summary:
              'The weekly default system should only lock harder when the underlying rhythm is structurally sound.',
          progress: weeklyProgress,
          accent: const Color(0xFF34D399),
        ),
        WeeklyAutopilotMetric(
          label: 'Day default carry',
          value: '${autopilotDay.commandScore}',
          unit: '/100',
          status: autopilotDay.commandLabel,
          summary:
              'Weekly autopilot is only as good as the day defaults it can reliably repeat across the week.',
          progress: dayProgress,
          accent: const Color(0xFF8B5CF6),
        ),
        WeeklyAutopilotMetric(
          label: 'Data truth',
          value: '${dataTruth.commandScore}',
          unit: '/100',
          status: dataTruth.commandLabel,
          summary:
              'If the synced health signal is thin, weekly defaults should stay conservative rather than pretending confidence.',
          progress: truthProgress,
          accent: const Color(0xFF06B6D4),
        ),
      ],
      lanes: _buildLanes(
        weekly: weekly,
        autopilotDay: autopilotDay,
        dataTruth: dataTruth,
      ),
      guardrails: _buildGuardrails(
        weekly: weekly,
        autopilotDay: autopilotDay,
        dataTruth: dataTruth,
      ),
    );
  }

  List<WeeklyAutopilotLane> _buildLanes({
    required WeeklyOsSnapshot weekly,
    required AutopilotDaySnapshot autopilotDay,
    required DataTruthSnapshot dataTruth,
  }) {
    final defaults = autopilotDay.defaults;
    return <WeeklyAutopilotLane>[
      WeeklyAutopilotLane(
        title: 'Opening lane',
        dayLabel: weekly.rhythm.isNotEmpty
            ? weekly.rhythm.first.dayLabel
            : 'Early week',
        defaultMode: defaults.isNotEmpty
            ? defaults.first.defaultAction
            : 'Start with a protected build day.',
        reason:
            'The week opens best when the strongest early signal is spent on structure instead of random ambition.',
        locked: dataTruth.commandScore >= 68,
        accent: const Color(0xFF22C55E),
      ),
      WeeklyAutopilotLane(
        title: 'Friction lane',
        dayLabel: weekly.rhythm.length > 2
            ? weekly.rhythm[2].dayLabel
            : 'Midweek',
        defaultMode: defaults.length > 1
            ? defaults[1].defaultAction
            : 'Reduce spread and protect the bend point.',
        reason:
            'A weekly autopilot becomes valuable when it already knows how to absorb the usual midweek bend.',
        locked: autopilotDay.commandScore >= 68,
        accent: const Color(0xFFF59E0B),
      ),
      WeeklyAutopilotLane(
        title: 'Closeout lane',
        dayLabel: weekly.rhythm.isNotEmpty
            ? weekly.rhythm.last.dayLabel
            : 'Late week',
        defaultMode: defaults.isNotEmpty
            ? defaults.last.defaultAction
            : 'Close the week without leaking next week.',
        reason:
            'The week should end in a way that protects the next one, not in a way that burns the remaining edge.',
        locked: weekly.weekScore >= 68 && dataTruth.commandScore >= 64,
        accent: const Color(0xFF8B5CF6),
      ),
    ];
  }

  List<WeeklyAutopilotGuardrail> _buildGuardrails({
    required WeeklyOsSnapshot weekly,
    required AutopilotDaySnapshot autopilotDay,
    required DataTruthSnapshot dataTruth,
  }) {
    return <WeeklyAutopilotGuardrail>[
      WeeklyAutopilotGuardrail(
        title: 'Truth-first guardrail',
        trigger: 'When synced coverage thins out',
        action:
            'Default to conservative weekly settings until sleep, HRV, and resting HR regain enough density.',
        accent: const Color(0xFF06B6D4),
        progress: dataTruth.commandScore / 100,
      ),
      WeeklyAutopilotGuardrail(
        title: 'Bend-point guardrail',
        trigger: 'When midweek friction rises',
        action:
            'Switch the week from push intent to protect intent before one bad window spreads across the whole rhythm.',
        accent: const Color(0xFFF59E0B),
        progress: autopilotDay.commandScore / 100,
      ),
      WeeklyAutopilotGuardrail(
        title: 'Carryover guardrail',
        trigger: 'When the end of the week starts leaking',
        action:
            'Reduce late-week scatter so the next week starts with signal, not cleanup debt.',
        accent: const Color(0xFF8B5CF6),
        progress: weekly.weekScore / 100,
      ),
    ];
  }
}
