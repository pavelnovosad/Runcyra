import 'package:flutter/material.dart';

import '../../models/data_truth_models.dart';
import '../../models/recovery_delta_proof_models.dart';
import '../../models/user_profile.dart';
import '../../models/wellness_snapshot.dart';
import '../truth/data_truth_service.dart';
import '../wellness/wellness_service.dart';
import 'completion_loop_service.dart';

class RecoveryDeltaProofService {
  RecoveryDeltaProofService({
    CompletionLoopService? completionLoopService,
    DataTruthService? dataTruthService,
    WellnessService? wellnessService,
  }) : _completionLoopService =
           completionLoopService ?? CompletionLoopService(),
       _dataTruthService = dataTruthService ?? DataTruthService(),
       _wellnessService = wellnessService ?? WellnessService.instance;

  final CompletionLoopService _completionLoopService;
  final DataTruthService _dataTruthService;
  final WellnessService _wellnessService;

  Future<RecoveryDeltaProofSnapshot> build({
    required UserProfile profile,
  }) async {
    final loop = await _completionLoopService.build(profile: profile);
    final truth = await _dataTruthService.build(profile: profile);
    final wellness = await _wellnessService.getSnapshot();

    final latest = _latestMeaningfulDay(wellness.dailySummaries);
    final previous = latest == null
        ? null
        : _previousMeaningfulDay(wellness.dailySummaries, latest.date);
    final proofs = _buildProofs(
      latest: latest,
      previous: previous,
      truth: truth,
    );

    final proofCoverage = proofs.length / 4;
    final proofStrength = proofs.isEmpty
        ? 0.0
        : proofs.map((item) => item.progress).reduce((a, b) => a + b) /
              proofs.length;
    final score =
        ((loop.commandScore * 0.38) +
                (truth.commandScore * 0.28) +
                (proofCoverage.clamp(0.0, 1.0) * 100 * 0.18) +
                (proofStrength * 100 * 0.16))
            .round()
            .clamp(0, 100);

    return RecoveryDeltaProofSnapshot(
      commandScore: score,
      commandLabel: score >= 84
          ? 'Delta Proven'
          : score >= 68
          ? 'Delta Usable'
          : 'Delta Thin',
      commandSummary:
          'This layer is stronger than a generic progress recap because it only shows change where valid synced before/after evidence exists.',
      metrics: <RecoveryDeltaProofMetric>[
        RecoveryDeltaProofMetric(
          label: 'Evidence density',
          value: '${(proofCoverage.clamp(0.0, 1.0) * 100).round()}',
          unit: '/100',
          status: proofs.length >= 3
              ? 'Dense'
              : proofs.length >= 2
              ? 'Usable'
              : 'Thin',
          summary:
              'Delta proof should only expand when enough before/after pairs exist across recovery signals.',
          progress: proofCoverage.clamp(0.0, 1.0),
          accent: const Color(0xFF06B6D4),
        ),
        RecoveryDeltaProofMetric(
          label: 'Proof strength',
          value: '${(proofStrength * 100).round()}',
          unit: '/100',
          status: proofStrength >= 0.72
              ? 'Strong'
              : proofStrength >= 0.56
              ? 'Building'
              : 'Fragile',
          summary:
              'This reflects whether the available deltas are actually moving in a recovery-positive direction.',
          progress: proofStrength,
          accent: const Color(0xFF22C55E),
        ),
        RecoveryDeltaProofMetric(
          label: 'Truth gate',
          value: '${truth.commandScore}',
          unit: '/100',
          status: truth.commandLabel,
          summary:
              'If synced signal depth is thin, delta claims stay conservative even when one metric looks better.',
          progress: truth.commandScore / 100,
          accent: const Color(0xFFF97316),
        ),
      ],
      proofs: proofs,
    );
  }

  List<RecoveryDeltaProofCard> _buildProofs({
    required WellnessDailySummary? latest,
    required WellnessDailySummary? previous,
    required DataTruthSnapshot truth,
  }) {
    if (latest == null || previous == null) {
      return const <RecoveryDeltaProofCard>[];
    }

    final cards = <RecoveryDeltaProofCard>[
      RecoveryDeltaProofCard(
        title: 'Sleep duration delta',
        beforeValue: _formatMinutes(previous.sleepMinutes),
        afterValue: _formatMinutes(latest.sleepMinutes),
        deltaLabel: _signedMinutes(latest.sleepMinutes - previous.sleepMinutes),
        status: latest.sleepMinutes >= previous.sleepMinutes
            ? 'Recovery-positive'
            : 'Recovery-cost',
        evidenceLabel: 'Platform health sync • valid night-to-night pair',
        whyItMatters:
            'Sleep delta matters because it is one of the clearest real inputs for whether the body had more room to absorb today.',
        accent: latest.sleepMinutes >= previous.sleepMinutes
            ? const Color(0xFF22C55E)
            : const Color(0xFFF97316),
        progress:
            ((latest.sleepMinutes / 540).clamp(0.0, 1.0) * 0.6 +
                    (truth.commandScore / 100) * 0.4)
                .clamp(0.0, 1.0),
      ),
    ];

    if (latest.hrv != null && previous.hrv != null) {
      cards.add(
        RecoveryDeltaProofCard(
          title: 'HRV delta',
          beforeValue: '${previous.hrv!.toStringAsFixed(0)} ms',
          afterValue: '${latest.hrv!.toStringAsFixed(0)} ms',
          deltaLabel: _signedNumber(latest.hrv! - previous.hrv!, 'ms'),
          status: latest.hrv! >= previous.hrv!
              ? 'Recovery-positive'
              : 'Recovery-cost',
          evidenceLabel: 'Platform health sync • paired HRV samples',
          whyItMatters:
              'HRV delta matters because it shows whether recovery capacity likely improved or tightened compared with the prior valid day.',
          accent: latest.hrv! >= previous.hrv!
              ? const Color(0xFF22C55E)
              : const Color(0xFFF97316),
          progress:
              (((latest.hrv! / 80).clamp(0.0, 1.0)) * 0.6 +
                      (truth.commandScore / 100) * 0.4)
                  .clamp(0.0, 1.0),
        ),
      );
    }

    if (latest.restingHr != null && previous.restingHr != null) {
      cards.add(
        RecoveryDeltaProofCard(
          title: 'Resting HR delta',
          beforeValue: '${previous.restingHr!.toStringAsFixed(0)} bpm',
          afterValue: '${latest.restingHr!.toStringAsFixed(0)} bpm',
          deltaLabel: _signedNumber(
            previous.restingHr! - latest.restingHr!,
            'bpm',
          ),
          status: latest.restingHr! <= previous.restingHr!
              ? 'Recovery-positive'
              : 'Recovery-cost',
          evidenceLabel: 'Platform health sync • paired resting HR samples',
          whyItMatters:
              'Resting heart-rate delta matters because a lower paired reading often supports the case that load is easing rather than compounding.',
          accent: latest.restingHr! <= previous.restingHr!
              ? const Color(0xFF22C55E)
              : const Color(0xFFF97316),
          progress:
              (((1 - ((latest.restingHr! - 45) / 25).clamp(0.0, 1.0))) * 0.6 +
                      (truth.commandScore / 100) * 0.4)
                  .clamp(0.0, 1.0),
        ),
      );
    }

    cards.add(
      RecoveryDeltaProofCard(
        title: 'Readiness score delta',
        beforeValue: '${previous.readinessScore}/100',
        afterValue: '${latest.readinessScore}/100',
        deltaLabel: _signedNumber(
          (latest.readinessScore - previous.readinessScore).toDouble(),
          'pts',
        ),
        status: latest.readinessScore >= previous.readinessScore
            ? 'Recovery-positive'
            : 'Recovery-cost',
        evidenceLabel: 'Synced wellness aggregation • valid daily pair',
        whyItMatters:
            'Readiness delta matters because it compresses multiple synced recovery signals into one comparable day-to-day proof line.',
        accent: latest.readinessScore >= previous.readinessScore
            ? const Color(0xFF22C55E)
            : const Color(0xFFF97316),
        progress:
            ((latest.readinessScore / 100) * 0.7 +
                    (truth.commandScore / 100) * 0.3)
                .clamp(0.0, 1.0),
      ),
    );

    return cards;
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

  String _formatMinutes(double minutes) {
    final total = minutes.round();
    final hours = total ~/ 60;
    final mins = total % 60;
    return '${hours}h ${mins.toString().padLeft(2, '0')}m';
  }

  String _signedMinutes(double deltaMinutes) {
    final rounded = deltaMinutes.round();
    final sign = rounded >= 0 ? '+' : '-';
    final absolute = rounded.abs();
    final hours = absolute ~/ 60;
    final mins = absolute % 60;
    return '$sign${hours}h ${mins.toString().padLeft(2, '0')}m';
  }

  String _signedNumber(double delta, String unit) {
    final sign = delta >= 0 ? '+' : '-';
    return '$sign${delta.abs().toStringAsFixed(0)} $unit';
  }
}
