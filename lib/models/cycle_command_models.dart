import 'package:flutter/material.dart';

enum CyclePhase {
  menstrual,
  follicular,
  ovulatory,
  luteal;

  String get label {
    switch (this) {
      case CyclePhase.menstrual:
        return 'Menstrual';
      case CyclePhase.follicular:
        return 'Follicular';
      case CyclePhase.ovulatory:
        return 'Ovulatory';
      case CyclePhase.luteal:
        return 'Luteal';
    }
  }
}

class CycleLogEntry {
  const CycleLogEntry({
    required this.id,
    required this.date,
    required this.flowLevel,
    required this.symptoms,
    required this.note,
  });

  final String id;
  final DateTime date;
  final int flowLevel;
  final List<String> symptoms;
  final String note;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'date': date.toIso8601String(),
    'flowLevel': flowLevel,
    'symptoms': symptoms,
    'note': note,
  };

  factory CycleLogEntry.fromJson(Map<String, dynamic> json) {
    return CycleLogEntry(
      id: json['id'] as String? ?? '',
      date: DateTime.tryParse(json['date'] as String? ?? '') ?? DateTime.now(),
      flowLevel: (json['flowLevel'] as num?)?.toInt() ?? 1,
      symptoms: (json['symptoms'] as List<dynamic>? ?? <dynamic>[])
          .map((item) => item.toString())
          .toList(growable: false),
      note: json['note'] as String? ?? '',
    );
  }
}

class CycleCommandSettings {
  const CycleCommandSettings({
    required this.lastCycleStart,
    required this.cycleLengthDays,
    required this.periodLengthDays,
  });

  final DateTime lastCycleStart;
  final int cycleLengthDays;
  final int periodLengthDays;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'lastCycleStart': lastCycleStart.toIso8601String(),
    'cycleLengthDays': cycleLengthDays,
    'periodLengthDays': periodLengthDays,
  };

  factory CycleCommandSettings.fromJson(Map<String, dynamic> json) {
    return CycleCommandSettings(
      lastCycleStart:
          DateTime.tryParse(json['lastCycleStart'] as String? ?? '') ??
          DateTime.now(),
      cycleLengthDays: (json['cycleLengthDays'] as num?)?.toInt() ?? 28,
      periodLengthDays: (json['periodLengthDays'] as num?)?.toInt() ?? 5,
    );
  }
}

class CycleCommandMetric {
  const CycleCommandMetric({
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

class CyclePhaseCard {
  const CyclePhaseCard({
    required this.title,
    required this.primaryValue,
    required this.secondaryValue,
    required this.summary,
    required this.accent,
  });

  final String title;
  final String primaryValue;
  final String secondaryValue;
  final String summary;
  final Color accent;
}

class CycleActionCard {
  const CycleActionCard({
    required this.title,
    required this.summary,
    required this.accent,
    required this.positive,
  });

  final String title;
  final String summary;
  final Color accent;
  final bool positive;
}

class CycleCommandSnapshot {
  const CycleCommandSnapshot({
    required this.cycleScore,
    required this.cycleLabel,
    required this.cycleSummary,
    required this.currentPhase,
    required this.dayOfCycle,
    required this.nextPhaseInDays,
    required this.metrics,
    required this.phaseCards,
    required this.actionCards,
    required this.recentLogs,
    required this.symptomLoad,
  });

  final int cycleScore;
  final String cycleLabel;
  final String cycleSummary;
  final CyclePhase currentPhase;
  final int dayOfCycle;
  final int nextPhaseInDays;
  final List<CycleCommandMetric> metrics;
  final List<CyclePhaseCard> phaseCards;
  final List<CycleActionCard> actionCards;
  final List<CycleLogEntry> recentLogs;
  final int symptomLoad;
}
