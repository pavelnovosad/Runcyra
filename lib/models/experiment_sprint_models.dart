import 'package:flutter/material.dart';

class ExperimentSprintMetric {
  const ExperimentSprintMetric({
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

class ExperimentSprintStep {
  const ExperimentSprintStep({
    required this.id,
    required this.title,
    required this.summary,
    required this.done,
    required this.accent,
  });

  final String id;
  final String title;
  final String summary;
  final bool done;
  final Color accent;

  ExperimentSprintStep copyWith({bool? done}) {
    return ExperimentSprintStep(
      id: id,
      title: title,
      summary: summary,
      done: done ?? this.done,
      accent: accent,
    );
  }
}

class ExperimentSprintBlueprint {
  const ExperimentSprintBlueprint({
    required this.id,
    required this.title,
    required this.hypothesis,
    required this.successSignal,
    required this.expectedGain,
    required this.status,
    required this.isActive,
    required this.progress,
    required this.accent,
    required this.steps,
  });

  final String id;
  final String title;
  final String hypothesis;
  final String successSignal;
  final int expectedGain;
  final String status;
  final bool isActive;
  final double progress;
  final Color accent;
  final List<ExperimentSprintStep> steps;
}

class ActiveExperimentSprintState {
  const ActiveExperimentSprintState({
    required this.sprintId,
    required this.startedAt,
    required this.completedStepIds,
  });

  final String sprintId;
  final DateTime startedAt;
  final List<String> completedStepIds;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'sprintId': sprintId,
    'startedAt': startedAt.toIso8601String(),
    'completedStepIds': completedStepIds,
  };

  factory ActiveExperimentSprintState.fromJson(Map<String, dynamic> json) {
    return ActiveExperimentSprintState(
      sprintId: json['sprintId']?.toString() ?? '',
      startedAt:
          DateTime.tryParse(json['startedAt']?.toString() ?? '') ??
          DateTime.now(),
      completedStepIds: (json['completedStepIds'] as List<dynamic>? ?? [])
          .map((item) => item.toString())
          .toList(growable: false),
    );
  }
}

class ExperimentSprintSnapshot {
  const ExperimentSprintSnapshot({
    required this.commandScore,
    required this.commandLabel,
    required this.commandSummary,
    required this.metrics,
    required this.sprints,
    required this.activeSprint,
  });

  final int commandScore;
  final String commandLabel;
  final String commandSummary;
  final List<ExperimentSprintMetric> metrics;
  final List<ExperimentSprintBlueprint> sprints;
  final ExperimentSprintBlueprint? activeSprint;
}
