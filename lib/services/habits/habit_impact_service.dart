import 'dart:convert';
import 'package:flutter/material.dart';

import '../../models/habit_models.dart';
import '../../models/wellness_snapshot.dart';
import '../../theme/app_theme.dart';
import '../security/secure_storage_service.dart';

/// Single morning check-in entry recording the 5 rapid lifestyle habits.
class HabitCheckInEntry {
  const HabitCheckInEntry({
    required this.date,
    this.caffeineAfter14 = false,
    this.alcoholEvening = false,
    this.magnesiumSupplements = false,
    this.coldShower = false,
    this.lateScreens = false,
  });

  final DateTime date;
  final bool caffeineAfter14;
  final bool alcoholEvening;
  final bool magnesiumSupplements;
  final bool coldShower;
  final bool lateScreens;

  Map<String, dynamic> toJson() => {
    'date': date.toIso8601String().substring(0, 10),
    'caffeineAfter14': caffeineAfter14,
    'alcoholEvening': alcoholEvening,
    'magnesiumSupplements': magnesiumSupplements,
    'coldShower': coldShower,
    'lateScreens': lateScreens,
  };

  factory HabitCheckInEntry.fromJson(Map<String, dynamic> json) {
    return HabitCheckInEntry(
      date: DateTime.tryParse(json['date']?.toString() ?? '') ?? DateTime.now(),
      caffeineAfter14: json['caffeineAfter14'] as bool? ?? false,
      alcoholEvening: json['alcoholEvening'] as bool? ?? false,
      magnesiumSupplements: json['magnesiumSupplements'] as bool? ?? false,
      coldShower: json['coldShower'] as bool? ?? false,
      lateScreens: json['lateScreens'] as bool? ?? false,
    );
  }

  HabitCheckInEntry copyWith({
    DateTime? date,
    bool? caffeineAfter14,
    bool? alcoholEvening,
    bool? magnesiumSupplements,
    bool? coldShower,
    bool? lateScreens,
  }) {
    return HabitCheckInEntry(
      date: date ?? this.date,
      caffeineAfter14: caffeineAfter14 ?? this.caffeineAfter14,
      alcoholEvening: alcoholEvening ?? this.alcoholEvening,
      magnesiumSupplements: magnesiumSupplements ?? this.magnesiumSupplements,
      coldShower: coldShower ?? this.coldShower,
      lateScreens: lateScreens ?? this.lateScreens,
    );
  }
}

/// Correlation insight revealing how a specific habit shifts biometric recovery and HRV.
class HabitImpactReport {
  const HabitImpactReport({
    required this.habitKey,
    required this.title,
    required this.icon,
    required this.recoveryDeltaPercent,
    required this.hrvDeltaMs,
    required this.rhrDeltaBpm,
    required this.isPositive,
    required this.headline,
    required this.detail,
    required this.loggedDaysCount,
  });

  final String habitKey;
  final String title;
  final IconData icon;

  /// Shift in recovery score percentage (e.g. +8 or -17).
  final int recoveryDeltaPercent;

  /// Shift in HRV rMSSD in ms (e.g. +11 or -9).
  final int hrvDeltaMs;

  /// Shift in resting heart rate in bpm (e.g. -2 or +5).
  final int rhrDeltaBpm;

  /// True if the habit promotes autonomic recovery.
  final bool isPositive;

  /// Summary headline formatted like WHOOP insight.
  final String headline;

  /// Detailed physiological explanation.
  final String detail;

  /// Number of comparison samples.
  final int loggedDaysCount;

  Color get accentColor =>
      isPositive ? SovereignColors.recoveryEmerald : SovereignColors.alertCoral;
}

/// Service managing the 5-second rapid habit check-in and calculating biometric correlations.
class HabitImpactService {
  HabitImpactService._internal();

  static final HabitImpactService instance = HabitImpactService._internal();

  static const String _storageKey = 'whoop_habit_impact_checkins_v1';
  static List<HabitCheckInEntry>? _cachedCheckIns;
  static String? _cachedCheckInsRaw;

  void clearCache() {
    _cachedCheckIns = null;
    _cachedCheckInsRaw = null;
  }

  /// Saves today's 5-switch check-in.
  Future<void> saveCheckIn(HabitCheckInEntry entry) async {
    final all = await getCheckIns();

    final dateKey = _formatDateKey(entry.date);
    final index = all.indexWhere((e) => _formatDateKey(e.date) == dateKey);

    if (index >= 0) {
      all[index] = entry;
    } else {
      all.add(entry);
    }

    all.sort((a, b) => a.date.compareTo(b.date));

    final encoded = jsonEncode(all.map((e) => e.toJson()).toList());
    await SecureStorageService.instance.putAndPurgeLegacy(_storageKey, encoded);
    _cachedCheckIns = List<HabitCheckInEntry>.unmodifiable(all);
    _cachedCheckInsRaw = encoded;
  }

  /// Retrieves check-in for a specific date (or defaults to empty entry).
  Future<HabitCheckInEntry> getCheckInForDate(DateTime date) async {
    final all = await getCheckIns();
    final dateKey = _formatDateKey(date);

    for (final entry in all) {
      if (_formatDateKey(entry.date) == dateKey) {
        return entry;
      }
    }

    return HabitCheckInEntry(date: date);
  }

  /// Retrieves all recorded habit check-ins.
  Future<List<HabitCheckInEntry>> getCheckIns({
    bool seedIfEmpty = false,
  }) async {
    final storage = SecureStorageService.instance;
    final raw = await storage.getStringMigrated(_storageKey);

    if (raw == null || raw.isEmpty) {
      if (seedIfEmpty) {
        final seeded = _generateSeededHistory();
        final encoded = jsonEncode(seeded.map((e) => e.toJson()).toList());
        await storage.putAndPurgeLegacy(_storageKey, encoded);
        _cachedCheckIns = List<HabitCheckInEntry>.unmodifiable(seeded);
        _cachedCheckInsRaw = encoded;
        return seeded;
      }
      _cachedCheckIns = const [];
      _cachedCheckInsRaw = raw;
      return <HabitCheckInEntry>[];
    }

    if (_cachedCheckIns != null && _cachedCheckInsRaw == raw) {
      return List<HabitCheckInEntry>.from(_cachedCheckIns!);
    }

    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      final list =
          decoded
              .map(
                (item) =>
                    HabitCheckInEntry.fromJson(item as Map<String, dynamic>),
              )
              .toList()
            ..sort((a, b) => a.date.compareTo(b.date));
      _cachedCheckIns = List<HabitCheckInEntry>.unmodifiable(list);
      _cachedCheckInsRaw = raw;
      return List<HabitCheckInEntry>.from(list);
    } catch (_) {
      return <HabitCheckInEntry>[];
    }
  }

  /// Builds a date-keyed biometrics map from wearable daily summaries, falling
  /// back to subjective `RecoveryCheckIn` entries for non-wearable dates.
  /// When HRV is absent (`0`), callers should omit HRV delta claims.
  Map<String, ({int recovery, double hrv, double rhr})>
  buildExternalDailyBiometrics({
    required List<WellnessDailySummary> summaries,
    required List<RecoveryCheckIn> checkIns,
  }) {
    final map = <String, ({int recovery, double hrv, double rhr})>{};
    for (final summary in summaries) {
      if (summary.readinessScore <= 0 &&
          summary.hrv == null &&
          summary.restingHr == null) {
        continue;
      }
      map[_formatDateKey(summary.date)] = (
        recovery: summary.readinessScore,
        hrv: summary.hrv ?? 0,
        rhr: summary.restingHr ?? 0,
      );
    }
    for (final checkIn in checkIns) {
      final key = _formatDateKey(checkIn.date);
      map.putIfAbsent(
        key,
        () => (
          recovery: checkIn.readinessSignal,
          hrv: 0,
          rhr: checkIn.restingHr ?? 0,
        ),
      );
    }
    return map;
  }

  /// Calculates correlation impact reports across the 5 habits based on logged check-ins
  /// and associated daily biometric measurements.
  Future<List<HabitImpactReport>> computeImpactReports({
    Map<String, ({int recovery, double hrv, double rhr})>?
    externalDailyBiometrics,
  }) async {
    final checkIns = await getCheckIns();
    if (checkIns.length < 3) {
      return <HabitImpactReport>[];
    }

    final biometrics = externalDailyBiometrics;
    if (biometrics == null || biometrics.isEmpty) {
      return <HabitImpactReport>[];
    }

    final candidates = <HabitImpactReport?>[
      _analyzeHabit(
        habitKey: 'magnesium',
        title: 'Hořčík / Suplementy',
        icon: Icons.medication_liquid_rounded,
        checkIns: checkIns,
        biometrics: biometrics,
        predicate: (e) => e.magnesiumSupplements,
        positiveExplanation:
            'Podporuje syntézu GABA receptorů a uvolňuje svalové napětí. Prokazatelně prodlužuje hluboký spánek (SWS).',
      ),
      _analyzeHabit(
        habitKey: 'alcohol',
        title: 'Alkohol večer',
        icon: Icons.local_bar_rounded,
        checkIns: checkIns,
        biometrics: biometrics,
        predicate: (e) => e.alcoholEvening,
        invertLogic: true,
        positiveExplanation:
            'Blokuje REM spánek, dehydratuje tkáně a udržuje zvýšený noční srdeční tep (zvýšený sympatikus).',
      ),
      _analyzeHabit(
        habitKey: 'cold_shower',
        title: 'Studená sprcha / Otužování',
        icon: Icons.ac_unit_rounded,
        checkIns: checkIns,
        biometrics: biometrics,
        predicate: (e) => e.coldShower,
        positiveExplanation:
            'Aktivuje bloudivý nerv (vagus), snižuje systémové záněty po těžkém tréninku a urychluje adaptaci cévního řečiště.',
      ),
      _analyzeHabit(
        habitKey: 'caffeine',
        title: 'Kofein po 14:00',
        icon: Icons.coffee_rounded,
        checkIns: checkIns,
        biometrics: biometrics,
        predicate: (e) => e.caffeineAfter14,
        invertLogic: true,
        positiveExplanation:
            'Kofein má poločas rozpadu 5–7 hodin. Blokuje adenosinové receptory a zhoršuje nástup i kontinuitu hlubokého spánku.',
      ),
      _analyzeHabit(
        habitKey: 'screens',
        title: 'Modré světlo / Mobil v posteli',
        icon: Icons.smartphone_rounded,
        checkIns: checkIns,
        biometrics: biometrics,
        predicate: (e) => e.lateScreens,
        invertLogic: true,
        positiveExplanation:
            'Modré světlo potlačuje produkci melatoninu v epifýze. Prodlužuje latenci usnutí a narušuje cirkadiánní rytmus.',
      ),
    ];

    return candidates.whereType<HabitImpactReport>().toList();
  }

  HabitImpactReport? _analyzeHabit({
    required String habitKey,
    required String title,
    required IconData icon,
    required List<HabitCheckInEntry> checkIns,
    required Map<String, ({int recovery, double hrv, double rhr})> biometrics,
    required bool Function(HabitCheckInEntry) predicate,
    required String positiveExplanation,
    bool invertLogic = false,
  }) {
    final withHabit = <({int recovery, double hrv, double rhr})>[];
    final withoutHabit = <({int recovery, double hrv, double rhr})>[];

    for (final entry in checkIns) {
      final key = _formatDateKey(entry.date);
      final bio = biometrics[key];
      if (bio == null) continue;

      if (predicate(entry)) {
        withHabit.add(bio);
      } else {
        withoutHabit.add(bio);
      }
    }

    if (withHabit.isEmpty || withoutHabit.isEmpty) {
      return null;
    }

    final double avgRecWith =
        withHabit.map((e) => e.recovery).reduce((a, b) => a + b) /
        withHabit.length;
    final double avgRecWithout =
        withoutHabit.map((e) => e.recovery).reduce((a, b) => a + b) /
        withoutHabit.length;

    final hrvWithSamples = withHabit.where((e) => e.hrv > 0).toList();
    final hrvWithoutSamples = withoutHabit.where((e) => e.hrv > 0).toList();
    final hasHrvData =
        hrvWithSamples.isNotEmpty && hrvWithoutSamples.isNotEmpty;
    final int hrvDelta = hasHrvData
        ? ((hrvWithSamples.map((e) => e.hrv).reduce((a, b) => a + b) /
                      hrvWithSamples.length) -
                  (hrvWithoutSamples.map((e) => e.hrv).reduce((a, b) => a + b) /
                      hrvWithoutSamples.length))
              .round()
        : 0;

    final rhrWithSamples = withHabit.where((e) => e.rhr > 0).toList();
    final rhrWithoutSamples = withoutHabit.where((e) => e.rhr > 0).toList();
    final hasRhrData =
        rhrWithSamples.isNotEmpty && rhrWithoutSamples.isNotEmpty;
    final int rhrDelta = hasRhrData
        ? ((rhrWithSamples.map((e) => e.rhr).reduce((a, b) => a + b) /
                      rhrWithSamples.length) -
                  (rhrWithoutSamples.map((e) => e.rhr).reduce((a, b) => a + b) /
                      rhrWithoutSamples.length))
              .round()
        : 0;

    final int recDelta = (avgRecWith - avgRecWithout).round();

    final bool isPositive = recDelta > 0;
    final prefix = recDelta > 0 ? '+' : '';
    final hrvPrefix = hrvDelta > 0 ? '+' : '';
    final rhrPrefix = rhrDelta > 0 ? '+' : '';
    final dotEmoji = isPositive ? '🟢' : '🔴';

    final String headline;
    if (isPositive && hasHrvData) {
      headline =
          '$title: $dotEmoji $prefix$recDelta % k regeneraci ($hrvPrefix$hrvDelta ms HRV)';
    } else if (!isPositive && hasRhrData) {
      headline =
          '$title: $dotEmoji $prefix$recDelta % k regeneraci ($rhrPrefix$rhrDelta bpm klidový tep)';
    } else {
      headline = '$title: $dotEmoji $prefix$recDelta % k regeneraci';
    }

    return HabitImpactReport(
      habitKey: habitKey,
      title: title,
      icon: icon,
      recoveryDeltaPercent: recDelta,
      hrvDeltaMs: hrvDelta,
      rhrDeltaBpm: rhrDelta,
      isPositive: isPositive,
      headline: headline,
      detail: positiveExplanation,
      loggedDaysCount: checkIns.length,
    );
  }

  String _formatDateKey(DateTime date) =>
      date.toIso8601String().substring(0, 10);

  @visibleForTesting
  Future<void> seedForTesting() async {
    final seeded = _generateSeededHistory();
    await SecureStorageService.instance.putAndPurgeLegacy(
      _storageKey,
      jsonEncode(seeded.map((e) => e.toJson()).toList()),
    );
  }

  List<HabitCheckInEntry> _generateSeededHistory() {
    final now = DateTime.now();
    final list = <HabitCheckInEntry>[];

    for (int i = 14; i >= 0; i--) {
      final date = now.subtract(Duration(days: i));
      list.add(
        HabitCheckInEntry(
          date: date,
          caffeineAfter14: (i % 3 == 1),
          alcoholEvening: (i == 3 || i == 7 || i == 11),
          magnesiumSupplements: (i % 2 == 0),
          coldShower: (i % 3 == 0),
          lateScreens: (i % 4 == 1),
        ),
      );
    }

    return list;
  }

  @visibleForTesting
  Map<String, ({int recovery, double hrv, double rhr})> generateTestBiometrics(
    List<HabitCheckInEntry> checkIns,
  ) {
    final map = <String, ({int recovery, double hrv, double rhr})>{};

    for (final e in checkIns) {
      int recovery = 72;
      double hrv = 64.0;
      double rhr = 50.0;

      if (e.magnesiumSupplements) {
        recovery += 18;
        hrv += 15.0;
        rhr -= 3.0;
      }
      if (e.coldShower) {
        recovery += 10;
        hrv += 8.0;
        rhr -= 2.0;
      }
      if (e.alcoholEvening) {
        recovery -= 25;
        hrv -= 16.0;
        rhr += 6.0;
      }
      if (e.caffeineAfter14) {
        recovery -= 8;
        hrv -= 6.0;
        rhr += 2.0;
      }
      if (e.lateScreens) {
        recovery -= 8;
        hrv -= 6.0;
        rhr += 2.0;
      }

      map[_formatDateKey(e.date)] = (
        recovery: recovery.clamp(20, 98),
        hrv: hrv.clamp(35.0, 110.0),
        rhr: rhr.clamp(40.0, 75.0),
      );
    }

    return map;
  }
}
