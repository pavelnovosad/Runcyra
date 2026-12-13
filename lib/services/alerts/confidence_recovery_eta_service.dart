import 'package:flutter/material.dart';

import '../../models/confidence_recovery_eta_models.dart';
import '../../models/data_truth_models.dart';
import '../../models/fallback_mode_models.dart';
import '../../models/performance_center_snapshot.dart';
import '../../models/signal_acquisition_models.dart';
import '../../models/user_profile.dart';
import '../performance/performance_center_service.dart';
import '../truth/data_truth_service.dart';
import 'fallback_mode_service.dart';
import 'signal_acquisition_service.dart';

class ConfidenceRecoveryEtaService {
  ConfidenceRecoveryEtaService({
    SignalAcquisitionService? signalAcquisitionService,
    FallbackModeService? fallbackModeService,
    DataTruthService? dataTruthService,
    PerformanceCenterService? performanceCenterService,
  }) : _signalAcquisitionService =
           signalAcquisitionService ?? SignalAcquisitionService(),
       _fallbackModeService = fallbackModeService ?? FallbackModeService(),
       _dataTruthService = dataTruthService ?? DataTruthService(),
       _performanceCenterService =
           performanceCenterService ?? PerformanceCenterService();

  final SignalAcquisitionService _signalAcquisitionService;
  final FallbackModeService _fallbackModeService;
  final DataTruthService _dataTruthService;
  final PerformanceCenterService _performanceCenterService;

  Future<ConfidenceRecoveryEtaSnapshot> build({
    required UserProfile profile,
  }) async {
    final acquisition = await _signalAcquisitionService.build(profile: profile);
    final fallback = await _fallbackModeService.build(profile: profile);
    final truth = await _dataTruthService.build(profile: profile);
    final performance = await _performanceCenterService.build(profile: profile);

    final shortEta = _shortRecoveryScore(acquisition, truth, performance);
    final overnightEta = _overnightRecoveryScore(acquisition, fallback, truth);
    final nextDayEta = _nextDayRecoveryScore(
      acquisition,
      fallback,
      performance,
    );
    final score =
        ((shortEta * 0.24) +
                (overnightEta * 0.38) +
                (nextDayEta * 0.24) +
                (acquisition.commandScore * 0.14))
            .round()
            .clamp(0, 100);

    return ConfidenceRecoveryEtaSnapshot(
      commandScore: score,
      commandLabel: score >= 84
          ? 'Recovery ETA Clear'
          : score >= 68
          ? 'Recovery ETA Usable'
          : 'Recovery ETA Slow',
      commandSummary:
          'This layer is stronger than a generic next-step list because it estimates when decision confidence is likely to recover if the current acquisition path is followed.',
      metrics: _buildMetrics(
        shortEta: shortEta,
        overnightEta: overnightEta,
        nextDayEta: nextDayEta,
        fallback: fallback,
      ),
      windows: _buildWindows(
        acquisition: acquisition,
        truth: truth,
        fallback: fallback,
        performance: performance,
      ),
      evidence: _buildEvidence(
        acquisition: acquisition,
        truth: truth,
        fallback: fallback,
        performance: performance,
      ),
    );
  }

  List<ConfidenceRecoveryMetric> _buildMetrics({
    required int shortEta,
    required int overnightEta,
    required int nextDayEta,
    required FallbackModeSnapshot fallback,
  }) {
    return <ConfidenceRecoveryMetric>[
      ConfidenceRecoveryMetric(
        label: '0-2h recovery',
        value: '$shortEta',
        unit: '/100',
        status: shortEta >= 76
            ? 'Fast'
            : shortEta >= 60
            ? 'Possible'
            : 'Limited',
        summary:
            'How much confidence can realistically come back from immediate logging and near-term refreshes.',
        progress: shortEta / 100,
        accent: const Color(0xFF22C55E),
      ),
      ConfidenceRecoveryMetric(
        label: 'Overnight recovery',
        value: '$overnightEta',
        unit: '/100',
        status: overnightEta >= 76
            ? 'Strong reset'
            : overnightEta >= 60
            ? 'Likely'
            : 'Weak',
        summary:
            'Whether one clean night and next sync cycle are enough to restore a strong operating floor.',
        progress: overnightEta / 100,
        accent: const Color(0xFF8B5CF6),
      ),
      ConfidenceRecoveryMetric(
        label: 'Next-day recovery',
        value: '$nextDayEta',
        unit: '/100',
        status: nextDayEta >= 76
            ? 'Recoverable'
            : nextDayEta >= 60
            ? 'Partial'
            : 'Dragging',
        summary:
            'How complete the confidence rebound should look by the next full operating day if the current gaps are handled well.',
        progress: nextDayEta / 100,
        accent: const Color(0xFF38BDF8),
      ),
      ConfidenceRecoveryMetric(
        label: 'Fallback drag',
        value: '${100 - fallback.commandScore}',
        unit: '/100',
        status: fallback.commandScore >= 76
            ? 'Low drag'
            : fallback.commandScore >= 60
            ? 'Some drag'
            : 'Heavy drag',
        summary:
            'The heavier the fallback mode, the slower strong confidence tends to come back.',
        progress: (100 - fallback.commandScore) / 100,
        accent: const Color(0xFFF59E0B),
      ),
    ];
  }

  List<ConfidenceRecoveryWindow> _buildWindows({
    required SignalAcquisitionSnapshot acquisition,
    required DataTruthSnapshot truth,
    required FallbackModeSnapshot fallback,
    required PerformanceCenterSnapshot performance,
  }) {
    final immediate = _shortRecoveryScore(acquisition, truth, performance);
    final overnight = _overnightRecoveryScore(acquisition, fallback, truth);
    final nextDay = _nextDayRecoveryScore(acquisition, fallback, performance);

    return <ConfidenceRecoveryWindow>[
      _window(
        title: 'Immediate recovery window',
        score: immediate,
        etaLabel: immediate >= 76
            ? '15-90 min ETA'
            : immediate >= 60
            ? '1-3h ETA'
            : 'Minimal immediate rebound',
        triggerLabel: acquisition.steps.isNotEmpty
            ? acquisition.steps.first.priorityLabel
            : acquisition.commandSummary,
        recoveryLabel:
            'Fastest gains come from fresh logs and the next small input that removes ambiguity.',
        actionLabel: immediate >= 76
            ? 'Use the first acquisition step now and re-check soon'
            : 'Treat immediate recovery as partial, not complete',
      ),
      _window(
        title: 'Overnight confidence reset',
        score: overnight,
        etaLabel: overnight >= 76
            ? 'Next sleep-sync cycle'
            : overnight >= 60
            ? 'Likely overnight, but not guaranteed'
            : 'Overnight alone probably will not be enough',
        triggerLabel:
            '${truth.commandScore}/100 truth • ${fallback.commandScore}/100 fallback',
        recoveryLabel:
            'This window depends most on whether the next clean sync arrives after a stabilized day closeout.',
        actionLabel: overnight >= 76
            ? 'Protect the night and expect a meaningful confidence rebound'
            : 'Do not assume sleep alone fixes the whole stack',
      ),
      _window(
        title: 'Next-day operating rebound',
        score: nextDay,
        etaLabel: nextDay >= 76
            ? 'Strong by next day'
            : nextDay >= 60
            ? 'Partially restored by next day'
            : 'Still degraded tomorrow',
        triggerLabel:
            '${performance.bodyEnergy}/100 body energy • ${performance.loadAlignment}/100 load match',
        recoveryLabel:
            'This is the best estimate of when the full system can stop operating in degraded mode.',
        actionLabel: nextDay >= 76
            ? 'Plan for a near-normal operating day after the next recovery cycle'
            : 'Keep tomorrow protected and do not over-upgrade expectations',
      ),
    ]..sort((a, b) => b.progress.compareTo(a.progress));
  }

  ConfidenceRecoveryWindow _window({
    required String title,
    required int score,
    required String etaLabel,
    required String triggerLabel,
    required String recoveryLabel,
    required String actionLabel,
  }) {
    return ConfidenceRecoveryWindow(
      title: title,
      etaLabel: '$score/100 • $etaLabel',
      triggerLabel: triggerLabel,
      recoveryLabel: recoveryLabel,
      actionLabel: actionLabel,
      whyItMatters:
          'This matters because users should know not only what to do next, but when that effort is likely to pay back stronger decisions.',
      accent: _accentForScore(score),
      progress: score / 100,
    );
  }

  List<ConfidenceRecoveryEvidenceRow> _buildEvidence({
    required SignalAcquisitionSnapshot acquisition,
    required DataTruthSnapshot truth,
    required FallbackModeSnapshot fallback,
    required PerformanceCenterSnapshot performance,
  }) {
    return <ConfidenceRecoveryEvidenceRow>[
      ConfidenceRecoveryEvidenceRow(
        label: 'Acquisition path',
        value: '${acquisition.commandScore}/100',
        source: 'Signal Acquisition Planner',
        contextLabel: 'Defines how efficient the next evidence step should be',
        accent: const Color(0xFF14B8A6),
      ),
      ConfidenceRecoveryEvidenceRow(
        label: 'Truth layer',
        value: '${truth.commandScore}/100',
        source: 'Data Truth',
        contextLabel:
            'Sets the baseline for how quickly clean confidence can return',
        accent: const Color(0xFF38BDF8),
      ),
      ConfidenceRecoveryEvidenceRow(
        label: 'Fallback drag',
        value: '${100 - fallback.commandScore}/100',
        source: 'Fallback Mode Orchestrator',
        contextLabel:
            'More fallback drag usually means slower confidence restoration',
        accent: const Color(0xFFF59E0B),
      ),
      ConfidenceRecoveryEvidenceRow(
        label: 'Current adaptive room',
        value: '${performance.bodyEnergy}/100',
        source: 'Performance sync',
        contextLabel:
            'Higher adaptive room usually shortens the path back to confidence',
        accent: const Color(0xFF22C55E),
      ),
    ];
  }

  int _shortRecoveryScore(
    SignalAcquisitionSnapshot acquisition,
    DataTruthSnapshot truth,
    PerformanceCenterSnapshot performance,
  ) {
    return ((acquisition.commandScore * 0.42) +
            (truth.commandScore * 0.26) +
            (performance.fuelScore * 0.16) +
            (performance.bodyEnergy * 0.16))
        .round()
        .clamp(0, 100);
  }

  int _overnightRecoveryScore(
    SignalAcquisitionSnapshot acquisition,
    FallbackModeSnapshot fallback,
    DataTruthSnapshot truth,
  ) {
    return ((acquisition.commandScore * 0.34) +
            (truth.commandScore * 0.32) +
            (fallback.commandScore * 0.34))
        .round()
        .clamp(0, 100);
  }

  int _nextDayRecoveryScore(
    SignalAcquisitionSnapshot acquisition,
    FallbackModeSnapshot fallback,
    PerformanceCenterSnapshot performance,
  ) {
    return ((acquisition.commandScore * 0.32) +
            (fallback.commandScore * 0.28) +
            (performance.bodyEnergy * 0.20) +
            (performance.loadAlignment * 0.20))
        .round()
        .clamp(0, 100);
  }

  Color _accentForScore(int score) {
    if (score >= 76) {
      return const Color(0xFF22C55E);
    }
    if (score >= 60) {
      return const Color(0xFFF59E0B);
    }
    return const Color(0xFFEF4444);
  }
}
