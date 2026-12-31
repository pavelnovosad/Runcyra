import 'package:flutter/material.dart';

enum HabitFrequency { daily, weekly }

extension HabitFrequencyX on HabitFrequency {
  String get label {
    switch (this) {
      case HabitFrequency.daily:
        return 'Daily';
      case HabitFrequency.weekly:
        return 'Weekly';
    }
  }
}

class HabitDefinition {
  static const String _defaultIconFontFamily = 'MaterialIcons';

  const HabitDefinition({
    required this.id,
    required this.name,
    required this.description,
    required this.frequency,
    required this.targetCount,
    required this.iconCodePoint,
    required this.iconFontFamily,
    required this.colorValue,
    required this.createdAt,
    this.isSystem = false,
  });

  final String id;
  final String name;
  final String description;
  final HabitFrequency frequency;
  final int targetCount;
  final int iconCodePoint;
  final String? iconFontFamily;
  final int colorValue;
  final DateTime createdAt;
  final bool isSystem;

  IconData get icon => _iconFromCodePoint(iconCodePoint);

  static IconData _iconFromCodePoint(int codePoint) {
    if (codePoint == Icons.bolt_rounded.codePoint) {
      return Icons.bolt_rounded;
    }
    if (codePoint == Icons.water_drop_rounded.codePoint) {
      return Icons.water_drop_rounded;
    }
    if (codePoint == Icons.bedtime_rounded.codePoint) {
      return Icons.bedtime_rounded;
    }
    if (codePoint == Icons.self_improvement_rounded.codePoint) {
      return Icons.self_improvement_rounded;
    }
    if (codePoint == Icons.fitness_center_rounded.codePoint) {
      return Icons.fitness_center_rounded;
    }
    if (codePoint == Icons.wb_sunny_rounded.codePoint) {
      return Icons.wb_sunny_rounded;
    }
    if (codePoint == Icons.directions_run_rounded.codePoint) {
      return Icons.directions_run_rounded;
    }
    if (codePoint == Icons.timer_rounded.codePoint) {
      return Icons.timer_rounded;
    }
    return Icons.check_circle_rounded;
  }

  Color get color => Color(colorValue);

  HabitDefinition copyWith({
    String? id,
    String? name,
    String? description,
    HabitFrequency? frequency,
    int? targetCount,
    int? iconCodePoint,
    String? iconFontFamily,
    int? colorValue,
    DateTime? createdAt,
    bool? isSystem,
  }) {
    return HabitDefinition(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      frequency: frequency ?? this.frequency,
      targetCount: targetCount ?? this.targetCount,
      iconCodePoint: iconCodePoint ?? this.iconCodePoint,
      iconFontFamily: iconFontFamily ?? this.iconFontFamily,
      colorValue: colorValue ?? this.colorValue,
      createdAt: createdAt ?? this.createdAt,
      isSystem: isSystem ?? this.isSystem,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'name': name,
      'description': description,
      'frequency': frequency.name,
      'targetCount': targetCount,
      'iconCodePoint': iconCodePoint,
      'iconFontFamily': iconFontFamily,
      'colorValue': colorValue,
      'createdAt': createdAt.toIso8601String(),
      'isSystem': isSystem,
    };
  }

  factory HabitDefinition.fromJson(Map<String, dynamic> json) {
    return HabitDefinition(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      frequency: HabitFrequency.values.firstWhere(
        (value) => value.name == json['frequency'],
        orElse: () => HabitFrequency.daily,
      ),
      targetCount: (json['targetCount'] as num?)?.toInt() ?? 1,
      iconCodePoint:
          (json['iconCodePoint'] as num?)?.toInt() ??
          Icons.check_circle_outline.codePoint,
      iconFontFamily:
          json['iconFontFamily']?.toString() ?? _defaultIconFontFamily,
      colorValue:
          (json['colorValue'] as num?)?.toInt() ?? Colors.blue.toARGB32(),
      createdAt:
          DateTime.tryParse(json['createdAt']?.toString() ?? '') ??
          DateTime.now(),
      isSystem: json['isSystem'] == true,
    );
  }
}

class HabitLogEntry {
  const HabitLogEntry({
    required this.habitId,
    required this.date,
    required this.completedCount,
  });

  final String habitId;
  final DateTime date;
  final int completedCount;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'habitId': habitId,
      'date': date.toIso8601String(),
      'completedCount': completedCount,
    };
  }

  factory HabitLogEntry.fromJson(Map<String, dynamic> json) {
    return HabitLogEntry(
      habitId: json['habitId']?.toString() ?? '',
      date: DateTime.tryParse(json['date']?.toString() ?? '') ?? DateTime.now(),
      completedCount: (json['completedCount'] as num?)?.toInt() ?? 0,
    );
  }
}

class RecoveryCheckIn {
  const RecoveryCheckIn({
    required this.date,
    required this.energy,
    required this.mood,
    required this.soreness,
    required this.stress,
    required this.sleepQuality,
    required this.note,
    this.sleepMinutes,
    this.restingHr,
  });

  final DateTime date;
  final int energy;
  final int mood;
  final int soreness;
  final int stress;
  final int sleepQuality;
  final String note;
  final double? sleepMinutes;
  final double? restingHr;

  int get readinessSignal =>
      (((energy + mood + sleepQuality) - (stress + soreness)) * 10 + 50).clamp(
        0,
        100,
      );

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'date': date.toIso8601String(),
      'energy': energy,
      'mood': mood,
      'soreness': soreness,
      'stress': stress,
      'sleepQuality': sleepQuality,
      'note': note,
      if (sleepMinutes != null) 'sleepMinutes': sleepMinutes,
      if (restingHr != null) 'restingHr': restingHr,
    };
  }

  factory RecoveryCheckIn.fromJson(Map<String, dynamic> json) {
    return RecoveryCheckIn(
      date: DateTime.tryParse(json['date']?.toString() ?? '') ?? DateTime.now(),
      energy: (json['energy'] as num?)?.toInt() ?? 3,
      mood: (json['mood'] as num?)?.toInt() ?? 3,
      soreness: (json['soreness'] as num?)?.toInt() ?? 3,
      stress: (json['stress'] as num?)?.toInt() ?? 3,
      sleepQuality: (json['sleepQuality'] as num?)?.toInt() ?? 3,
      note: json['note']?.toString() ?? '',
      sleepMinutes: (json['sleepMinutes'] as num?)?.toDouble(),
      restingHr: (json['restingHr'] as num?)?.toDouble(),
    );
  }
}

class HabitProgress {
  const HabitProgress({
    required this.habit,
    required this.completedToday,
    required this.target,
    required this.progress,
    required this.currentStreak,
    required this.weeklyConsistency,
  });

  final HabitDefinition habit;
  final int completedToday;
  final int target;
  final double progress;
  final int currentStreak;
  final double weeklyConsistency;
}

class HabitsDashboardSnapshot {
  const HabitsDashboardSnapshot({
    required this.habits,
    required this.progress,
    required this.completionRate,
    required this.activeStreaks,
    required this.bestStreak,
    required this.latestCheckIn,
  });

  final List<HabitDefinition> habits;
  final List<HabitProgress> progress;
  final double completionRate;
  final int activeStreaks;
  final int bestStreak;
  final RecoveryCheckIn? latestCheckIn;
}
