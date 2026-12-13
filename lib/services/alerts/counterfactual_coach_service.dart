import 'package:flutter/material.dart';

import '../../models/counterfactual_coach_models.dart';
import '../../models/recommendation_weighting_models.dart';
import '../../models/user_profile.dart';
import 'recommendation_weighting_service.dart';

class CounterfactualCoachService {
  CounterfactualCoachService({
    RecommendationWeightingService? recommendationWeightingService,
  }) : _recommendationWeightingService =
           recommendationWeightingService ?? RecommendationWeightingService();

  final RecommendationWeightingService _recommendationWeightingService;

  Future<CounterfactualCoachSnapshot> build({
    required UserProfile profile,
  }) async {
    final weighting = await _recommendationWeightingService.build(
      profile: profile,
    );

    final comparisons = _buildComparisons(weighting: weighting);
    final strongestEdge = comparisons.isEmpty
        ? 0.0
        : comparisons
              .map((item) => item.progress)
              .reduce((a, b) => a > b ? a : b);
    final comparisonCount = comparisons.length;
    final score =
        ((weighting.commandScore * 0.54) +
                (strongestEdge * 100 * 0.28) +
                ((comparisonCount.clamp(0, 3) / 3) * 100 * 0.18))
            .round()
            .clamp(0, 100);

    return CounterfactualCoachSnapshot(
      commandScore: score,
      commandLabel: score >= 84
          ? 'Counterfactual Ready'
          : score >= 68
          ? 'Counterfactual Useful'
          : 'Counterfactual Early',
      commandSummary:
          'This layer is stronger than a normal recommendation card because it explains why the top intervention beat the next-best alternative using proof-backed weighting instead of vague confidence.',
      metrics: <CounterfactualCoachMetric>[
        CounterfactualCoachMetric(
          label: 'Decision edge',
          value: '${(strongestEdge * 100).round()}',
          unit: '/100',
          status: strongestEdge >= 0.72
              ? 'Clear winner'
              : strongestEdge >= 0.56
              ? 'Useful edge'
              : 'Tight race',
          summary:
              'Decision edge shows how convincingly the chosen intervention beat the best alternative after memory weighting.',
          progress: strongestEdge,
          accent: const Color(0xFF22C55E),
        ),
        CounterfactualCoachMetric(
          label: 'Compared paths',
          value: '$comparisonCount',
          unit: 'scenarios',
          status: comparisonCount >= 2 ? 'Multi-path' : 'Single path',
          summary:
              'A premium coach compares plausible paths instead of pretending there was only one valid move.',
          progress: (comparisonCount.clamp(0, 3) / 3).clamp(0.0, 1.0),
          accent: const Color(0xFF06B6D4),
        ),
        CounterfactualCoachMetric(
          label: 'Weighting trust',
          value: '${weighting.commandScore}',
          unit: '/100',
          status: weighting.commandLabel,
          summary:
              'Counterfactual comparisons should lean only as hard as the underlying recommendation weighting has earned.',
          progress: weighting.commandScore / 100,
          accent: const Color(0xFFF97316),
        ),
      ],
      comparisons: comparisons,
    );
  }

  List<CounterfactualCoachCard> _buildComparisons({
    required RecommendationWeightingSnapshot weighting,
  }) {
    final queue = weighting.weightedQueue;
    if (queue.length < 2) {
      return const <CounterfactualCoachCard>[];
    }

    final top = queue[0];
    final next = queue[1];
    final edge = (top.weightedScore - next.weightedScore).clamp(0, 100);

    final cards = <CounterfactualCoachCard>[
      CounterfactualCoachCard(
        title: 'Primary vs next-best move',
        primaryLabel:
            '${top.title} • ${top.weightedScore}/100 weighted (${top.memoryBoostLabel})',
        alternativeLabel:
            '${next.title} • ${next.weightedScore}/100 weighted (${next.memoryBoostLabel})',
        edgeLabel: '+$edge pts primary edge',
        tradeoffLabel: _tradeoffLabel(primary: top, alternative: next),
        whyPrimaryWon:
            'The primary won because its current pressure score plus proof-backed memory created a stronger combined case than the alternative.',
        whyAlternativeLost:
            'The alternative lost because its weighted upside did not clear the same threshold of repeatable trust or immediate leverage.',
        accent: const Color(0xFF22C55E),
        progress: (edge / 100).clamp(0.0, 1.0),
      ),
    ];

    if (queue.length >= 3) {
      final third = queue[2];
      final altEdge = (next.weightedScore - third.weightedScore).clamp(0, 100);
      cards.add(
        CounterfactualCoachCard(
          title: 'Second choice vs fallback',
          primaryLabel:
              '${next.title} • ${next.weightedScore}/100 weighted (${next.memoryBoostLabel})',
          alternativeLabel:
              '${third.title} • ${third.weightedScore}/100 weighted (${third.memoryBoostLabel})',
          edgeLabel: '+$altEdge pts second-path edge',
          tradeoffLabel: _tradeoffLabel(primary: next, alternative: third),
          whyPrimaryWon:
              'The second choice remains viable because its memory-adjusted upside still beats the lower-trust fallback.',
          whyAlternativeLost:
              'The fallback stays lower because its current case is either less urgent or less proven for this user.',
          accent: const Color(0xFF06B6D4),
          progress: (altEdge / 100).clamp(0.0, 1.0),
        ),
      );
    }

    return cards;
  }

  String _tradeoffLabel({
    required RecommendationWeightingCard primary,
    required RecommendationWeightingCard alternative,
  }) {
    if (primary.weightedScore - alternative.weightedScore >= 15) {
      return 'Choosing the alternative would likely cost too much immediate leverage.';
    }
    if (primary.routeLabel != alternative.routeLabel) {
      return 'The alternative is plausible, but it solves the pressure through a less trusted route type.';
    }
    return 'The alternative stays close, but the primary is still the cleaner call for this user today.';
  }
}
