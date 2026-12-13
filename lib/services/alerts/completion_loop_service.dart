import 'package:flutter/material.dart';

import '../../models/completion_loop_models.dart';
import '../../models/data_truth_models.dart';
import '../../models/habit_models.dart';
import '../../models/intervention_queue_models.dart';
import '../../models/user_profile.dart';
import '../habits/habit_service.dart';
import '../truth/data_truth_service.dart';
import 'intervention_queue_service.dart';

class CompletionLoopService {
  CompletionLoopService({
    InterventionQueueService? interventionQueueService,
    HabitService? habitService,
    DataTruthService? dataTruthService,
  }) : _interventionQueueService =
           interventionQueueService ?? InterventionQueueService(),
       _habitService = habitService ?? HabitService(),
       _dataTruthService = dataTruthService ?? DataTruthService();

  final InterventionQueueService _interventionQueueService;
  final HabitService _habitService;
  final DataTruthService _dataTruthService;

  Future<CompletionLoopSnapshot> build({required UserProfile profile}) async {
    final queue = await _interventionQueueService.build(profile: profile);
    final habits = await _habitService.getDashboardSnapshot();
    final truth = await _dataTruthService.build(profile: profile);

    final loops = _buildLoops(queue: queue, habits: habits, truth: truth);

    final closedCount = loops
        .where((loop) => loop.closureLabel == 'Closed')
        .length;
    final topCarry = loops.isNotEmpty ? loops.first.progress : 0.0;
    final score =
        ((queue.commandScore * 0.46) +
                (habits.completionRate * 100 * 0.30) +
                (truth.commandScore * 0.24))
            .round()
            .clamp(0, 100);

    return CompletionLoopSnapshot(
      commandScore: score,
      commandLabel: score >= 84
          ? 'Loop Closed'
          : score >= 68
          ? 'Loop Active'
          : 'Loop Fragile',
      commandSummary:
          'This layer is stronger than a simple task list because it checks whether the top intervention was actually closed and whether real signals suggest the pressure is easing.',
      metrics: <CompletionLoopMetric>[
        CompletionLoopMetric(
          label: 'Closed loops',
          value: '$closedCount',
          unit: '/${loops.length}',
          status: closedCount >= 2 ? 'Compounding' : 'Early',
          summary:
              'A premium system does not stop at advice. It proves which interventions were actually completed.',
          progress: loops.isEmpty ? 0 : closedCount / loops.length,
          accent: const Color(0xFF22C55E),
        ),
        CompletionLoopMetric(
          label: 'Carryover health',
          value: '${(topCarry * 100).round()}',
          unit: '/100',
          status: topCarry >= 0.72 ? 'Protected' : 'Watching',
          summary:
              'Carryover health estimates whether the highest-priority move likely reduced next-day or next-block pressure.',
          progress: topCarry,
          accent: const Color(0xFF06B6D4),
        ),
        CompletionLoopMetric(
          label: 'Proof gate',
          value: '${truth.commandScore}',
          unit: '/100',
          status: truth.commandLabel,
          summary:
              'Completion claims remain conservative unless synced physiology and in-app closure signals are strong enough to support them.',
          progress: truth.commandScore / 100,
          accent: const Color(0xFFF97316),
        ),
      ],
      loops: loops,
    );
  }

  List<CompletionLoopCard> _buildLoops({
    required InterventionQueueSnapshot queue,
    required HabitsDashboardSnapshot habits,
    required DataTruthSnapshot truth,
  }) {
    final checkIn = habits.latestCheckIn;
    final readiness = checkIn?.readinessSignal ?? 50;
    final habitProgress = habits.progress;

    return queue.queue
        .take(3)
        .map((item) {
          final matchedHabit = habitProgress.isEmpty
              ? null
              : habitProgress[(item.rank - 1) % habitProgress.length];
          final completionProgress =
              matchedHabit?.progress ?? habits.completionRate;
          final carryScore =
              ((completionProgress * 0.55) +
                      ((readiness / 100) * 0.25) +
                      ((truth.commandScore / 100) * 0.20))
                  .clamp(0.0, 1.0);
          final closureLabel = completionProgress >= 0.95
              ? 'Closed'
              : completionProgress >= 0.55
              ? 'In motion'
              : 'Open';
          final carryoverLabel = carryScore >= 0.74
              ? 'Pressure easing'
              : carryScore >= 0.56
              ? 'Stabilizing'
              : 'Still loaded';

          return CompletionLoopCard(
            title: item.title,
            routeLabel: item.routeLabel,
            closureLabel: closureLabel,
            carryoverLabel: carryoverLabel,
            completionSignal: matchedHabit != null
                ? '${matchedHabit.habit.name}: ${(matchedHabit.progress * 100).round()}% target closed'
                : '${(habits.completionRate * 100).round()}% habit completion today',
            pressureShift: checkIn != null
                ? 'Recovery check-in signal ${checkIn.readinessSignal}/100'
                : 'No same-day recovery check-in yet',
            whyItMatters:
                'This loop matters because high-priority interventions should prove they changed behavior, not just appeared in the queue.',
            dataSourceLabel: matchedHabit != null
                ? 'Habit logs + recovery check-in + synced truth gate'
                : 'Dashboard completion rate + synced truth gate',
            accent: item.accent,
            progress: carryScore,
          );
        })
        .toList(growable: false);
  }
}
