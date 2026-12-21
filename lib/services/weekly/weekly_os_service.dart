import 'package:flutter/material.dart';

import '../../models/day_planner_command_models.dart';
import '../../models/forecast_command_models.dart';
import '../../models/protocol_command_models.dart';
import '../../models/scenario_command_models.dart';
import '../../models/user_profile.dart';
import '../../models/weekly_os_models.dart';
import '../day_planner/day_planner_command_service.dart';
import '../forecast/forecast_command_service.dart';
import '../protocol/protocol_command_service.dart';
import '../scenario/scenario_command_service.dart';

class WeeklyOsService {
  WeeklyOsService({
    ForecastCommandService? forecastService,
    ProtocolCommandService? protocolService,
    DayPlannerCommandService? dayPlannerService,
    ScenarioCommandService? scenarioService,
  }) : _forecastService = forecastService ?? ForecastCommandService(),
       _protocolService = protocolService ?? ProtocolCommandService(),
       _dayPlannerService = dayPlannerService ?? DayPlannerCommandService(),
       _scenarioService = scenarioService ?? ScenarioCommandService();

  final ForecastCommandService _forecastService;
  final ProtocolCommandService _protocolService;
  final DayPlannerCommandService _dayPlannerService;
  final ScenarioCommandService _scenarioService;

  static const Duration _cacheTtl = Duration(minutes: 5);
  static WeeklyOsSnapshot? _cachedSnapshot;
  static DateTime? _cacheTimestamp;
  static String? _cachedProfileKey;
  static Future<WeeklyOsSnapshot>? _inFlightBuild;
  static String? _inFlightProfileKey;
  static int _cacheEpoch = 0;

  static void clearCache() {
    _cacheEpoch++;
    _cachedSnapshot = null;
    _cacheTimestamp = null;
    _cachedProfileKey = null;
    _inFlightBuild = null;
    _inFlightProfileKey = null;
  }

  static String _profileKey(UserProfile profile) =>
      '${profile.name}:${profile.unlockedChallenges.length}:${profile.pinnedChallenges.length}';

  Future<WeeklyOsSnapshot> build({
    required UserProfile profile,
    bool forceRefresh = false,
  }) {
    final key = _profileKey(profile);
    if (!forceRefresh) {
      if (_cachedSnapshot != null &&
          _cacheTimestamp != null &&
          _cachedProfileKey == key &&
          DateTime.now().difference(_cacheTimestamp!) < _cacheTtl) {
        return Future.value(_cachedSnapshot!);
      }
      if (_inFlightBuild != null && _inFlightProfileKey == key) {
        return _inFlightBuild!;
      }
    }

    final epoch = _cacheEpoch;
    final future =
        _computeSnapshot(
          profile: profile,
          profileKey: key,
          epoch: epoch,
        ).whenComplete(() {
          if (_cacheEpoch == epoch && _inFlightProfileKey == key) {
            _inFlightBuild = null;
            _inFlightProfileKey = null;
          }
        });
    _inFlightBuild = future;
    _inFlightProfileKey = key;
    return future;
  }

  Future<WeeklyOsSnapshot> _computeSnapshot({
    required UserProfile profile,
    required String profileKey,
    required int epoch,
  }) async {
    final results = await Future.wait([
      _forecastService.build(profile: profile),
      _protocolService.build(profile: profile),
      _dayPlannerService.build(profile: profile),
      _scenarioService.build(profile: profile),
    ]);
    final forecast = results[0] as ForecastCommandSnapshot;
    final protocols = results[1] as ProtocolCommandSnapshot;
    final planner = results[2] as DayPlannerCommandSnapshot;
    final scenarios = results[3] as ScenarioCommandSnapshot;

    final weekScore =
        ((forecast.forecastScore * 0.30) +
                (protocols.commandScore * 0.24) +
                (planner.plannerScore * 0.26) +
                (scenarios.scenarioScore * 0.20))
            .round()
            .clamp(0, 100);

    final rhythm = _buildRhythm(
      forecast: forecast,
      protocols: protocols,
      planner: planner,
    );
    final pressures = _buildPressures(
      forecast: forecast,
      protocols: protocols,
      scenarios: scenarios,
    );

    final snapshot = WeeklyOsSnapshot(
      weekScore: weekScore,
      weekLabel: weekScore >= 80
          ? 'Week System Strong'
          : weekScore >= 64
          ? 'Week System Ready'
          : 'Week System Fragile',
      weekSummary:
          'This layer is stronger than a weekly summary because it arranges the week into a rhythm of push, build, protect, and reset before drift appears.',
      metrics: <WeeklyOsMetric>[
        WeeklyOsMetric(
          label: 'Week architecture',
          value: '$weekScore',
          unit: '/100',
          status: weekScore >= 80
              ? 'Structured'
              : weekScore >= 64
              ? 'Usable'
              : 'Loose',
          summary:
              'Measures how well the week is organized around energy and recovery rhythm rather than around random task density.',
          progress: weekScore / 100,
          accent: const Color(0xFF0EA5E9),
        ),
        WeeklyOsMetric(
          label: 'Push timing',
          value: '${forecast.forecastScore}',
          unit: '/100',
          status: forecast.forecastLabel,
          summary:
              'A strong week chooses when to push and when to protect instead of trying to make every day carry equal load.',
          progress: forecast.forecastScore / 100,
          accent: const Color(0xFF38BDF8),
        ),
        WeeklyOsMetric(
          label: 'Protection rhythm',
          value: '${planner.plannerScore}',
          unit: '/100',
          status: planner.plannerLabel,
          summary:
              'The weekly system is only strong if the protection logic repeats across days and not just inside one good day.',
          progress: planner.plannerScore / 100,
          accent: const Color(0xFF22C55E),
        ),
      ],
      rhythm: rhythm,
      pressures: pressures,
    );
    if (_cacheEpoch == epoch) {
      _cachedSnapshot = snapshot;
      _cacheTimestamp = DateTime.now();
      _cachedProfileKey = profileKey;
    }
    return snapshot;
  }

  List<WeeklyRhythmCard> _buildRhythm({
    required ForecastCommandSnapshot forecast,
    required ProtocolCommandSnapshot protocols,
    required DayPlannerCommandSnapshot planner,
  }) {
    final activeProtocol = protocols.activeProtocol?.title ?? 'Standard mode';
    final firstAction = forecast.horizons.isNotEmpty
        ? forecast.horizons.first.priorityAction
        : 'Use your strongest day deliberately.';
    return <WeeklyRhythmCard>[
      WeeklyRhythmCard(
        title: 'Build day',
        dayLabel: 'Early week',
        modeLabel: 'Structure first',
        summary:
            'Use the first strong day to create traction and lock basic rhythm instead of spending early momentum on random intensity.',
        guardrail: 'Do not spend the best day before the week has shape.',
        accent: const Color(0xFF22C55E),
      ),
      WeeklyRhythmCard(
        title: 'Push day',
        dayLabel: 'Best forecast window',
        modeLabel: 'Exploit the edge',
        summary: firstAction,
        guardrail:
            'Push only inside the strongest forecast lane, not inside emotional pressure.',
        accent: const Color(0xFF38BDF8),
      ),
      WeeklyRhythmCard(
        title: 'Protect day',
        dayLabel: 'Midweek compression',
        modeLabel: 'Prevent bend',
        summary:
            'Use planner protection logic and reduce low-value friction before midweek drift becomes recovery debt.',
        guardrail:
            'A protect day is not weakness. It is what preserves the second half of the week.',
        accent: const Color(0xFFF59E0B),
      ),
      WeeklyRhythmCard(
        title: 'Reset day',
        dayLabel: 'Late week / carryover control',
        modeLabel: activeProtocol,
        summary:
            'Close the week under the right operating mode so the next one starts with signal, not with leftover fatigue and unfinished decisions.',
        guardrail:
            'A week should end with reduced carryover, not with one last expensive day.',
        accent: const Color(0xFF8B5CF6),
      ),
    ];
  }

  List<WeeklyPressureCard> _buildPressures({
    required ForecastCommandSnapshot forecast,
    required ProtocolCommandSnapshot protocols,
    required ScenarioCommandSnapshot scenarios,
  }) {
    return <WeeklyPressureCard>[
      WeeklyPressureCard(
        title: 'Forecast bend risk',
        levelLabel: forecast.forecastScore >= 72 ? 'Managed' : 'Rising',
        summary: forecast.forecastScore >= 72
            ? 'The current week can absorb pressure if the strongest window is used deliberately.'
            : 'The week is likely to bend unless one day is actively protected before the drift compounds.',
        accent: const Color(0xFF38BDF8),
        positive: forecast.forecastScore >= 72,
      ),
      WeeklyPressureCard(
        title: 'Protocol carryover',
        levelLabel: protocols.activeProtocol != null ? 'Directed' : 'Loose',
        summary: protocols.activeProtocol != null
            ? 'A live protocol gives the week a cleaner operating lane and reduces random decision costs.'
            : 'Without a live protocol, the week is more exposed to daily context switching and reactive choices.',
        accent: const Color(0xFF14B8A6),
        positive: protocols.activeProtocol != null,
      ),
      WeeklyPressureCard(
        title: 'Scenario disruption risk',
        levelLabel: scenarios.scenarioScore >= 68 ? 'Prepared' : 'Open',
        summary: scenarios.scenarioScore >= 68
            ? 'The week has enough scenario logic to survive travel, peak, or reset days without losing the whole rhythm.'
            : 'One non-normal day could still fracture the week because the disruption logic is not preloaded strongly enough.',
        accent: const Color(0xFF0EA5E9),
        positive: scenarios.scenarioScore >= 68,
      ),
    ];
  }
}
