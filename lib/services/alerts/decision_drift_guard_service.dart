import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../models/autopilot_day_models.dart';
import '../../models/data_truth_models.dart';
import '../../models/day_planner_command_models.dart';
import '../../models/decision_drift_guard_models.dart';
import '../../models/habit_models.dart';
import '../../models/user_profile.dart';
import '../../models/wellness_snapshot.dart';
import '../autopilot/autopilot_day_service.dart';
import '../day_planner/day_planner_command_service.dart';
import '../habits/habit_service.dart';
import '../truth/data_truth_service.dart';
import '../wellness/wellness_service.dart';

class DecisionDriftGuardService {
  DecisionDriftGuardService({
    WellnessService? wellnessService,
    HabitService? habitService,
    DataTruthService? dataTruthService,
    DayPlannerCommandService? dayPlannerCommandService,
    AutopilotDayService? autopilotDayService,
  }) : _wellnessService = wellnessService ?? WellnessService.instance,
       _habitService = habitService ?? HabitService(),
       _dataTruthService = dataTruthService ?? DataTruthService(),
       _dayPlannerCommandService =
           dayPlannerCommandService ?? DayPlannerCommandService(),
       _autopilotDayService = autopilotDayService ?? AutopilotDayService();

  final WellnessService _wellnessService;
  final HabitService _habitService;
  final DataTruthService _dataTruthService;
  final DayPlannerCommandService _dayPlannerCommandService;
  final AutopilotDayService _autopilotDayService;

  Future<DecisionDriftGuardSnapshot> build({
    required UserProfile profile,
  }) async {
    final wellness = await _wellnessService.getSnapshot();
    final habits = await _habitService.getDashboardSnapshot();
    final truth = await _dataTruthService.build(profile: profile);
    final planner = await _dayPlannerCommandService.build(profile: profile);
    final autopilot = await _autopilotDayService.build(profile: profile);

    final latest = wellness.dailySummaries.isNotEmpty
        ? wellness.dailySummaries.last
        : null;
    final sleepFit = _sleepFit(
      latest: latest,
      recommendedMinutes: wellness.sleepNeed.recommendedMinutes,
    );
    final readinessFit = _readinessFit(
      syncedReadiness: wellness.readinessScore,
      checkIn: habits.latestCheckIn,
    );
    final executionFit = _executionFit(
      habits: habits,
      planner: planner,
      autopilot: autopilot,
    );

    final score =
        ((sleepFit * 100 * 0.30) +
                (readinessFit * 100 * 0.24) +
                (executionFit * 100 * 0.24) +
                (truth.commandScore * 0.22))
            .round()
            .clamp(0, 100);

    return DecisionDriftGuardSnapshot(
      commandScore: score,
      commandLabel: score >= 84
          ? 'Drift Guard Locked'
          : score >= 68
          ? 'Drift Guard Watching'
          : 'Drift Guard Triggered',
      commandSummary:
          'This layer is stronger than a generic summary because it checks where the data-backed plan is drifting away from what synced physiology and logged behavior actually prove.',
      metrics: _buildMetrics(
        wellness: wellness,
        habits: habits,
        truth: truth,
        planner: planner,
        autopilot: autopilot,
        sleepFit: sleepFit,
        readinessFit: readinessFit,
        executionFit: executionFit,
      ),
      drifts: _buildDriftCards(
        wellness: wellness,
        habits: habits,
        truth: truth,
        planner: planner,
        autopilot: autopilot,
        latest: latest,
        sleepFit: sleepFit,
        readinessFit: readinessFit,
        executionFit: executionFit,
      ),
      evidence: _buildEvidence(latest: latest, habits: habits),
    );
  }

  List<DecisionDriftGuardMetric> _buildMetrics({
    required WellnessSnapshot wellness,
    required HabitsDashboardSnapshot habits,
    required DataTruthSnapshot truth,
    required DayPlannerCommandSnapshot planner,
    required AutopilotDaySnapshot autopilot,
    required double sleepFit,
    required double readinessFit,
    required double executionFit,
  }) {
    final lockedDefaults = autopilot.defaults
        .where((item) => item.locked)
        .length;
    return <DecisionDriftGuardMetric>[
      DecisionDriftGuardMetric(
        label: 'Sleep plan fit',
        value: '${(sleepFit * 100).round()}',
        unit: '/100',
        status: sleepFit >= 0.86
            ? 'Protected'
            : sleepFit >= 0.68
            ? 'Minor drift'
            : 'Recovery drift',
        summary:
            'This compares synced sleep duration against the current sleep need, so protection does not exist only in theory.',
        progress: sleepFit,
        accent: const Color(0xFF8B5CF6),
      ),
      DecisionDriftGuardMetric(
        label: 'Readiness agreement',
        value: '${(readinessFit * 100).round()}',
        unit: '/100',
        status: habits.latestCheckIn == null
            ? 'Check-in missing'
            : readinessFit >= 0.8
            ? 'Signals agree'
            : 'Signals diverge',
        summary:
            'This checks whether subjective recovery and synced readiness are telling the same story.',
        progress: readinessFit,
        accent: const Color(0xFF38BDF8),
      ),
      DecisionDriftGuardMetric(
        label: 'Execution closure',
        value: '${(executionFit * 100).round()}',
        unit: '/100',
        status: executionFit >= 0.82
            ? 'Plan held'
            : executionFit >= 0.64
            ? 'Some slippage'
            : 'Plan drift',
        summary:
            'This compares data-backed day pressure with actual habit closure, so the planner is judged by execution, not intention.',
        progress: executionFit,
        accent: const Color(0xFF22C55E),
      ),
      DecisionDriftGuardMetric(
        label: 'Truth gate',
        value: '${truth.commandScore}',
        unit: '/100',
        status: truth.commandLabel,
        summary:
            'If truth support is thin, the drift guard stays more conservative instead of faking precision.',
        progress: truth.commandScore / 100,
        accent: const Color(0xFF06B6D4),
      ),
      DecisionDriftGuardMetric(
        label: 'Planner pressure',
        value: '${planner.timeline.length + lockedDefaults}',
        unit: ' blocks',
        status: planner.plannerLabel,
        summary:
            'Pressure counts how many active execution surfaces the day is asking the user to hold at once.',
        progress: ((planner.timeline.length + lockedDefaults) / 8).clamp(
          0.0,
          1.0,
        ),
        accent: const Color(0xFFF97316),
      ),
    ];
  }

  List<DecisionDriftGuardCard> _buildDriftCards({
    required WellnessSnapshot wellness,
    required HabitsDashboardSnapshot habits,
    required DataTruthSnapshot truth,
    required DayPlannerCommandSnapshot planner,
    required AutopilotDaySnapshot autopilot,
    required WellnessDailySummary? latest,
    required double sleepFit,
    required double readinessFit,
    required double executionFit,
  }) {
    final sleepActual = latest == null
        ? 'No valid sleep sync yet'
        : '${_formatMinutes(latest.sleepMinutes)} synced last night';
    final sleepTarget =
        '${_formatMinutes(wellness.sleepNeed.recommendedMinutes.toDouble())} current sleep need';
    final readinessActual = habits.latestCheckIn == null
        ? 'No same-day recovery check-in yet'
        : '${habits.latestCheckIn!.readinessSignal}/100 subjective readiness';
    final readinessTarget = '${wellness.readinessScore}/100 synced readiness';
    final executionTarget =
        '${planner.timeline.length} timeline blocks + ${autopilot.defaults.where((item) => item.locked).length} locked defaults';
    final executionActual =
        '${(habits.completionRate * 100).round()}% habit closure from logs';

    return <DecisionDriftGuardCard>[
      DecisionDriftGuardCard(
        title: 'Sleep protection drift',
        driftLabel: sleepFit >= 0.86
            ? 'Sleep matched protection'
            : sleepFit >= 0.68
            ? 'Sleep is slipping'
            : 'Protection drift high',
        plannedSignal: sleepTarget,
        actualSignal: sleepActual,
        dataGateLabel: truth.commandLabel,
        correctionLabel: sleepFit >= 0.86
            ? 'Keep the same recovery protection'
            : sleepFit >= 0.68
            ? 'Protect tonight before adding more load'
            : 'Cut optional load and close the night earlier',
        whyItMatters:
            'This matters because the sleep need is already derived from synced recovery context, so missing it should change decisions, not just charts.',
        accent: _accentFor(sleepFit),
        progress: sleepFit,
      ),
      DecisionDriftGuardCard(
        title: 'Readiness agreement drift',
        driftLabel: habits.latestCheckIn == null
            ? 'Agreement cannot be verified yet'
            : readinessFit >= 0.8
            ? 'Signals are aligned'
            : readinessFit >= 0.62
            ? 'Agreement is soft'
            : 'Signals are colliding',
        plannedSignal: readinessTarget,
        actualSignal: readinessActual,
        dataGateLabel: habits.latestCheckIn == null
            ? 'Needs check-in evidence'
            : truth.commandLabel,
        correctionLabel: habits.latestCheckIn == null
            ? 'Log a recovery check-in before trusting the comparison'
            : readinessFit >= 0.8
            ? 'Proceed with current mode'
            : 'Use the lower signal as the safer ceiling today',
        whyItMatters:
            'This keeps the product honest when the body signal and the self-report tell different stories.',
        accent: _accentFor(readinessFit),
        progress: readinessFit,
      ),
      DecisionDriftGuardCard(
        title: 'Execution closure drift',
        driftLabel: executionFit >= 0.82
            ? 'Execution matched the day'
            : executionFit >= 0.64
            ? 'Closure is lagging'
            : 'Planner outran behavior',
        plannedSignal: executionTarget,
        actualSignal: executionActual,
        dataGateLabel: '${truth.commandScore}/100 truth support',
        correctionLabel: executionFit >= 0.82
            ? 'Keep current day pressure'
            : executionFit >= 0.64
            ? 'Collapse the day to fewer non-negotiables'
            : 'Reduce pressure and rebuild from one closed loop',
        whyItMatters:
            'A plan only deserves trust if the behavior logs can actually carry it.',
        accent: _accentFor(executionFit),
        progress: executionFit,
      ),
    ];
  }

  List<DecisionDriftEvidenceRow> _buildEvidence({
    required WellnessDailySummary? latest,
    required HabitsDashboardSnapshot habits,
  }) {
    return <DecisionDriftEvidenceRow>[
      DecisionDriftEvidenceRow(
        label: 'Sleep duration',
        value: latest == null ? 'Missing' : _formatMinutes(latest.sleepMinutes),
        source: 'Platform health sync',
        freshnessLabel: 'Last valid night',
        accent: const Color(0xFF8B5CF6),
      ),
      DecisionDriftEvidenceRow(
        label: 'HRV',
        value: latest?.hrv == null
            ? 'Missing'
            : '${latest!.hrv!.toStringAsFixed(0)} ms',
        source: 'Platform health sync',
        freshnessLabel: 'Latest valid sample',
        accent: const Color(0xFF38BDF8),
      ),
      DecisionDriftEvidenceRow(
        label: 'Resting HR',
        value: latest?.restingHr == null
            ? 'Missing'
            : '${latest!.restingHr!.toStringAsFixed(0)} bpm',
        source: 'Platform health sync',
        freshnessLabel: 'Latest valid sample',
        accent: const Color(0xFF22C55E),
      ),
      DecisionDriftEvidenceRow(
        label: 'Steps',
        value: latest == null ? 'Missing' : '${latest.steps}',
        source: 'Platform health sync',
        freshnessLabel: 'Today / last synced day',
        accent: const Color(0xFF06B6D4),
      ),
      DecisionDriftEvidenceRow(
        label: 'Recovery check-in',
        value: habits.latestCheckIn == null
            ? 'Missing'
            : '${habits.latestCheckIn!.readinessSignal}/100',
        source: 'In-app recovery log',
        freshnessLabel: habits.latestCheckIn == null
            ? 'No entry yet'
            : 'Latest logged day',
        accent: const Color(0xFFF97316),
      ),
      DecisionDriftEvidenceRow(
        label: 'Habit closure',
        value: '${(habits.completionRate * 100).round()}%',
        source: 'Habit completion logs',
        freshnessLabel: 'Today',
        accent: const Color(0xFF22C55E),
      ),
    ];
  }

  double _sleepFit({
    required WellnessDailySummary? latest,
    required int recommendedMinutes,
  }) {
    if (latest == null || latest.sleepMinutes <= 0 || recommendedMinutes <= 0) {
      return 0.36;
    }
    return (latest.sleepMinutes / recommendedMinutes).clamp(0.0, 1.0);
  }

  double _readinessFit({
    required int syncedReadiness,
    required RecoveryCheckIn? checkIn,
  }) {
    if (checkIn == null) {
      return 0.42;
    }
    final gap = (syncedReadiness - checkIn.readinessSignal).abs();
    return (1 - (gap / 40).clamp(0.0, 1.0)).clamp(0.0, 1.0);
  }

  double _executionFit({
    required HabitsDashboardSnapshot habits,
    required DayPlannerCommandSnapshot planner,
    required AutopilotDaySnapshot autopilot,
  }) {
    final planPressure = math.min(
      100,
      (planner.timeline.length * 18) +
          (autopilot.defaults.where((item) => item.locked).length * 12),
    );
    final closure = (habits.completionRate * 100).round();
    final gap = (planPressure - closure).abs();
    return (1 - (gap / 100).clamp(0.0, 1.0)).clamp(0.0, 1.0);
  }

  Color _accentFor(double fit) {
    if (fit >= 0.82) {
      return const Color(0xFF22C55E);
    }
    if (fit >= 0.64) {
      return const Color(0xFF06B6D4);
    }
    return const Color(0xFFF97316);
  }

  String _formatMinutes(double minutes) {
    final total = minutes.round();
    final hours = total ~/ 60;
    final mins = total % 60;
    return '${hours}h ${mins.toString().padLeft(2, '0')}m';
  }
}
