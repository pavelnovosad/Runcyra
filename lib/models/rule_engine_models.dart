import 'package:flutter/material.dart';

enum PersonalRuleMode { protect, repeat, avoid, escalate }

extension PersonalRuleModeX on PersonalRuleMode {
  String get label {
    switch (this) {
      case PersonalRuleMode.protect:
        return 'Protect';
      case PersonalRuleMode.repeat:
        return 'Repeat';
      case PersonalRuleMode.avoid:
        return 'Avoid';
      case PersonalRuleMode.escalate:
        return 'Escalate';
    }
  }
}

class RuleEngineMetric {
  const RuleEngineMetric({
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

class PersonalRuleCard {
  const PersonalRuleCard({
    required this.id,
    required this.title,
    required this.trigger,
    required this.action,
    required this.reason,
    required this.mode,
    required this.enabled,
    required this.confidence,
    required this.accent,
  });

  final String id;
  final String title;
  final String trigger;
  final String action;
  final String reason;
  final PersonalRuleMode mode;
  final bool enabled;
  final double confidence;
  final Color accent;
}

class RuleEngineSnapshot {
  const RuleEngineSnapshot({
    required this.commandScore,
    required this.commandLabel,
    required this.commandSummary,
    required this.metrics,
    required this.rules,
  });

  final int commandScore;
  final String commandLabel;
  final String commandSummary;
  final List<RuleEngineMetric> metrics;
  final List<PersonalRuleCard> rules;
}
