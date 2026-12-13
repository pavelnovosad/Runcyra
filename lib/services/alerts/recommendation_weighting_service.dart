import 'package:flutter/material.dart';

import '../../models/intervention_memory_models.dart';
import '../../models/intervention_queue_models.dart';
import '../../models/recommendation_weighting_models.dart';
import '../../models/user_profile.dart';
import 'intervention_memory_service.dart';
import 'intervention_queue_service.dart';

class RecommendationWeightingService {
  RecommendationWeightingService({
    InterventionQueueService? interventionQueueService,
    InterventionMemoryService? interventionMemoryService,
  }) : _interventionQueueService =
           interventionQueueService ?? InterventionQueueService(),
       _interventionMemoryService =
           interventionMemoryService ?? InterventionMemoryService();

  final InterventionQueueService _interventionQueueService;
  final InterventionMemoryService _interventionMemoryService;

  Future<RecommendationWeightingSnapshot> build({
    required UserProfile profile,
  }) async {
    final queue = await _interventionQueueService.build(profile: profile);
    final memory = await _interventionMemoryService.build(profile: profile);

    final weighted = _buildWeightedQueue(queue: queue, memory: memory);
    final directMatches = weighted
        .where((item) => item.matchReason.startsWith('Direct'))
        .length;
    final routeMatches = weighted
        .where((item) => item.matchReason.startsWith('Route'))
        .length;
    final strongest = weighted.isNotEmpty ? weighted.first.progress : 0.0;

    final score =
        ((queue.commandScore * 0.42) +
                (memory.commandScore * 0.34) +
                (strongest * 100 * 0.24))
            .round()
            .clamp(0, 100);

    return RecommendationWeightingSnapshot(
      commandScore: score,
      commandLabel: score >= 84
          ? 'Weighting Locked'
          : score >= 68
          ? 'Weighting Active'
          : 'Weighting Early',
      commandSummary:
          'This layer is stronger than ordinary prioritization because it lets proven intervention history actively tilt future recommendation order.',
      metrics: <RecommendationWeightingMetric>[
        RecommendationWeightingMetric(
          label: 'Direct memory hits',
          value: '$directMatches',
          unit: '/${weighted.length}',
          status: directMatches >= 1 ? 'Grounded' : 'Learning',
          summary:
              'Direct hits happen when the system has already seen the same intervention reduce pressure before.',
          progress: weighted.isEmpty ? 0.0 : directMatches / weighted.length,
          accent: const Color(0xFF22C55E),
        ),
        RecommendationWeightingMetric(
          label: 'Route memory',
          value: '$routeMatches',
          unit: '/${weighted.length}',
          status: routeMatches >= 1 ? 'Reusable' : 'Thin',
          summary:
              'Even when the exact intervention is new, the system can still learn from route types that have repeatedly worked.',
          progress: weighted.isEmpty ? 0.0 : routeMatches / weighted.length,
          accent: const Color(0xFF06B6D4),
        ),
        RecommendationWeightingMetric(
          label: 'Top weighted edge',
          value: '${(strongest * 100).round()}',
          unit: '/100',
          status: strongest >= 0.72
              ? 'High trust'
              : strongest >= 0.56
              ? 'Usable'
              : 'Cautious',
          summary:
              'This shows how strongly the best next move is being reinforced by proof-backed memory rather than by today alone.',
          progress: strongest,
          accent: const Color(0xFFF97316),
        ),
      ],
      weightedQueue: weighted,
    );
  }

  List<RecommendationWeightingCard> _buildWeightedQueue({
    required InterventionQueueSnapshot queue,
    required InterventionMemorySnapshot memory,
  }) {
    final weighted =
        queue.queue
            .map((item) {
              final direct = memory.memories
                  .cast<InterventionMemoryCard?>()
                  .firstWhere(
                    (card) => card?.title == item.title,
                    orElse: () => null,
                  );
              final route = memory.memories
                  .cast<InterventionMemoryCard?>()
                  .firstWhere(
                    (card) => card?.dominantRouteLabel == item.routeLabel,
                    orElse: () => null,
                  );

              final directBoost = direct == null
                  ? 0
                  : ((direct.progress * 22) + (direct.sampleCount.clamp(0, 6)))
                        .round();
              final routeBoost = route == null
                  ? 0
                  : (route.progress * 12).round();
              final chosenBoost = direct != null ? directBoost : routeBoost;
              final weightedScore = (item.priorityScore + chosenBoost).clamp(
                0,
                100,
              );
              final reason = direct != null
                  ? 'Direct memory match from proof-backed history'
                  : route != null
                  ? 'Route memory match from repeated relief wins'
                  : 'No reliable history yet, so the base queue stays in control';

              return RecommendationWeightingCard(
                rank: item.rank,
                title: item.title,
                routeLabel: item.routeLabel,
                baseScore: item.priorityScore,
                weightedScore: weightedScore,
                memoryBoostLabel: '+$chosenBoost memory weight',
                matchReason: reason,
                whyItMatters:
                    'This matters because the product should favor interventions that have already earned trust through real relief, not just through abstract logic.',
                accent: item.accent,
                progress: weightedScore / 100,
              );
            })
            .toList(growable: false)
          ..sort((a, b) => b.weightedScore.compareTo(a.weightedScore));

    return weighted
        .asMap()
        .entries
        .map((entry) {
          final item = entry.value;
          return RecommendationWeightingCard(
            rank: entry.key + 1,
            title: item.title,
            routeLabel: item.routeLabel,
            baseScore: item.baseScore,
            weightedScore: item.weightedScore,
            memoryBoostLabel: item.memoryBoostLabel,
            matchReason: item.matchReason,
            whyItMatters: item.whyItMatters,
            accent: item.accent,
            progress: item.progress,
          );
        })
        .toList(growable: false);
  }
}
