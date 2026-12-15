import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/habit_models.dart';
import '../aws/aws_backup_service.dart';

class HabitService {
  static const String _habitsKey = 'habit_definitions_v1';
  static const String _habitLogsKey = 'habit_logs_v1';
  static const String _checkInsKey = 'recovery_checkins_v1';
  static const Duration _dashboardCacheTtl = Duration(seconds: 5);

  static HabitsDashboardSnapshot? _cachedDashboardSnapshot;
  static DateTime? _cachedDashboardAt;
  static Future<HabitsDashboardSnapshot>? _inFlightDashboard;

  static void clearCache() {
    _cachedDashboardSnapshot = null;
    _cachedDashboardAt = null;
    _inFlightDashboard = null;
  }

  Future<HabitsDashboardSnapshot> getDashboardSnapshot({
    bool forceRefresh = false,
  }) {
    if (!forceRefresh &&
        _cachedDashboardSnapshot != null &&
        _cachedDashboardAt != null &&
        DateTime.now().difference(_cachedDashboardAt!) < _dashboardCacheTtl) {
      return Future.value(_cachedDashboardSnapshot!);
    }
    if (!forceRefresh && _inFlightDashboard != null) {
      return _inFlightDashboard!;
    }
    final future = _computeDashboardSnapshot()
        .then((snapshot) {
          _cachedDashboardSnapshot = snapshot;
          _cachedDashboardAt = DateTime.now();
          return snapshot;
        })
        .whenComplete(() {
          _inFlightDashboard = null;
        });
    _inFlightDashboard = future;
    return future;
  }

  Future<HabitsDashboardSnapshot> _computeDashboardSnapshot() async {
    final results = await Future.wait<dynamic>([
      getHabits(),
      _getHabitLogs(),
      _getRecoveryCheckIns(),
    ]);
    final habits = results[0] as List<HabitDefinition>;
    final logs = results[1] as List<HabitLogEntry>;
    final checkIns = results[2] as List<RecoveryCheckIn>;
    final today = _day(DateTime.now());

    final progress = habits.map((habit) {
      final todayCount = _entryFor(logs, habit.id, today)?.completedCount ?? 0;
      final weeklyConsistency = _weeklyConsistency(habit, logs, today);
      final streak = _currentStreak(habit, logs, today);
      return HabitProgress(
        habit: habit,
        completedToday: todayCount,
        target: habit.targetCount,
        progress: habit.targetCount == 0
            ? 0
            : (todayCount / habit.targetCount).clamp(0.0, 1.0),
        currentStreak: streak,
        weeklyConsistency: weeklyConsistency,
      );
    }).toList()..sort((a, b) => b.currentStreak.compareTo(a.currentStreak));

    final completionRate = progress.isEmpty
        ? 0.0
        : progress.map((item) => item.progress).reduce((a, b) => a + b) /
              progress.length;
    final activeStreaks = progress
        .where((item) => item.currentStreak > 0)
        .length;
    final bestStreak = progress.isEmpty
        ? 0
        : progress
              .map((item) => item.currentStreak)
              .reduce((a, b) => a > b ? a : b);

    return HabitsDashboardSnapshot(
      habits: habits,
      progress: progress,
      completionRate: completionRate,
      activeStreaks: activeStreaks,
      bestStreak: bestStreak,
      latestCheckIn: checkIns.isEmpty ? null : checkIns.last,
    );
  }

  Future<List<HabitDefinition>> getHabits() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_habitsKey);
    if (raw == null || raw.isEmpty) {
      final defaults = _defaultHabits();
      await prefs.setString(
        _habitsKey,
        jsonEncode(defaults.map((habit) => habit.toJson()).toList()),
      );
      return defaults;
    }

    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .map((item) => HabitDefinition.fromJson(item as Map<String, dynamic>))
          .toList();
    } catch (_) {
      final defaults = _defaultHabits();
      await prefs.setString(
        _habitsKey,
        jsonEncode(defaults.map((habit) => habit.toJson()).toList()),
      );
      return defaults;
    }
  }

  Future<void> saveHabit(HabitDefinition habit) async {
    final habits = await getHabits();
    final index = habits.indexWhere((item) => item.id == habit.id);
    if (index >= 0) {
      habits[index] = habit;
    } else {
      habits.add(habit);
    }
    await _saveHabits(habits);
  }

  Future<void> logHabit({
    required String habitId,
    required DateTime date,
    required int completedCount,
  }) async {
    final logs = await _getHabitLogs();
    final normalized = _day(date);
    final index = logs.indexWhere(
      (entry) => entry.habitId == habitId && _isSameDay(entry.date, normalized),
    );

    final nextEntry = HabitLogEntry(
      habitId: habitId,
      date: normalized,
      completedCount: completedCount,
    );

    if (index >= 0) {
      logs[index] = nextEntry;
    } else {
      logs.add(nextEntry);
    }

    await _saveHabitLogs(logs);
  }

  Future<void> saveRecoveryCheckIn(RecoveryCheckIn checkIn) async {
    final checkIns = await _getRecoveryCheckIns();
    final normalized = _day(checkIn.date);
    final index = checkIns.indexWhere(
      (entry) => _isSameDay(entry.date, normalized),
    );
    final next = RecoveryCheckIn(
      date: normalized,
      energy: checkIn.energy,
      mood: checkIn.mood,
      soreness: checkIn.soreness,
      stress: checkIn.stress,
      sleepQuality: checkIn.sleepQuality,
      note: checkIn.note,
    );

    if (index >= 0) {
      checkIns[index] = next;
    } else {
      checkIns.add(next);
    }

    await _saveRecoveryCheckIns(checkIns);
  }

  Future<RecoveryCheckIn?> getCheckInFor(DateTime date) async {
    final checkIns = await _getRecoveryCheckIns();
    final normalized = _day(date);
    for (final checkIn in checkIns.reversed) {
      if (_isSameDay(checkIn.date, normalized)) {
        return checkIn;
      }
    }
    return null;
  }

  Future<List<RecoveryCheckIn>> getRecoveryCheckIns() async {
    return _getRecoveryCheckIns();
  }

  Future<List<HabitLogEntry>> _getHabitLogs() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_habitLogsKey);
    if (raw == null || raw.isEmpty) {
      return <HabitLogEntry>[];
    }

    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .map((item) => HabitLogEntry.fromJson(item as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return <HabitLogEntry>[];
    }
  }

  Future<List<RecoveryCheckIn>> _getRecoveryCheckIns() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_checkInsKey);
    if (raw == null || raw.isEmpty) {
      return <RecoveryCheckIn>[];
    }

    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .map((item) => RecoveryCheckIn.fromJson(item as Map<String, dynamic>))
          .toList()
        ..sort((a, b) => a.date.compareTo(b.date));
    } catch (_) {
      return <RecoveryCheckIn>[];
    }
  }

  Future<void> _saveHabits(List<HabitDefinition> habits) async {
    clearCache();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _habitsKey,
      jsonEncode(habits.map((habit) => habit.toJson()).toList()),
    );
    AwsBackupService.instance.scheduleSync();
  }

  Future<void> _saveHabitLogs(List<HabitLogEntry> logs) async {
    clearCache();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _habitLogsKey,
      jsonEncode(logs.map((entry) => entry.toJson()).toList()),
    );
    AwsBackupService.instance.scheduleSync();
  }

  Future<void> _saveRecoveryCheckIns(List<RecoveryCheckIn> checkIns) async {
    clearCache();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _checkInsKey,
      jsonEncode(checkIns.map((entry) => entry.toJson()).toList()),
    );
    AwsBackupService.instance.scheduleSync();
  }

  HabitLogEntry? _entryFor(
    List<HabitLogEntry> logs,
    String habitId,
    DateTime date,
  ) {
    for (final entry in logs) {
      if (entry.habitId == habitId && _isSameDay(entry.date, date)) {
        return entry;
      }
    }
    return null;
  }

  int _currentStreak(
    HabitDefinition habit,
    List<HabitLogEntry> logs,
    DateTime today,
  ) {
    var streak = 0;
    var cursor = _day(today);
    while (true) {
      if (habit.frequency == HabitFrequency.daily) {
        final count = _entryFor(logs, habit.id, cursor)?.completedCount ?? 0;
        if (count >= habit.targetCount) {
          streak++;
          cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
          continue;
        }
      } else {
        final weekStart = _startOfWeek(cursor);
        final weekDates = List<DateTime>.generate(
          7,
          (index) =>
              DateTime(weekStart.year, weekStart.month, weekStart.day + index),
        );
        final weeklyCount = weekDates.fold<int>(
          0,
          (sum, date) =>
              sum + (_entryFor(logs, habit.id, date)?.completedCount ?? 0),
        );
        if (weeklyCount >= habit.targetCount) {
          streak++;
          cursor = DateTime(weekStart.year, weekStart.month, weekStart.day - 1);
          continue;
        }
      }
      break;
    }
    return streak;
  }

  double _weeklyConsistency(
    HabitDefinition habit,
    List<HabitLogEntry> logs,
    DateTime today,
  ) {
    final start = DateTime(today.year, today.month, today.day - 6);
    if (habit.frequency == HabitFrequency.daily) {
      var completedDays = 0;
      for (var offset = 0; offset < 7; offset++) {
        final date = DateTime(start.year, start.month, start.day + offset);
        final count = _entryFor(logs, habit.id, date)?.completedCount ?? 0;
        if (count >= habit.targetCount) {
          completedDays++;
        }
      }
      return completedDays / 7;
    }

    final weekStart = _startOfWeek(today);
    final weekDates = List<DateTime>.generate(
      7,
      (index) =>
          DateTime(weekStart.year, weekStart.month, weekStart.day + index),
    );
    final count = weekDates.fold<int>(
      0,
      (sum, date) =>
          sum + (_entryFor(logs, habit.id, date)?.completedCount ?? 0),
    );
    return (count / habit.targetCount).clamp(0.0, 1.0);
  }

  List<HabitDefinition> _defaultHabits() {
    final now = DateTime.now();
    return <HabitDefinition>[
      HabitDefinition(
        id: 'habit_hydration',
        name: 'Hydration target',
        description:
            'Hit your fluid target before the day starts leaking quality.',
        frequency: HabitFrequency.daily,
        targetCount: 1,
        iconCodePoint: Icons.water_drop_rounded.codePoint,
        iconFontFamily: Icons.water_drop_rounded.fontFamily,
        colorValue: const Color(0xFF0EA5E9).toARGB32(),
        createdAt: now,
        isSystem: true,
      ),
      HabitDefinition(
        id: 'habit_sleep_routine',
        name: 'Sleep routine',
        description:
            'Protect bedtime consistency instead of chasing perfect nights.',
        frequency: HabitFrequency.daily,
        targetCount: 1,
        iconCodePoint: Icons.bedtime_rounded.codePoint,
        iconFontFamily: Icons.bedtime_rounded.fontFamily,
        colorValue: const Color(0xFF6366F1).toARGB32(),
        createdAt: now,
        isSystem: true,
      ),
      HabitDefinition(
        id: 'habit_mobility',
        name: 'Mobility reset',
        description:
            'Short movement hygiene to keep stiffness from stealing quality.',
        frequency: HabitFrequency.daily,
        targetCount: 1,
        iconCodePoint: Icons.self_improvement_rounded.codePoint,
        iconFontFamily: Icons.self_improvement_rounded.fontFamily,
        colorValue: const Color(0xFF22C55E).toARGB32(),
        createdAt: now,
        isSystem: true,
      ),
      HabitDefinition(
        id: 'habit_strength',
        name: 'Strength micro-dose',
        description: 'Keep foundational strength work alive every week.',
        frequency: HabitFrequency.weekly,
        targetCount: 2,
        iconCodePoint: Icons.fitness_center_rounded.codePoint,
        iconFontFamily: Icons.fitness_center_rounded.fontFamily,
        colorValue: const Color(0xFFF97316).toARGB32(),
        createdAt: now,
        isSystem: true,
      ),
    ];
  }

  DateTime _day(DateTime date) => DateTime(date.year, date.month, date.day);

  DateTime _startOfWeek(DateTime date) {
    return DateTime(date.year, date.month, date.day - (date.weekday - 1));
  }

  bool _isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }
}
