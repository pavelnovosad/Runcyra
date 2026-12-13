import 'package:flutter/material.dart';

import '../../models/completion_loop_models.dart';
import '../../models/data_truth_models.dart';
import '../../models/intervention_queue_models.dart';
import '../../models/pressure_relief_proof_models.dart';
import '../../models/user_profile.dart';
import '../../models/wellness_snapshot.dart';
import '../truth/data_truth_service.dart';
import '../wellness/wellness_service.dart';
import 'completion_loop_service.dart';
import 'intervention_queue_service.dart';

class PressureReliefProofService {
  PressureReliefProofService({
    CompletionLoopService? completionLoopService,
    InterventionQueueService? interventionQueueService,
    DataTruthService? dataTruthService,
    WellnessService? wellnessService,
  }) : _completionLoopService =
           completionLoopService ?? CompletionLoopService(),
       _interventionQueueService =
           interventionQueueService ?? InterventionQueueService(),
       _dataTruthService = dataTruthService ?? DataTruthService(),
       _wellnessService = wellnessService ?? WellnessService.instance;

  final CompletionLoopService _completionLoopService;
  final InterventionQueueService _interventionQueueService;
  final DataTruthService _dataTruthService;
  final WellnessService _wellnessService;

  Future<PressureReliefProofSnapshot> build({
    required UserProfile profile,
  }) async {
    final completionLoop = await _completionLoopService.build(profile: profile);
    final interventionQueue = await _interventionQueueService.build(
      profile: profile,
    );
    final truth = await _dataTruthService.build(profile: profile);
    final wellness = await _wellnessService.getSnapshot();

    final latest = _latestMeaningfulDay(wellness.dailySummaries);
    final previous = latest == null
        ? null
        : _previousMeaningfulDay(wellness.dailySummaries, latest.date);
    final proofs = _buildProofs(
      latest: latest,
      previous: previous,
      completionLoop: completionLoop,
      interventionQueue: interventionQueue,
      truth: truth,
    );

    final reliefStrength = proofs.isEmpty
        ? 0.0
        : proofs.map((item) => item.progress).reduce((a, b) => a + b) /
              proofs.length;
    final evidenceDensity = proofs.length / 4;
    final score =
        ((completionLoop.commandScore * 0.30) +
                (interventionQueue.commandScore * 0.24) +
                (truth.commandScore * 0.24) +
                (reliefStrength * 100 * 0.12) +
                (evidenceDensity.clamp(0.0, 1.0) * 100 * 0.10))
            .round()
            .clamp(0, 100);

    return PressureReliefProofSnapshot(
      commandScore: score,
      commandLabel: score >= 84
          ? 'Relief Proven'
          : score >= 68
          ? 'Relief Building'
          : 'Relief Thin',
      commandSummary:
          'This layer is stronger than a normal recap because it shows whether the system as a whole is unloading, not just whether one metric twitched in the right direction.',
      metrics: <PressureReliefProofMetric>[
        PressureReliefProofMetric(
          label: 'Relief strength',
          value: '${(reliefStrength * 100).round()}',
          unit: '/100',
          status: reliefStrength >= 0.72
              ? 'System easing'
              : reliefStrength >= 0.56
              ? 'Early easing'
              : 'Still loaded',
          summary:
              'Relief strength asks whether recovery, behavior closure, and operating pressure are moving together in the right direction.',
          progress: reliefStrength,
          accent: const Color(0xFF22C55E),
        ),
        PressureReliefProofMetric(
          label: 'Evidence density',
          value: '${(evidenceDensity.clamp(0.0, 1.0) * 100).round()}',
          unit: '/100',
          status: proofs.length >= 3
              ? 'Layered'
              : proofs.length >= 2
              ? 'Usable'
              : 'Thin',
          summary:
              'A premium proof layer should stack evidence from synced physiology, queue pressure, and closure rather than overclaim from one source.',
          progress: evidenceDensity.clamp(0.0, 1.0),
          accent: const Color(0xFF06B6D4),
        ),
        PressureReliefProofMetric(
          label: 'Truth gate',
          value: '${truth.commandScore}',
          unit: '/100',
          status: truth.commandLabel,
          summary:
              'System relief stays conservative unless the synced signal depth is strong enough to justify a real before-and-after claim.',
          progress: truth.commandScore / 100,
          accent: const Color(0xFFF97316),
        ),
      ],
      proofs: proofs,
    );
  }

  List<PressureReliefProofCard> _buildProofs({
    required WellnessDailySummary? latest,
    required WellnessDailySummary? previous,
    required CompletionLoopSnapshot completionLoop,
    required InterventionQueueSnapshot interventionQueue,
    required DataTruthSnapshot truth,
  }) {
    if (latest == null || previous == null) {
      return const <PressureReliefProofCard>[];
    }

    final beforePhysiologyPressure = _physiologyPressureScore(previous);
    final afterPhysiologyPressure = _physiologyPressureScore(latest);
    final physiologyRelief =
        (beforePhysiologyPressure - afterPhysiologyPressure).clamp(-100, 100);

    final firstLoop = completionLoop.loops.isNotEmpty
        ? completionLoop.loops.first
        : null;
    final topQueue = interventionQueue.queue.isNotEmpty
        ? interventionQueue.queue.first
        : null;

    final proofs = <PressureReliefProofCard>[
      PressureReliefProofCard(
        title: 'Physiology pressure relief',
        beforeLabel: '$beforePhysiologyPressure/100 load',
        afterLabel: '$afterPhysiologyPressure/100 load',
        deltaLabel: _signedInt(physiologyRelief, invertMeaning: true),
        status: physiologyRelief > 0 ? 'Relief proven' : 'Relief not proven',
        evidenceLabel:
            'Sleep + HRV + resting HR paired from synced health data',
        whyItMatters:
            'A real intervention should reduce physiological pressure, not just create the feeling that something productive happened.',
        accent: physiologyRelief > 0
            ? const Color(0xFF22C55E)
            : const Color(0xFFF97316),
        progress: ((100 - afterPhysiologyPressure) / 100).clamp(0.0, 1.0),
      ),
      PressureReliefProofCard(
        title: 'Queue pressure relief',
        beforeLabel: '${topQueue?.priorityScore ?? 0}/100 top pressure',
        afterLabel:
            '${((topQueue?.priorityScore ?? 0) * (1 - (firstLoop?.progress ?? 0))).round()}/100 residual',
        deltaLabel: _signedInt(
          (topQueue?.priorityScore ?? 0) -
              (((topQueue?.priorityScore ?? 0) *
                      (1 - (firstLoop?.progress ?? 0)))
                  .round()),
          invertMeaning: true,
        ),
        status: (firstLoop?.progress ?? 0) >= 0.65
            ? 'Pressure reduced'
            : 'Pressure still live',
        evidenceLabel:
            'Intervention queue priority + completion loop carryover',
        whyItMatters:
            'Pressure relief should be visible not only in biology, but also in the size of the next intervention still demanding attention.',
        accent: (firstLoop?.progress ?? 0) >= 0.65
            ? const Color(0xFF22C55E)
            : const Color(0xFFF97316),
        progress: firstLoop?.progress ?? 0,
      ),
    ];

    if (truth.commandScore >= 60) {
      proofs.add(
        PressureReliefProofCard(
          title: 'Readiness relief line',
          beforeLabel: '${previous.readinessScore}/100 readiness',
          afterLabel: '${latest.readinessScore}/100 readiness',
          deltaLabel: _signedInt(
            latest.readinessScore - previous.readinessScore,
          ),
          status: latest.readinessScore >= previous.readinessScore
              ? 'Supportive'
              : 'Mixed',
          evidenceLabel: 'Synced readiness pair under active truth gate',
          whyItMatters:
              'A higher readiness line strengthens the case that the system is not just less busy, but also more capable of absorbing the next block.',
          accent: latest.readinessScore >= previous.readinessScore
              ? const Color(0xFF22C55E)
              : const Color(0xFFF59E0B),
          progress:
              ((latest.readinessScore / 100) * 0.7 +
                      (truth.commandScore / 100) * 0.3)
                  .clamp(0.0, 1.0),
        ),
      );
    }

    if (firstLoop != null) {
      proofs.add(
        PressureReliefProofCard(
          title: 'Closure-to-relief carry',
          beforeLabel: 'Closure ${firstLoop.closureLabel}',
          afterLabel: firstLoop.carryoverLabel,
          deltaLabel: '${(firstLoop.progress * 100).round()}/100 carry',
          status: firstLoop.progress >= 0.72
              ? 'Carry confirmed'
              : 'Carry forming',
          evidenceLabel: firstLoop.dataSourceLabel,
          whyItMatters:
              'The best interventions do not end at completion. They carry forward as reduced fragility into the next decision window.',
          accent: firstLoop.progress >= 0.72
              ? const Color(0xFF22C55E)
              : const Color(0xFF06B6D4),
          progress: firstLoop.progress,
        ),
      );
    }

    return proofs;
  }

  int _physiologyPressureScore(WellnessDailySummary day) {
    var pressure = 45.0;

    if (day.sleepMinutes > 0) {
      final sleepPenalty =
          ((420 - day.sleepMinutes).clamp(0.0, 180.0) / 180) * 25;
      pressure += sleepPenalty;
    } else {
      pressure += 12;
    }

    if (day.hrv != null) {
      pressure += ((50 - day.hrv!).clamp(0.0, 30.0) / 30) * 22;
    } else {
      pressure += 8;
    }

    if (day.restingHr != null) {
      pressure += ((day.restingHr! - 55).clamp(0.0, 20.0) / 20) * 18;
    } else {
      pressure += 6;
    }

    pressure += ((100 - day.readinessScore).clamp(0, 100) / 100) * 15;
    return pressure.round().clamp(0, 100);
  }

  WellnessDailySummary? _latestMeaningfulDay(List<WellnessDailySummary> days) {
    for (final day in days.reversed) {
      if (_isMeaningful(day)) {
        return day;
      }
    }
    return null;
  }

  WellnessDailySummary? _previousMeaningfulDay(
    List<WellnessDailySummary> days,
    DateTime beforeDate,
  ) {
    for (final day in days.reversed) {
      if (day.date.isBefore(beforeDate) && _isMeaningful(day)) {
        return day;
      }
    }
    return null;
  }

  bool _isMeaningful(WellnessDailySummary day) {
    return day.sleepMinutes > 0 ||
        day.hrv != null ||
        day.restingHr != null ||
        day.readinessScore > 0;
  }

  String _signedInt(int value, {bool invertMeaning = false}) {
    final display = invertMeaning ? -value : value;
    final sign = display >= 0 ? '+' : '-';
    return '$sign${display.abs()} pts';
  }
}
