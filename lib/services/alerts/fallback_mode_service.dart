import 'package:flutter/material.dart';

import '../../models/evidence_sufficiency_models.dart';
import '../../models/fallback_mode_models.dart';
import '../../models/performance_center_snapshot.dart';
import '../../models/trust_arbitration_models.dart';
import '../../models/user_profile.dart';
import '../performance/performance_center_service.dart';
import 'evidence_sufficiency_service.dart';
import 'trust_arbitration_service.dart';

class FallbackModeService {
  FallbackModeService({
    EvidenceSufficiencyService? evidenceSufficiencyService,
    TrustArbitrationService? trustArbitrationService,
    PerformanceCenterService? performanceCenterService,
  }) : _evidenceSufficiencyService =
           evidenceSufficiencyService ?? EvidenceSufficiencyService(),
       _trustArbitrationService =
           trustArbitrationService ?? TrustArbitrationService(),
       _performanceCenterService =
           performanceCenterService ?? PerformanceCenterService();

  final EvidenceSufficiencyService _evidenceSufficiencyService;
  final TrustArbitrationService _trustArbitrationService;
  final PerformanceCenterService _performanceCenterService;

  Future<FallbackModeSnapshot> build({required UserProfile profile}) async {
    final evidence = await _evidenceSufficiencyService.build(profile: profile);
    final trust = await _trustArbitrationService.build(profile: profile);
    final performance = await _performanceCenterService.build(profile: profile);

    final containmentNeed = _containmentNeed(
      evidence: evidence,
      trust: trust,
      performance: performance,
    );
    final modeConfidence = _modeConfidence(
      evidence: evidence,
      trust: trust,
      performance: performance,
    );
    final systemElasticity = _systemElasticity(
      evidence: evidence,
      performance: performance,
    );
    final score =
        ((modeConfidence * 0.34) +
                ((100 - containmentNeed) * 0.24) +
                (systemElasticity * 0.22) +
                (evidence.commandScore * 0.20))
            .round()
            .clamp(0, 100);

    return FallbackModeSnapshot(
      commandScore: score,
      commandLabel: score >= 84
          ? 'Fallback Clear'
          : score >= 68
          ? 'Fallback Guarded'
          : 'Fallback Critical',
      commandSummary:
          'This layer is stronger than a normal low-confidence warning because it translates thin evidence into a concrete safe operating mode instead of leaving the user in uncertainty.',
      metrics: _buildMetrics(
        containmentNeed: containmentNeed,
        modeConfidence: modeConfidence,
        systemElasticity: systemElasticity,
        evidence: evidence,
      ),
      lanes: _buildLanes(
        evidence: evidence,
        trust: trust,
        performance: performance,
        containmentNeed: containmentNeed,
      ),
      evidence: _buildEvidence(
        evidence: evidence,
        trust: trust,
        performance: performance,
      ),
    );
  }

  List<FallbackModeMetric> _buildMetrics({
    required int containmentNeed,
    required int modeConfidence,
    required int systemElasticity,
    required EvidenceSufficiencySnapshot evidence,
  }) {
    return <FallbackModeMetric>[
      FallbackModeMetric(
        label: 'Containment need',
        value: '$containmentNeed',
        unit: '/100',
        status: containmentNeed <= 28
            ? 'Low'
            : containmentNeed <= 48
            ? 'Moderate'
            : 'High',
        summary:
            'How strongly the app should shrink risk, force, and decision speed because the evidence stack is degrading.',
        progress: containmentNeed / 100,
        accent: const Color(0xFFEF4444),
      ),
      FallbackModeMetric(
        label: 'Mode confidence',
        value: '$modeConfidence',
        unit: '/100',
        status: modeConfidence >= 76
            ? 'Mode clear'
            : modeConfidence >= 60
            ? 'Usable'
            : 'Fragile',
        summary:
            'How confidently the system can choose the right fallback mode instead of just saying data is weak.',
        progress: modeConfidence / 100,
        accent: const Color(0xFF22C55E),
      ),
      FallbackModeMetric(
        label: 'System elasticity',
        value: '$systemElasticity',
        unit: '/100',
        status: systemElasticity >= 76
            ? 'Flexible'
            : systemElasticity >= 60
            ? 'Limited'
            : 'Rigid',
        summary:
            'Whether the current body-energy and load structure still have room for adaptation while evidence is thin.',
        progress: systemElasticity / 100,
        accent: const Color(0xFF38BDF8),
      ),
      FallbackModeMetric(
        label: 'Evidence floor',
        value: '${evidence.commandScore}',
        unit: '/100',
        status: evidence.commandLabel,
        summary:
            'The fallback system only opens up when the evidence floor is strong enough to support it.',
        progress: evidence.commandScore / 100,
        accent: const Color(0xFFF59E0B),
      ),
    ];
  }

  List<FallbackModeLane> _buildLanes({
    required EvidenceSufficiencySnapshot evidence,
    required TrustArbitrationSnapshot trust,
    required PerformanceCenterSnapshot performance,
    required int containmentNeed,
  }) {
    final protectMode = _modeScore(
      evidence: evidence.commandScore,
      trust: trust.commandScore,
      energy: performance.bodyEnergy,
      load: performance.loadAlignment,
      offset: 8,
    );
    final reducedMode = _modeScore(
      evidence: evidence.commandScore,
      trust: trust.commandScore,
      energy: performance.bodyEnergy,
      load: performance.loadAlignment,
      offset: -6,
    );
    final observeMode = _modeScore(
      evidence: evidence.commandScore,
      trust: trust.commandScore,
      energy: performance.bodyEnergy,
      load: performance.loadAlignment,
      offset: -18,
    );

    return <FallbackModeLane>[
      _lane(
        title: 'Protect mode',
        modeScore: protectMode,
        modeLabel: protectMode >= 70
            ? 'Protect-first mode'
            : 'Protect mode on standby',
        triggerLabel:
            '${evidence.commandScore}/100 evidence • ${performance.bodyEnergy}/100 body energy',
        guardrailLabel:
            'Trim force, prefer reversible moves, and protect tomorrow until the data floor recovers.',
        actionLabel: containmentNeed >= 52
            ? 'Switch the day into protection bias now'
            : 'Keep protect mode ready as the immediate fallback',
      ),
      _lane(
        title: 'Reduced-force mode',
        modeScore: reducedMode,
        modeLabel: reducedMode >= 70
            ? 'Reduced-force mode'
            : 'Reduced mode partial',
        triggerLabel:
            '${trust.commandScore}/100 trust • ${performance.loadAlignment}/100 load match',
        guardrailLabel:
            'Keep the planned direction, but use lighter execution, fewer stacked decisions, and tighter review points.',
        actionLabel: reducedMode >= 70
            ? 'Run the plan in reduced-force mode'
            : 'Use only if the evidence floor holds steady',
      ),
      _lane(
        title: 'Observe-and-refresh mode',
        modeScore: observeMode,
        modeLabel: observeMode >= 70 ? 'Observe mode' : 'Observe mode weak',
        triggerLabel:
            '${performance.wellnessSnapshot.confidence.score}/100 synced confidence • ${evidence.commandScore}/100 evidence',
        guardrailLabel:
            'Do less, log more, and wait for the next clean sync or check-in before escalating.',
        actionLabel: observeMode >= 70
            ? 'Pause stronger moves and refresh the evidence stack'
            : 'Only use as a short transition, not as a blind delay',
      ),
    ]..sort((a, b) => b.progress.compareTo(a.progress));
  }

  FallbackModeLane _lane({
    required String title,
    required int modeScore,
    required String modeLabel,
    required String triggerLabel,
    required String guardrailLabel,
    required String actionLabel,
  }) {
    return FallbackModeLane(
      title: title,
      modeLabel: '$modeScore/100 • $modeLabel',
      triggerLabel: triggerLabel,
      guardrailLabel: guardrailLabel,
      actionLabel: actionLabel,
      whyItMatters:
          'This matters because the product should not stop at “data is weak”; it should convert weak evidence into a safer operating mode immediately.',
      accent: _accentForMode(modeScore),
      progress: modeScore / 100,
    );
  }

  List<FallbackModeEvidenceRow> _buildEvidence({
    required EvidenceSufficiencySnapshot evidence,
    required TrustArbitrationSnapshot trust,
    required PerformanceCenterSnapshot performance,
  }) {
    return <FallbackModeEvidenceRow>[
      FallbackModeEvidenceRow(
        label: 'Evidence sufficiency',
        value: '${evidence.commandScore}/100',
        source: 'Evidence Sufficiency Gate',
        contextLabel:
            'Defines how much evidence is actually available for action',
        accent: const Color(0xFF14B8A6),
      ),
      FallbackModeEvidenceRow(
        label: 'Trust order',
        value: '${trust.commandScore}/100',
        source: 'Trust Arbitration',
        contextLabel: 'Shows whether the signal stack still has a clear winner',
        accent: const Color(0xFF22C55E),
      ),
      FallbackModeEvidenceRow(
        label: 'Body energy',
        value: '${performance.bodyEnergy}/100',
        source: 'Performance sync',
        contextLabel:
            'Fallback mode should tighten faster when adaptive room is low',
        accent: const Color(0xFF38BDF8),
      ),
      FallbackModeEvidenceRow(
        label: 'Load alignment',
        value: '${performance.loadAlignment}/100',
        source: 'Performance sync',
        contextLabel:
            'Misaligned load makes aggressive fallback decisions riskier',
        accent: const Color(0xFFF59E0B),
      ),
    ];
  }

  int _containmentNeed({
    required EvidenceSufficiencySnapshot evidence,
    required TrustArbitrationSnapshot trust,
    required PerformanceCenterSnapshot performance,
  }) {
    return (((100 - evidence.commandScore) * 0.44) +
            ((100 - trust.commandScore) * 0.28) +
            ((100 - performance.bodyEnergy) * 0.16) +
            ((100 - performance.loadAlignment) * 0.12))
        .round()
        .clamp(0, 100);
  }

  int _modeConfidence({
    required EvidenceSufficiencySnapshot evidence,
    required TrustArbitrationSnapshot trust,
    required PerformanceCenterSnapshot performance,
  }) {
    return ((evidence.commandScore * 0.42) +
            (trust.commandScore * 0.34) +
            (performance.wellnessSnapshot.confidence.score * 0.24))
        .round()
        .clamp(0, 100);
  }

  int _systemElasticity({
    required EvidenceSufficiencySnapshot evidence,
    required PerformanceCenterSnapshot performance,
  }) {
    return ((performance.bodyEnergy * 0.42) +
            (performance.loadAlignment * 0.30) +
            (evidence.commandScore * 0.28))
        .round()
        .clamp(0, 100);
  }

  int _modeScore({
    required int evidence,
    required int trust,
    required int energy,
    required int load,
    required int offset,
  }) {
    return ((evidence * 0.36) +
            (trust * 0.28) +
            (energy * 0.20) +
            (load * 0.16) +
            offset)
        .round()
        .clamp(0, 100);
  }

  Color _accentForMode(int score) {
    if (score >= 76) {
      return const Color(0xFF22C55E);
    }
    if (score >= 60) {
      return const Color(0xFFF59E0B);
    }
    return const Color(0xFFEF4444);
  }
}
