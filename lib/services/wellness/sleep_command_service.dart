import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/habit_models.dart';
import '../../models/sleep_command_models.dart';
import '../../models/wellness_snapshot.dart';
import '../habits/habit_service.dart';
import '../aws/aws_backup_service.dart';
import '../app_refresh_service.dart';
import '../../utils/formatters.dart';
import 'wellness_service.dart';

class SleepCommandService {
  SleepCommandService({
    WellnessService? wellnessService,
    HabitService? habitService,
  }) : _wellnessService = wellnessService ?? WellnessService.instance,
       _habitService = habitService ?? HabitService();

  static const String _settingsKey = 'sleep_command_settings_v1';

  final WellnessService _wellnessService;
  final HabitService _habitService;

  static SleepCommandSnapshot? _cachedSnapshot;
  static DateTime? _cachedAt;
  static Future<SleepCommandSnapshot>? _inFlightBuild;
  static const Duration _cacheTtl = Duration(seconds: 60);
  static int _cacheEpoch = 0;

  static void clearCache() {
    _cacheEpoch++;
    _cachedSnapshot = null;
    _cachedAt = null;
    _inFlightBuild = null;
  }

  Future<SleepCommandSnapshot> build({bool forceRefresh = false}) {
    if (!forceRefresh &&
        _cachedSnapshot != null &&
        _cachedAt != null &&
        DateTime.now().difference(_cachedAt!) < _cacheTtl) {
      return Future.value(_cachedSnapshot!);
    }
    if (!forceRefresh && _inFlightBuild != null) {
      return _inFlightBuild!;
    }
    final epoch = _cacheEpoch;
    final future = _computeBuild()
        .then((snapshot) {
          if (epoch == _cacheEpoch) {
            _cachedSnapshot = snapshot;
            _cachedAt = DateTime.now();
          }
          return snapshot;
        })
        .whenComplete(() {
          if (epoch == _cacheEpoch) {
            _inFlightBuild = null;
          }
        });
    _inFlightBuild = future;
    return future;
  }

  Future<SleepCommandSnapshot> _computeBuild() async {
    final settingsFuture = loadSettings();
    final snapshotFuture = _wellnessService.getSnapshot();
    final habitsFuture = _habitService.getDashboardSnapshot();
    await Future.wait([settingsFuture, snapshotFuture, habitsFuture]);
    final settings = await settingsFuture;
    final snapshot = await snapshotFuture;
    final habits = await habitsFuture;
    final latestCheckIn = habits.latestCheckIn;

    final targetBedtimeMinutes = _targetBedtime(
      targetWakeMinutes: settings.targetWakeMinutes,
      recommendedSleepMinutes: snapshot.sleepNeed.recommendedMinutes,
    );
    final protectionScore = _nextDayProtectionScore(
      snapshot: snapshot,
      checkIn: latestCheckIn,
      flexibilityMinutes: settings.flexibilityMinutes,
    );

    final sleepScore =
        ((snapshot.readinessScore * 0.22) +
                (math.max(0, 100 - snapshot.sleepNeed.debtAdjustmentMinutes) *
                    0.24) +
                ((100 -
                        snapshot.sleepCoach.regularityGapMinutes.clamp(
                          0,
                          120,
                        )) *
                    0.26) +
                (protectionScore * 0.28))
            .round()
            .clamp(0, 100);

    final metrics = <SleepCommandMetric>[
      SleepCommandMetric(
        label: 'Bedtime precision',
        value:
            '${(100 - snapshot.sleepCoach.regularityGapMinutes.clamp(0, 100)).round()}',
        unit: '/100',
        status: snapshot.sleepCoach.regularityGapMinutes <= 35
            ? 'Tight'
            : snapshot.sleepCoach.regularityGapMinutes <= 60
            ? 'Loose'
            : 'Drifting',
        summary:
            'Better than a basic sleep score, this shows how dependable your nightly timing is before debt piles up.',
        progress:
            ((100 - snapshot.sleepCoach.regularityGapMinutes.clamp(0, 100)) /
                    100)
                .clamp(0.0, 1.0),
        accent: const Color(0xFF38BDF8),
      ),
      SleepCommandMetric(
        label: 'Sleep debt pressure',
        value: '${snapshot.sleepNeed.debtAdjustmentMinutes}',
        unit: 'min',
        status: snapshot.sleepNeed.debtAdjustmentMinutes <= 45
            ? 'Light'
            : snapshot.sleepNeed.debtAdjustmentMinutes <= 110
            ? 'Building'
            : 'Heavy',
        summary:
            'Makes the hidden cost of recent under-sleep obvious before it spills into readiness and mood.',
        progress:
            (1 -
            (snapshot.sleepNeed.debtAdjustmentMinutes / 180).clamp(0.0, 1.0)),
        accent: const Color(0xFFF97316),
      ),
      SleepCommandMetric(
        label: 'Wake anchor',
        value: _formatMinutesOfDay(settings.targetWakeMinutes),
        unit: '',
        status: '${settings.flexibilityMinutes} min window',
        summary:
            'The product uses one wake anchor to coordinate bedtime, flexibility, and next-day protection instead of treating sleep as isolated nights.',
        progress: 0.82,
        accent: const Color(0xFF14B8A6),
      ),
      SleepCommandMetric(
        label: 'Next-day protection',
        value: '$protectionScore',
        unit: '/100',
        status: protectionScore >= 78
            ? 'Protected'
            : protectionScore >= 60
            ? 'Needs guarding'
            : 'Exposed',
        summary:
            'This predicts how much tomorrow is at risk if tonight gets messy, which is far more useful than grading sleep after the fact.',
        progress: protectionScore / 100,
        accent: const Color(0xFFA855F7),
      ),
    ];

    final scheduleCards = <SleepScheduleCard>[
      SleepScheduleCard(
        title: 'Ideal bedtime',
        primaryValue: _formatMinutesOfDay(targetBedtimeMinutes),
        secondaryValue:
            'Wake ${_formatMinutesOfDay(settings.targetWakeMinutes)}',
        summary:
            'Built from sleep need, your chosen wake anchor, and a protection-first philosophy instead of a generic 8-hour rule.',
        accent: const Color(0xFF38BDF8),
      ),
      SleepScheduleCard(
        title: 'Smart wake window',
        primaryValue:
            '${_formatMinutesOfDay(settings.targetWakeMinutes - settings.flexibilityMinutes)} - ${_formatMinutesOfDay(settings.targetWakeMinutes + settings.flexibilityMinutes)}',
        secondaryValue: '${settings.flexibilityMinutes} min flexibility',
        summary:
            'A wake range is easier to sustain than one rigid minute, but still disciplined enough to protect circadian stability.',
        accent: const Color(0xFF14B8A6),
      ),
      SleepScheduleCard(
        title: 'Recovery runway tonight',
        primaryValue: _formatDuration(snapshot.sleepNeed.recommendedMinutes),
        secondaryValue:
            '${snapshot.sleepNeed.label} • debt ${snapshot.sleepNeed.debtAdjustmentMinutes} min',
        summary:
            'Shows what the night needs to buy back, not just how long you happened to sleep last time.',
        accent: const Color(0xFF22C55E),
      ),
    ];

    final protectionCards = _buildProtectionCards(
      snapshot: snapshot,
      checkIn: latestCheckIn,
      protectionScore: protectionScore,
    );

    return SleepCommandSnapshot(
      sleepScore: sleepScore,
      sleepLabel: sleepScore >= 80
          ? 'Sleep System Locked'
          : sleepScore >= 62
          ? 'Sleep System Buildable'
          : 'Needs Night Protection',
      sleepSummary: _summary(
        snapshot: snapshot,
        score: sleepScore,
        protectionScore: protectionScore,
      ),
      targetBedtimeMinutes: targetBedtimeMinutes,
      targetWakeMinutes: settings.targetWakeMinutes,
      flexibilityMinutes: settings.flexibilityMinutes,
      nextDayProtectionScore: protectionScore,
      metrics: metrics,
      scheduleCards: scheduleCards,
      protectionCards: protectionCards,
    );
  }

  Future<SleepCommandSettings> loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_settingsKey);
    if (raw == null || raw.isEmpty) {
      return const SleepCommandSettings(
        targetWakeMinutes: 7 * 60,
        flexibilityMinutes: 20,
      );
    }

    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return SleepCommandSettings(
        targetWakeMinutes:
            (decoded['targetWakeMinutes'] as num?)?.toInt() ?? 7 * 60,
        flexibilityMinutes:
            (decoded['flexibilityMinutes'] as num?)?.toInt() ?? 20,
      );
    } catch (_) {
      return const SleepCommandSettings(
        targetWakeMinutes: 7 * 60,
        flexibilityMinutes: 20,
      );
    }
  }

  Future<void> saveSettings(SleepCommandSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _settingsKey,
      jsonEncode(<String, dynamic>{
        'targetWakeMinutes': settings.targetWakeMinutes,
        'flexibilityMinutes': settings.flexibilityMinutes,
      }),
    );
    clearCache();
    AppRefreshService.instance.bump(domains: const {RefreshDomain.sleep});
    AwsBackupService.instance.scheduleSync();
  }

  List<SleepProtectionCard> _buildProtectionCards({
    required WellnessSnapshot snapshot,
    required RecoveryCheckIn? checkIn,
    required int protectionScore,
  }) {
    final cards = <SleepProtectionCard>[
      SleepProtectionCard(
        title: protectionScore >= 75
            ? 'Tomorrow looks protected'
            : 'Tomorrow is easy to damage tonight',
        summary: protectionScore >= 75
            ? 'If you keep the evening disciplined, tomorrow should inherit freshness instead of cleanup duty.'
            : 'Tonight matters more than usual. Sleep debt, irregularity, or stress are making tomorrow more fragile than it looks.',
        accent: protectionScore >= 75
            ? const Color(0xFF22C55E)
            : const Color(0xFFF97316),
        positive: protectionScore >= 75,
      ),
      SleepProtectionCard(
        title: 'Bedtime drift control',
        summary: snapshot.sleepCoach.regularityGapMinutes <= 35
            ? 'Your current timing is stable enough that preserving the routine is probably worth more than chasing hacks.'
            : 'The biggest easy win is tightening bedtime drift. Your body is paying a timing tax before it even starts paying a duration tax.',
        accent: snapshot.sleepCoach.regularityGapMinutes <= 35
            ? const Color(0xFF38BDF8)
            : const Color(0xFFEF4444),
        positive: snapshot.sleepCoach.regularityGapMinutes <= 35,
      ),
    ];

    if (checkIn != null) {
      cards.add(
        SleepProtectionCard(
          title: 'Subjective recovery pressure',
          summary: checkIn.sleepQuality >= 4 && checkIn.stress <= 2
              ? 'Your self-check suggests the system can actually convert a good night into a better tomorrow.'
              : 'The self-check shows that stress or poor recent sleep quality may blunt tomorrow even if tonight is decent. Protect the evening harder.',
          accent: checkIn.sleepQuality >= 4 && checkIn.stress <= 2
              ? const Color(0xFF22C55E)
              : const Color(0xFFA855F7),
          positive: checkIn.sleepQuality >= 4 && checkIn.stress <= 2,
        ),
      );
    }

    return cards;
  }

  int _nextDayProtectionScore({
    required WellnessSnapshot snapshot,
    required RecoveryCheckIn? checkIn,
    required int flexibilityMinutes,
  }) {
    final debtScore =
        100 - snapshot.sleepNeed.debtAdjustmentMinutes.clamp(0, 150);
    final regularityScore =
        100 - snapshot.sleepCoach.regularityGapMinutes.clamp(0, 100);
    final flexibilityScore = 100 - (flexibilityMinutes - 20).abs().clamp(0, 40);
    final subjectiveScore = checkIn == null
        ? 68
        : (((checkIn.sleepQuality + checkIn.energy + checkIn.mood) -
                          (checkIn.stress + checkIn.soreness)) *
                      10 +
                  50)
              .clamp(0, 100);

    return ((debtScore * 0.34) +
            (regularityScore * 0.28) +
            (flexibilityScore * 0.10) +
            (subjectiveScore * 0.28))
        .round()
        .clamp(0, 100);
  }

  int _targetBedtime({
    required int targetWakeMinutes,
    required int recommendedSleepMinutes,
  }) {
    final bedtime = targetWakeMinutes - recommendedSleepMinutes;
    return bedtime < 0 ? bedtime + (24 * 60) : bedtime;
  }

  String _summary({
    required WellnessSnapshot snapshot,
    required int score,
    required int protectionScore,
  }) {
    if (score >= 80) {
      return 'Excellent sleep consistency. Your circadian rhythm is well synchronized, supporting high physical readiness.';
    }
    if (protectionScore < 60) {
      return 'Elevated recovery debt detected. Prioritize an earlier bedtime to restore optimal physical and cognitive recovery.';
    }
    return 'Your sleep schedule is moderately consistent. Maintaining a fixed wake time will improve deep sleep efficiency and next-day recovery.';
  }

  String _formatMinutesOfDay(int totalMinutes) {
    final normalized = ((totalMinutes % (24 * 60)) + (24 * 60)) % (24 * 60);
    final hour = normalized ~/ 60;
    final minute = normalized % 60;
    final suffix = hour >= 12 ? 'PM' : 'AM';
    final displayHour = hour % 12 == 0 ? 12 : hour % 12;
    return '$displayHour:${minute.toString().padLeft(2, '0')} $suffix';
  }

  String _formatDuration(int minutes) =>
      RunCyraFormatters.formatCompactDuration(
        Duration(minutes: minutes),
        padMinutes: true,
        alwaysShowHours: true,
      );
}
