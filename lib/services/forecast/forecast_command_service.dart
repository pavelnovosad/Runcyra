import 'package:flutter/material.dart';

import '../../models/challenge_hub_models.dart';
import '../../models/forecast_command_models.dart';
import '../../models/habit_models.dart';
import '../../models/nutrition_command_models.dart';
import '../../models/performance_center_snapshot.dart';
import '../../models/sleep_command_models.dart';
import '../../models/user_profile.dart';
import '../challenges/challenge_hub_service.dart';
import '../habits/habit_service.dart';
import '../nutrition/nutrition_command_service.dart';
import '../performance/performance_center_service.dart';
import '../wellness/sleep_command_service.dart';

class ForecastCommandService {
  ForecastCommandService({
    PerformanceCenterService? performanceService,
    NutritionCommandService? nutritionService,
    SleepCommandService? sleepService,
    HabitService? habitService,
    ChallengeHubService? challengeService,
  }) : _performanceService = performanceService ?? PerformanceCenterService(),
       _nutritionService = nutritionService ?? NutritionCommandService(),
       _sleepService = sleepService ?? SleepCommandService(),
       _habitService = habitService ?? HabitService(),
       _challengeService = challengeService ?? ChallengeHubService();

  final PerformanceCenterService _performanceService;
  final NutritionCommandService _nutritionService;
  final SleepCommandService _sleepService;
  final HabitService _habitService;
  final ChallengeHubService _challengeService;

  static const Duration _cacheTtl = Duration(minutes: 5);
  static ForecastCommandSnapshot? _cachedSnapshot;
  static DateTime? _cacheTimestamp;
  static String? _cachedProfileKey;
  static Future<ForecastCommandSnapshot>? _inFlightBuild;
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

  Future<ForecastCommandSnapshot> build({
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

  Future<ForecastCommandSnapshot> _computeSnapshot({
    required UserProfile profile,
    required String profileKey,
    required int epoch,
  }) async {
    final results = await Future.wait([
      _performanceService.build(profile: profile),
      _nutritionService.build(),
      _sleepService.build(),
      _habitService.getDashboardSnapshot(),
      _challengeService.build(profile: profile),
    ]);
    final performance = results[0] as PerformanceCenterSnapshot;
    final nutrition = results[1] as NutritionCommandSnapshot;
    final sleep = results[2] as SleepCommandSnapshot;
    final habits = results[3] as HabitsDashboardSnapshot;
    final challenges = results[4] as ChallengeHubSnapshot;

    final forecastScore =
        ((performance.edgeScore * 0.34) +
                (sleep.nextDayProtectionScore * 0.28) +
                (nutrition.fuelScore * 0.20) +
                (habits.completionRate * 100 * 0.10) +
                (challenges.momentumScore * 0.08))
            .round()
            .clamp(0, 100);

    final horizons = _buildHorizons(
      performance: performance,
      sleep: sleep,
      nutrition: nutrition,
      habits: habits,
    );
    final shifts = _buildShifts(
      performance: performance,
      sleep: sleep,
      nutrition: nutrition,
      habits: habits,
      challenges: challenges,
    );

    final snapshot = ForecastCommandSnapshot(
      forecastScore: forecastScore,
      forecastLabel: forecastScore >= 80
          ? 'Trajectory Strong'
          : forecastScore >= 64
          ? 'Trajectory Manageable'
          : 'Trajectory Fragile',
      forecastSummary:
          'This layer is stronger than normal readiness views because it projects the next 72 hours and shows where today’s decisions are likely to bend the curve.',
      metrics: <ForecastMetric>[
        ForecastMetric(
          label: '72h outlook',
          value: '$forecastScore',
          unit: '/100',
          status: forecastScore >= 80
              ? 'Clear'
              : forecastScore >= 64
              ? 'Mixed'
              : 'Risk',
          summary:
              'A forward signal that helps the user steer the next three days instead of constantly reacting to damage after it lands.',
          progress: forecastScore / 100,
          accent: const Color(0xFF38BDF8),
        ),
        ForecastMetric(
          label: 'Sleep carryover',
          value: '${sleep.nextDayProtectionScore}',
          unit: '/100',
          status: sleep.nextDayProtectionScore >= 76 ? 'Stable' : 'Soft',
          summary:
              'Captures whether tonight is likely to stabilize the next day or allow fatigue pressure to keep leaking forward.',
          progress: sleep.nextDayProtectionScore / 100,
          accent: const Color(0xFF8B5CF6),
        ),
        ForecastMetric(
          label: 'Fuel carryover',
          value: '${nutrition.fuelScore}',
          unit: '/100',
          status: nutrition.fuelScore >= 74 ? 'Covered' : 'Leaking',
          summary:
              'Shows whether the current fuel setup is strong enough to support tomorrow or still creates deferred energy debt.',
          progress: nutrition.fuelScore / 100,
          accent: const Color(0xFF22C55E),
        ),
      ],
      horizons: horizons,
      shifts: shifts,
    );
    if (_cacheEpoch == epoch) {
      _cachedSnapshot = snapshot;
      _cacheTimestamp = DateTime.now();
      _cachedProfileKey = profileKey;
    }
    return snapshot;
  }

  List<ForecastHorizonCard> _buildHorizons({
    required PerformanceCenterSnapshot performance,
    required SleepCommandSnapshot sleep,
    required NutritionCommandSnapshot nutrition,
    required HabitsDashboardSnapshot habits,
  }) {
    final baseline = performance.edgeScore;
    final habitLift = (habits.completionRate * 10).round();
    final h24 =
        (baseline * 0.45 +
                sleep.nextDayProtectionScore * 0.30 +
                nutrition.fuelScore * 0.20 +
                habitLift * 0.05)
            .round()
            .clamp(0, 100);
    final e24 =
        ((performance.bodyEnergy * 0.55) +
                (nutrition.fuelScore * 0.25) +
                (sleep.nextDayProtectionScore * 0.20))
            .round()
            .clamp(0, 100);
    final h48 =
        (h24 -
                ((100 - sleep.nextDayProtectionScore) * 0.10).round() +
                ((nutrition.fuelScore - 70) * 0.12).round())
            .clamp(0, 100);
    final e48 =
        (e24 -
                ((100 - nutrition.fuelScore) * 0.08).round() +
                ((habits.completionRate * 100 - 70) * 0.05).round())
            .clamp(0, 100);
    final h72 =
        (h48 -
                ((100 - performance.loadAlignment) * 0.08).round() +
                (sleep.nextDayProtectionScore >= 78 ? 5 : -4))
            .clamp(0, 100);
    final e72 =
        (e48 -
                ((100 - performance.bodyEnergy) * 0.06).round() +
                (nutrition.hydrationProgress >= 0.8 ? 4 : -5))
            .clamp(0, 100);

    return <ForecastHorizonCard>[
      ForecastHorizonCard(
        title: 'Tomorrow',
        windowLabel: '0-24h',
        readinessScore: h24,
        energyScore: e24,
        riskLabel: h24 >= 78
            ? 'Push window'
            : h24 >= 64
            ? 'Manage'
            : 'Protect',
        summary:
            'Tomorrow is where tonight’s sleep protection and today’s fuel choices will hit first.',
        priorityAction: h24 >= 78
            ? 'Use the best training slot early.'
            : h24 >= 64
            ? 'Keep the day sharp and low-noise.'
            : 'Cut optional load before fatigue compounds.',
        accent: const Color(0xFF38BDF8),
      ),
      ForecastHorizonCard(
        title: 'Two-day curve',
        windowLabel: '24-48h',
        readinessScore: h48,
        energyScore: e48,
        riskLabel: h48 >= 76
            ? 'Holding'
            : h48 >= 60
            ? 'Drift risk'
            : 'Slip',
        summary:
            'This window shows whether the system is absorbing pressure cleanly or quietly leaking output.',
        priorityAction: h48 >= 76
            ? 'Bank momentum, do not overspend it.'
            : h48 >= 60
            ? 'Hold habits and hydration tighter.'
            : 'Trigger a reset protocol before the week bends.',
        accent: const Color(0xFF22C55E),
      ),
      ForecastHorizonCard(
        title: '72h trajectory',
        windowLabel: '48-72h',
        readinessScore: h72,
        energyScore: e72,
        riskLabel: h72 >= 74
            ? 'Stable line'
            : h72 >= 58
            ? 'Bend'
            : 'Break risk',
        summary:
            'A three-day forecast turns scattered daily signals into an actual trajectory the user can steer.',
        priorityAction: h72 >= 74
            ? 'Keep the line clean and consistent.'
            : h72 >= 58
            ? 'Guard sleep and skip low-value friction.'
            : 'Reset load and rebuild fuel before pushing again.',
        accent: const Color(0xFFF59E0B),
      ),
    ];
  }

  List<ForecastShiftCard> _buildShifts({
    required PerformanceCenterSnapshot performance,
    required SleepCommandSnapshot sleep,
    required NutritionCommandSnapshot nutrition,
    required HabitsDashboardSnapshot habits,
    required ChallengeHubSnapshot challenges,
  }) {
    final nightDelta = ((sleep.nextDayProtectionScore - 70) * 0.20).round();
    final fuelDelta = ((nutrition.fuelScore - 70) * 0.18).round();
    final consistencyDelta =
        (((habits.completionRate * 100).round() - 70) * 0.15).round();
    final loadDelta = ((performance.loadAlignment - 70) * 0.16).round();
    final momentumDelta = ((challenges.momentumScore - 68) * 0.12).round();

    return <ForecastShiftCard>[
      ForecastShiftCard(
        title: 'If tonight lands clean',
        deltaLabel: _deltaLabel(nightDelta),
        summary: nightDelta >= 0
            ? 'A stable bedtime and wake anchor likely lift tomorrow more than another late rescue would.'
            : 'Tonight is currently weak enough to bend the next day down unless it is protected deliberately.',
        accent: const Color(0xFF8B5CF6),
        positive: nightDelta >= 0,
      ),
      ForecastShiftCard(
        title: 'If fuel closes today',
        deltaLabel: _deltaLabel(fuelDelta),
        summary: fuelDelta >= 0
            ? 'Closing hydration and timing gaps should carry usable energy forward instead of forcing a reactive rebuild tomorrow.'
            : 'Unfinished fuel debt is likely to show up as flat energy, not as obvious hunger alone.',
        accent: const Color(0xFF22C55E),
        positive: fuelDelta >= 0,
      ),
      ForecastShiftCard(
        title: 'If the day stays tight',
        deltaLabel: _deltaLabel(consistencyDelta + loadDelta + momentumDelta),
        summary: consistencyDelta + loadDelta + momentumDelta >= 0
            ? 'Consistency, smarter load, and live momentum are likely to reinforce each other across the next few days.'
            : 'Loose habits plus misaligned load quietly pull the whole line down even when individual metrics look acceptable.',
        accent: const Color(0xFF14B8A6),
        positive: consistencyDelta + loadDelta + momentumDelta >= 0,
      ),
    ];
  }

  String _deltaLabel(int delta) {
    if (delta > 0) {
      return '+$delta forecast';
    }
    if (delta < 0) {
      return '$delta forecast';
    }
    return '0 shift';
  }
}
