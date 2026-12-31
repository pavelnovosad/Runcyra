import 'package:flutter/material.dart';

import '../../models/experiment_sprint_models.dart';
import '../../models/intervention_impact_models.dart';
import '../../models/user_profile.dart';
import '../habits/habit_service.dart';
import '../intervention/intervention_impact_service.dart';
import '../aws/aws_backup_service.dart';

import '../app_refresh_service.dart';
import '../command_snapshot_cache.dart';
import '../json_local_store.dart';

class ExperimentSprintService {
  ExperimentSprintService({
    InterventionImpactService? impactService,
    HabitService? habitService,
  }) : _impactService = impactService ?? InterventionImpactService(),
       _habitService = habitService ?? HabitService();

  static const String _activeKey = 'experiment_sprint_active_v1';
  static final JsonLocalStore<ActiveExperimentSprintState?> _activeStore =
      JsonLocalStore<ActiveExperimentSprintState?>(
        key: _activeKey,
        fromJson: (decoded) => decoded is Map
            ? ActiveExperimentSprintState.fromJson(
                Map<String, dynamic>.from(decoded),
              )
            : null,
        toJson: (state) => state?.toJson(),
        empty: () => null,
        cacheInMemory: false,
      );

  final InterventionImpactService _impactService;
  final HabitService _habitService;

  static final CommandSnapshotCache<ExperimentSprintSnapshot> _cache =
      CommandCacheRegistry.register(
        CommandSnapshotCache<ExperimentSprintSnapshot>(
          ttl: const Duration(seconds: 60),
        ),
        const {RefreshDomain.training, RefreshDomain.wellness},
      );

  static void clearCache() => _cache.clear();

  Future<ExperimentSprintSnapshot> build({
    required UserProfile profile,
    bool forceRefresh = false,
  }) {
    return _cache.getOrBuild(
      key: commandProfileCacheKey(profile),
      forceRefresh: forceRefresh,
      compute: (_) => _computeBuild(profile: profile),
    );
  }

  Future<ExperimentSprintSnapshot> _computeBuild({
    required UserProfile profile,
  }) async {
    final impactFuture = _impactService.build(profile: profile);
    final habitsFuture = _habitService.getDashboardSnapshot();
    final activeStateFuture = _loadActiveState();
    await Future.wait([impactFuture, habitsFuture, activeStateFuture]);
    final impact = await impactFuture;
    final habits = await habitsFuture;
    final activeState = await activeStateFuture;
    final sprints =
        impact.interventions
            .take(4)
            .map((item) {
              final steps = <ExperimentSprintStep>[
                ExperimentSprintStep(
                  id: '${item.id}_baseline',
                  title: 'Define the baseline',
                  summary:
                      'Start by noticing where this lane sits now, so the sprint compares against reality instead of mood.',
                  done:
                      activeState?.completedStepIds.contains(
                        '${item.id}_baseline',
                      ) ==
                      true,
                  accent: item.accent,
                ),
                ExperimentSprintStep(
                  id: '${item.id}_repeat',
                  title: 'Repeat the intervention for 3 high-friction moments',
                  summary:
                      'A sprint is only useful if it survives pressure, not only one ideal day.',
                  done:
                      activeState?.completedStepIds.contains(
                        '${item.id}_repeat',
                      ) ==
                      true,
                  accent: item.accent,
                ),
                ExperimentSprintStep(
                  id: '${item.id}_verify',
                  title: 'Verify the expected signal',
                  summary:
                      'Check if the promised signal actually moved: better protection, smoother execution, or cleaner consistency.',
                  done:
                      activeState?.completedStepIds.contains(
                        '${item.id}_verify',
                      ) ==
                      true,
                  accent: item.accent,
                ),
              ];
              final doneCount = steps.where((step) => step.done).length;
              final isActive = activeState?.sprintId == item.id;
              return ExperimentSprintBlueprint(
                id: item.id,
                title: item.title,
                hypothesis:
                    'If we focus on ${item.driver.toLowerCase()}, we should gain a cleaner system response instead of scattered effort.',
                successSignal: item.proofReason,
                expectedGain: item.expectedUplift,
                status: isActive
                    ? 'Running'
                    : item.verdict == InterventionVerdict.proved
                    ? 'Ready to scale'
                    : item.verdict == InterventionVerdict.leaking
                    ? 'Retest carefully'
                    : 'Ready to test',
                isActive: isActive,
                progress: steps.isEmpty ? 0 : doneCount / steps.length,
                accent: item.accent,
                steps: steps,
              );
            })
            .toList(growable: false)
          ..sort((a, b) {
            if (a.isActive == b.isActive) {
              return b.expectedGain.compareTo(a.expectedGain);
            }
            return a.isActive ? -1 : 1;
          });

    final activeSprint = sprints.cast<ExperimentSprintBlueprint?>().firstWhere(
      (item) => item?.isActive == true,
      orElse: () => null,
    );
    final proofReady = impact.interventions
        .where((item) => item.verdict == InterventionVerdict.proved)
        .length;
    final activeProgress = activeSprint?.progress ?? 0.0;
    final consistencyCarry = habits.completionRate;
    final score =
        ((impact.commandScore * 0.42) +
                (activeProgress * 100 * 0.22) +
                (consistencyCarry * 100 * 0.18) +
                (proofReady * 9))
            .round()
            .clamp(0, 100);

    return ExperimentSprintSnapshot(
      commandScore: score,
      commandLabel: score >= 82
          ? 'Sprint Engine Strong'
          : score >= 64
          ? 'Sprint Engine Useful'
          : 'Sprint Engine Thin',
      commandSummary:
          'This layer is stronger than ordinary habit plans because it treats change as an experiment with a hypothesis, a pressure test, and a success signal.',
      metrics: <ExperimentSprintMetric>[
        ExperimentSprintMetric(
          label: 'Sprint readiness',
          value: '${activeSprint != null ? 1 : 0}',
          unit: '/1',
          status: activeSprint != null ? 'Running' : 'Idle',
          summary:
              'A good product should not only suggest improvements. It should help the user run one clean experiment at a time.',
          progress: activeSprint != null ? 1 : 0,
          accent: const Color(0xFF38BDF8),
        ),
        ExperimentSprintMetric(
          label: 'Proof backlog',
          value: '$proofReady',
          unit: '/${impact.interventions.length}',
          status: proofReady >= 2
              ? 'Growing'
              : proofReady >= 1
              ? 'Started'
              : 'Early',
          summary:
              'Proof backlog measures how many interventions are already trustworthy enough to scale, not just interesting enough to try.',
          progress: impact.interventions.isEmpty
              ? 0
              : proofReady / impact.interventions.length,
          accent: const Color(0xFF22C55E),
        ),
        ExperimentSprintMetric(
          label: 'Execution carry',
          value: '${(consistencyCarry * 100).round()}',
          unit: '/100',
          status: consistencyCarry >= 0.75
              ? 'Stable'
              : consistencyCarry >= 0.55
              ? 'Buildable'
              : 'Fragile',
          summary:
              'Experiments only mean something when the user can carry them through friction, not just understand them conceptually.',
          progress: consistencyCarry,
          accent: const Color(0xFF8B5CF6),
        ),
      ],
      sprints: sprints,
      activeSprint: activeSprint,
    );
  }

  Future<void> toggleStep({
    required String sprintId,
    required String stepId,
  }) async {
    final active = await _loadActiveState();
    if (active == null || active.sprintId != sprintId) {
      return;
    }
    final nextIds = active.completedStepIds.toSet();
    if (!nextIds.add(stepId)) {
      nextIds.remove(stepId);
    }
    final next = ActiveExperimentSprintState(
      sprintId: active.sprintId,
      startedAt: active.startedAt,
      completedStepIds: nextIds.toList(growable: false),
    );
    await _activeStore.save(next);
    clearCache();
    AwsBackupService.instance.scheduleSync();
  }

  Future<ActiveExperimentSprintState?> _loadActiveState() =>
      _activeStore.load();
}
