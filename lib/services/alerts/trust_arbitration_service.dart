import 'package:flutter/material.dart';

import '../../models/data_truth_models.dart';
import '../../models/habit_models.dart';
import '../../models/performance_center_snapshot.dart';
import '../../models/signal_conflict_resolver_models.dart';
import '../../models/trust_arbitration_models.dart';
import '../../models/user_profile.dart';
import '../habits/habit_service.dart';
import '../performance/performance_center_service.dart';
import '../truth/data_truth_service.dart';
import 'signal_conflict_resolver_service.dart';

class TrustArbitrationService {
  TrustArbitrationService({
    PerformanceCenterService? performanceCenterService,
    HabitService? habitService,
    DataTruthService? dataTruthService,
    SignalConflictResolverService? signalConflictResolverService,
  }) : _performanceCenterService =
           performanceCenterService ?? PerformanceCenterService(),
       _habitService = habitService ?? HabitService(),
       _dataTruthService = dataTruthService ?? DataTruthService(),
       _signalConflictResolverService =
           signalConflictResolverService ?? SignalConflictResolverService();

  final PerformanceCenterService _performanceCenterService;
  final HabitService _habitService;
  final DataTruthService _dataTruthService;
  final SignalConflictResolverService _signalConflictResolverService;

  Future<TrustArbitrationSnapshot> build({required UserProfile profile}) async {
    final performance = await _performanceCenterService.build(profile: profile);
    final habits = await _habitService.getDashboardSnapshot();
    final truth = await _dataTruthService.build(profile: profile);
    final conflict = await _signalConflictResolverService.build(
      profile: profile,
    );

    final latestCheckIn = habits.latestCheckIn;
    final ranks = _buildRanks(
      performance: performance,
      truth: truth,
      conflict: conflict,
      latestCheckIn: latestCheckIn,
    );
    final primaryTrust = ranks.isEmpty
        ? 0
        : (ranks.first.progress * 100).round();
    final spread = ranks.length < 2
        ? primaryTrust
        : ((ranks.first.progress - ranks[1].progress) * 100).round().clamp(
            0,
            100,
          );
    final fragility = _fragility(
      truth: truth,
      conflict: conflict,
      latestCheckIn: latestCheckIn,
    );
    final score =
        ((primaryTrust * 0.34) +
                (spread * 0.20) +
                ((100 - fragility) * 0.22) +
                (truth.commandScore * 0.14) +
                (conflict.commandScore * 0.10))
            .round()
            .clamp(0, 100);

    return TrustArbitrationSnapshot(
      commandScore: score,
      commandLabel: score >= 84
          ? 'Trust Stack Clear'
          : score >= 68
          ? 'Trust Stack Usable'
          : 'Trust Stack Fragile',
      commandSummary:
          'This layer is stronger than a normal confidence badge because it explicitly ranks which signals deserve the most decision power right now and why.',
      metrics: _buildMetrics(
        primaryTrust: primaryTrust,
        spread: spread,
        fragility: fragility,
        truth: truth,
      ),
      ranks: ranks,
      evidence: _buildEvidence(
        performance: performance,
        truth: truth,
        conflict: conflict,
        latestCheckIn: latestCheckIn,
      ),
    );
  }

  List<TrustArbitrationMetric> _buildMetrics({
    required int primaryTrust,
    required int spread,
    required int fragility,
    required DataTruthSnapshot truth,
  }) {
    return <TrustArbitrationMetric>[
      TrustArbitrationMetric(
        label: 'Primary trust',
        value: '$primaryTrust',
        unit: '/100',
        status: primaryTrust >= 76
            ? 'Strong lead'
            : primaryTrust >= 60
            ? 'Usable lead'
            : 'Weak lead',
        summary:
            'This shows how much decision weight the top-ranked signal stack deserves right now.',
        progress: primaryTrust / 100,
        accent: const Color(0xFF22C55E),
      ),
      TrustArbitrationMetric(
        label: 'Priority spread',
        value: '$spread',
        unit: '/100',
        status: spread >= 24
            ? 'Clear order'
            : spread >= 12
            ? 'Tight race'
            : 'Nearly tied',
        summary:
            'A premium system should show whether the best signal really won clearly or only barely edged out the next-best source.',
        progress: spread / 100,
        accent: const Color(0xFF38BDF8),
      ),
      TrustArbitrationMetric(
        label: 'Trust fragility',
        value: '$fragility',
        unit: '/100',
        status: fragility <= 28
            ? 'Stable'
            : fragility <= 48
            ? 'Watch'
            : 'Fragile',
        summary:
            'Fragility rises when the stack depends on sparse sync coverage, stale self-report, or unresolved conflict between key inputs.',
        progress: fragility / 100,
        accent: const Color(0xFFEF4444),
      ),
      TrustArbitrationMetric(
        label: 'Truth support',
        value: '${truth.commandScore}',
        unit: '/100',
        status: truth.commandLabel,
        summary:
            'Arbitration should only become aggressive when the underlying data truth layer is strong enough to justify it.',
        progress: truth.commandScore / 100,
        accent: const Color(0xFFF59E0B),
      ),
    ];
  }

  List<TrustArbitrationRank> _buildRanks({
    required PerformanceCenterSnapshot performance,
    required DataTruthSnapshot truth,
    required SignalConflictResolverSnapshot conflict,
    required RecoveryCheckIn? latestCheckIn,
  }) {
    final syncTrust =
        ((truth.commandScore * 0.44) +
                (performance.wellnessSnapshot.confidence.score * 0.28) +
                ((100 - _syncPenalty(performance)) * 0.28))
            .round()
            .clamp(0, 100);
    final selfReportTrust =
        ((_checkInFreshness(latestCheckIn) * 0.42) +
                (_selfReportCoherence(latestCheckIn) * 0.34) +
                ((100 - _selfReportPenalty(latestCheckIn)) * 0.24))
            .round()
            .clamp(0, 100);
    final blendedTrust =
        ((conflict.commandScore * 0.44) +
                (truth.commandScore * 0.28) +
                ((100 - _blendPenalty(conflict, latestCheckIn)) * 0.28))
            .round()
            .clamp(0, 100);

    final ranks = <TrustArbitrationRank>[
      _rank(
        title: 'Synced physiology stack',
        trust: syncTrust,
        sourceLabel:
            '${performance.wellnessSnapshot.readinessScore}/100 readiness • ${performance.bodyEnergy}/100 body energy',
        weaknessLabel: _syncPenalty(performance) > 34
            ? 'Coverage or internal coherence is too thin for blind trust'
            : 'This stack is currently well-supported by synced evidence',
        actionLabel: syncTrust >= selfReportTrust
            ? 'Use synced physiology as the primary anchor for the next move'
            : 'Keep it in the stack, but do not let it overrule fresher lived state',
      ),
      _rank(
        title: 'Self-reported state stack',
        trust: selfReportTrust,
        sourceLabel: latestCheckIn == null
            ? 'No fresh check-in available'
            : '${latestCheckIn.readinessSignal}/100 readiness • ${_selfStress(latestCheckIn)}/100 stress',
        weaknessLabel: latestCheckIn == null
            ? 'No direct self-report exists yet'
            : _checkInFreshness(latestCheckIn) < 70
            ? 'The self-report is aging and should not fully dominate'
            : 'Fresh subjective state is giving meaningful counterweight',
        actionLabel: selfReportTrust > syncTrust
            ? 'Bias the plan toward how the user is actually feeling right now'
            : 'Use self-report as a guardrail, not the sole driver',
      ),
      _rank(
        title: 'Resolved blended stack',
        trust: blendedTrust,
        sourceLabel:
            '${conflict.commandScore}/100 conflict resolve • ${truth.commandScore}/100 truth',
        weaknessLabel: _blendPenalty(conflict, latestCheckIn) > 34
            ? 'Conflict is still too active for a clean blended answer'
            : 'The blend is stable enough to drive a guarded decision',
        actionLabel:
            blendedTrust >= syncTrust && blendedTrust >= selfReportTrust
            ? 'Use the blended path with guardrails as the operational default'
            : 'Keep the blend as a secondary tie-break layer',
      ),
    ]..sort((a, b) => b.progress.compareTo(a.progress));

    return <TrustArbitrationRank>[
      for (var i = 0; i < ranks.length; i++)
        TrustArbitrationRank(
          rank: i + 1,
          title: ranks[i].title,
          trustLabel: ranks[i].trustLabel,
          sourceLabel: ranks[i].sourceLabel,
          weaknessLabel: ranks[i].weaknessLabel,
          actionLabel: ranks[i].actionLabel,
          whyItMatters: ranks[i].whyItMatters,
          accent: ranks[i].accent,
          progress: ranks[i].progress,
        ),
    ];
  }

  TrustArbitrationRank _rank({
    required String title,
    required int trust,
    required String sourceLabel,
    required String weaknessLabel,
    required String actionLabel,
  }) {
    return TrustArbitrationRank(
      rank: 0,
      title: title,
      trustLabel: '$trust/100 trust weight',
      sourceLabel: sourceLabel,
      weaknessLabel: weaknessLabel,
      actionLabel: actionLabel,
      whyItMatters:
          'This matters because the app should not just show signals. It should show which signal stack currently deserves the final say.',
      accent: _accentForTrust(trust),
      progress: trust / 100,
    );
  }

  List<TrustArbitrationEvidenceRow> _buildEvidence({
    required PerformanceCenterSnapshot performance,
    required DataTruthSnapshot truth,
    required SignalConflictResolverSnapshot conflict,
    required RecoveryCheckIn? latestCheckIn,
  }) {
    return <TrustArbitrationEvidenceRow>[
      TrustArbitrationEvidenceRow(
        label: 'Synced confidence',
        value: '${performance.wellnessSnapshot.confidence.score}/100',
        source: 'Wellness sync',
        contextLabel: 'Core confidence in the current physiology stack',
        accent: const Color(0xFF38BDF8),
      ),
      TrustArbitrationEvidenceRow(
        label: 'Fresh self-report',
        value: '${_checkInFreshness(latestCheckIn)}/100',
        source: 'Recovery Check-in log',
        contextLabel: 'How much recency the subjective layer still has',
        accent: const Color(0xFF22C55E),
      ),
      TrustArbitrationEvidenceRow(
        label: 'Conflict resolve',
        value: '${conflict.commandScore}/100',
        source: 'Signal Conflict Resolver',
        contextLabel:
            'How well the system can reconcile disagreement right now',
        accent: const Color(0xFFEF4444),
      ),
      TrustArbitrationEvidenceRow(
        label: 'Truth layer',
        value: '${truth.commandScore}/100',
        source: 'Data Truth',
        contextLabel: 'Global floor for how bold trust arbitration can be',
        accent: const Color(0xFFF59E0B),
      ),
    ];
  }

  int _fragility({
    required DataTruthSnapshot truth,
    required SignalConflictResolverSnapshot conflict,
    required RecoveryCheckIn? latestCheckIn,
  }) {
    return (((100 - truth.commandScore) * 0.42) +
            ((100 - conflict.commandScore) * 0.34) +
            ((100 - _checkInFreshness(latestCheckIn)) * 0.24))
        .round()
        .clamp(0, 100);
  }

  int _syncPenalty(PerformanceCenterSnapshot performance) {
    final mismatch =
        (performance.wellnessSnapshot.readinessScore - performance.bodyEnergy)
            .abs();
    return ((100 - performance.wellnessSnapshot.confidence.score) * 0.68 +
            mismatch * 0.32)
        .round()
        .clamp(0, 100);
  }

  int _selfReportCoherence(RecoveryCheckIn? latestCheckIn) {
    if (latestCheckIn == null) {
      return 28;
    }
    final readiness = latestCheckIn.readinessSignal;
    final stress = _selfStress(latestCheckIn);
    final sleep = (((latestCheckIn.sleepQuality - 1) / 4) * 100).round().clamp(
      0,
      100,
    );
    final mismatch =
        (readiness - ((100 - stress) * 0.56 + sleep * 0.44).round()).abs();
    return (100 - mismatch).clamp(0, 100);
  }

  int _selfReportPenalty(RecoveryCheckIn? latestCheckIn) {
    if (latestCheckIn == null) {
      return 72;
    }
    return ((100 - _checkInFreshness(latestCheckIn)) * 0.60 +
            (100 - _selfReportCoherence(latestCheckIn)) * 0.40)
        .round()
        .clamp(0, 100);
  }

  int _blendPenalty(
    SignalConflictResolverSnapshot conflict,
    RecoveryCheckIn? latestCheckIn,
  ) {
    return ((100 - conflict.commandScore) * 0.72 +
            (100 - _checkInFreshness(latestCheckIn)) * 0.28)
        .round()
        .clamp(0, 100);
  }

  int _checkInFreshness(RecoveryCheckIn? latestCheckIn) {
    if (latestCheckIn == null) {
      return 22;
    }
    final days = DateTime.now().difference(latestCheckIn.date).inDays;
    return (100 - days * 18).clamp(24, 100);
  }

  int _selfStress(RecoveryCheckIn latestCheckIn) {
    return (((latestCheckIn.stress - 1) / 4) * 100).round().clamp(0, 100);
  }

  Color _accentForTrust(int trust) {
    if (trust >= 76) {
      return const Color(0xFF22C55E);
    }
    if (trust >= 60) {
      return const Color(0xFFF59E0B);
    }
    return const Color(0xFFEF4444);
  }
}
