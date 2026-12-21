import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/challenge_hub_models.dart';
import '../../models/habit_models.dart';
import '../../models/nutrition_command_models.dart';
import '../../models/performance_center_snapshot.dart';
import '../../models/protocol_command_models.dart';
import '../../models/resource_vault_models.dart';
import '../../models/sleep_command_models.dart';
import '../../models/user_profile.dart';
import '../challenges/challenge_hub_service.dart';
import '../habits/habit_service.dart';
import '../nutrition/nutrition_command_service.dart';
import '../performance/performance_center_service.dart';
import '../resources/resource_vault_service.dart';
import '../aws/aws_backup_service.dart';
import '../wellness/sleep_command_service.dart';

class ProtocolCommandService {
  ProtocolCommandService({
    PerformanceCenterService? performanceService,
    SleepCommandService? sleepService,
    NutritionCommandService? nutritionService,
    HabitService? habitService,
    ChallengeHubService? challengeService,
    ResourceVaultService? resourceVaultService,
  }) : _performanceService = performanceService ?? PerformanceCenterService(),
       _sleepService = sleepService ?? SleepCommandService(),
       _nutritionService = nutritionService ?? NutritionCommandService(),
       _habitService = habitService ?? HabitService(),
       _challengeService = challengeService ?? ChallengeHubService(),
       _resourceVaultService = resourceVaultService ?? ResourceVaultService();

  static const String _activeKey = 'protocol_command_active_v1';
  static const Duration _cacheTtl = Duration(minutes: 5);
  static ProtocolCommandSnapshot? _cachedSnapshot;
  static DateTime? _cacheTimestamp;
  static String? _cachedProfileKey;
  static Future<ProtocolCommandSnapshot>? _inFlightBuild;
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

  final PerformanceCenterService _performanceService;
  final SleepCommandService _sleepService;
  final NutritionCommandService _nutritionService;
  final HabitService _habitService;
  final ChallengeHubService _challengeService;
  final ResourceVaultService _resourceVaultService;

  Future<ProtocolCommandSnapshot> build({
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

  Future<ProtocolCommandSnapshot> _computeSnapshot({
    required UserProfile profile,
    required String profileKey,
    required int epoch,
  }) async {
    final results = await Future.wait([
      _performanceService.build(profile: profile),
      _sleepService.build(),
      _nutritionService.build(),
      _habitService.getDashboardSnapshot(),
      _challengeService.build(profile: profile),
      _resourceVaultService.build(profile: profile),
      _loadActiveState(),
    ]);
    final performance = results[0] as PerformanceCenterSnapshot;
    final sleep = results[1] as SleepCommandSnapshot;
    final nutrition = results[2] as NutritionCommandSnapshot;
    final habits = results[3] as HabitsDashboardSnapshot;
    final challenges = results[4] as ChallengeHubSnapshot;
    final resources = results[5] as ResourceVaultSnapshot;
    final activeState = results[6] as ActiveProtocolState?;

    final protocols = <ProtocolBlueprint>[
      _sleepRescueProtocol(
        performance: performance,
        sleep: sleep,
        nutrition: nutrition,
        habits: habits,
      ),
      _fuelRebuildProtocol(
        nutrition: nutrition,
        performance: performance,
        sleep: sleep,
      ),
      _loadResetProtocol(
        performance: performance,
        sleep: sleep,
        resources: resources,
      ),
      _consistencyRelaunchProtocol(
        habits: habits,
        challenges: challenges,
        resources: resources,
      ),
      _sharpDayProtocol(
        performance: performance,
        nutrition: nutrition,
        habits: habits,
        challenges: challenges,
      ),
    ].map((protocol) => _mergeActiveState(protocol, activeState)).toList();

    protocols.sort((a, b) => b.score.compareTo(a.score));

    final activeProtocol = protocols.cast<ProtocolBlueprint?>().firstWhere(
      (protocol) => protocol?.isActive == true,
      orElse: () => null,
    );

    final commandScore = protocols.isEmpty
        ? 0
        : (protocols
                      .take(3)
                      .map((protocol) => protocol.score)
                      .reduce((a, b) => a + b) /
                  protocols.take(3).length)
              .round()
              .clamp(0, 100);

    final metrics = <ProtocolMetric>[
      ProtocolMetric(
        label: 'Execution pressure',
        value: '${protocols.first.score}',
        unit: '/100',
        status: protocols.first.statusLabel,
        summary:
            'Measures whether the system should stay in normal mode or shift into a more protective operating protocol.',
        progress: protocols.first.score / 100,
        accent: protocols.first.accent,
      ),
      ProtocolMetric(
        label: 'Stack cohesion',
        value:
            '${((performance.edgeScore + nutrition.fuelScore + sleep.nextDayProtectionScore) / 3).round()}',
        unit: '/100',
        status: performance.edgeScore >= 76 ? 'Aligned' : 'Drifting',
        summary:
            'A strong protocol layer turns scattered signals into one executable mode instead of leaving the user to translate three dashboards alone.',
        progress:
            ((performance.edgeScore +
                        nutrition.fuelScore +
                        sleep.nextDayProtectionScore) /
                    300)
                .clamp(0.0, 1.0),
        accent: const Color(0xFF38BDF8),
      ),
      ProtocolMetric(
        label: 'Follow-through',
        value: '${(habits.completionRate * 100).round()}',
        unit: '/100',
        status: habits.completionRate >= 0.75 ? 'Sticky' : 'Leaky',
        summary:
            'Protocols become better than plain plans when they are short enough to execute and visibly connected to the user’s consistency state.',
        progress: habits.completionRate.clamp(0.0, 1.0),
        accent: const Color(0xFF22C55E),
      ),
    ];

    final snapshot = ProtocolCommandSnapshot(
      commandScore: commandScore,
      commandLabel: commandScore >= 78
          ? 'Protocol Layer Strong'
          : commandScore >= 62
          ? 'Protocol Layer Ready'
          : 'Protocol Layer Thin',
      commandSummary:
          'This layer is stronger than normal plans because it converts multiple command systems into operating modes the user can actually execute in the real day.',
      metrics: metrics,
      protocols: protocols,
      activeProtocol: activeProtocol,
    );
    if (_cacheEpoch == epoch) {
      _cachedSnapshot = snapshot;
      _cacheTimestamp = DateTime.now();
      _cachedProfileKey = profileKey;
    }
    return snapshot;
  }

  Future<void> activateProtocol(String protocolId) async {
    final prefs = await SharedPreferences.getInstance();
    final next = ActiveProtocolState(
      protocolId: protocolId,
      startedAt: DateTime.now(),
      completedStepIds: const <String>[],
    );
    await prefs.setString(_activeKey, jsonEncode(next.toJson()));
    clearCache();
    AwsBackupService.instance.scheduleSync();
  }

  Future<void> clearActiveProtocol() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_activeKey);
    clearCache();
    AwsBackupService.instance.scheduleSync();
  }

  Future<void> toggleStep({
    required String protocolId,
    required String stepId,
  }) async {
    final current = await _loadActiveState();
    if (current == null || current.protocolId != protocolId) {
      return;
    }
    final nextIds = current.completedStepIds.toSet();
    if (!nextIds.add(stepId)) {
      nextIds.remove(stepId);
    }
    final next = ActiveProtocolState(
      protocolId: protocolId,
      startedAt: current.startedAt,
      completedStepIds: nextIds.toList(growable: false),
    );
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_activeKey, jsonEncode(next.toJson()));
    clearCache();
    AwsBackupService.instance.scheduleSync();
  }

  ProtocolBlueprint _sleepRescueProtocol({
    required PerformanceCenterSnapshot performance,
    required SleepCommandSnapshot sleep,
    required NutritionCommandSnapshot nutrition,
    required HabitsDashboardSnapshot habits,
  }) {
    final latestSignal = habits.latestCheckIn?.readinessSignal ?? 68;
    final score =
        ((100 - sleep.nextDayProtectionScore) * 0.45 +
                (100 - performance.edgeScore) * 0.24 +
                (100 - nutrition.fuelScore) * 0.16 +
                (100 - latestSignal) * 0.15)
            .round()
            .clamp(0, 100);
    return ProtocolBlueprint(
      id: 'sleep_rescue',
      title: 'Sleep Rescue',
      summary:
          'Protect tonight hard when tomorrow is already fragile. This protocol shrinks decision fatigue and preserves output before low sleep spills into the next day.',
      triggerReason:
          'Best when next-day protection is weak, body energy is soft, or the latest check-in already shows drift.',
      advantage:
          'Better than a smart alarm because it manages the whole evening system, not just the wake-up moment.',
      durationLabel: 'One evening reset',
      statusLabel: score >= 70 ? 'Run tonight' : 'Optional',
      score: score,
      progress: 0,
      accent: const Color(0xFF8B5CF6),
      icon: Icons.bedtime_rounded,
      isActive: false,
      steps: const [
        ProtocolActionStep(
          id: 'sleep_rescue_anchor',
          title: 'Lock the wake anchor',
          detail:
              'Keep tomorrow’s wake time stable and shift tonight around it instead of chasing random extra sleep late in the morning.',
          moduleLabel: 'Sleep',
          done: false,
          accent: Color(0xFF8B5CF6),
        ),
        ProtocolActionStep(
          id: 'sleep_rescue_fuel',
          title: 'Close hydration and protein gaps before the evening slide',
          detail:
              'Use an early finish for hydration and a calm recovery meal so the night is not carrying unfinished fuel debt.',
          moduleLabel: 'Nutrition',
          done: false,
          accent: Color(0xFF22C55E),
        ),
        ProtocolActionStep(
          id: 'sleep_rescue_load',
          title: 'Strip tomorrow down to the minimum effective session',
          detail:
              'Protect output by reducing load before the missed sleep turns into a bad session plus longer recovery cost.',
          moduleLabel: 'Performance',
          done: false,
          accent: Color(0xFF38BDF8),
        ),
        ProtocolActionStep(
          id: 'sleep_rescue_downshift',
          title: 'Run a 10-minute downshift routine',
          detail:
              'Use one fixed shutdown checklist so the protocol becomes repeatable, not dependent on willpower.',
          moduleLabel: 'Habits',
          done: false,
          accent: Color(0xFFF59E0B),
        ),
      ],
    );
  }

  ProtocolBlueprint _fuelRebuildProtocol({
    required NutritionCommandSnapshot nutrition,
    required PerformanceCenterSnapshot performance,
    required SleepCommandSnapshot sleep,
  }) {
    final score =
        ((100 - nutrition.fuelScore) * 0.50 +
                (100 - (nutrition.hydrationProgress * 100).round()) * 0.18 +
                (100 - (nutrition.proteinProgress * 100).round()) * 0.18 +
                (100 - performance.edgeScore) * 0.14)
            .round()
            .clamp(0, 100);
    return ProtocolBlueprint(
      id: 'fuel_rebuild',
      title: 'Fuel Rebuild',
      summary:
          'Rebuild energy without guesswork by fixing the biggest leverage points first: timing, hydration, and the first protein anchor of the day.',
      triggerReason:
          'Best when fuel readiness is weak, hydration runway is short, or recovery feels flatter than the training load should justify.',
      advantage:
          'Better than macro tracking because it restores performance flow, not just nutrition compliance.',
      durationLabel: 'One-day rebuild',
      statusLabel: score >= 68 ? 'Run today' : 'Stand by',
      score: score,
      progress: 0,
      accent: const Color(0xFF22C55E),
      icon: Icons.restaurant_rounded,
      isActive: false,
      steps: const [
        ProtocolActionStep(
          id: 'fuel_rebuild_protein',
          title: 'Anchor the morning with protein',
          detail:
              'Open the day with a reliable protein hit so appetite, recovery, and energy do not start from a deficit.',
          moduleLabel: 'Nutrition',
          done: false,
          accent: Color(0xFF22C55E),
        ),
        ProtocolActionStep(
          id: 'fuel_rebuild_hydration',
          title: 'Recover the hydration runway by midday',
          detail:
              'Do not drip water randomly all day. Pull the runway forward so the afternoon is not spent catching up.',
          moduleLabel: 'Hydration',
          done: false,
          accent: Color(0xFF38BDF8),
        ),
        ProtocolActionStep(
          id: 'fuel_rebuild_timing',
          title: 'Protect the pre-session fuel window',
          detail:
              'Use a clean carb window before training instead of trying to rescue the session after energy is already low.',
          moduleLabel: 'Timing',
          done: false,
          accent: Color(0xFFF59E0B),
        ),
        ProtocolActionStep(
          id: 'fuel_rebuild_sleep',
          title: 'Support tonight with a calm finish meal',
          detail:
              'Tie the rebuild back into sleep protection so recovery keeps compounding instead of resetting tomorrow.',
          moduleLabel: 'Sleep',
          done: false,
          accent: Color(0xFF8B5CF6),
        ),
      ],
    );
  }

  ProtocolBlueprint _loadResetProtocol({
    required PerformanceCenterSnapshot performance,
    required SleepCommandSnapshot sleep,
    required ResourceVaultSnapshot resources,
  }) {
    final score =
        (((100 - performance.bodyEnergy) * 0.35) +
                ((100 - performance.edgeScore) * 0.35) +
                ((100 - performance.loadAlignment) * 0.18) +
                ((100 - sleep.nextDayProtectionScore) * 0.12))
            .round()
            .clamp(0, 100);
    final resourceHint = resources.recommendations.isNotEmpty
        ? resources.recommendations.first.item.title
        : 'Recovery checklist';
    return ProtocolBlueprint(
      id: 'load_reset',
      title: 'Load Reset',
      summary:
          'Take pressure out of the system before fatigue turns into low-quality volume. This protocol protects adaptation by cutting noise, not by stopping everything.',
      triggerReason:
          'Best when body energy is compressed, load alignment is off, or performance feels heavier than the actual plan should create.',
      advantage:
          'Better than “take a rest day” because it preserves momentum while removing the parts of the day that are actually causing drag.',
      durationLabel: '24-hour reset',
      statusLabel: score >= 66 ? 'De-load now' : 'Monitor',
      score: score,
      progress: 0,
      accent: const Color(0xFF38BDF8),
      icon: Icons.speed_rounded,
      isActive: false,
      steps: [
        const ProtocolActionStep(
          id: 'load_reset_cut',
          title: 'Drop the non-essential load today',
          detail:
              'Keep the minimum effective work and remove filler sets, optional extras, or intensity that is only there out of guilt.',
          moduleLabel: 'Training',
          done: false,
          accent: Color(0xFF38BDF8),
        ),
        const ProtocolActionStep(
          id: 'load_reset_walk',
          title: 'Replace force with movement quality',
          detail:
              'Use a low-friction session like walking, mobility, or an easy aerobic reset to keep the system moving without adding stress.',
          moduleLabel: 'Recovery',
          done: false,
          accent: Color(0xFF14B8A6),
        ),
        ProtocolActionStep(
          id: 'load_reset_resource',
          title: 'Open the current reset resource',
          detail:
              'Use $resourceHint as the operating checklist so the reset is specific and repeatable instead of vague.',
          moduleLabel: 'Resources',
          done: false,
          accent: const Color(0xFFF59E0B),
        ),
        const ProtocolActionStep(
          id: 'load_reset_sleep',
          title: 'Protect tonight from second-hit fatigue',
          detail:
              'End the reset by making tonight easier, otherwise the system absorbs one recovery day and then loses the next morning anyway.',
          moduleLabel: 'Sleep',
          done: false,
          accent: Color(0xFF8B5CF6),
        ),
      ],
    );
  }

  ProtocolBlueprint _consistencyRelaunchProtocol({
    required HabitsDashboardSnapshot habits,
    required ChallengeHubSnapshot challenges,
    required ResourceVaultSnapshot resources,
  }) {
    final score =
        (((1 - habits.completionRate) * 100) * 0.42 +
                ((100 - challenges.momentumScore) * 0.36) +
                ((resources.vaultScore < 70 ? 80 : 40) * 0.22))
            .round()
            .clamp(0, 100);
    return ProtocolBlueprint(
      id: 'consistency_relaunch',
      title: 'Consistency Relaunch',
      summary:
          'Restart adherence without pretending motivation is enough. This protocol shrinks the day to the smallest actions that rebuild identity and momentum quickly.',
      triggerReason:
          'Best when habits are leaking, challenge momentum is cooling off, or the user is opening the app but not closing the day.',
      advantage:
          'Better than generic habit reminders because it treats consistency as a restart sequence, not as a guilt scoreboard.',
      durationLabel: '3-day relaunch',
      statusLabel: score >= 64 ? 'Restart now' : 'Healthy',
      score: score,
      progress: 0,
      accent: const Color(0xFFF97316),
      icon: Icons.restart_alt_rounded,
      isActive: false,
      steps: const [
        ProtocolActionStep(
          id: 'consistency_relaunch_floor',
          title: 'Set the floor, not the dream version',
          detail:
              'Shrink today into a version that is almost impossible to fail so the streak can reattach before ambition expands again.',
          moduleLabel: 'Habits',
          done: false,
          accent: Color(0xFFF97316),
        ),
        ProtocolActionStep(
          id: 'consistency_relaunch_mission',
          title: 'Forge one short mission only',
          detail:
              'Run a single challenge window so the user feels momentum again instead of facing five competing goals.',
          moduleLabel: 'Challenges',
          done: false,
          accent: Color(0xFFAA00FF),
        ),
        ProtocolActionStep(
          id: 'consistency_relaunch_proof',
          title: 'Create one visible proof point',
          detail:
              'Use a quick check-in or finished action that is hard to ignore later in the day.',
          moduleLabel: 'Check-in',
          done: false,
          accent: Color(0xFF38BDF8),
        ),
        ProtocolActionStep(
          id: 'consistency_relaunch_close',
          title: 'Close the day deliberately',
          detail:
              'End with a small completion ritual so the restart lands as a finished day, not as another partial attempt.',
          moduleLabel: 'Closure',
          done: false,
          accent: Color(0xFF22C55E),
        ),
      ],
    );
  }

  ProtocolBlueprint _sharpDayProtocol({
    required PerformanceCenterSnapshot performance,
    required NutritionCommandSnapshot nutrition,
    required HabitsDashboardSnapshot habits,
    required ChallengeHubSnapshot challenges,
  }) {
    final score =
        ((performance.edgeScore * 0.34) +
                (nutrition.fuelScore * 0.26) +
                (habits.completionRate * 100 * 0.18) +
                (challenges.momentumScore * 0.22))
            .round()
            .clamp(0, 100);
    return ProtocolBlueprint(
      id: 'sharp_day',
      title: 'Sharp Day',
      summary:
          'When the system is already aligned, this protocol turns good readiness into a high-quality day instead of wasting it on noisy decisions.',
      triggerReason:
          'Best when recovery, fuel, and momentum are all strong enough to convert today into a clean high-value performance day.',
      advantage:
          'Better than passive readiness scores because it tells the user how to capitalize on a good day, not just admire it.',
      durationLabel: 'One high-value day',
      statusLabel: score >= 74 ? 'Exploit the edge' : 'Bank for later',
      score: score,
      progress: 0,
      accent: const Color(0xFF14B8A6),
      icon: Icons.rocket_launch_rounded,
      isActive: false,
      steps: const [
        ProtocolActionStep(
          id: 'sharp_day_commit',
          title: 'Commit to the one session that matters',
          detail:
              'Do not spread a good day thin. Pick the key training or execution block and optimize around that one outcome.',
          moduleLabel: 'Performance',
          done: false,
          accent: Color(0xFF14B8A6),
        ),
        ProtocolActionStep(
          id: 'sharp_day_fuel',
          title: 'Protect the strongest fuel window',
          detail:
              'Make the best part of the day easy to convert by feeding before pressure rises.',
          moduleLabel: 'Nutrition',
          done: false,
          accent: Color(0xFF22C55E),
        ),
        ProtocolActionStep(
          id: 'sharp_day_focus',
          title: 'Refuse low-value noise',
          detail:
              'Treat the edge as expensive. Cut avoidable distractions so the day closes with something the user can actually feel.',
          moduleLabel: 'Focus',
          done: false,
          accent: Color(0xFF38BDF8),
        ),
        ProtocolActionStep(
          id: 'sharp_day_close',
          title: 'Bank tomorrow before the high fades',
          detail:
              'End the day by protecting sleep and the next habit touchpoint so a strong day becomes a sequence, not an isolated spike.',
          moduleLabel: 'Sleep',
          done: false,
          accent: Color(0xFF8B5CF6),
        ),
      ],
    );
  }

  ProtocolBlueprint _mergeActiveState(
    ProtocolBlueprint protocol,
    ActiveProtocolState? activeState,
  ) {
    if (activeState == null || activeState.protocolId != protocol.id) {
      return protocol;
    }
    final completed = activeState.completedStepIds.toSet();
    final mergedSteps = protocol.steps
        .map((step) => step.copyWith(done: completed.contains(step.id)))
        .toList(growable: false);
    final progress = mergedSteps.isEmpty
        ? 0.0
        : mergedSteps.where((step) => step.done).length / mergedSteps.length;
    return protocol.copyWith(
      steps: mergedSteps,
      progress: progress,
      isActive: true,
      statusLabel: progress >= 1 ? 'Completed' : 'Active now',
      score: protocol.score,
    );
  }

  Future<ActiveProtocolState?> _loadActiveState() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_activeKey);
    if (raw == null || raw.isEmpty) {
      return null;
    }
    try {
      return ActiveProtocolState.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );
    } catch (_) {
      return null;
    }
  }
}
