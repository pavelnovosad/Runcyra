import 'package:flutter/material.dart';

import '../../models/data_truth_models.dart';
import '../../models/habit_models.dart';
import '../../models/performance_center_snapshot.dart';
import '../../models/signal_conflict_resolver_models.dart';
import '../../models/sleep_command_models.dart';
import '../../models/user_profile.dart';
import '../habits/habit_service.dart';
import '../performance/performance_center_service.dart';
import '../truth/data_truth_service.dart';
import '../wellness/sleep_command_service.dart';

class SignalConflictResolverService {
  SignalConflictResolverService({
    PerformanceCenterService? performanceCenterService,
    HabitService? habitService,
    SleepCommandService? sleepCommandService,
    DataTruthService? dataTruthService,
  }) : _performanceCenterService =
           performanceCenterService ?? PerformanceCenterService(),
       _habitService = habitService ?? HabitService(),
       _sleepCommandService = sleepCommandService ?? SleepCommandService(),
       _dataTruthService = dataTruthService ?? DataTruthService();

  final PerformanceCenterService _performanceCenterService;
  final HabitService _habitService;
  final SleepCommandService _sleepCommandService;
  final DataTruthService _dataTruthService;

  Future<SignalConflictResolverSnapshot> build({
    required UserProfile profile,
  }) async {
    final performance = await _performanceCenterService.build(profile: profile);
    final habits = await _habitService.getDashboardSnapshot();
    final sleep = await _sleepCommandService.build();
    final truth = await _dataTruthService.build(profile: profile);

    final latestCheckIn = habits.latestCheckIn;
    final readinessGap = _readinessGap(performance, latestCheckIn);
    final sleepGap = _sleepGap(sleep, latestCheckIn);
    final loadGap = _loadGap(performance, latestCheckIn);
    final conflictPressure = _conflictPressure(
      readinessGap: readinessGap,
      sleepGap: sleepGap,
      loadGap: loadGap,
      truth: truth,
      latestCheckIn: latestCheckIn,
    );
    final resolutionConfidence = _resolutionConfidence(
      conflictPressure: conflictPressure,
      truth: truth,
      latestCheckIn: latestCheckIn,
    );
    final score =
        ((resolutionConfidence * 0.34) +
                ((100 - conflictPressure) * 0.26) +
                (truth.commandScore * 0.24) +
                (_checkInFreshness(latestCheckIn) * 0.16))
            .round()
            .clamp(0, 100);

    return SignalConflictResolverSnapshot(
      commandScore: score,
      commandLabel: score >= 84
          ? 'Conflict Clear'
          : score >= 68
          ? 'Conflict Watch'
          : 'Conflict High',
      commandSummary:
          'This layer is stronger than ordinary readiness logic because it catches when synced physiology and self-reported state disagree, then shows which side should drive the decision right now.',
      metrics: _buildMetrics(
        readinessGap: readinessGap,
        conflictPressure: conflictPressure,
        resolutionConfidence: resolutionConfidence,
        latestCheckIn: latestCheckIn,
      ),
      lanes: _buildLanes(
        performance: performance,
        sleep: sleep,
        latestCheckIn: latestCheckIn,
        readinessGap: readinessGap,
        sleepGap: sleepGap,
        loadGap: loadGap,
        truth: truth,
      ),
      evidence: _buildEvidence(
        performance: performance,
        sleep: sleep,
        latestCheckIn: latestCheckIn,
        truth: truth,
      ),
    );
  }

  List<SignalConflictMetric> _buildMetrics({
    required int readinessGap,
    required int conflictPressure,
    required int resolutionConfidence,
    required RecoveryCheckIn? latestCheckIn,
  }) {
    return <SignalConflictMetric>[
      SignalConflictMetric(
        label: 'Readiness gap',
        value: '$readinessGap',
        unit: '/100',
        status: readinessGap <= 16
            ? 'Aligned'
            : readinessGap <= 34
            ? 'Tension'
            : 'Conflict',
        summary:
            'This compares synced readiness and body energy against the latest explicit recovery check-in, so the app can see when the person and the physiology disagree.',
        progress: readinessGap / 100,
        accent: const Color(0xFF38BDF8),
      ),
      SignalConflictMetric(
        label: 'Conflict pressure',
        value: '$conflictPressure',
        unit: '/100',
        status: conflictPressure <= 30
            ? 'Low'
            : conflictPressure <= 52
            ? 'Manageable'
            : 'High',
        summary:
            'Conflict pressure grows when sync data says one thing, the user reports another, and the disagreement is strong enough to change the recommended move.',
        progress: conflictPressure / 100,
        accent: const Color(0xFFEF4444),
      ),
      SignalConflictMetric(
        label: 'Resolution confidence',
        value: '$resolutionConfidence',
        unit: '/100',
        status: resolutionConfidence >= 76
            ? 'Clear tie-break'
            : resolutionConfidence >= 60
            ? 'Usable'
            : 'Need caution',
        summary:
            'This shows how confidently the resolver can say whether to trust synced physiology more, self-report more, or hold the decision until better data arrives.',
        progress: resolutionConfidence / 100,
        accent: const Color(0xFF22C55E),
      ),
      SignalConflictMetric(
        label: 'Check-in freshness',
        value: '${_checkInFreshness(latestCheckIn)}',
        unit: '/100',
        status: latestCheckIn == null
            ? 'Missing'
            : _checkInFreshness(latestCheckIn) >= 70
            ? 'Fresh'
            : 'Aging',
        summary:
            'The resolver should not over-trust an old self-report when the synced physiology is much fresher.',
        progress: _checkInFreshness(latestCheckIn) / 100,
        accent: const Color(0xFFF59E0B),
      ),
    ];
  }

  List<SignalConflictLane> _buildLanes({
    required PerformanceCenterSnapshot performance,
    required SleepCommandSnapshot sleep,
    required RecoveryCheckIn? latestCheckIn,
    required int readinessGap,
    required int sleepGap,
    required int loadGap,
    required DataTruthSnapshot truth,
  }) {
    final selfReadiness = _selfReadiness(latestCheckIn);
    final selfSleep = _selfSleepQuality(latestCheckIn);
    final selfStress = _selfStress(latestCheckIn);
    final syncReadiness = performance.wellnessSnapshot.readinessScore;
    final syncSleep = sleep.sleepScore;
    final syncLoad = performance.loadAlignment;

    return <SignalConflictLane>[
      _lane(
        title: 'Synced readiness vs felt recovery',
        gap: readinessGap,
        syncLabel: '$syncReadiness/100 synced readiness',
        selfReportLabel: selfReadiness == null
            ? 'No fresh readiness check-in'
            : '$selfReadiness/100 felt recovery',
        resolutionLabel: readinessGap <= 16
            ? 'Signals agree enough to keep the normal operating plan'
            : truth.commandScore >= 74 && _checkInFreshness(latestCheckIn) < 60
            ? 'Lean more on synced physiology until the user logs a fresher state'
            : selfReadiness != null && selfReadiness < syncReadiness
            ? 'Bias toward the user-reported lower state and trim the plan'
            : 'Use a guarded version of the synced plan, then re-check later',
      ),
      _lane(
        title: 'Sleep score vs felt sleep quality',
        gap: sleepGap,
        syncLabel: '$syncSleep/100 synced sleep protection',
        selfReportLabel: selfSleep == null
            ? 'No sleep quality check-in'
            : '$selfSleep/100 felt sleep quality',
        resolutionLabel: sleepGap <= 16
            ? 'Night data and felt sleep are aligned'
            : selfSleep != null && selfSleep < syncSleep
            ? 'Treat the night as less restorative than the wearable alone suggests'
            : 'Keep the sleep plan, but do not overreact if the user feels fine',
      ),
      _lane(
        title: 'Load match vs felt stress cost',
        gap: loadGap,
        syncLabel: '$syncLoad/100 synced load match',
        selfReportLabel: selfStress == null
            ? 'No stress check-in'
            : '$selfStress/100 felt stress cost',
        resolutionLabel: loadGap <= 18
            ? 'The current load looks metabolically and subjectively consistent'
            : selfStress != null && selfStress >= 70
            ? 'The body may still be able to do it, but the nervous-system cost is too high to ignore'
            : 'Keep load structure, but route it through a lower-friction execution mode',
      ),
    ]..sort((a, b) => b.progress.compareTo(a.progress));
  }

  SignalConflictLane _lane({
    required String title,
    required int gap,
    required String syncLabel,
    required String selfReportLabel,
    required String resolutionLabel,
  }) {
    return SignalConflictLane(
      title: title,
      conflictLabel: gap <= 16
          ? 'Signals aligned'
          : gap <= 34
          ? 'Signals diverging'
          : 'Signals conflicting',
      syncLabel: syncLabel,
      selfReportLabel: selfReportLabel,
      resolutionLabel: resolutionLabel,
      whyItMatters:
          'This matters because the best decision system should catch when the body data and the lived experience are no longer telling the same story.',
      accent: _accentForGap(gap),
      progress: ((100 - gap) / 100).clamp(0.0, 1.0),
    );
  }

  List<SignalConflictEvidenceRow> _buildEvidence({
    required PerformanceCenterSnapshot performance,
    required SleepCommandSnapshot sleep,
    required RecoveryCheckIn? latestCheckIn,
    required DataTruthSnapshot truth,
  }) {
    return <SignalConflictEvidenceRow>[
      SignalConflictEvidenceRow(
        label: 'Synced readiness',
        value: '${performance.wellnessSnapshot.readinessScore}/100',
        source: 'Platform health sync',
        contextLabel: 'Derived from synced recovery inputs, not guessed state',
        accent: const Color(0xFF38BDF8),
      ),
      SignalConflictEvidenceRow(
        label: 'Self-reported readiness',
        value: latestCheckIn == null
            ? 'Missing'
            : '${_selfReadiness(latestCheckIn)}/100',
        source: 'Recovery Check-in log',
        contextLabel:
            'Explicit user-reported energy, mood, soreness, stress, and sleep quality',
        accent: const Color(0xFFF59E0B),
      ),
      SignalConflictEvidenceRow(
        label: 'Synced sleep protection',
        value: '${sleep.sleepScore}/100',
        source: 'Sleep Command',
        contextLabel: 'Night quality from synced sleep and protection logic',
        accent: const Color(0xFF8B5CF6),
      ),
      SignalConflictEvidenceRow(
        label: 'Logged sleep quality',
        value: latestCheckIn == null
            ? 'Missing'
            : '${_selfSleepQuality(latestCheckIn)}/100',
        source: 'Recovery Check-in log',
        contextLabel: 'How the user actually felt after the night',
        accent: const Color(0xFF22C55E),
      ),
      SignalConflictEvidenceRow(
        label: 'Truth support',
        value: '${truth.commandScore}/100',
        source: 'Data Truth',
        contextLabel:
            'Resolver gets more cautious when sync coverage is thin or incomplete',
        accent: const Color(0xFF14B8A6),
      ),
    ];
  }

  int _readinessGap(
    PerformanceCenterSnapshot performance,
    RecoveryCheckIn? latestCheckIn,
  ) {
    final selfReadiness = _selfReadiness(latestCheckIn);
    if (selfReadiness == null) {
      return 32;
    }
    final syncReadiness =
        ((performance.wellnessSnapshot.readinessScore * 0.60) +
                (performance.bodyEnergy * 0.40))
            .round()
            .clamp(0, 100);
    return (syncReadiness - selfReadiness).abs().clamp(0, 100);
  }

  int _sleepGap(SleepCommandSnapshot sleep, RecoveryCheckIn? latestCheckIn) {
    final selfSleep = _selfSleepQuality(latestCheckIn);
    if (selfSleep == null) {
      return 28;
    }
    return (sleep.sleepScore - selfSleep).abs().clamp(0, 100);
  }

  int _loadGap(
    PerformanceCenterSnapshot performance,
    RecoveryCheckIn? latestCheckIn,
  ) {
    final selfStress = _selfStress(latestCheckIn);
    if (selfStress == null) {
      return 26;
    }
    final syncCost =
        ((100 - performance.loadAlignment) * 0.55 +
                (performance.todaysTrainingLoad.clamp(0, 100) * 0.45))
            .round()
            .clamp(0, 100);
    return (syncCost - selfStress).abs().clamp(0, 100);
  }

  int _conflictPressure({
    required int readinessGap,
    required int sleepGap,
    required int loadGap,
    required DataTruthSnapshot truth,
    required RecoveryCheckIn? latestCheckIn,
  }) {
    final checkInPenalty = latestCheckIn == null ? 10 : 0;
    return ((readinessGap * 0.42) +
            (sleepGap * 0.24) +
            (loadGap * 0.18) +
            ((100 - truth.commandScore) * 0.16) +
            checkInPenalty)
        .round()
        .clamp(0, 100);
  }

  int _resolutionConfidence({
    required int conflictPressure,
    required DataTruthSnapshot truth,
    required RecoveryCheckIn? latestCheckIn,
  }) {
    return (((100 - conflictPressure) * 0.42) +
            (truth.commandScore * 0.38) +
            (_checkInFreshness(latestCheckIn) * 0.20))
        .round()
        .clamp(0, 100);
  }

  int? _selfReadiness(RecoveryCheckIn? latestCheckIn) {
    return latestCheckIn?.readinessSignal;
  }

  int? _selfSleepQuality(RecoveryCheckIn? latestCheckIn) {
    if (latestCheckIn == null) {
      return null;
    }
    return (((latestCheckIn.sleepQuality - 1) / 4) * 100).round().clamp(0, 100);
  }

  int? _selfStress(RecoveryCheckIn? latestCheckIn) {
    if (latestCheckIn == null) {
      return null;
    }
    return (((latestCheckIn.stress - 1) / 4) * 100).round().clamp(0, 100);
  }

  int _checkInFreshness(RecoveryCheckIn? latestCheckIn) {
    if (latestCheckIn == null) {
      return 22;
    }
    final days = DateTime.now().difference(latestCheckIn.date).inDays;
    return (100 - days * 18).clamp(24, 100);
  }

  Color _accentForGap(int gap) {
    if (gap <= 16) {
      return const Color(0xFF22C55E);
    }
    if (gap <= 34) {
      return const Color(0xFFF59E0B);
    }
    return const Color(0xFFEF4444);
  }
}
