import 'package:flutter/foundation.dart';

/// Distance categories for athletic track sprints and road endurance efforts.
enum BestEffortDistance {
  // Sprints & Track
  m100('100 m', 100.0, true, 'Sprint na 100 m'),
  m200('200 m', 200.0, true, 'Sprint na 200 m'),
  m400('400 m', 400.0, true, 'Jedno atletické kolo'),
  m800('800 m', 800.0, true, 'Dvě atletická kola'),
  m1000('1 km', 1000.0, true, '1 000 m (Kilometr)'),
  m1500('1 500 m', 1500.0, true, 'Královská atletická míle'),

  // Endurance & Road
  mile1('1 míle', 1609.34, false, 'Silniční míle (1 609 m)'),
  m3000('3 000 m', 3000.0, false, 'Vytrvalostní test 3 km'),
  k5('5 km', 5000.0, false, 'Silniční závod 5 km'),
  k10('10 km', 10000.0, false, 'Klasický běh 10 km'),
  halfMarathon('Půlmaraton', 21097.5, false, 'Půlmaraton (21.1 km)');

  final String label;
  final double meters;
  final bool isTrackDiscipline;
  final String description;

  const BestEffortDistance(
    this.label,
    this.meters,
    this.isTrackDiscipline,
    this.description,
  );

  static BestEffortDistance fromString(String? value) {
    if (value == null) return BestEffortDistance.m1000;
    return BestEffortDistance.values.firstWhere(
      (e) => e.name == value || e.label == value,
      orElse: () => BestEffortDistance.m1000,
    );
  }
}

/// Represents the fastest estimated rolling effort for a benchmark distance.
///
/// Features built-in Anti-Downhill Cheat Guard:
/// If net slope is steeper than -1.5%, [isDownhillAssisted] is true,
/// tagging it as `Downhill-Aided ⚠️` and preventing it from overwriting
/// official all-time personal records.
@immutable
class BestEstimatedEffort {
  final BestEffortDistance distanceCategory;
  final double distanceMeters;
  final double timeSeconds;
  final double paceSecPerKm;
  final double gradePercent;
  final double? startElevation;
  final double? endElevation;
  final bool isDownhillAssisted;
  final bool isPr;
  final int
  prRank; // 1 = All-Time PR 🥇, 2 = 2nd Best 🥈, 3 = 3rd Best 🥈, 0 = none
  final bool isSeasonBest; // 🥉 Season Best
  final int startIndex; // Start index in track GPS coordinates/seconds
  final int endIndex; // End index in track GPS coordinates/seconds
  final int startSeconds;
  final int endSeconds;
  final String? activityId;
  final DateTime? date;

  const BestEstimatedEffort({
    required this.distanceCategory,
    required this.distanceMeters,
    required this.timeSeconds,
    required this.paceSecPerKm,
    required this.gradePercent,
    this.startElevation,
    this.endElevation,
    required this.isDownhillAssisted,
    this.isPr = false,
    this.prRank = 0,
    this.isSeasonBest = false,
    required this.startIndex,
    required this.endIndex,
    this.startSeconds = 0,
    this.endSeconds = 0,
    this.activityId,
    this.date,
  });

  /// True if eligible for official all-time leaderboard / PR
  bool get isOfficialEligible => !isDownhillAssisted;

  /// Returns medal emoji if earned: 🥇, 🥈, 🥉
  String? get medalEmoji {
    if (isPr || prRank == 1) return '🥇';
    if (prRank == 2 || prRank == 3) return '🥈';
    if (isSeasonBest) return '🥉';
    return null;
  }

  /// Human-readable achievement label
  String? get achievementLabel {
    if (isPr || prRank == 1) return 'All-Time PR';
    if (prRank == 2) return '2. historický čas';
    if (prRank == 3) return '3. historický čas';
    if (isSeasonBest) return 'Season Best';
    return null;
  }

  /// Formatted duration string (e.g. "12.4s", "54.2s", "3:38", "18:42", "1:24:15")
  String get formattedTime {
    if (timeSeconds < 60.0) {
      return '${timeSeconds.toStringAsFixed(1)} s';
    }
    final int totalSecs = timeSeconds.round();
    final int hours = totalSecs ~/ 3600;
    final int minutes = (totalSecs % 3600) ~/ 60;
    final int seconds = totalSecs % 60;

    if (hours > 0) {
      return '$hours:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
    } else {
      return '$minutes:${seconds.toString().padLeft(2, '0')}';
    }
  }

  /// Formatted pace string (e.g. "3:38/km")
  String get formattedPace {
    if (paceSecPerKm <= 0 || paceSecPerKm.isInfinite || paceSecPerKm.isNaN) {
      return '--:--/km';
    }
    final int totalSecs = paceSecPerKm.round();
    final int minutes = totalSecs ~/ 60;
    final int seconds = totalSecs % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}/km';
  }

  /// Formatted slope string (e.g. "+0.3%" or "-2.1% ⚠️")
  String get formattedGrade {
    final prefix = gradePercent > 0 ? '+' : '';
    final gradeStr = '$prefix${gradePercent.toStringAsFixed(1)}%';
    if (isDownhillAssisted) {
      return '$gradeStr ⚠️';
    }
    return gradeStr;
  }

  BestEstimatedEffort copyWith({
    BestEffortDistance? distanceCategory,
    double? distanceMeters,
    double? timeSeconds,
    double? paceSecPerKm,
    double? gradePercent,
    double? startElevation,
    double? endElevation,
    bool? isDownhillAssisted,
    bool? isPr,
    int? prRank,
    bool? isSeasonBest,
    int? startIndex,
    int? endIndex,
    int? startSeconds,
    int? endSeconds,
    String? activityId,
    DateTime? date,
  }) {
    return BestEstimatedEffort(
      distanceCategory: distanceCategory ?? this.distanceCategory,
      distanceMeters: distanceMeters ?? this.distanceMeters,
      timeSeconds: timeSeconds ?? this.timeSeconds,
      paceSecPerKm: paceSecPerKm ?? this.paceSecPerKm,
      gradePercent: gradePercent ?? this.gradePercent,
      startElevation: startElevation ?? this.startElevation,
      endElevation: endElevation ?? this.endElevation,
      isDownhillAssisted: isDownhillAssisted ?? this.isDownhillAssisted,
      isPr: isPr ?? this.isPr,
      prRank: prRank ?? this.prRank,
      isSeasonBest: isSeasonBest ?? this.isSeasonBest,
      startIndex: startIndex ?? this.startIndex,
      endIndex: endIndex ?? this.endIndex,
      startSeconds: startSeconds ?? this.startSeconds,
      endSeconds: endSeconds ?? this.endSeconds,
      activityId: activityId ?? this.activityId,
      date: date ?? this.date,
    );
  }

  Map<String, dynamic> toJson() => {
    'distanceCategory': distanceCategory.name,
    'distanceMeters': distanceMeters,
    'timeSeconds': timeSeconds,
    'paceSecPerKm': paceSecPerKm,
    'gradePercent': gradePercent,
    'startElevation': startElevation,
    'endElevation': endElevation,
    'isDownhillAssisted': isDownhillAssisted,
    'isPr': isPr,
    'prRank': prRank,
    'isSeasonBest': isSeasonBest,
    'startIndex': startIndex,
    'endIndex': endIndex,
    'startSeconds': startSeconds,
    'endSeconds': endSeconds,
    if (activityId != null) 'activityId': activityId,
    if (date != null) 'date': date!.toIso8601String(),
  };

  factory BestEstimatedEffort.fromJson(Map<String, dynamic> json) {
    return BestEstimatedEffort(
      distanceCategory: BestEffortDistance.fromString(
        json['distanceCategory'] as String?,
      ),
      distanceMeters: (json['distanceMeters'] as num?)?.toDouble() ?? 1000.0,
      timeSeconds: (json['timeSeconds'] as num?)?.toDouble() ?? 0.0,
      paceSecPerKm: (json['paceSecPerKm'] as num?)?.toDouble() ?? 0.0,
      gradePercent: (json['gradePercent'] as num?)?.toDouble() ?? 0.0,
      startElevation: (json['startElevation'] as num?)?.toDouble(),
      endElevation: (json['endElevation'] as num?)?.toDouble(),
      isDownhillAssisted: json['isDownhillAssisted'] as bool? ?? false,
      isPr: json['isPr'] as bool? ?? false,
      prRank: (json['prRank'] as num?)?.toInt() ?? 0,
      isSeasonBest: json['isSeasonBest'] as bool? ?? false,
      startIndex: (json['startIndex'] as num?)?.toInt() ?? 0,
      endIndex: (json['endIndex'] as num?)?.toInt() ?? 0,
      startSeconds: (json['startSeconds'] as num?)?.toInt() ?? 0,
      endSeconds: (json['endSeconds'] as num?)?.toInt() ?? 0,
      activityId: json['activityId'] as String?,
      date: json['date'] != null
          ? DateTime.tryParse(json['date'] as String)
          : null,
    );
  }
}
