import 'package:flutter/material.dart';

import '../../models/confidence_envelope_models.dart';
import '../../models/counterfactual_coach_models.dart';
import '../../models/data_truth_models.dart';
import '../../models/user_profile.dart';
import '../truth/data_truth_service.dart';
import 'counterfactual_coach_service.dart';

class ConfidenceEnvelopeService {
  ConfidenceEnvelopeService({
    CounterfactualCoachService? counterfactualCoachService,
    DataTruthService? dataTruthService,
  }) : _counterfactualCoachService =
           counterfactualCoachService ?? CounterfactualCoachService(),
       _dataTruthService = dataTruthService ?? DataTruthService();

  final CounterfactualCoachService _counterfactualCoachService;
  final DataTruthService _dataTruthService;

  Future<ConfidenceEnvelopeSnapshot> build({
    required UserProfile profile,
  }) async {
    final coach = await _counterfactualCoachService.build(profile: profile);
    final truth = await _dataTruthService.build(profile: profile);

    final envelopes = _buildEnvelopes(coach: coach, truth: truth);
    final narrowCount = envelopes
        .where((item) => item.envelopeLabel.startsWith('Narrow'))
        .length;
    final strongest = envelopes.isEmpty
        ? 0.0
        : envelopes
              .map((item) => item.progress)
              .reduce((a, b) => a > b ? a : b);

    final score =
        ((coach.commandScore * 0.48) +
                (truth.commandScore * 0.32) +
                (strongest * 100 * 0.20))
            .round()
            .clamp(0, 100);

    return ConfidenceEnvelopeSnapshot(
      commandScore: score,
      commandLabel: score >= 84
          ? 'Envelope Tight'
          : score >= 68
          ? 'Envelope Usable'
          : 'Envelope Wide',
      commandSummary:
          'This layer is stronger than a plain confidence badge because it shows how tight or wide the safe decision boundary really is around the top recommendation.',
      metrics: <ConfidenceEnvelopeMetric>[
        ConfidenceEnvelopeMetric(
          label: 'Narrow envelopes',
          value: '$narrowCount',
          unit: '/${envelopes.length}',
          status: narrowCount >= 1 ? 'Strong picks' : 'Cautious field',
          summary:
              'Narrow envelopes mean the winning move is clearly ahead of the alternatives rather than barely leading.',
          progress: envelopes.isEmpty ? 0.0 : narrowCount / envelopes.length,
          accent: const Color(0xFF22C55E),
        ),
        ConfidenceEnvelopeMetric(
          label: 'Truth support',
          value: '${truth.commandScore}',
          unit: '/100',
          status: truth.commandLabel,
          summary:
              'Envelope confidence is only as useful as the synced signal depth underneath it.',
          progress: truth.commandScore / 100,
          accent: const Color(0xFF06B6D4),
        ),
        ConfidenceEnvelopeMetric(
          label: 'Coach stability',
          value: '${coach.commandScore}',
          unit: '/100',
          status: coach.commandLabel,
          summary:
              'A stable coach gives envelopes that help the user act with the right level of conviction instead of false certainty.',
          progress: coach.commandScore / 100,
          accent: const Color(0xFFF97316),
        ),
      ],
      envelopes: envelopes,
    );
  }

  List<ConfidenceEnvelopeCard> _buildEnvelopes({
    required CounterfactualCoachSnapshot coach,
    required DataTruthSnapshot truth,
  }) {
    return coach.comparisons
        .map((comparison) {
          final primary = _extractPrimaryScore(comparison.primaryLabel);
          final alternative = _extractAlternativeScore(
            comparison.alternativeLabel,
          );
          final edge = (primary - alternative).clamp(0, 100);
          final confidence =
              (((edge / 100) * 0.6) + (truth.commandScore / 100) * 0.4).clamp(
                0.0,
                1.0,
              );

          final envelopeLabel = edge >= 18
              ? 'Narrow safe envelope'
              : edge >= 10
              ? 'Usable envelope'
              : 'Wide caution envelope';
          final boundaryLabel = edge >= 18
              ? 'Low risk of alternative regret'
              : edge >= 10
              ? 'Some alternative risk remains'
              : 'Alternative is still close enough to matter';
          final actionLabel = edge >= 18
              ? 'Act with conviction'
              : edge >= 10
              ? 'Act, but stay observant'
              : 'Act gently and re-check';

          return ConfidenceEnvelopeCard(
            title: comparison.title,
            envelopeLabel: envelopeLabel,
            primaryConfidenceLabel: '$primary/100 primary confidence',
            alternativeConfidenceLabel:
                '$alternative/100 alternative confidence',
            boundaryLabel: boundaryLabel,
            actionLabel: actionLabel,
            whyItMatters:
                'This matters because users should know when the recommendation is a clear winner and when it is only a careful preference over a close alternative.',
            accent: confidence >= 0.72
                ? const Color(0xFF22C55E)
                : confidence >= 0.56
                ? const Color(0xFF06B6D4)
                : const Color(0xFFF97316),
            progress: confidence,
          );
        })
        .toList(growable: false);
  }

  int _extractPrimaryScore(String label) {
    final match = RegExp(r'(\d{1,3})/100').firstMatch(label);
    return int.tryParse(match?.group(1) ?? '') ?? 0;
  }

  int _extractAlternativeScore(String label) {
    final match = RegExp(r'(\d{1,3})/100').firstMatch(label);
    return int.tryParse(match?.group(1) ?? '') ?? 0;
  }
}
