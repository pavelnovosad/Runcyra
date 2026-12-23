import 'dart:async';
import '../crash_reporting_service.dart';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/split_data.dart';
import '../../models/training_session.dart';
import '../security/secure_storage_service.dart';

/// Immutable crash-recovery snapshot of an active GPS recording session.
@immutable
class RecordingCheckpoint {
  const RecordingCheckpoint({
    required this.activityType,
    required this.startedAt,
    required this.savedAt,
    required this.activeElapsedSeconds,
    required this.distanceKm,
    required this.elevationGain,
    required this.elevationLoss,
    this.minElevation,
    this.maxElevation,
    this.maxSpeedKmh = 0.0,
    this.maxPowerWatts = 0.0,
    this.nextAutoSplitKm = 1.0,
    this.manualLapCount = 0,
    this.lastSplitElapsedSeconds = 0,
    this.lastSplitDistance = 0.0,
    this.lastSplitElevation = 0.0,
    this.route = const <LatLng>[],
    this.splits = const <Split>[],
  });

  static const int maxPersistedRoutePoints = 4000;
  static const Duration freshWindow = Duration(hours: 24);

  final ActivityType activityType;
  final DateTime startedAt;
  final DateTime savedAt;
  final int activeElapsedSeconds;
  final double distanceKm;
  final double elevationGain;
  final double elevationLoss;
  final double? minElevation;
  final double? maxElevation;
  final double maxSpeedKmh;
  final double maxPowerWatts;
  final double nextAutoSplitKm;
  final int manualLapCount;
  final int lastSplitElapsedSeconds;
  final double lastSplitDistance;
  final double lastSplitElevation;
  final List<LatLng> route;
  final List<Split> splits;

  bool isFreshAt(DateTime now) {
    final age = now.difference(savedAt);
    return age < freshWindow && !age.isNegative;
  }

  bool get isFresh => DateTime.now().difference(savedAt) < freshWindow;

  Map<String, dynamic> toJson() {
    final compactRoute = _downsampleRoute(route, maxPersistedRoutePoints);
    return <String, dynamic>{
      'v': 1,
      'activityType': activityType.storageKey,
      'startedAt': startedAt.toIso8601String(),
      'savedAt': savedAt.toIso8601String(),
      'activeElapsedSeconds': activeElapsedSeconds,
      'distanceKm': distanceKm,
      'elevationGain': elevationGain,
      'elevationLoss': elevationLoss,
      'minElevation': minElevation,
      'maxElevation': maxElevation,
      'maxSpeedKmh': maxSpeedKmh,
      'maxPowerWatts': maxPowerWatts,
      'nextAutoSplitKm': nextAutoSplitKm,
      'manualLapCount': manualLapCount,
      'lastSplitElapsedSeconds': lastSplitElapsedSeconds,
      'lastSplitDistance': lastSplitDistance,
      'lastSplitElevation': lastSplitElevation,
      'route': compactRoute
          .map((p) => <double>[p.latitude, p.longitude])
          .toList(growable: false),
      'splits': splits.map((s) => s.toJson()).toList(growable: false),
    };
  }

  static RecordingCheckpoint? tryFromJson(Map<String, dynamic> json) {
    try {
      final startedAtRaw = json['startedAt'] as String?;
      final savedAtRaw = json['savedAt'] as String?;
      if (startedAtRaw == null || savedAtRaw == null) return null;

      final startedAt = DateTime.tryParse(startedAtRaw);
      final savedAt = DateTime.tryParse(savedAtRaw);
      if (startedAt == null || savedAt == null) return null;

      final rawRoute = json['route'] as List<dynamic>? ?? const <dynamic>[];
      final parsedRoute = <LatLng>[];
      for (final point in rawRoute) {
        if (point is List && point.length >= 2) {
          final lat = (point[0] as num?)?.toDouble();
          final lon = (point[1] as num?)?.toDouble();
          if (lat != null && lon != null) {
            parsedRoute.add(LatLng(latitude: lat, longitude: lon));
          }
        } else if (point is Map) {
          final lat = (point['latitude'] as num?)?.toDouble();
          final lon = (point['longitude'] as num?)?.toDouble();
          if (lat != null && lon != null) {
            parsedRoute.add(LatLng(latitude: lat, longitude: lon));
          }
        }
      }

      final rawSplits = json['splits'] as List<dynamic>? ?? const <dynamic>[];
      final parsedSplits = <Split>[];
      for (final item in rawSplits) {
        if (item is Map<String, dynamic>) {
          parsedSplits.add(Split.fromJson(item));
        } else if (item is Map) {
          parsedSplits.add(Split.fromJson(Map<String, dynamic>.from(item)));
        }
      }

      return RecordingCheckpoint(
        activityType: ActivityTypeX.fromString(json['activityType'] as String?),
        startedAt: startedAt,
        savedAt: savedAt,
        activeElapsedSeconds:
            (json['activeElapsedSeconds'] as num?)?.toInt() ?? 0,
        distanceKm: (json['distanceKm'] as num?)?.toDouble() ?? 0.0,
        elevationGain: (json['elevationGain'] as num?)?.toDouble() ?? 0.0,
        elevationLoss: (json['elevationLoss'] as num?)?.toDouble() ?? 0.0,
        minElevation: (json['minElevation'] as num?)?.toDouble(),
        maxElevation: (json['maxElevation'] as num?)?.toDouble(),
        maxSpeedKmh: (json['maxSpeedKmh'] as num?)?.toDouble() ?? 0.0,
        maxPowerWatts: (json['maxPowerWatts'] as num?)?.toDouble() ?? 0.0,
        nextAutoSplitKm: (json['nextAutoSplitKm'] as num?)?.toDouble() ?? 1.0,
        manualLapCount: (json['manualLapCount'] as num?)?.toInt() ?? 0,
        lastSplitElapsedSeconds:
            (json['lastSplitElapsedSeconds'] as num?)?.toInt() ?? 0,
        lastSplitDistance:
            (json['lastSplitDistance'] as num?)?.toDouble() ?? 0.0,
        lastSplitElevation:
            (json['lastSplitElevation'] as num?)?.toDouble() ?? 0.0,
        route: List<LatLng>.unmodifiable(parsedRoute),
        splits: List<Split>.unmodifiable(parsedSplits),
      );
    } catch (e, st) {
      unawaited(
        CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'recording_checkpoint_try_from_json_failed',
        ),
      );
      return null;
    }
  }

  static List<LatLng> _downsampleRoute(List<LatLng> points, int maxPoints) {
    if (points.length <= maxPoints) return points;
    final result = <LatLng>[];
    final step = (points.length - 1) / (maxPoints - 1);
    for (var i = 0; i < maxPoints - 1; i++) {
      final index = (i * step).round().clamp(0, points.length - 1);
      result.add(points[index]);
    }
    result.add(points.last);
    return result;
  }
}

/// Persists in-progress recording state into [SecureStorageService] (encrypted
/// Hive box) so active workouts survive unexpected termination or iOS background
/// suspension without storing GPS coordinates in plaintext SharedPreferences.
class RecordingCheckpointStore {
  const RecordingCheckpointStore();

  static const String storageKey = 'active_recording_checkpoint_v1';
  static bool _legacyCleared = false;

  static const int _isolateDecodeThresholdBytes = 16384;

  static String _encodeCheckpointInIsolate(RecordingCheckpoint checkpoint) {
    return jsonEncode(checkpoint.toJson());
  }

  static RecordingCheckpoint? _decodeCheckpointInIsolate(String raw) {
    final decoded = jsonDecode(raw);
    if (decoded is! Map) return null;
    return RecordingCheckpoint.tryFromJson(Map<String, dynamic>.from(decoded));
  }

  Future<void> _removeLegacyPrefs() async {
    if (_legacyCleared) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.containsKey(storageKey)) {
        await prefs.remove(storageKey);
      }
      _legacyCleared = true;
    } catch (e, st) {
      unawaited(
        CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'recording_checkpoint_legacy_cleanup',
        ),
      );
    }
  }

  Future<void> save(
    RecordingCheckpoint checkpoint, {
    bool Function()? shouldAbort,
  }) async {
    try {
      if (shouldAbort?.call() == true) return;
      final secureStorage = SecureStorageService.instance;
      await secureStorage.init();
      if (shouldAbort?.call() == true) return;
      final encoded = checkpoint.route.length >= 200
          ? await compute(_encodeCheckpointInIsolate, checkpoint)
          : jsonEncode(checkpoint.toJson());
      if (shouldAbort?.call() == true) return;
      await secureStorage.put(storageKey, encoded);
      await _removeLegacyPrefs();
    } catch (e, st) {
      debugPrint('[RecordingCheckpointStore] save failed: $e');
      unawaited(
        CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'recording_checkpoint_save_failed',
        ),
      );
    }
  }

  Future<RecordingCheckpoint?> load({DateTime? now}) async {
    try {
      final secureStorage = SecureStorageService.instance;
      await secureStorage.init();
      var raw = secureStorage.getString(storageKey);
      if (raw == null || raw.isEmpty) {
        final prefs = await SharedPreferences.getInstance();
        final legacy = prefs.getString(storageKey);
        if (legacy != null && legacy.isNotEmpty) {
          raw = legacy;
          await secureStorage.put(storageKey, legacy);
          await prefs.remove(storageKey);
        }
      }
      if (raw == null || raw.isEmpty) return null;

      final RecordingCheckpoint? checkpoint;
      if (raw.length >= _isolateDecodeThresholdBytes) {
        checkpoint = await compute(_decodeCheckpointInIsolate, raw);
      } else {
        final decoded = jsonDecode(raw);
        if (decoded is! Map) {
          await clear();
          return null;
        }
        checkpoint = RecordingCheckpoint.tryFromJson(
          Map<String, dynamic>.from(decoded),
        );
      }
      if (checkpoint == null) {
        await clear();
        return null;
      }
      if (!checkpoint.isFreshAt(now ?? DateTime.now()) ||
          (checkpoint.distanceKm <= 0 &&
              checkpoint.activeElapsedSeconds < 5 &&
              checkpoint.route.isEmpty)) {
        await clear();
        return null;
      }

      final sanityDist = math.max(0.0, checkpoint.distanceKm);
      if (sanityDist != checkpoint.distanceKm) {
        await clear();
        return null;
      }
      return checkpoint;
    } catch (e, st) {
      unawaited(
        CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'recording_checkpoint_load_failed',
        ),
      );
      await clear();
      return null;
    }
  }

  Future<void> clear() async {
    try {
      await SecureStorageService.instance.remove(storageKey);
      await _removeLegacyPrefs();
    } catch (e, st) {
      unawaited(
        CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'recording_checkpoint_store_error',
        ),
      );
    }
  }
}
