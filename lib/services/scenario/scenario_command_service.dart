import 'package:flutter/material.dart';

import '../../models/challenge_hub_models.dart';
import '../../models/forecast_command_models.dart';
import '../../models/nutrition_command_models.dart';
import '../../models/protocol_command_models.dart';
import '../../models/scenario_command_models.dart';
import '../../models/sleep_command_models.dart';
import '../../models/user_profile.dart';
import '../challenges/challenge_hub_service.dart';
import '../forecast/forecast_command_service.dart';
import '../nutrition/nutrition_command_service.dart';
import '../protocol/protocol_command_service.dart';
import '../wellness/sleep_command_service.dart';

class ScenarioCommandService {
  ScenarioCommandService({
    ForecastCommandService? forecastService,
    ProtocolCommandService? protocolService,
    NutritionCommandService? nutritionService,
    SleepCommandService? sleepService,
    ChallengeHubService? challengeService,
  }) : _forecastService = forecastService ?? ForecastCommandService(),
       _protocolService = protocolService ?? ProtocolCommandService(),
       _nutritionService = nutritionService ?? NutritionCommandService(),
       _sleepService = sleepService ?? SleepCommandService(),
       _challengeService = challengeService ?? ChallengeHubService();

  final ForecastCommandService _forecastService;
  final ProtocolCommandService _protocolService;
  final NutritionCommandService _nutritionService;
  final SleepCommandService _sleepService;
  final ChallengeHubService _challengeService;

  static const Duration _cacheTtl = Duration(minutes: 5);
  static ScenarioCommandSnapshot? _cachedSnapshot;
  static DateTime? _cacheTimestamp;
  static String? _cachedProfileKey;
  static Future<ScenarioCommandSnapshot>? _inFlightBuild;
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

  Future<ScenarioCommandSnapshot> build({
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

  Future<ScenarioCommandSnapshot> _computeSnapshot({
    required UserProfile profile,
    required String profileKey,
    required int epoch,
  }) async {
    final results = await Future.wait([
      _forecastService.build(profile: profile),
      _protocolService.build(profile: profile),
      _nutritionService.build(),
      _sleepService.build(),
      _challengeService.build(profile: profile),
    ]);
    final forecast = results[0] as ForecastCommandSnapshot;
    final protocols = results[1] as ProtocolCommandSnapshot;
    final nutrition = results[2] as NutritionCommandSnapshot;
    final sleep = results[3] as SleepCommandSnapshot;
    final challenges = results[4] as ChallengeHubSnapshot;

    final scenarios = <ScenarioBlueprint>[
      _travelScenario(forecast: forecast, sleep: sleep, nutrition: nutrition),
      _raceWeekScenario(
        forecast: forecast,
        protocols: protocols,
        challenges: challenges,
      ),
      _deepResetScenario(
        forecast: forecast,
        protocols: protocols,
        sleep: sleep,
      ),
      _consistencySprintScenario(
        forecast: forecast,
        protocols: protocols,
        challenges: challenges,
      ),
    ]..sort((a, b) => b.score.compareTo(a.score));

    final scenarioScore = scenarios.isEmpty
        ? 0
        : (scenarios.map((item) => item.score).reduce((a, b) => a + b) /
                  scenarios.length)
              .round()
              .clamp(0, 100);

    final snapshot = ScenarioCommandSnapshot(
      scenarioScore: scenarioScore,
      scenarioLabel: scenarioScore >= 78
          ? 'Scenario Layer Strong'
          : scenarioScore >= 62
          ? 'Scenario Layer Ready'
          : 'Scenario Layer Thin',
      scenarioSummary:
          'This layer is stronger than ordinary plans because it pre-builds operating logic for high-friction situations before the user enters them.',
      metrics: <ScenarioMetric>[
        ScenarioMetric(
          label: 'Scenario readiness',
          value: '$scenarioScore',
          unit: '/100',
          status: scenarioScore >= 78
              ? 'Prepared'
              : scenarioScore >= 62
              ? 'Usable'
              : 'Thin',
          summary:
              'Measures how ready the system is to handle non-normal days like travel, race week, or a needed reset.',
          progress: scenarioScore / 100,
          accent: const Color(0xFF06B6D4),
        ),
        ScenarioMetric(
          label: 'Forecast leverage',
          value: '${forecast.forecastScore}',
          unit: '/100',
          status: forecast.forecastLabel,
          summary:
              'A strong scenario planner should visibly improve the next 72 hours, not just present another checklist.',
          progress: forecast.forecastScore / 100,
          accent: const Color(0xFF38BDF8),
        ),
        ScenarioMetric(
          label: 'Protocol leverage',
          value: '${protocols.commandScore}',
          unit: '/100',
          status: protocols.commandLabel,
          summary:
              'Scenarios become more valuable when they can immediately point to the right protocol instead of forcing the user to decide again later.',
          progress: protocols.commandScore / 100,
          accent: const Color(0xFF14B8A6),
        ),
      ],
      scenarios: scenarios,
    );
    if (_cacheEpoch == epoch) {
      _cachedSnapshot = snapshot;
      _cacheTimestamp = DateTime.now();
      _cachedProfileKey = profileKey;
    }
    return snapshot;
  }

  ScenarioBlueprint _travelScenario({
    required ForecastCommandSnapshot forecast,
    required SleepCommandSnapshot sleep,
    required NutritionCommandSnapshot nutrition,
  }) {
    final score =
        ((100 - sleep.nextDayProtectionScore) * 0.34 +
                (100 - nutrition.fuelScore) * 0.26 +
                (100 - forecast.forecastScore) * 0.22 +
                18)
            .round()
            .clamp(0, 100);
    return ScenarioBlueprint(
      id: 'travel',
      title: 'Travel Mode',
      windowLabel: 'Trip / transit / disrupted routine',
      riskLabel: score >= 70 ? 'Pre-load now' : 'Keep nearby',
      summary:
          'Travel days usually fail because sleep, hydration, food timing, and movement all drift at once. This scenario compresses those risks into a short protection plan.',
      advantage:
          'Better than a packing checklist because it protects physiology, not just logistics.',
      forecastEffect:
          'Strong travel prep prevents the 48-hour crash that usually lands after the first disrupted night.',
      protocolTieIn: 'Best paired with Sleep Rescue or Fuel Rebuild.',
      score: score,
      progress: score / 100,
      icon: Icons.luggage_rounded,
      accent: const Color(0xFF06B6D4),
      steps: const [
        ScenarioStep(
          title: 'Anchor wake time before the trip',
          detail:
              'Keep the wake anchor stable so the trip bends bedtime, not the whole circadian frame.',
          accent: Color(0xFF8B5CF6),
        ),
        ScenarioStep(
          title: 'Pre-load hydration and protein',
          detail:
              'Travel works better when the system is topped up before departure, not when it tries to recover from airport or road-food drift.',
          accent: Color(0xFF22C55E),
        ),
        ScenarioStep(
          title: 'Protect one movement minimum',
          detail:
              'Define the smallest movement dose that keeps the body from feeling shut down after long transit.',
          accent: Color(0xFF38BDF8),
        ),
      ],
    );
  }

  ScenarioBlueprint _raceWeekScenario({
    required ForecastCommandSnapshot forecast,
    required ProtocolCommandSnapshot protocols,
    required ChallengeHubSnapshot challenges,
  }) {
    final score =
        (forecast.forecastScore * 0.26 +
                protocols.commandScore * 0.28 +
                challenges.momentumScore * 0.20 +
                24)
            .round()
            .clamp(0, 100);
    return ScenarioBlueprint(
      id: 'race_week',
      title: 'Race Week',
      windowLabel: 'Peak execution window',
      riskLabel: score >= 75 ? 'Exploit the edge' : 'Protect sharpness',
      summary:
          'A peak week needs less noise, not more effort. This scenario narrows the system around readiness, fuel timing, and restraint.',
      advantage:
          'Better than generic taper advice because it preserves execution quality across the whole week, not only the session itself.',
      forecastEffect:
          'A clean race-week line should lift the 24h and 48h forecast without spending unnecessary energy early.',
      protocolTieIn: 'Best paired with Sharp Day.',
      score: score,
      progress: score / 100,
      icon: Icons.rocket_launch_rounded,
      accent: const Color(0xFFF97316),
      steps: const [
        ScenarioStep(
          title: 'Cut all non-essential effort',
          detail:
              'Protect sharpness by removing optional training and decision noise, not by trying to force one more gain late.',
          accent: Color(0xFFF97316),
        ),
        ScenarioStep(
          title: 'Pre-decide fuel and wake anchors',
          detail:
              'Reduce execution friction by locking the key timing windows before the pressure day arrives.',
          accent: Color(0xFF22C55E),
        ),
        ScenarioStep(
          title: 'Keep momentum emotional, not physical',
          detail:
              'Use challenge energy and focus without converting it into extra load that drains readiness.',
          accent: Color(0xFF14B8A6),
        ),
      ],
    );
  }

  ScenarioBlueprint _deepResetScenario({
    required ForecastCommandSnapshot forecast,
    required ProtocolCommandSnapshot protocols,
    required SleepCommandSnapshot sleep,
  }) {
    final score =
        ((100 - forecast.forecastScore) * 0.32 +
                (100 - sleep.nextDayProtectionScore) * 0.24 +
                (100 - protocols.commandScore) * 0.20 +
                30)
            .round()
            .clamp(0, 100);
    return ScenarioBlueprint(
      id: 'deep_reset',
      title: 'Deep Reset',
      windowLabel: 'System drift / accumulated fatigue',
      riskLabel: score >= 68 ? 'Reset soon' : 'Monitor drift',
      summary:
          'Some weeks do not need optimization, they need a controlled reset. This scenario turns that decision into a clean operating block instead of a vague break.',
      advantage:
          'Better than taking a random day off because it protects the rebound, not just the pause.',
      forecastEffect:
          'A proper reset bends the 72h forecast upward by stopping hidden fatigue from compounding further.',
      protocolTieIn: 'Best paired with Load Reset or Sleep Rescue.',
      score: score,
      progress: score / 100,
      icon: Icons.spa_rounded,
      accent: const Color(0xFF8B5CF6),
      steps: const [
        ScenarioStep(
          title: 'Declare a 24h low-noise block',
          detail:
              'The reset works when it removes pressure from the whole day, not only from one workout slot.',
          accent: Color(0xFF38BDF8),
        ),
        ScenarioStep(
          title: 'Protect sleep before chasing recovery hacks',
          detail:
              'Sleep is the highest-leverage reset tool, so everything else should support it instead of compete with it.',
          accent: Color(0xFF8B5CF6),
        ),
        ScenarioStep(
          title: 'Re-enter with a floor, not a spike',
          detail:
              'Come back in through a minimum effective day so the reset actually carries forward.',
          accent: Color(0xFF14B8A6),
        ),
      ],
    );
  }

  ScenarioBlueprint _consistencySprintScenario({
    required ForecastCommandSnapshot forecast,
    required ProtocolCommandSnapshot protocols,
    required ChallengeHubSnapshot challenges,
  }) {
    final score =
        (((100 - challenges.momentumScore) * 0.32) +
                ((100 - forecast.forecastScore) * 0.16) +
                (protocols.commandScore * 0.20) +
                22)
            .round()
            .clamp(0, 100);
    return ScenarioBlueprint(
      id: 'consistency_sprint',
      title: 'Consistency Sprint',
      windowLabel: '3-5 day restart sequence',
      riskLabel: score >= 66 ? 'Restart the line' : 'Stable enough',
      summary:
          'When the week is slipping, the fastest fix is not motivation but a short consistency scenario that restores closure and visible wins.',
      advantage:
          'Better than generic reminders because it creates a temporary operating lane with a defined exit.',
      forecastEffect:
          'A short sprint can quickly improve the 48h and 72h line by rebuilding follow-through before deeper drift sets in.',
      protocolTieIn: 'Best paired with Consistency Relaunch.',
      score: score,
      progress: score / 100,
      icon: Icons.flag_rounded,
      accent: const Color(0xFF22C55E),
      steps: const [
        ScenarioStep(
          title: 'Shrink the week to one visible win per day',
          detail:
              'The sprint works because it rebuilds reliability before it asks for ambition.',
          accent: Color(0xFF22C55E),
        ),
        ScenarioStep(
          title: 'Use one challenge lane only',
          detail:
              'Focus all momentum into a single lane so progress feels cumulative instead of fragmented.',
          accent: Color(0xFFF97316),
        ),
        ScenarioStep(
          title: 'Close each day deliberately',
          detail:
              'Daily closure is what turns a sprint from hopeful intent into regained identity.',
          accent: Color(0xFF14B8A6),
        ),
      ],
    );
  }
}
