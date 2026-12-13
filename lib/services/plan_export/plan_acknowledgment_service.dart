import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/client_plan_export_models.dart';
import '../../models/habit_models.dart';
import '../../models/plan_acknowledgment_models.dart';
import '../../models/user_profile.dart';
import '../habits/habit_service.dart';
import 'client_plan_export_service.dart';

class PlanAcknowledgmentService {
  PlanAcknowledgmentService({
    ClientPlanExportService? exportService,
    HabitService? habitService,
  }) : _exportService = exportService ?? ClientPlanExportService(),
       _habitService = habitService ?? HabitService();

  static const String _stateKey = 'plan_acknowledgment_state_v1';

  final ClientPlanExportService _exportService;
  final HabitService _habitService;

  Future<PlanAcknowledgmentSnapshot> build({
    required UserProfile profile,
  }) async {
    final export = await _exportService.build(profile: profile);
    final habits = await _habitService.getDashboardSnapshot();
    final signature = _signatureFor(export);
    final state = await _loadStateFor(signature);
    final checkpoints = _buildCheckpoints(
      export: export,
      habits: habits,
      state: state,
    );

    final completedCheckpoints = checkpoints
        .where((item) => item.completed)
        .length;
    final checkpointProgress = checkpoints.isEmpty
        ? 0.0
        : completedCheckpoints / checkpoints.length;
    final acknowledgmentProgress = state.isAcknowledged ? 1.0 : 0.0;
    final habitPressure = (habits.completionRate * 100).round().clamp(0, 100);
    final exportStrength = export.exportScore.clamp(0, 100);
    final score =
        ((exportStrength * 0.40) +
                (checkpointProgress * 100 * 0.28) +
                (acknowledgmentProgress * 100 * 0.20) +
                (habitPressure * 0.12))
            .round()
            .clamp(0, 100);

    final metrics = <PlanAcknowledgmentMetric>[
      PlanAcknowledgmentMetric(
        label: 'Commitment lock',
        value: state.isAcknowledged ? '1' : '0',
        unit: '/1',
        status: state.isAcknowledged ? 'Locked' : 'Pending',
        summary:
            'The plan becomes operational only after it is explicitly acknowledged. That reduces drift between reading and actually following through.',
        progress: acknowledgmentProgress,
        accent: const Color(0xFF22C55E),
      ),
      PlanAcknowledgmentMetric(
        label: 'Checkpoint flow',
        value: '$completedCheckpoints',
        unit: '/${checkpoints.length}',
        status: completedCheckpoints == checkpoints.length
            ? 'Closed'
            : completedCheckpoints >= 2
            ? 'Moving'
            : 'Thin',
        summary:
            'A stronger system does not stop at a shared plan. It breaks execution into a small number of checkpoints that can actually be finished.',
        progress: checkpointProgress,
        accent: const Color(0xFF38BDF8),
      ),
      PlanAcknowledgmentMetric(
        label: 'Drift pressure',
        value: '${(100 - score).clamp(0, 100)}',
        unit: '/100',
        status: score >= 78
            ? 'Contained'
            : score >= 60
            ? 'Watch'
            : 'High',
        summary:
            'Drift risk falls when the plan is acknowledged, translated into steps, and backed by enough real consistency to survive a messy day.',
        progress: ((100 - score).clamp(0, 100)) / 100,
        accent: const Color(0xFFF59E0B),
      ),
      PlanAcknowledgmentMetric(
        label: 'Consistency carry',
        value: '$habitPressure',
        unit: '/100',
        status: habitPressure >= 78
            ? 'Carried'
            : habitPressure >= 58
            ? 'Buildable'
            : 'Fragile',
        summary:
            'The best plan still needs enough consistency underneath it. This signal shows whether habits can carry the exported plan into the real week.',
        progress: habitPressure / 100,
        accent: const Color(0xFF8B5CF6),
      ),
    ];

    return PlanAcknowledgmentSnapshot(
      commandScore: score,
      commandLabel: score >= 84
          ? 'Commitment Loop Active'
          : score >= 66
          ? 'Commitment Building'
          : 'Follow-through Exposed',
      commandSummary: state.isAcknowledged
          ? 'This plan is no longer just exported. It has been acknowledged and translated into concrete follow-through checkpoints.'
          : 'This layer adds value because it turns a shared plan into a real commitment loop instead of hoping the plan gets remembered later.',
      planTitle: export.headerTitle,
      planSubtitle:
          'A commitment layer that keeps the exported plan alive after it leaves the screen.',
      planSignature: signature,
      isAcknowledged: state.isAcknowledged,
      acknowledgedAt: state.acknowledgedAt,
      completedCheckpoints: completedCheckpoints,
      totalCheckpoints: checkpoints.length,
      metrics: metrics,
      commitmentCards: _buildCommitmentCards(
        score: score,
        state: state,
        checkpointProgress: checkpointProgress,
        habits: habits,
      ),
      checkpoints: checkpoints,
    );
  }

  Future<void> acknowledgePlan({required String planSignature}) async {
    final state = await _loadStateFor(planSignature);
    await _saveState(
      state.copyWith(acknowledgedAt: state.acknowledgedAt ?? DateTime.now()),
    );
  }

  Future<void> toggleCheckpoint({
    required String planSignature,
    required String checkpointId,
  }) async {
    final state = await _loadStateFor(planSignature);
    final ids = state.completedCheckpointIds.toList(growable: true);
    if (ids.contains(checkpointId)) {
      ids.remove(checkpointId);
    } else {
      ids.add(checkpointId);
    }
    await _saveState(state.copyWith(completedCheckpointIds: ids));
  }

  Future<void> resetPlan({required String planSignature}) async {
    await _saveState(
      PlanAcknowledgmentState(
        planSignature: planSignature,
        completedCheckpointIds: const <String>[],
      ),
    );
  }

  List<PlanCheckpoint> _buildCheckpoints({
    required ClientPlanExportSnapshot export,
    required HabitsDashboardSnapshot habits,
    required PlanAcknowledgmentState state,
  }) {
    final completedIds = state.completedCheckpointIds.toSet();
    final sectionCards = export.sections.take(3).toList(growable: false);
    final checkpoints = <PlanCheckpoint>[
      for (var index = 0; index < sectionCards.length; index++)
        PlanCheckpoint(
          id: 'section_$index',
          title: 'Lock ${sectionCards[index].title.toLowerCase()}',
          summary:
              'Confirm that the ${sectionCards[index].title.toLowerCase()} section is understood well enough to survive a busy day without extra explanation.',
          completed: completedIds.contains('section_$index'),
          accent: sectionCards[index].accent,
        ),
      PlanCheckpoint(
        id: 'carry_consistency',
        title: 'Carry the plan with habits',
        summary: habits.completionRate >= 0.65
            ? 'Consistency is strong enough to carry the plan. Keep the baseline stable so the export does not collapse into good intentions.'
            : 'Baseline consistency is still fragile, so the plan needs extra protection from skipped habits and reactive days.',
        completed: completedIds.contains('carry_consistency'),
        accent: const Color(0xFF8B5CF6),
      ),
    ];
    return checkpoints;
  }

  List<PlanCommitmentCard> _buildCommitmentCards({
    required int score,
    required PlanAcknowledgmentState state,
    required double checkpointProgress,
    required HabitsDashboardSnapshot habits,
  }) {
    final habitPressure = (habits.completionRate * 100).round().clamp(0, 100);
    return <PlanCommitmentCard>[
      PlanCommitmentCard(
        title: 'Acknowledgment state',
        status: state.isAcknowledged ? 'Confirmed' : 'Waiting',
        summary: state.isAcknowledged
            ? 'The plan has been explicitly accepted, which makes the next actions easier to sustain.'
            : 'Until the plan is acknowledged, there is a gap between visibility and commitment.',
        accent: state.isAcknowledged
            ? const Color(0xFF22C55E)
            : const Color(0xFFF59E0B),
        progress: state.isAcknowledged ? 1 : 0.22,
      ),
      PlanCommitmentCard(
        title: 'Checkpoint completion',
        status: checkpointProgress >= 0.99
            ? 'Closed'
            : checkpointProgress >= 0.5
            ? 'In motion'
            : 'Open',
        summary:
            'A better plan system makes follow-through visible in small closures instead of leaving everything as one vague intention.',
        accent: const Color(0xFF38BDF8),
        progress: checkpointProgress,
      ),
      PlanCommitmentCard(
        title: 'Execution carry',
        status: habitPressure >= 78
            ? 'Stable'
            : habitPressure >= 58
            ? 'Buildable'
            : 'At risk',
        summary:
            'This card shows whether the user has enough everyday consistency to carry the plan when motivation drops and pressure rises.',
        accent: const Color(0xFF8B5CF6),
        progress: habitPressure / 100,
      ),
      PlanCommitmentCard(
        title: 'Drift shield',
        status: score >= 78
            ? 'Strong'
            : score >= 60
            ? 'Guarded'
            : 'Exposed',
        summary:
            'The real point of this layer is drift reduction. It protects the plan after export instead of assuming the plan will execute itself.',
        accent: score >= 78
            ? const Color(0xFF22C55E)
            : score >= 60
            ? const Color(0xFF38BDF8)
            : const Color(0xFFF97316),
        progress: score / 100,
      ),
    ];
  }

  String _signatureFor(ClientPlanExportSnapshot snapshot) =>
      '${snapshot.headerTitle}|${snapshot.shareText}';

  Future<PlanAcknowledgmentState> _loadStateFor(String signature) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_stateKey);
    if (raw == null || raw.isEmpty) {
      return PlanAcknowledgmentState(
        planSignature: signature,
        completedCheckpointIds: const <String>[],
      );
    }
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final state = PlanAcknowledgmentState.fromJson(decoded);
      if (state.planSignature != signature) {
        return PlanAcknowledgmentState(
          planSignature: signature,
          completedCheckpointIds: const <String>[],
        );
      }
      return state;
    } catch (_) {
      return PlanAcknowledgmentState(
        planSignature: signature,
        completedCheckpointIds: const <String>[],
      );
    }
  }

  Future<void> _saveState(PlanAcknowledgmentState state) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_stateKey, jsonEncode(state.toJson()));
  }
}
