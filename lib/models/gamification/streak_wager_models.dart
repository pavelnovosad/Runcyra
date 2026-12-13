import 'package:flutter/material.dart';

/// Status of a discipline streak wager.
enum StreakWagerStatus {
  active,
  won,
  lost,
  cancelled;

  String get czechLabel {
    switch (this) {
      case StreakWagerStatus.active:
        return 'Aktivní sázka';
      case StreakWagerStatus.won:
        return 'Vyhráno (+100 % XP)';
      case StreakWagerStatus.lost:
        return 'Nevyšlo (XP propadlo)';
      case StreakWagerStatus.cancelled:
        return 'Zrušeno';
    }
  }

  Color get color {
    switch (this) {
      case StreakWagerStatus.active:
        return const Color(0xFFFF9500); // Apple warm orange
      case StreakWagerStatus.won:
        return const Color(0xFF30D158); // Apple emerald
      case StreakWagerStatus.lost:
        return const Color(0xFFFF453A); // Apple coral red
      case StreakWagerStatus.cancelled:
        return const Color(0xFF8E8E93);
    }
  }
}

/// A behavioral discipline wager where an athlete bets their own XP
/// on completing their weekly workout target.
class StreakWager {
  final String id;
  final int wagerAmount; // Amount of XP placed on the wager
  final int targetWorkouts; // Target number of runs (e.g. 4)
  final int completedWorkouts; // Current count of completed runs
  final DateTime startDate; // Week start (Monday 00:00:00)
  final DateTime endDate; // Week end (Sunday 23:59:59)
  final StreakWagerStatus status;
  final DateTime createdAt;
  final DateTime? resolvedAt;

  const StreakWager({
    required this.id,
    required this.wagerAmount,
    required this.targetWorkouts,
    this.completedWorkouts = 0,
    required this.startDate,
    required this.endDate,
    this.status = StreakWagerStatus.active,
    required this.createdAt,
    this.resolvedAt,
  });

  /// Payout on success: 2x of wager (double or nothing!).
  int get potentialReward => wagerAmount * 2;

  /// Net XP profit on success.
  int get netProfit => potentialReward - wagerAmount;

  /// Progress ratio from 0.0 to 1.0.
  double get progressRatio =>
      (targetWorkouts > 0 ? (completedWorkouts / targetWorkouts) : 0.0).clamp(
        0.0,
        1.0,
      );

  /// True if the runner has reached or exceeded their goal.
  bool get isTargetMet => completedWorkouts >= targetWorkouts;

  /// Remaining runs to hit the goal.
  int get remainingWorkouts =>
      (targetWorkouts - completedWorkouts).clamp(0, targetWorkouts);

  /// Time remaining until Sunday cutoff.
  Duration get timeRemaining {
    final now = DateTime.now();
    if (now.isAfter(endDate)) return Duration.zero;
    return endDate.difference(now);
  }

  /// True if the current wager period is still active.
  bool get isActive => status == StreakWagerStatus.active;

  StreakWager copyWith({
    String? id,
    int? wagerAmount,
    int? targetWorkouts,
    int? completedWorkouts,
    DateTime? startDate,
    DateTime? endDate,
    StreakWagerStatus? status,
    DateTime? createdAt,
    DateTime? resolvedAt,
  }) {
    return StreakWager(
      id: id ?? this.id,
      wagerAmount: wagerAmount ?? this.wagerAmount,
      targetWorkouts: targetWorkouts ?? this.targetWorkouts,
      completedWorkouts: completedWorkouts ?? this.completedWorkouts,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      resolvedAt: resolvedAt ?? this.resolvedAt,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'wagerAmount': wagerAmount,
    'targetWorkouts': targetWorkouts,
    'completedWorkouts': completedWorkouts,
    'startDate': startDate.toIso8601String(),
    'endDate': endDate.toIso8601String(),
    'status': status.index,
    'createdAt': createdAt.toIso8601String(),
    'resolvedAt': resolvedAt?.toIso8601String(),
  };

  factory StreakWager.fromJson(Map<String, dynamic> json) {
    return StreakWager(
      id: json['id'] as String,
      wagerAmount: json['wagerAmount'] as int? ?? 50,
      targetWorkouts: json['targetWorkouts'] as int? ?? 4,
      completedWorkouts: json['completedWorkouts'] as int? ?? 0,
      startDate: DateTime.parse(json['startDate'] as String),
      endDate: DateTime.parse(json['endDate'] as String),
      status:
          StreakWagerStatus.values[(json['status'] as int? ?? 0).clamp(
            0,
            StreakWagerStatus.values.length - 1,
          )],
      createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'] as String)
          : DateTime.now(),
      resolvedAt: json['resolvedAt'] != null
          ? DateTime.tryParse(json['resolvedAt'] as String)
          : null,
    );
  }
}
