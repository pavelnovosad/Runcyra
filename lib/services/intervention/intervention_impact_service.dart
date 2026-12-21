import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/habit_models.dart';
import '../../models/intervention_impact_models.dart';
import '../../models/nutrition_command_models.dart';
import '../../models/performance_center_snapshot.dart';
import '../../models/protocol_command_models.dart';
import '../../models/sleep_command_models.dart';
import '../../models/user_profile.dart';
import '../../models/weekly_os_models.dart';
import '../habits/habit_service.dart';
import '../nutrition/nutrition_command_service.dart';
import '../performance/performance_center_service.dart';
import '../protocol/protocol_command_service.dart';
import '../aws/aws_backup_service.dart';
import '../weekly/weekly_os_service.dart';
import '../wellness/sleep_command_service.dart';

class InterventionImpactService {
  InterventionImpactService({
    PerformanceCenterService? performanceService,
    NutritionCommandService? nutritionService,
    SleepCommandService? sleepService,
    HabitService? habitService,
    ProtocolCommandService? protocolService,
    WeeklyOsService? weeklyOsService,
  }) : _performanceService = performanceService ?? PerformanceCenterService(),
       _nutritionService = nutritionService ?? NutritionCommandService(),
       _sleepService = sleepService ?? SleepCommandService(),
       _habitService = habitService ?? HabitService(),
       _protocolService = protocolService ?? ProtocolCommandService(),
       _weeklyOsService = weeklyOsService ?? WeeklyOsService();

  static const String _stateKey = 'intervention_impact_state_v1';
  static const Duration _cacheTtl = Duration(seconds: 60);
  static InterventionImpactSnapshot? _cachedSnapshot;
  static DateTime? _cachedAt;
  static String? _cachedProfileKey;
  static Future<InterventionImpactSnapshot>? _inFlightBuild;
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

  final PerformanceCenterService _performanceService;
  final NutritionCommandService _nutritionService;
  final SleepCommandService _sleepService;
  final HabitService _habitService;
  final ProtocolCommandService _protocolService;
  final WeeklyOsService _weeklyOsService;

  Future<InterventionImpactSnapshot> build({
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

  Future<InterventionImpactSnapshot> _computeBuild({
    required UserProfile profile,
  }) async {
    final performanceFuture = _performanceService.build(profile: profile);
    final nutritionFuture = _nutritionService.build();
    final sleepFuture = _sleepService.build();
    final habitsFuture = _habitService.getDashboardSnapshot();
    final protocolsFuture = _protocolService.build(profile: profile);
    final weeklyFuture = _weeklyOsService.build(profile: profile);
    final stateFuture = _loadState();
    await Future.wait([
      performanceFuture,
      nutritionFuture,
      sleepFuture,
      habitsFuture,
      protocolsFuture,
      weeklyFuture,
      stateFuture,
    ]);
    final performance = await performanceFuture;
    final nutrition = await nutritionFuture;
    final sleep = await sleepFuture;
    final habits = await habitsFuture;
    final protocols = await protocolsFuture;
    final weekly = await weeklyFuture;
    final state = await stateFuture;

    final interventions = _buildInterventions(
      performance: performance,
      nutrition: nutrition,
      sleep: sleep,
      habits: habits,
      protocols: protocols,
      weekly: weekly,
      state: state,
    )..sort((a, b) => b.expectedUplift.compareTo(a.expectedUplift));

    final provedCount = interventions
        .where((item) => item.verdict == InterventionVerdict.proved)
        .length;
    final leakingCount = interventions
        .where((item) => item.verdict == InterventionVerdict.leaking)
        .length;
    final confidenceAverage = interventions.isEmpty
        ? 0.0
        : interventions.map((item) => item.confidence).reduce((a, b) => a + b) /
              interventions.length;

    final score =
        ((performance.edgeScore * 0.22) +
                (nutrition.fuelScore * 0.18) +
                (sleep.nextDayProtectionScore * 0.18) +
                (weekly.weekScore * 0.18) +
                (confidenceAverage * 100 * 0.14) +
                (provedCount * 12) -
                (leakingCount * 8))
            .round()
            .clamp(0, 100);

    return InterventionImpactSnapshot(
      commandScore: score,
      commandLabel: score >= 82
          ? 'Impact Map Strong'
          : score >= 66
          ? 'Impact Map Useful'
          : 'Impact Map Thin',
      commandSummary:
          'This layer is stronger than normal insights because it does not stop at recommendations. It ranks what is most likely to move the system and remembers what has already proved itself for this user.',
      metrics: <InterventionImpactMetric>[
        InterventionImpactMetric(
          label: 'Proof coverage',
          value: '$provedCount',
          unit: '/${interventions.length}',
          status: provedCount >= 3
              ? 'Built'
              : provedCount >= 1
              ? 'Growing'
              : 'Sparse',
          summary:
              'Shows how much of the system is backed by validated interventions rather than generic best practices.',
          progress: interventions.isEmpty
              ? 0
              : provedCount / interventions.length,
          accent: const Color(0xFF22C55E),
        ),
        InterventionImpactMetric(
          label: 'Leak pressure',
          value: '$leakingCount',
          unit: '/${interventions.length}',
          status: leakingCount == 0
              ? 'Contained'
              : leakingCount <= 1
              ? 'Watch'
              : 'Bleeding',
          summary:
              'A better system also shows what is consuming effort without giving enough return, so the user can stop over-investing in weak lanes.',
          progress: interventions.isEmpty
              ? 0
              : leakingCount / interventions.length,
          accent: const Color(0xFFF97316),
        ),
        InterventionImpactMetric(
          label: 'Inference confidence',
          value: '${(confidenceAverage * 100).round()}',
          unit: '/100',
          status: confidenceAverage >= 0.78
              ? 'Convincing'
              : confidenceAverage >= 0.58
              ? 'Useful'
              : 'Early',
          summary:
              'This tells the user how much of the impact map is already supported by coherent signals rather than by loose assumptions.',
          progress: confidenceAverage,
          accent: const Color(0xFF38BDF8),
        ),
        InterventionImpactMetric(
          label: 'Operating gain',
          value: '$score',
          unit: '/100',
          status: score >= 82
              ? 'Leveraged'
              : score >= 66
              ? 'Movable'
              : 'Hidden',
          summary:
              'The point of this layer is leverage discovery. It reveals where one deliberate intervention can move multiple systems at once.',
          progress: score / 100,
          accent: const Color(0xFF8B5CF6),
        ),
      ],
      insights: <InterventionInsightCard>[
        InterventionInsightCard(
          title: 'Highest leverage lane',
          status: interventions.first.driver,
          summary:
              '${interventions.first.title} is currently the strongest intervention because it has the cleanest link to system uplift across recovery, execution, and consistency.',
          accent: interventions.first.accent,
          progress: interventions.first.expectedUplift / 100,
        ),
        InterventionInsightCard(
          title: 'What is already proved',
          status: '$provedCount proved',
          summary: provedCount == 0
              ? 'Nothing is fully validated yet, which means the app should keep helping the user separate assumptions from real return.'
              : 'The product now remembers interventions that actually work for this user, which is more valuable than repeating broad advice forever.',
          accent: const Color(0xFF22C55E),
          progress: interventions.isEmpty
              ? 0
              : provedCount / interventions.length,
        ),
        InterventionInsightCard(
          title: 'What may be leaking',
          status: '$leakingCount leaking',
          summary: leakingCount == 0
              ? 'No major leak is marked yet, so current effort is not obviously being wasted.'
              : 'Leak markers prevent the user from overcommitting to routines that feel disciplined but are not producing enough movement.',
          accent: const Color(0xFFF97316),
          progress: interventions.isEmpty
              ? 0
              : leakingCount / interventions.length,
        ),
      ],
      interventions: interventions,
    );
  }

  Future<void> setVerdict({
    required String interventionId,
    required InterventionVerdict verdict,
  }) async {
    final state = await _loadState();
    final next = Map<String, String>.from(state.verdicts);
    next[interventionId] = verdict.name;
    await _saveState(InterventionImpactState(verdicts: next));
    clearCache();
    AwsBackupService.instance.scheduleSync();
  }

  List<InterventionImpactItem> _buildInterventions({
    required PerformanceCenterSnapshot performance,
    required NutritionCommandSnapshot nutrition,
    required SleepCommandSnapshot sleep,
    required HabitsDashboardSnapshot habits,
    required ProtocolCommandSnapshot protocols,
    required WeeklyOsSnapshot weekly,
    required InterventionImpactState state,
  }) {
    return <InterventionImpactItem>[
      _item(
        id: 'sleep_lock',
        title: 'Lock the evening protection lane',
        driver: 'Sleep protection',
        expectedUplift: ((100 - sleep.nextDayProtectionScore) * 0.48 + 40)
            .round()
            .clamp(0, 100),
        summary:
            'The evening system is still one of the biggest levers because stronger sleep protection lifts tomorrow readiness, energy carry, and training quality at once.',
        proofReason:
            'Sleep protection is weak enough that improving it should create visible system movement quickly.',
        confidence:
            ((sleep.nextDayProtectionScore + performance.edgeScore) / 200)
                .clamp(0.0, 1.0),
        accent: const Color(0xFF8B5CF6),
        icon: Icons.bedtime_rounded,
        state: state,
      ),
      _item(
        id: 'fuel_timing',
        title: 'Tighten fuel timing around load',
        driver: 'Nutrition timing',
        expectedUplift: ((100 - nutrition.fuelScore) * 0.50 + 34).round().clamp(
          0,
          100,
        ),
        summary:
            'Fuel timing is a high-return lane when readiness is decent but day execution still slips or sessions feel flatter than they should.',
        proofReason:
            'The current nutrition stack still has enough slack that better timing should raise both training output and recovery feel.',
        confidence: ((nutrition.fuelScore + performance.edgeScore) / 200).clamp(
          0.0,
          1.0,
        ),
        accent: const Color(0xFF22C55E),
        icon: Icons.restaurant_rounded,
        state: state,
      ),
      _item(
        id: 'protocol_activation',
        title: 'Run a real protocol instead of generic effort',
        driver: 'Execution mode',
        expectedUplift: ((100 - protocols.commandScore) * 0.44 + 36)
            .round()
            .clamp(0, 100),
        summary:
            'A live protocol reduces wasted decision energy and usually raises follow-through faster than adding more rules.',
        proofReason: protocols.activeProtocol == null
            ? 'No active protocol means the system is still exposed to context switching.'
            : 'There is already a live protocol, so this lane can be proved or disproved quickly based on execution quality.',
        confidence:
            ((protocols.commandScore + habits.completionRate * 100) / 200)
                .clamp(0.0, 1.0),
        accent: const Color(0xFF14B8A6),
        icon: Icons.route_rounded,
        state: state,
      ),
      _item(
        id: 'habit_closure',
        title: 'Close the day with fewer but stickier habits',
        driver: 'Consistency',
        expectedUplift: ((100 - habits.completionRate * 100) * 0.54 + 28)
            .round()
            .clamp(0, 100),
        summary:
            'When consistency is patchy, the smartest gain often comes from making the baseline easier to carry instead of stacking more ambition on top.',
        proofReason:
            'Completion rate still leaves enough room for simpler closures to create fast wins.',
        confidence: habits.completionRate.clamp(0.0, 1.0),
        accent: const Color(0xFFAA00FF),
        icon: Icons.checklist_rounded,
        state: state,
      ),
      _item(
        id: 'week_structure',
        title: 'Protect the weekly push-build-reset rhythm',
        driver: 'Week architecture',
        expectedUplift: ((100 - weekly.weekScore) * 0.46 + 30).round().clamp(
          0,
          100,
        ),
        summary:
            'If the week has weak architecture, even good single days tend to leak away before they compound into a real trend.',
        proofReason:
            'Week structure is one of the few interventions that can improve both stress handling and performance carryover at the same time.',
        confidence: (weekly.weekScore / 100).clamp(0.0, 1.0),
        accent: const Color(0xFF34D399),
        icon: Icons.view_week_rounded,
        state: state,
      ),
    ];
  }

  InterventionImpactItem _item({
    required String id,
    required String title,
    required String driver,
    required int expectedUplift,
    required String summary,
    required String proofReason,
    required double confidence,
    required Color accent,
    required IconData icon,
    required InterventionImpactState state,
  }) {
    final verdict = InterventionVerdict.values.firstWhere(
      (value) => value.name == state.verdicts[id],
      orElse: () => InterventionVerdict.open,
    );
    return InterventionImpactItem(
      id: id,
      title: title,
      driver: driver,
      expectedUplift: expectedUplift,
      summary: summary,
      proofReason: proofReason,
      verdict: verdict,
      confidence: confidence,
      accent: accent,
      icon: icon,
    );
  }

  Future<InterventionImpactState> _loadState() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_stateKey);
    if (raw == null || raw.isEmpty) {
      return const InterventionImpactState(verdicts: <String, String>{});
    }
    try {
      return InterventionImpactState.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );
    } catch (_) {
      return const InterventionImpactState(verdicts: <String, String>{});
    }
  }

  Future<void> _saveState(InterventionImpactState state) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_stateKey, jsonEncode(state.toJson()));
  }
}
