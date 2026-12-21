import 'package:flutter/material.dart';

import '../../models/adaptive_setup_models.dart';
import '../../models/forecast_command_models.dart';
import '../../models/nutrition_command_models.dart';
import '../../models/protocol_command_models.dart';
import '../../models/scenario_command_models.dart';
import '../../models/sleep_command_models.dart';
import '../../models/user_profile.dart';
import '../forecast/forecast_command_service.dart';
import '../nutrition/nutrition_command_service.dart';
import '../protocol/protocol_command_service.dart';
import '../scenario/scenario_command_service.dart';
import '../wellness/sleep_command_service.dart';

class AdaptiveSetupService {
  AdaptiveSetupService({
    NutritionCommandService? nutritionService,
    SleepCommandService? sleepService,
    ProtocolCommandService? protocolService,
    ForecastCommandService? forecastService,
    ScenarioCommandService? scenarioService,
  }) : _nutritionService = nutritionService ?? NutritionCommandService(),
       _sleepService = sleepService ?? SleepCommandService(),
       _protocolService = protocolService ?? ProtocolCommandService(),
       _forecastService = forecastService ?? ForecastCommandService(),
       _scenarioService = scenarioService ?? ScenarioCommandService();

  final NutritionCommandService _nutritionService;
  final SleepCommandService _sleepService;
  final ProtocolCommandService _protocolService;
  final ForecastCommandService _forecastService;
  final ScenarioCommandService _scenarioService;

  static const Duration _cacheTtl = Duration(minutes: 5);
  static AdaptiveSetupSnapshot? _cachedSnapshot;
  static DateTime? _cacheTimestamp;
  static String? _cachedProfileKey;
  static Future<AdaptiveSetupSnapshot>? _inFlightBuild;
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

  Future<AdaptiveSetupSnapshot> build({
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

  Future<AdaptiveSetupSnapshot> _computeSnapshot({
    required UserProfile profile,
    required String profileKey,
    required int epoch,
  }) async {
    final results = await Future.wait([
      _nutritionService.build(),
      _sleepService.build(),
      _protocolService.build(profile: profile),
      _forecastService.build(profile: profile),
      _scenarioService.build(profile: profile),
    ]);
    final nutrition = results[0] as NutritionCommandSnapshot;
    final sleep = results[1] as SleepCommandSnapshot;
    final protocols = results[2] as ProtocolCommandSnapshot;
    final forecast = results[3] as ForecastCommandSnapshot;
    final scenarios = results[4] as ScenarioCommandSnapshot;

    final setupScore =
        ((nutrition.fuelScore * 0.24) +
                (sleep.nextDayProtectionScore * 0.24) +
                (protocols.commandScore * 0.20) +
                (forecast.forecastScore * 0.16) +
                (scenarios.scenarioScore * 0.16))
            .round()
            .clamp(0, 100);

    final lanes = <AdaptiveSetupLane>[
      _sleepLane(sleep, forecast),
      _fuelLane(nutrition, forecast),
      _protocolLane(protocols),
      _scenarioLane(scenarios),
    ]..sort((a, b) => a.readinessScore.compareTo(b.readinessScore));

    final snapshot = AdaptiveSetupSnapshot(
      setupScore: setupScore,
      setupLabel: setupScore >= 80
          ? 'Stack Ready'
          : setupScore >= 64
          ? 'Stack Building'
          : 'Stack Needs Setup',
      setupSummary:
          'This setup layer is stronger than ordinary onboarding because it translates the current state into the first command stack the user should actually run.',
      metrics: <AdaptiveSetupMetric>[
        AdaptiveSetupMetric(
          label: 'First-stack quality',
          value: '$setupScore',
          unit: '/100',
          status: setupScore >= 80
              ? 'Dialed'
              : setupScore >= 64
              ? 'Forming'
              : 'Thin',
          summary:
              'Measures how ready the app is to give the user a real first operating system instead of generic setup steps.',
          progress: setupScore / 100,
          accent: const Color(0xFF0EA5E9),
        ),
        AdaptiveSetupMetric(
          label: 'Protocol anchor',
          value: '${protocols.commandScore}',
          unit: '/100',
          status: protocols.commandLabel,
          summary:
              'A strong setup should leave the user with one protocol they can run right away, not a folder full of future possibilities.',
          progress: protocols.commandScore / 100,
          accent: const Color(0xFF14B8A6),
        ),
        AdaptiveSetupMetric(
          label: 'Forecast clarity',
          value: '${forecast.forecastScore}',
          unit: '/100',
          status: forecast.forecastLabel,
          summary:
              'The setup becomes more valuable when it immediately improves the next few days, not only the profile completeness.',
          progress: forecast.forecastScore / 100,
          accent: const Color(0xFF38BDF8),
        ),
      ],
      primaryLane: lanes.first,
      secondaryLane: lanes[1],
      baseStack: lanes,
    );
    if (_cacheEpoch == epoch) {
      _cachedSnapshot = snapshot;
      _cacheTimestamp = DateTime.now();
      _cachedProfileKey = profileKey;
    }
    return snapshot;
  }

  AdaptiveSetupLane _sleepLane(
    SleepCommandSnapshot sleep,
    ForecastCommandSnapshot forecast,
  ) {
    return AdaptiveSetupLane(
      title: 'Sleep-first setup',
      whyItMatters:
          'Sleep is usually the highest-leverage first layer because it stabilizes both recovery and the forecast line.',
      priorityLabel: sleep.nextDayProtectionScore < 72
          ? 'Set up first'
          : 'Secondary',
      readinessScore: sleep.nextDayProtectionScore,
      accent: const Color(0xFF8B5CF6),
      icon: Icons.bedtime_rounded,
      steps: <AdaptiveSetupStep>[
        AdaptiveSetupStep(
          title: 'Lock a wake anchor',
          detail:
              'Use one repeatable wake time so the rest of the stack can organize around a stable next-day line.',
          commandLabel: 'Sleep Command',
          accent: const Color(0xFF8B5CF6),
        ),
        AdaptiveSetupStep(
          title: 'Protect tonight’s recovery window',
          detail:
              'Use the forecast to reduce late drift before it can pull tomorrow down.',
          commandLabel: 'Forecast Command',
          accent: const Color(0xFF38BDF8),
        ),
      ],
    );
  }

  AdaptiveSetupLane _fuelLane(
    NutritionCommandSnapshot nutrition,
    ForecastCommandSnapshot forecast,
  ) {
    return AdaptiveSetupLane(
      title: 'Fuel-first setup',
      whyItMatters:
          'Fuel is often the fastest visible win because hydration, protein, and timing can improve the whole day within hours.',
      priorityLabel: nutrition.fuelScore < 70 ? 'Set up first' : 'Secondary',
      readinessScore: nutrition.fuelScore,
      accent: const Color(0xFF22C55E),
      icon: Icons.restaurant_rounded,
      steps: <AdaptiveSetupStep>[
        AdaptiveSetupStep(
          title: 'Anchor morning protein and hydration',
          detail:
              'Start the stack with two actions that immediately reduce energy volatility and flatten the forecast dip.',
          commandLabel: 'Nutrition Command',
          accent: const Color(0xFF22C55E),
        ),
        AdaptiveSetupStep(
          title: 'Protect one pre-session timing window',
          detail:
              'Make one fuel window automatic so readiness is easier to convert into output.',
          commandLabel: 'Forecast Command',
          accent: const Color(0xFF38BDF8),
        ),
      ],
    );
  }

  AdaptiveSetupLane _protocolLane(ProtocolCommandSnapshot protocols) {
    final first = protocols.protocols.isNotEmpty
        ? protocols.protocols.first
        : null;
    return AdaptiveSetupLane(
      title: 'Protocol-first setup',
      whyItMatters:
          'Some users need a runnable mode more than another metric. Protocol setup gives them a single operational lane to follow.',
      priorityLabel: protocols.activeProtocol == null ? 'Set up first' : 'Live',
      readinessScore: protocols.commandScore,
      accent: const Color(0xFF14B8A6),
      icon: Icons.route_rounded,
      steps: <AdaptiveSetupStep>[
        AdaptiveSetupStep(
          title: 'Activate one protocol only',
          detail: first == null
              ? 'Choose one operating mode that matches today’s friction.'
              : 'Start with ${first.title} so the user does not need to translate multiple command surfaces alone.',
          commandLabel: 'Protocol Command',
          accent: const Color(0xFF14B8A6),
        ),
        const AdaptiveSetupStep(
          title: 'Run the first two steps today',
          detail:
              'The setup works better when the user feels an immediate win instead of only configuring future intent.',
          commandLabel: 'Command Deck',
          accent: Color(0xFF06B6D4),
        ),
      ],
    );
  }

  AdaptiveSetupLane _scenarioLane(ScenarioCommandSnapshot scenarios) {
    final first = scenarios.scenarios.isNotEmpty
        ? scenarios.scenarios.first
        : null;
    return AdaptiveSetupLane(
      title: 'Scenario-first setup',
      whyItMatters:
          'Scenario setup is what keeps the stack from collapsing on travel days, peak weeks, or resets.',
      priorityLabel: scenarios.scenarioScore < 66 ? 'Set up first' : 'Reserve',
      readinessScore: scenarios.scenarioScore,
      accent: const Color(0xFF0EA5E9),
      icon: Icons.alt_route_rounded,
      steps: <AdaptiveSetupStep>[
        AdaptiveSetupStep(
          title: 'Prepare one non-normal day in advance',
          detail: first == null
              ? 'Pick the most likely disruption and prepare for it now.'
              : 'Start with ${first.title} so the first disruption does not force the user back into reactive mode.',
          commandLabel: 'Scenario Planner',
          accent: const Color(0xFF0EA5E9),
        ),
        const AdaptiveSetupStep(
          title: 'Tie that scenario to one protocol',
          detail:
              'The scenario becomes more valuable when it already knows which operating mode should take over.',
          commandLabel: 'Protocol Command',
          accent: Color(0xFF14B8A6),
        ),
      ],
    );
  }
}
