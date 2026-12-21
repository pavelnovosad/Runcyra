import 'package:flutter/material.dart';

import '../../models/adaptive_setup_models.dart';
import '../../models/day_planner_command_models.dart';
import '../../models/forecast_command_models.dart';
import '../../models/nutrition_command_models.dart';
import '../../models/protocol_command_models.dart';
import '../../models/sleep_command_models.dart';
import '../../models/user_profile.dart';
import '../forecast/forecast_command_service.dart';
import '../nutrition/nutrition_command_service.dart';
import '../protocol/protocol_command_service.dart';
import '../setup/adaptive_setup_service.dart';
import '../wellness/sleep_command_service.dart';

class DayPlannerCommandService {
  DayPlannerCommandService({
    ForecastCommandService? forecastService,
    ProtocolCommandService? protocolService,
    AdaptiveSetupService? setupService,
    NutritionCommandService? nutritionService,
    SleepCommandService? sleepService,
  }) : _forecastService = forecastService ?? ForecastCommandService(),
       _protocolService = protocolService ?? ProtocolCommandService(),
       _setupService = setupService ?? AdaptiveSetupService(),
       _nutritionService = nutritionService ?? NutritionCommandService(),
       _sleepService = sleepService ?? SleepCommandService();

  final ForecastCommandService _forecastService;
  final ProtocolCommandService _protocolService;
  final AdaptiveSetupService _setupService;
  final NutritionCommandService _nutritionService;
  final SleepCommandService _sleepService;

  static const Duration _cacheTtl = Duration(minutes: 5);
  static DayPlannerCommandSnapshot? _cachedSnapshot;
  static DateTime? _cacheTimestamp;
  static String? _cachedProfileKey;
  static Future<DayPlannerCommandSnapshot>? _inFlightBuild;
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

  Future<DayPlannerCommandSnapshot> build({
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

  Future<DayPlannerCommandSnapshot> _computeSnapshot({
    required UserProfile profile,
    required String profileKey,
    required int epoch,
  }) async {
    final results = await Future.wait([
      _forecastService.build(profile: profile),
      _protocolService.build(profile: profile),
      _setupService.build(profile: profile),
      _nutritionService.build(),
      _sleepService.build(),
    ]);
    final forecast = results[0] as ForecastCommandSnapshot;
    final protocols = results[1] as ProtocolCommandSnapshot;
    final setup = results[2] as AdaptiveSetupSnapshot;
    final nutrition = results[3] as NutritionCommandSnapshot;
    final sleep = results[4] as SleepCommandSnapshot;

    final plannerScore =
        ((forecast.forecastScore * 0.28) +
                (protocols.commandScore * 0.22) +
                (setup.setupScore * 0.20) +
                (nutrition.fuelScore * 0.18) +
                (sleep.nextDayProtectionScore * 0.12))
            .round()
            .clamp(0, 100);

    final timeline = _buildTimeline(
      forecast: forecast,
      protocols: protocols,
      setup: setup,
      nutrition: nutrition,
      sleep: sleep,
    );
    final pressures = _buildPressures(
      forecast: forecast,
      protocols: protocols,
      nutrition: nutrition,
      sleep: sleep,
    );

    final snapshot = DayPlannerCommandSnapshot(
      plannerScore: plannerScore,
      plannerLabel: plannerScore >= 80
          ? 'Day Plan Strong'
          : plannerScore >= 64
          ? 'Day Plan Ready'
          : 'Day Plan Fragile',
      plannerSummary:
          'This layer is stronger than a normal agenda because it arranges the day around physiological leverage and protection windows instead of around empty time slots.',
      metrics: <DayPlannerMetric>[
        DayPlannerMetric(
          label: 'Execution line',
          value: '$plannerScore',
          unit: '/100',
          status: plannerScore >= 80
              ? 'Tight'
              : plannerScore >= 64
              ? 'Usable'
              : 'Leaky',
          summary:
              'Shows whether the day is arranged tightly enough for readiness to actually turn into output.',
          progress: plannerScore / 100,
          accent: const Color(0xFF06B6D4),
        ),
        DayPlannerMetric(
          label: 'Protocol fit',
          value: '${protocols.commandScore}',
          unit: '/100',
          status: protocols.activeProtocol != null ? 'Active' : 'Idle',
          summary:
              'A stronger day planner does not just schedule tasks. It knows which operating mode the day should run under.',
          progress: protocols.commandScore / 100,
          accent: const Color(0xFF14B8A6),
        ),
        DayPlannerMetric(
          label: 'Protection window',
          value: '${sleep.nextDayProtectionScore}',
          unit: '/100',
          status: sleep.nextDayProtectionScore >= 74 ? 'Protected' : 'Exposed',
          summary:
              'Makes the most fragile part of the day visible so the user knows where drift is most likely to enter.',
          progress: sleep.nextDayProtectionScore / 100,
          accent: const Color(0xFF8B5CF6),
        ),
      ],
      timeline: timeline,
      pressures: pressures,
    );
    if (_cacheEpoch == epoch) {
      _cachedSnapshot = snapshot;
      _cacheTimestamp = DateTime.now();
      _cachedProfileKey = profileKey;
    }
    return snapshot;
  }

  List<DayTimelineBlock> _buildTimeline({
    required ForecastCommandSnapshot forecast,
    required ProtocolCommandSnapshot protocols,
    required AdaptiveSetupSnapshot setup,
    required NutritionCommandSnapshot nutrition,
    required SleepCommandSnapshot sleep,
  }) {
    final primary = setup.primaryLane.title;
    final activeProtocol =
        protocols.activeProtocol?.title ?? 'No live protocol';
    final firstAction = forecast.horizons.isNotEmpty
        ? forecast.horizons.first.priorityAction
        : 'Protect the highest-leverage part of the day.';

    return <DayTimelineBlock>[
      DayTimelineBlock(
        title: 'Morning anchor',
        windowLabel: 'Wake + first 90 min',
        intent: 'Stabilize the day before friction arrives',
        summary:
            'Open with the $primary lane, close the hydration/protein gap early, and make the first decision of the day low-effort and repeatable.',
        protectionNote:
            'This window prevents the rest of the day from inheriting low-signal chaos.',
        accent: const Color(0xFF22C55E),
      ),
      DayTimelineBlock(
        title: 'Prime work block',
        windowLabel: 'Best focus / training slot',
        intent: 'Spend the edge where it matters most',
        summary:
            '$firstAction The day planner uses the strongest forecast window instead of treating all hours as equal.',
        protectionNote:
            'Do not place admin, random messaging, or reactive tasks where readiness is supposed to convert.',
        accent: const Color(0xFF38BDF8),
      ),
      DayTimelineBlock(
        title: 'Midday protection',
        windowLabel: 'Energy drift window',
        intent: 'Prevent hidden drop-off',
        summary:
            'Use a short recovery block, protect nutrition timing, and avoid stacking more stress on top of the natural midday compression.',
        protectionNote:
            'This is where the day usually bends downward if the system is left unmanaged.',
        accent: const Color(0xFFF59E0B),
      ),
      DayTimelineBlock(
        title: 'Evening close',
        windowLabel: 'Last 2-3 hours',
        intent: 'Bank tomorrow before the day ends',
        summary:
            'Close under $activeProtocol, protect the wake anchor, and simplify the night so tomorrow starts with less carryover friction.',
        protectionNote:
            'A strong day is not finished when output is done. It is finished when the next morning has been protected.',
        accent: const Color(0xFF8B5CF6),
      ),
    ];
  }

  List<DayPressureCard> _buildPressures({
    required ForecastCommandSnapshot forecast,
    required ProtocolCommandSnapshot protocols,
    required NutritionCommandSnapshot nutrition,
    required SleepCommandSnapshot sleep,
  }) {
    final horizon = forecast.horizons.isNotEmpty
        ? forecast.horizons.first
        : null;
    return <DayPressureCard>[
      DayPressureCard(
        title: 'Best conversion window',
        levelLabel: horizon?.riskLabel ?? 'Manage',
        summary: horizon == null
            ? 'Use the strongest part of the day for the one outcome that matters most.'
            : horizon.priorityAction,
        accent: const Color(0xFF38BDF8),
        positive: true,
      ),
      DayPressureCard(
        title: 'Protocol pressure',
        levelLabel: protocols.activeProtocol != null ? 'Directed' : 'Loose',
        summary: protocols.activeProtocol != null
            ? 'The day already has a live operating mode, so decisions can stay narrower and cheaper.'
            : 'Without a live protocol, the day is more likely to leak into reactive choices.',
        accent: const Color(0xFF14B8A6),
        positive: protocols.activeProtocol != null,
      ),
      DayPressureCard(
        title: 'Late-day exposure',
        levelLabel: sleep.nextDayProtectionScore >= 74 ? 'Guarded' : 'Open',
        summary: nutrition.fuelScore >= 72
            ? 'Evening drift is lower because fuel debt is not stacking into the night.'
            : 'The late day is vulnerable because unfinished fuel debt can spill directly into sleep and tomorrow readiness.',
        accent: const Color(0xFF8B5CF6),
        positive:
            sleep.nextDayProtectionScore >= 74 && nutrition.fuelScore >= 72,
      ),
    ];
  }
}
