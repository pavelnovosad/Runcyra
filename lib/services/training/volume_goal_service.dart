import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

@immutable
class VolumeGoalSettings {
  const VolumeGoalSettings({this.weeklyGoalKm, this.monthlyGoalKm});

  final double? weeklyGoalKm;
  final double? monthlyGoalKm;
}

@immutable
class VolumeGoalProgress {
  const VolumeGoalProgress({
    required this.completedKm,
    required this.goalKm,
    required this.progressFraction,
    required this.percentInt,
    required this.remainingKm,
    required this.expectedPaceKm,
    required this.deltaVsExpectedKm,
  });

  final double completedKm;
  final double goalKm;
  final double progressFraction;
  final int percentInt;
  final double remainingKm;
  final double expectedPaceKm;
  final double deltaVsExpectedKm;
}

class VolumeGoalService {
  const VolumeGoalService();

  static const String weeklyKey = 'training_weekly_goal_km_v1';
  static const String monthlyKey = 'training_monthly_goal_km_v1';

  Future<VolumeGoalSettings> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final weekly = prefs.getDouble(weeklyKey);
      final monthly = prefs.getDouble(monthlyKey);
      return VolumeGoalSettings(
        weeklyGoalKm: (weekly != null && weekly > 0) ? weekly : null,
        monthlyGoalKm: (monthly != null && monthly > 0) ? monthly : null,
      );
    } catch (_) {
      return const VolumeGoalSettings();
    }
  }

  Future<void> saveWeeklyGoal(double? km) async {
    final prefs = await SharedPreferences.getInstance();
    if (km == null || !km.isFinite || km <= 0) {
      await prefs.remove(weeklyKey);
    } else {
      await prefs.setDouble(weeklyKey, double.parse(km.toStringAsFixed(1)));
    }
  }

  Future<void> saveMonthlyGoal(double? km) async {
    final prefs = await SharedPreferences.getInstance();
    if (km == null || !km.isFinite || km <= 0) {
      await prefs.remove(monthlyKey);
    } else {
      await prefs.setDouble(monthlyKey, double.parse(km.toStringAsFixed(1)));
    }
  }

  static VolumeGoalProgress evaluateProgress({
    required double completedKm,
    required double goalKm,
    required bool isMonthly,
    DateTime? now,
  }) {
    final safeGoal = goalKm > 0 ? goalKm : 1.0;
    final safeCompleted = completedKm.isFinite && completedKm > 0
        ? completedKm
        : 0.0;
    final current = now ?? DateTime.now();

    final double elapsedFraction;
    if (isMonthly) {
      final daysInMonth = DateTime(current.year, current.month + 1, 0).day;
      elapsedFraction = (current.day / daysInMonth).clamp(0.0, 1.0);
    } else {
      elapsedFraction = (current.weekday / 7.0).clamp(0.0, 1.0);
    }

    final expectedPaceKm = safeGoal * elapsedFraction;
    final rawRatio = safeCompleted / safeGoal;
    return VolumeGoalProgress(
      completedKm: safeCompleted,
      goalKm: safeGoal,
      progressFraction: rawRatio.clamp(0.0, 1.0),
      percentInt: (rawRatio * 100).round().clamp(0, 999),
      remainingKm: math.max(0.0, safeGoal - safeCompleted),
      expectedPaceKm: expectedPaceKm,
      deltaVsExpectedKm: safeCompleted - expectedPaceKm,
    );
  }
}
