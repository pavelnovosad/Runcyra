import 'package:flutter/material.dart';

import '../../models/adaptive_alert_routing_models.dart';
import '../../models/data_truth_models.dart';
import '../../models/intervention_queue_models.dart';
import '../../models/user_profile.dart';
import '../truth/data_truth_service.dart';
import 'adaptive_alert_routing_service.dart';

class InterventionQueueService {
  InterventionQueueService({
    AdaptiveAlertRoutingService? adaptiveAlertRoutingService,
    DataTruthService? dataTruthService,
  }) : _adaptiveAlertRoutingService =
           adaptiveAlertRoutingService ?? AdaptiveAlertRoutingService(),
       _dataTruthService = dataTruthService ?? DataTruthService();

  final AdaptiveAlertRoutingService _adaptiveAlertRoutingService;
  final DataTruthService _dataTruthService;

  Future<InterventionQueueSnapshot> build({
    required UserProfile profile,
  }) async {
    final routing = await _adaptiveAlertRoutingService.build(profile: profile);
    final truth = await _dataTruthService.build(profile: profile);

    final queue = _buildQueue(routing: routing, truth: truth);
    final topScore = queue.isNotEmpty ? queue.first.priorityScore : 0;
    final actionableCount = queue
        .where((item) => item.priorityScore >= 60)
        .length;

    final score = ((routing.commandScore * 0.58) + (truth.commandScore * 0.42))
        .round()
        .clamp(0, 100);

    return InterventionQueueSnapshot(
      commandScore: score,
      commandLabel: score >= 84
          ? 'Queue Locked'
          : score >= 68
          ? 'Queue Active'
          : 'Queue Conservative',
      commandSummary:
          'This layer is stronger than ordinary reminders because it ranks interventions by leverage, urgency, and synced data trust instead of firing everything at once.',
      metrics: <InterventionQueueMetric>[
        InterventionQueueMetric(
          label: 'Top leverage',
          value: '$topScore',
          unit: '/100',
          status: topScore >= 75 ? 'Strong first move' : 'Moderate first move',
          summary:
              'The first slot should be the action most likely to bend the day or week, not simply the loudest alert.',
          progress: topScore / 100,
          accent: const Color(0xFFF97316),
        ),
        InterventionQueueMetric(
          label: 'Actionable now',
          value: '$actionableCount',
          unit: '/${queue.length}',
          status: actionableCount >= 2 ? 'Stacked' : 'Focused',
          summary:
              'A premium queue keeps the list short and usable, so the user sees what deserves motion right now.',
          progress: queue.isEmpty ? 0 : actionableCount / queue.length,
          accent: const Color(0xFF06B6D4),
        ),
        InterventionQueueMetric(
          label: 'Truth gate',
          value: '${truth.commandScore}',
          unit: '/100',
          status: truth.commandLabel,
          summary:
              'Priority should rise only when synced physiology is strong enough to support a confident intervention.',
          progress: truth.commandScore / 100,
          accent: const Color(0xFF22C55E),
        ),
      ],
      queue: queue,
    );
  }

  List<InterventionQueueCard> _buildQueue({
    required AdaptiveAlertRoutingSnapshot routing,
    required DataTruthSnapshot truth,
  }) {
    final truthScore = truth.commandScore;
    final ranked =
        routing.routes
            .map((route) {
              final routeWeight = switch (route.routeLabel) {
                'Escalate' => 92,
                'Protect' => 82,
                'Nudge' => 68,
                'Hold' => 36,
                _ => 54,
              };
              final dataModifier = (truthScore * 0.30).round();
              final routeModifier = (route.progress * 35).round();
              final score = (routeWeight + dataModifier + routeModifier).clamp(
                0,
                100,
              );
              return _RankedRoute(route: route, score: score);
            })
            .toList(growable: false)
          ..sort((a, b) => b.score.compareTo(a.score));

    return ranked
        .asMap()
        .entries
        .map((entry) {
          final route = entry.value.route;
          final score = entry.value.score;
          return InterventionQueueCard(
            rank: entry.key + 1,
            title: route.title,
            routeLabel: route.routeLabel,
            priorityScore: score,
            action: route.action,
            timeWindow: route.windowLabel,
            whyFirst: _whyFirst(route: route, score: score),
            dataGate: route.isBlocked
                ? route.holdReason
                : 'Routed only because current synced coverage cleared the intervention gate.',
            accent: route.accent,
            progress: score / 100,
          );
        })
        .toList(growable: false);
  }

  String _whyFirst({
    required AdaptiveAlertRouteCard route,
    required int score,
  }) {
    if (route.isBlocked) {
      return 'This stays low in the queue because the system is deliberately refusing false precision.';
    }
    if (route.routeLabel == 'Escalate') {
      return 'This sits first because the signal is both strong and immediate enough to justify a harder interruption.';
    }
    if (route.routeLabel == 'Protect') {
      return 'This rises early because protecting carryover is worth more than forcing a compromised plan.';
    }
    if (score >= 70) {
      return 'This is high enough to act on now, but it does not need the force of a full interruption.';
    }
    return 'This remains in the queue as a lighter next move once higher leverage items are closed.';
  }
}

class _RankedRoute {
  const _RankedRoute({required this.route, required this.score});

  final AdaptiveAlertRouteCard route;
  final int score;
}
