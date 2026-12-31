import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../models/habit_models.dart';
import '../aws/aws_backup_service.dart';
import '../security/secure_storage_service.dart';

List<HabitLogEntry> _decodeHabitLogsIsolate(String raw) {
  final decoded = jsonDecode(raw) as List<dynamic>;
  return decoded
      .map((item) => HabitLogEntry.fromJson(item as Map<String, dynamic>))
      .toList(growable: false);
}

List<RecoveryCheckIn> _decodeRecoveryCheckInsIsolate(String raw) {
  final decoded = jsonDecode(raw) as List<dynamic>;
  return decoded
      .map((item) => RecoveryCheckIn.fromJson(item as Map<String, dynamic>))
      .toList(growable: false)
    ..sort((a, b) => a.date.compareTo(b.date));
}

String _encodeHabitLogsIsolate(List<HabitLogEntry> items) =>
    jsonEncode(items.map((entry) => entry.toJson()).toList(growable: false));

String _encodeRecoveryCheckInsIsolate(List<RecoveryCheckIn> items) =>
    jsonEncode(items.map((entry) => entry.toJson()).toList(growable: false));

class HabitService {
  static const String _habitsKey = 'habit_definitions_v1';
  static const String _habitLogsKey = 'habit_logs_v1';
  static const String _checkInsKey = 'recovery_checkins_v1';
  static const Duration _dashboardCacheTtl = Duration(seconds: 5);

  static HabitsDashboardSnapshot? _cachedDashboardSnapshot;
  static DateTime? _cachedDashboardAt;
  static Future<HabitsDashboardSnapshot>? _inFlightDashboard;
  static List<HabitDefinition>? _cachedHabits;
  static String? _cachedHabitsRaw;
  static List<HabitLogEntry>? _cachedLogs;
  static String? _cachedLogsRaw;
  static List<RecoveryCheckIn>? _cachedCheckIns;
  static String? _cachedCheckInsRaw;
  static int _cacheEpoch = 0;

  static void clearCache() {
    _cacheEpoch++;
    _cachedDashboardSnapshot = null;
    _cachedDashboardAt = null;
    _inFlightDashboard = null;
    _cachedHabits = null;
    _cachedHabitsRaw = null;
    _cachedLogs = null;
    _cachedLogsRaw = null;
    _cachedCheckIns = null;
    _cachedCheckInsRaw = null;
  }

  static void _invalidateDashboard() {
    _cachedDashboardSnapshot = null;
    _cachedDashboardAt = null;
    _inFlightDashboard = null;
  }

  static int _dayKey(DateTime date) =>
      date.year * 10000 + date.month * 100 + date.day;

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
    final countsByHabitAndDay = <String, Map<int, int>>{};
    for (final entry in logs) {
      countsByHabitAndDay.putIfAbsent(
        entry.habitId,
        () => <int, int>{},
      )[_dayKey(entry.date)] = entry.completedCount;
    }

    final progress = habits.map((habit) {
      final habitCounts = countsByHabitAndDay[habit.id];
      final todayCount = habitCounts?[_dayKey(today)] ?? 0;
      final weeklyConsistency = _weeklyConsistencyIndexed(
        habit,
        habitCounts,
        today,
      );
      final streak = _currentStreakIndexed(habit, habitCounts, today);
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
    final storage = SecureStorageService.instance;
    final raw = await storage.getStringMigrated(_habitsKey);
    if (raw == null || raw.isEmpty) {
      final defaults = _defaultHabits();
      final encoded = jsonEncode(
        defaults.map((habit) => habit.toJson()).toList(),
      );
      await storage.putAndPurgeLegacy(_habitsKey, encoded);
      _cachedHabits = List<HabitDefinition>.unmodifiable(defaults);
      _cachedHabitsRaw = encoded;
      return defaults;
    }
    if (_cachedHabits != null && _cachedHabitsRaw == raw) {
      return List<HabitDefinition>.from(_cachedHabits!);
    }

    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      final parsed = decoded
          .map((item) => HabitDefinition.fromJson(item as Map<String, dynamic>))
          .toList();
      _cachedHabits = List<HabitDefinition>.unmodifiable(parsed);
      _cachedHabitsRaw = raw;
      return List<HabitDefinition>.from(parsed);
    } catch (_) {
      final defaults = _defaultHabits();
      final encoded = jsonEncode(
        defaults.map((habit) => habit.toJson()).toList(),
      );
      await storage.putAndPurgeLegacy(_habitsKey, encoded);
      _cachedHabits = List<HabitDefinition>.unmodifiable(defaults);
      _cachedHabitsRaw = encoded;
      return defaults;
    }
  }

  Future<void> saveHabit(HabitDefinition habit) async {
    final epoch = _cacheEpoch;
    final habits = await getHabits();
    if (_cacheEpoch != epoch) return;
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
    final epoch = _cacheEpoch;
    final logs = await _getHabitLogs();
    if (_cacheEpoch != epoch) return;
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
    final epoch = _cacheEpoch;
    final checkIns = await _getRecoveryCheckIns();
    if (_cacheEpoch != epoch) return;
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
      sleepMinutes: checkIn.sleepMinutes,
      restingHr: checkIn.restingHr,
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
    final epoch = _cacheEpoch;
    final raw = await SecureStorageService.instance.getStringMigrated(
      _habitLogsKey,
    );
    if (raw == null || raw.isEmpty) {
      if (_cacheEpoch == epoch) {
        _cachedLogs = const [];
        _cachedLogsRaw = raw;
      }
      return <HabitLogEntry>[];
    }
    if (_cachedLogs != null && _cachedLogsRaw == raw) {
      return List<HabitLogEntry>.from(_cachedLogs!);
    }

    try {
      final parsed = raw.length >= 16384
          ? await compute(_decodeHabitLogsIsolate, raw)
          : _decodeHabitLogsIsolate(raw);
      if (_cacheEpoch == epoch) {
        _cachedLogs = List<HabitLogEntry>.unmodifiable(parsed);
        _cachedLogsRaw = raw;
      }
      return List<HabitLogEntry>.from(parsed);
    } catch (_) {
      return <HabitLogEntry>[];
    }
  }

  Future<List<RecoveryCheckIn>> _getRecoveryCheckIns() async {
    final epoch = _cacheEpoch;
    final raw = await SecureStorageService.instance.getStringMigrated(
      _checkInsKey,
    );
    if (raw == null || raw.isEmpty) {
      if (_cacheEpoch == epoch) {
        _cachedCheckIns = const [];
        _cachedCheckInsRaw = raw;
      }
      return <RecoveryCheckIn>[];
    }
    if (_cachedCheckIns != null && _cachedCheckInsRaw == raw) {
      return List<RecoveryCheckIn>.from(_cachedCheckIns!);
    }

    try {
      final parsed = raw.length >= 16384
          ? await compute(_decodeRecoveryCheckInsIsolate, raw)
          : _decodeRecoveryCheckInsIsolate(raw);
      if (_cacheEpoch == epoch) {
        _cachedCheckIns = List<RecoveryCheckIn>.unmodifiable(parsed);
        _cachedCheckInsRaw = raw;
      }
      return List<RecoveryCheckIn>.from(parsed);
    } catch (_) {
      return <RecoveryCheckIn>[];
    }
  }

  Future<void> _saveHabits(List<HabitDefinition> habits) async {
    _invalidateDashboard();
    final epoch = _cacheEpoch;
    final encoded = jsonEncode(habits.map((habit) => habit.toJson()).toList());
    if (_cacheEpoch != epoch) return;
    await SecureStorageService.instance.putAndPurgeLegacy(_habitsKey, encoded);
    if (_cacheEpoch != epoch) return;
    _cachedHabits = List<HabitDefinition>.unmodifiable(habits);
    _cachedHabitsRaw = encoded;
    AwsBackupService.instance.scheduleSync();
  }

  Future<void> _saveHabitLogs(List<HabitLogEntry> logs) async {
    _invalidateDashboard();
    final epoch = _cacheEpoch;
    final snapshot = List<HabitLogEntry>.from(logs, growable: false);
    final encoded = snapshot.length >= 30
        ? await compute(_encodeHabitLogsIsolate, snapshot)
        : _encodeHabitLogsIsolate(snapshot);
    if (_cacheEpoch != epoch) return;
    await SecureStorageService.instance.putAndPurgeLegacy(
      _habitLogsKey,
      encoded,
    );
    if (_cacheEpoch != epoch) return;
    _cachedLogs = List<HabitLogEntry>.unmodifiable(logs);
    _cachedLogsRaw = encoded;
    AwsBackupService.instance.scheduleSync();
  }

  Future<void> _saveRecoveryCheckIns(List<RecoveryCheckIn> checkIns) async {
    _invalidateDashboard();
    final epoch = _cacheEpoch;
    final sorted = List<RecoveryCheckIn>.from(checkIns)
      ..sort((a, b) => a.date.compareTo(b.date));
    final encoded = sorted.length >= 30
        ? await compute(_encodeRecoveryCheckInsIsolate, sorted)
        : _encodeRecoveryCheckInsIsolate(sorted);
    if (_cacheEpoch != epoch) return;
    await SecureStorageService.instance.putAndPurgeLegacy(
      _checkInsKey,
      encoded,
    );
    if (_cacheEpoch != epoch) return;
    _cachedCheckIns = List<RecoveryCheckIn>.unmodifiable(sorted);
    _cachedCheckInsRaw = encoded;
    AwsBackupService.instance.scheduleSync();
  }

  int _currentStreakIndexed(
    HabitDefinition habit,
    Map<int, int>? habitCounts,
    DateTime today,
  ) {
    if (habitCounts == null || habitCounts.isEmpty) return 0;
    var streak = 0;
    var cursor = _day(today);
    while (true) {
      if (habit.frequency == HabitFrequency.daily) {
        final count = habitCounts[_dayKey(cursor)] ?? 0;
        if (count >= habit.targetCount) {
          streak++;
          cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
          continue;
        }
      } else {
        final weekStart = _startOfWeek(cursor);
        var weeklyCount = 0;
        for (var index = 0; index < 7; index++) {
          final date = DateTime(
            weekStart.year,
            weekStart.month,
            weekStart.day + index,
          );
          weeklyCount += habitCounts[_dayKey(date)] ?? 0;
        }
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

  double _weeklyConsistencyIndexed(
    HabitDefinition habit,
    Map<int, int>? habitCounts,
    DateTime today,
  ) {
    if (habitCounts == null || habitCounts.isEmpty) return 0.0;
    final start = DateTime(today.year, today.month, today.day - 6);
    if (habit.frequency == HabitFrequency.daily) {
      var completedDays = 0;
      for (var offset = 0; offset < 7; offset++) {
        final date = DateTime(start.year, start.month, start.day + offset);
        final count = habitCounts[_dayKey(date)] ?? 0;
        if (count >= habit.targetCount) {
          completedDays++;
        }
      }
      return completedDays / 7;
    }

    final weekStart = _startOfWeek(today);
    var count = 0;
    for (var index = 0; index < 7; index++) {
      final date = DateTime(
        weekStart.year,
        weekStart.month,
        weekStart.day + index,
      );
      count += habitCounts[_dayKey(date)] ?? 0;
    }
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
