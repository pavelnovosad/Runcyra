import 'package:flutter/material.dart';

import '../../models/performance_center_snapshot.dart';
import '../../models/recovery_center_models.dart';

class RecoveryCenterService {
  const RecoveryCenterService();

  RecoveryCenterSnapshot build({
    required PerformanceCenterSnapshot performance,
  }) {
    final score = performance.edgeScore;
    final label = _label(score);
    final summary = _summary(score);
    final primaryMessage = _primaryMessage(performance);

    return RecoveryCenterSnapshot(
      score: score,
      label: label,
      summary: summary,
      primaryMessage: primaryMessage,
      readinessValue:
          '${performance.wellnessSnapshot.readinessScore}/100 ${performance.wellnessSnapshot.readinessTitle}',
      readinessScore: performance.wellnessSnapshot.readinessScore,
      readinessStatus: performance.wellnessSnapshot.readinessTitle,
      bodyEnergyValue: '${performance.bodyEnergy}/100',
      bodyEnergyScore: performance.bodyEnergy,
      fuelValue: '${performance.fuelScore}/100',
      fuelScore: performance.fuelScore,
      loadValue: '${performance.loadAlignment}/100',
      loadScore: performance.loadAlignment,
      functionalAgeLabel: performance.functionalAgeInsight == null
          ? 'Pending'
          : '${performance.functionalAgeInsight!.functionalAge.toStringAsFixed(1)}y • ${performance.functionalAgeInsight!.statusLabel}',
      signalCoverageLabel:
          '${performance.connectedSources} source${performance.connectedSources == 1 ? '' : 's'} connected',
      actions: _buildActions(performance),
      recoveryDebtValue:
          '${performance.wellnessSnapshot.recoveryDebt.toStringAsFixed(0)}/100',
      recoveryDebtScore: performance.wellnessSnapshot.recoveryDebt,
    );
  }

  List<RecoveryCenterAction> _buildActions(
    PerformanceCenterSnapshot performance,
  ) {
    final actions = <RecoveryCenterAction>[];
    final readiness = performance.wellnessSnapshot.readinessScore;

    if (readiness < 65 || performance.loadAlignment < 55) {
      actions.add(
        const RecoveryCenterAction(
          title: 'Reduce the day\'s training cost',
          detail:
              'Use an easier session, technique work, or lower volume so recovery stops paying for a training decision it cannot currently support.',
          route: RecoveryCenterActionRoute.training,
          accent: Color(0xFFEF4444),
          icon: Icons.speed_rounded,
        ),
      );
    } else {
      actions.add(
        const RecoveryCenterAction(
          title: 'Keep the session precise',
          detail:
              'Your system is usable, but the edge comes from tight execution rather than adding extra effort or noise.',
          route: RecoveryCenterActionRoute.training,
          accent: Color(0xFF38BDF8),
          icon: Icons.track_changes_rounded,
        ),
      );
    }

    if (performance.fuelScore < 72 || performance.hydrationProgress < 0.75) {
      actions.add(
        const RecoveryCenterAction(
          title: 'Close fuel and hydration gaps',
          detail:
              'Recovery is currently being asked to solve a support problem. Tighten calories, protein, carbs, and hydration before pushing harder.',
          route: RecoveryCenterActionRoute.nutrition,
          accent: Color(0xFF10B981),
          icon: Icons.restaurant_rounded,
        ),
      );
    }

    final sleepNeed = performance.wellnessSnapshot.sleepNeed;
    if (sleepNeed.debtAdjustmentMinutes > 20 ||
        performance.wellnessSnapshot.readinessScore < 70) {
      actions.add(
        RecoveryCenterAction(
          title: 'Protect tonight\'s sleep target',
          detail:
              '${sleepNeed.recommendedMinutes} min is the current target, so the next gain is more likely to come from earlier protection than from more stimulation.',
          route: RecoveryCenterActionRoute.sleep,
          accent: const Color(0xFF2563EB),
          icon: Icons.bedtime_rounded,
        ),
      );
    }

    if (performance.connectedSources < 2) {
      actions.add(
        const RecoveryCenterAction(
          title: 'Increase signal trust',
          detail:
              'Connect more device or health sources so recovery decisions stop relying on a thin evidence base.',
          route: RecoveryCenterActionRoute.signals,
          accent: Color(0xFF8B5CF6),
          icon: Icons.sensors_rounded,
        ),
      );
    }

    if (actions.length < 3) {
      actions.add(
        const RecoveryCenterAction(
          title: 'Increase signal trust',
          detail:
              'If the simplified decision still feels uncertain, the next leverage is usually better signal quality rather than more guesswork.',
          route: RecoveryCenterActionRoute.signals,
          accent: Color(0xFF0EA5E9),
          icon: Icons.sensors_rounded,
        ),
      );
    }

    return actions.take(3).toList(growable: false);
  }

  String _label(int score) {
    if (score >= 82) {
      return 'Press';
    }
    if (score >= 68) {
      return 'Build';
    }
    if (score >= 55) {
      return 'Stabilise';
    }
    return 'Protect';
  }

  String _summary(int score) {
    if (score >= 82) {
      return 'Recovery, fuel, and load are aligned enough to spend the day decisively.';
    }
    if (score >= 68) {
      return 'The system is usable, but the win comes from precision more than aggression.';
    }
    if (score >= 55) {
      return 'Today can still be productive, but your best move is to reconnect the support layer before forcing bigger output.';
    }
    return 'The smartest play is to reduce friction and protect tomorrow instead of trying to win with intensity.';
  }

  String _primaryMessage(PerformanceCenterSnapshot performance) {
    if (performance.wellnessSnapshot.alerts.isNotEmpty) {
      return performance.wellnessSnapshot.alerts.first.body;
    }
    if (performance.callouts.isNotEmpty) {
      return performance.callouts.first.body;
    }
    return performance.edgeSummary;
  }
}
