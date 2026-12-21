import 'dart:async';

import 'package:flutter/material.dart';

import '../../models/training_session.dart';
import '../../models/user_profile.dart';
import '../../models/widget_studio_models.dart';
import '../native_surface_export_service.dart';
import '../training/training_service.dart';
import '../training/volume_goal_service.dart';
import 'watch_connectivity_service.dart';

@immutable
class WidgetKitSnapshot {
  const WidgetKitSnapshot({
    required this.weeklyVolumes,
    required this.weeklyDistanceKm,
    required this.recoveryScore,
    required this.presets,
  });

  final List<double> weeklyVolumes;
  final double weeklyDistanceKm;
  final int? recoveryScore;
  final List<WidgetSurfacePreset> presets;
}

/// Synchronizes real athlete telemetry into iOS WidgetKit AppGroup storage
/// in the background after workout saves and Today dashboard refreshes.
class WidgetKitSyncService {
  WidgetKitSyncService._internal();
  static final WidgetKitSyncService instance = WidgetKitSyncService._internal();

  static const Duration _minSyncInterval = Duration(seconds: 2);
  DateTime? _lastSyncAt;
  Future<void>? _inFlightSync;
  int _cacheEpoch = 0;

  void clearCache() {
    _cacheEpoch++;
    _lastSyncAt = null;
    _inFlightSync = null;
  }

  @visibleForTesting
  void resetThrottleForTesting() {
    clearCache();
  }

  static DateTime _startOfIsoWeek(DateTime date) {
    final localDay = DateTime(date.year, date.month, date.day);
    return localDay.subtract(Duration(days: localDay.weekday - 1));
  }

  static String _formatPace(double paceSecondsPerKm) {
    final totalSeconds = paceSecondsPerKm.round();
    final mins = totalSeconds ~/ 60;
    final secs = totalSeconds % 60;
    return '$mins:${secs.toString().padLeft(2, '0')}';
  }

  static WidgetKitSnapshot buildSnapshot({
    required UserProfile profile,
    required List<TrainingSession> sessions,
    int? recoveryScore,
    double? weeklyGoalKm,
    DateTime? now,
  }) {
    final current = now ?? DateTime.now();
    final weekStart = _startOfIsoWeek(current);
    final weekEnd = weekStart.add(const Duration(days: 7));

    final weeklyVolumes = List<double>.filled(7, 0.0);
    for (final session in sessions) {
      final localDate = session.dateTime.toLocal();
      if (!localDate.isBefore(weekStart) && localDate.isBefore(weekEnd)) {
        final dayIdx = (localDate.weekday - 1).clamp(0, 6);
        final dist = session.distance.isFinite && session.distance > 0
            ? session.distance
            : 0.0;
        weeklyVolumes[dayIdx] += dist;
      }
    }

    final roundedVolumes = weeklyVolumes
        .map((d) => double.parse(d.toStringAsFixed(2)))
        .toList(growable: false);
    final weeklyDistanceKm = roundedVolumes.fold<double>(0.0, (a, b) => a + b);

    TrainingSession? latest;
    for (final session in sessions) {
      if (latest == null || session.dateTime.isAfter(latest.dateTime)) {
        latest = session;
      }
    }

    final String primaryMetric = sessions.isEmpty
        ? '— km'
        : '${weeklyDistanceKm.toStringAsFixed(1)} km';

    String secondaryMetric = 'Připraveno k běhu';
    if (latest != null &&
        latest.averagePaceSecondsPerKm != null &&
        latest.averagePaceSecondsPerKm! > 0 &&
        !latest.activityType.isCyclingLike) {
      secondaryMetric =
          'Tempo ${_formatPace(latest.averagePaceSecondsPerKm!)} /km';
    } else if (latest != null && latest.distance > 0) {
      secondaryMetric = 'Naposledy ${latest.distance.toStringAsFixed(1)} km';
    }

    final int? clampedRecovery = recoveryScore?.clamp(0, 100);
    final String priorityLabel = clampedRecovery == null
        ? (sessions.isEmpty ? 'ČEKÁ NA DATA' : 'AKTIVNÍ TÝDEN')
        : (clampedRecovery >= 67
              ? 'VYSOKÁ PŘIPRAVENOST'
              : (clampedRecovery >= 34 ? 'VYVÁŽENÁ ZÁTĚŽ' : 'REGENERAČNÍ DEN'));

    final String summary;
    if (weeklyGoalKm != null && weeklyGoalKm > 0) {
      final goalPct = ((weeklyDistanceKm / weeklyGoalKm) * 100).round();
      summary =
          'Cíl ${weeklyDistanceKm.toStringAsFixed(1)} / ${weeklyGoalKm.toStringAsFixed(0)} km ($goalPct %)';
    } else if (latest != null) {
      summary =
          'Poslední: ${latest.displayTitle} (${latest.distance.toStringAsFixed(1)} km)';
    } else {
      summary = 'Otevři RUNCYRA pro první trénink';
    }

    final homePreset = WidgetSurfacePreset(
      id: 'runcyra_home_summary',
      title: 'RunCyra Týden',
      family: SurfaceFamily.homeStack,
      primaryMetric: primaryMetric,
      secondaryMetric: secondaryMetric,
      summary: summary,
      priorityLabel: priorityLabel,
      accent: const Color(0xFF38BDF8),
    );

    final lockPreset = WidgetSurfacePreset(
      id: 'runcyra_lock_mini',
      title: 'RunCyra Lock',
      family: SurfaceFamily.lockMini,
      primaryMetric: clampedRecovery != null
          ? '$clampedRecovery%'
          : primaryMetric,
      secondaryMetric: secondaryMetric,
      summary: summary,
      priorityLabel: priorityLabel,
      accent: const Color(0xFF30D158),
    );

    return WidgetKitSnapshot(
      weeklyVolumes: roundedVolumes,
      weeklyDistanceKm: weeklyDistanceKm,
      recoveryScore: clampedRecovery,
      presets: <WidgetSurfacePreset>[homePreset, lockPreset],
    );
  }

  Future<void> syncFromLiveData({
    UserProfile? profile,
    List<TrainingSession>? sessions,
    int? recoveryScore,
    double? weeklyGoalKm,
    NativeSurfaceExportService? exporter,
    DateTime? now,
    bool force = false,
  }) async {
    final timestamp = now ?? DateTime.now();
    if (!force &&
        _lastSyncAt != null &&
        timestamp.difference(_lastSyncAt!) < _minSyncInterval) {
      return;
    }
    if (_inFlightSync != null && !force) {
      return _inFlightSync;
    }

    final epoch = _cacheEpoch;
    final future = _performSync(
      profile: profile,
      sessions: sessions,
      recoveryScore: recoveryScore,
      weeklyGoalKm: weeklyGoalKm,
      exporter: exporter,
      now: timestamp,
      epoch: epoch,
    );
    _inFlightSync = future;
    try {
      await future;
    } finally {
      if (epoch == _cacheEpoch && identical(_inFlightSync, future)) {
        _inFlightSync = null;
      }
    }
  }

  Future<void> syncAfterSessionSave({
    UserProfile? profile,
    List<TrainingSession>? sessions,
    int? recoveryScore,
    double? weeklyGoalKm,
    NativeSurfaceExportService? exporter,
  }) async {
    await syncFromLiveData(
      profile: profile,
      sessions: sessions,
      recoveryScore: recoveryScore,
      weeklyGoalKm: weeklyGoalKm,
      exporter: exporter,
      force: true,
    );
  }

  Future<void> _performSync({
    UserProfile? profile,
    List<TrainingSession>? sessions,
    int? recoveryScore,
    double? weeklyGoalKm,
    NativeSurfaceExportService? exporter,
    required DateTime now,
    required int epoch,
  }) async {
    try {
      final profileFuture = profile != null
          ? Future<UserProfile>.value(profile)
          : UserProfileService().getProfile();
      final sessionsFuture = sessions != null
          ? Future<List<TrainingSession>>.value(sessions)
          : TrainingService().getAllTrainingSessions();
      final goalFuture = weeklyGoalKm != null
          ? Future<double>.value(weeklyGoalKm)
          : const VolumeGoalService().load().then((g) => g.weeklyGoalKm);

      final resolvedProfile = await profileFuture;
      final resolvedSessions = await sessionsFuture;
      final resolvedWeeklyGoalKm = await goalFuture;
      if (epoch != _cacheEpoch) return;
      final snapshot = buildSnapshot(
        profile: resolvedProfile,
        sessions: resolvedSessions,
        recoveryScore: recoveryScore,
        weeklyGoalKm: resolvedWeeklyGoalKm,
        now: now,
      );
      await (exporter ?? NativeSurfaceExportService()).export(
        profile: resolvedProfile,
        presets: snapshot.presets,
        recoveryScore: snapshot.recoveryScore,
        weeklyVolumes: snapshot.weeklyVolumes,
      );
      if (epoch != _cacheEpoch) return;
      unawaited(
        WatchConnectivityService.instance.syncReadinessSnapshot(
          recoveryScore: snapshot.recoveryScore,
          weeklyDistanceKm: snapshot.weeklyDistanceKm,
          weeklyVolumes: snapshot.weeklyVolumes,
          priorityLabel: snapshot.presets.first.priorityLabel,
          summary: snapshot.presets.first.summary,
        ),
      );
      _lastSyncAt = now;
    } catch (e) {
      debugPrint('[WidgetKitSyncService] background sync skipped: $e');
    }
  }
}
