import 'package:flutter/material.dart';

class ProtocolMetric {
  const ProtocolMetric({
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

class ProtocolActionStep {
  const ProtocolActionStep({
    required this.id,
    required this.title,
    required this.detail,
    required this.moduleLabel,
    required this.done,
    required this.accent,
  });

  final String id;
  final String title;
  final String detail;
  final String moduleLabel;
  final bool done;
  final Color accent;

  ProtocolActionStep copyWith({bool? done}) {
    return ProtocolActionStep(
      id: id,
      title: title,
      detail: detail,
      moduleLabel: moduleLabel,
      done: done ?? this.done,
      accent: accent,
    );
  }
}

class ProtocolBlueprint {
  const ProtocolBlueprint({
    required this.id,
    required this.title,
    required this.summary,
    required this.triggerReason,
    required this.advantage,
    required this.durationLabel,
    required this.statusLabel,
    required this.score,
    required this.progress,
    required this.accent,
    required this.icon,
    required this.steps,
    required this.isActive,
  });

  final String id;
  final String title;
  final String summary;
  final String triggerReason;
  final String advantage;
  final String durationLabel;
  final String statusLabel;
  final int score;
  final double progress;
  final Color accent;
  final IconData icon;
  final List<ProtocolActionStep> steps;
  final bool isActive;

  ProtocolBlueprint copyWith({
    List<ProtocolActionStep>? steps,
    double? progress,
    bool? isActive,
    String? statusLabel,
    int? score,
  }) {
    return ProtocolBlueprint(
      id: id,
      title: title,
      summary: summary,
      triggerReason: triggerReason,
      advantage: advantage,
      durationLabel: durationLabel,
      statusLabel: statusLabel ?? this.statusLabel,
      score: score ?? this.score,
      progress: progress ?? this.progress,
      accent: accent,
      icon: icon,
      steps: steps ?? this.steps,
      isActive: isActive ?? this.isActive,
    );
  }
}

class ActiveProtocolState {
  const ActiveProtocolState({
    required this.protocolId,
    required this.startedAt,
    required this.completedStepIds,
  });

  final String protocolId;
  final DateTime startedAt;
  final List<String> completedStepIds;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'protocolId': protocolId,
    'startedAt': startedAt.toIso8601String(),
    'completedStepIds': completedStepIds,
  };

  factory ActiveProtocolState.fromJson(Map<String, dynamic> json) {
    return ActiveProtocolState(
      protocolId: json['protocolId']?.toString() ?? '',
      startedAt:
          DateTime.tryParse(json['startedAt']?.toString() ?? '') ??
          DateTime.now(),
      completedStepIds: (json['completedStepIds'] as List<dynamic>? ?? [])
          .map((item) => item.toString())
          .toList(growable: false),
    );
  }
}

class ProtocolCommandSnapshot {
  const ProtocolCommandSnapshot({
    required this.commandScore,
    required this.commandLabel,
    required this.commandSummary,
    required this.metrics,
    required this.protocols,
    required this.activeProtocol,
  });

  final int commandScore;
  final String commandLabel;
  final String commandSummary;
  final List<ProtocolMetric> metrics;
  final List<ProtocolBlueprint> protocols;
  final ProtocolBlueprint? activeProtocol;
}
