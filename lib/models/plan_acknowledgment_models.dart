import 'package:flutter/material.dart';

class PlanAcknowledgmentMetric {
  const PlanAcknowledgmentMetric({
    required this.label,
    required this.value,
    required this.unit,
    required this.status,
    required this.summary,
    required this.progress,
    required this.accent,
  });

  final String label;
  final String value;
  final String unit;
  final String status;
  final String summary;
  final double progress;
  final Color accent;
}

class PlanCommitmentCard {
  const PlanCommitmentCard({
    required this.title,
    required this.status,
    required this.summary,
    required this.accent,
    required this.progress,
  });

  final String title;
  final String status;
  final String summary;
  final Color accent;
  final double progress;
}

class PlanCheckpoint {
  const PlanCheckpoint({
    required this.id,
    required this.title,
    required this.summary,
    required this.completed,
    required this.accent,
  });

  final String id;
  final String title;
  final String summary;
  final bool completed;
  final Color accent;

  PlanCheckpoint copyWith({
    String? id,
    String? title,
    String? summary,
    bool? completed,
    Color? accent,
  }) {
    return PlanCheckpoint(
      id: id ?? this.id,
      title: title ?? this.title,
      summary: summary ?? this.summary,
      completed: completed ?? this.completed,
      accent: accent ?? this.accent,
    );
  }
}

class PlanAcknowledgmentState {
  const PlanAcknowledgmentState({
    required this.planSignature,
    required this.completedCheckpointIds,
    this.acknowledgedAt,
  });

  final String planSignature;
  final DateTime? acknowledgedAt;
  final List<String> completedCheckpointIds;

  bool get isAcknowledged => acknowledgedAt != null;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'planSignature': planSignature,
      'acknowledgedAt': acknowledgedAt?.toIso8601String(),
      'completedCheckpointIds': completedCheckpointIds,
    };
  }

  factory PlanAcknowledgmentState.fromJson(Map<String, dynamic> json) {
    final completedRaw = json['completedCheckpointIds'];
    return PlanAcknowledgmentState(
      planSignature: json['planSignature']?.toString() ?? '',
      acknowledgedAt: DateTime.tryParse(
        json['acknowledgedAt']?.toString() ?? '',
      ),
      completedCheckpointIds: completedRaw is List<dynamic>
          ? completedRaw.map((item) => item.toString()).toList(growable: false)
          : const <String>[],
    );
  }

  PlanAcknowledgmentState copyWith({
    String? planSignature,
    DateTime? acknowledgedAt,
    bool clearAcknowledgedAt = false,
    List<String>? completedCheckpointIds,
  }) {
    return PlanAcknowledgmentState(
      planSignature: planSignature ?? this.planSignature,
      acknowledgedAt: clearAcknowledgedAt
          ? null
          : acknowledgedAt ?? this.acknowledgedAt,
      completedCheckpointIds:
          completedCheckpointIds ?? this.completedCheckpointIds,
    );
  }
}

class PlanAcknowledgmentSnapshot {
  const PlanAcknowledgmentSnapshot({
    required this.commandScore,
    required this.commandLabel,
    required this.commandSummary,
    required this.planTitle,
    required this.planSubtitle,
    required this.planSignature,
    required this.isAcknowledged,
    required this.acknowledgedAt,
    required this.completedCheckpoints,
    required this.totalCheckpoints,
    required this.metrics,
    required this.commitmentCards,
    required this.checkpoints,
  });

  final int commandScore;
  final String commandLabel;
  final String commandSummary;
  final String planTitle;
  final String planSubtitle;
  final String planSignature;
  final bool isAcknowledged;
  final DateTime? acknowledgedAt;
  final int completedCheckpoints;
  final int totalCheckpoints;
  final List<PlanAcknowledgmentMetric> metrics;
  final List<PlanCommitmentCard> commitmentCards;
  final List<PlanCheckpoint> checkpoints;
}
