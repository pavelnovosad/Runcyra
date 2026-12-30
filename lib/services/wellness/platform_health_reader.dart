import '../crash_reporting_service.dart';
import '../privacy/privacy_consent_service.dart';
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:health/health.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/training_session.dart';

typedef HealthWorkoutWriterFn =
    Future<bool> Function({
      required HealthWorkoutActivityType activityType,
      required DateTime start,
      required DateTime end,
      int? totalEnergyBurned,
      HealthDataUnit totalEnergyBurnedUnit,
      int? totalDistance,
      HealthDataUnit totalDistanceUnit,
      String? title,
      RecordingMethod recordingMethod,
    });

class PlatformHealthReader {
  PlatformHealthReader._internal();
  static final PlatformHealthReader instance = PlatformHealthReader._internal();

  final Health _health = Health();
  bool _configured = false;

  static const String _platformAuthorizedKey = 'wellness_platform_authorized';
  static const String autoWriteWorkoutsKey = 'health_auto_write_workouts';
  static const Duration _healthTimeout = Duration(seconds: 3);

  @visibleForTesting
  HealthWorkoutWriterFn? workoutWriterOverride;

  @visibleForTesting
  Future<bool> Function()? healthConsentCheckerOverride;

  Future<bool> _hasHealthConsent() {
    final override = healthConsentCheckerOverride;
    if (override != null) return override();
    return PrivacyConsentService.instance.canSyncHealthData;
  }

  bool get isSupportedPlatform =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.android);

  bool get isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  bool get isIos => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  static const List<HealthDataType> wellnessSummaryTypes = <HealthDataType>[
    HealthDataType.STEPS,
    HealthDataType.SLEEP_SESSION,
    HealthDataType.SLEEP_ASLEEP,
    HealthDataType.SLEEP_LIGHT,
    HealthDataType.SLEEP_DEEP,
    HealthDataType.SLEEP_REM,
    HealthDataType.RESTING_HEART_RATE,
    HealthDataType.HEART_RATE_VARIABILITY_SDNN,
    HealthDataType.HEART_RATE_VARIABILITY_RMSSD,
    HealthDataType.RESPIRATORY_RATE,
    HealthDataType.EXERCISE_TIME,
    HealthDataType.WORKOUT,
  ];

  List<HealthDataType> get _readTypes => const <HealthDataType>[
    HealthDataType.STEPS,
    HealthDataType.SLEEP_SESSION,
    HealthDataType.SLEEP_ASLEEP,
    HealthDataType.SLEEP_LIGHT,
    HealthDataType.SLEEP_DEEP,
    HealthDataType.SLEEP_REM,
    HealthDataType.RESTING_HEART_RATE,
    HealthDataType.HEART_RATE,
    HealthDataType.HEART_RATE_VARIABILITY_SDNN,
    HealthDataType.HEART_RATE_VARIABILITY_RMSSD,
    HealthDataType.RESPIRATORY_RATE,
    HealthDataType.EXERCISE_TIME,
    HealthDataType.WORKOUT,
    HealthDataType.ACTIVE_ENERGY_BURNED,
  ];

  List<HealthDataType> get _supportedReadTypes {
    final platformTypes = isIos ? dataTypeKeysIOS : dataTypeKeysAndroid;
    return _readTypes.where(platformTypes.contains).toList();
  }

  List<HealthDataAccess> get _readPermissions => _supportedReadTypes
      .map(
        (type) =>
            (type == HealthDataType.WORKOUT ||
                type == HealthDataType.ACTIVE_ENERGY_BURNED)
            ? HealthDataAccess.READ_WRITE
            : HealthDataAccess.READ,
      )
      .toList(growable: false);

  @visibleForTesting
  List<HealthDataAccess> permissionsForTypes(List<HealthDataType> types) =>
      types
          .map(
            (type) =>
                (type == HealthDataType.WORKOUT ||
                    type == HealthDataType.ACTIVE_ENERGY_BURNED)
                ? HealthDataAccess.READ_WRITE
                : HealthDataAccess.READ,
          )
          .toList(growable: false);

  Future<void> ensureConfigured() async {
    if (_configured || !isSupportedPlatform) {
      return;
    }
    try {
      await _health.configure().timeout(_healthTimeout);
      if (isAndroid) {
        await _health.getHealthConnectSdkStatus().timeout(_healthTimeout);
      }
      _configured = true;
    } catch (e) {
      debugPrint('[PlatformHealthReader] ensureConfigured failed: $e');
    }
  }

  Future<bool> hasPlatformAccess() async {
    if (!isSupportedPlatform) {
      return false;
    }

    try {
      if (isAndroid &&
          !(await _health.isHealthConnectAvailable().timeout(
            _healthTimeout,
            onTimeout: () => false,
          ))) {
        return false;
      }
    } catch (_) {
      return false;
    }

    if (isIos) {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_platformAuthorizedKey) ?? false;
    }

    try {
      final permissions = await _health
          .hasPermissions(_supportedReadTypes, permissions: _readPermissions)
          .timeout(_healthTimeout, onTimeout: () => false);
      return permissions ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<List<HealthDataPoint>> readHealthPoints({
    required DateTime start,
    required DateTime end,
    List<HealthDataType>? types,
  }) async {
    if (!(await _hasHealthConsent())) {
      return const <HealthDataPoint>[];
    }
    final targetTypes = types == null
        ? _supportedReadTypes
        : types.where(_supportedReadTypes.contains).toList(growable: false);
    if (targetTypes.isEmpty) {
      return const <HealthDataPoint>[];
    }
    final batches = await Future.wait(
      targetTypes.map(
        (type) => _readHealthType(type: type, start: start, end: end),
      ),
    );
    final points = <HealthDataPoint>[for (final batch in batches) ...batch];

    final unique = <_HealthPointKey, HealthDataPoint>{};
    for (final point in points) {
      unique[_HealthPointKey(
            type: point.type,
            uuid: point.uuid,
            fromMs: point.dateFrom.millisecondsSinceEpoch,
            toMs: point.dateTo.millisecondsSinceEpoch,
            sourceId: point.sourceId,
            value: point.value,
          )] =
          point;
    }
    return unique.values.toList();
  }

  /// Raw heart-rate samples recorded by the platform between [start] and [end].
  ///
  /// Used to backfill the heart-rate stream of activities recorded inside the
  /// app, which has no sensor of its own.
  Future<List<HealthDataPoint>> readHeartRatePoints({
    required DateTime start,
    required DateTime end,
  }) async {
    if (!(await _hasHealthConsent())) {
      return const <HealthDataPoint>[];
    }
    if (!isSupportedPlatform) return const <HealthDataPoint>[];
    if (!_supportedReadTypes.contains(HealthDataType.HEART_RATE)) {
      return const <HealthDataPoint>[];
    }
    await ensureConfigured();
    return _readHealthType(
      type: HealthDataType.HEART_RATE,
      start: start,
      end: end,
    );
  }

  Future<List<HealthDataPoint>> _readHealthType({
    required HealthDataType type,
    required DateTime start,
    required DateTime end,
  }) async {
    try {
      if (isIos) {
        return await _health
            .getHealthDataFromTypes(
              types: <HealthDataType>[type],
              startTime: start,
              endTime: end,
            )
            .timeout(
              _healthTimeout,
              onTimeout: () => const <HealthDataPoint>[],
            );
      }

      return await _health
          .getHealthDataFromTypes(
            types: <HealthDataType>[type],
            startTime: start,
            endTime: end,
            recordingMethodsToFilter: isAndroid
                ? const <RecordingMethod>[RecordingMethod.automatic]
                : const <RecordingMethod>[],
          )
          .timeout(_healthTimeout, onTimeout: () => const <HealthDataPoint>[]);
    } catch (_) {
      return const <HealthDataPoint>[];
    }
  }

  Future<bool> isHealthConnectAvailable() async {
    if (!isAndroid) return false;
    try {
      return await _health.isHealthConnectAvailable().timeout(
        _healthTimeout,
        onTimeout: () => false,
      );
    } catch (_) {
      return false;
    }
  }

  Future<bool> requestPlatformAuthorization() async {
    try {
      await ensureConfigured();
      if (isAndroid) {
        await Permission.activityRecognition.request();
      }

      final authorized = await _health.requestAuthorization(
        _supportedReadTypes,
        permissions: _readPermissions,
      );

      if (authorized && isAndroid) {
        if (await _health.isHealthDataHistoryAvailable()) {
          await _health.requestHealthDataHistoryAuthorization();
        }
        if (await _health.isHealthDataInBackgroundAvailable()) {
          await _health.requestHealthDataInBackgroundAuthorization();
        }
      }

      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_platformAuthorizedKey, authorized);
      return authorized;
    } catch (e) {
      debugPrint(
        '[PlatformHealthReader] requestPlatformAuthorization error: $e',
      );
      return false;
    }
  }

  Future<void> setAuthorized(bool authorized) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_platformAuthorizedKey, authorized);
  }

  Future<void> revokeAuthorization() => setAuthorized(false);

  Future<void> installHealthConnect() async {
    if (isAndroid) {
      try {
        await _health.installHealthConnect();
      } catch (e, st) {
        unawaited(
          CrashReportingService.instance.recordError(
            e,
            st,
            reason: 'platform_health_reader_error',
          ),
        );
      }
    }
  }

  Future<bool> isAutoWriteWorkoutsEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(autoWriteWorkoutsKey) ?? true;
  }

  Future<void> setAutoWriteWorkoutsEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(autoWriteWorkoutsKey, enabled);
  }

  static HealthWorkoutActivityType mapWorkoutActivityType(
    ActivityType type, {
    bool isIos = true,
  }) {
    switch (type) {
      case ActivityType.running:
      case ActivityType.trailRunning:
      case ActivityType.treadmill:
        return HealthWorkoutActivityType.RUNNING;
      case ActivityType.walking:
        return HealthWorkoutActivityType.WALKING;
      case ActivityType.hiking:
        return HealthWorkoutActivityType.HIKING;
      case ActivityType.cycling:
      case ActivityType.mountainBiking:
        return HealthWorkoutActivityType.BIKING;
      case ActivityType.swimming:
        return HealthWorkoutActivityType.SWIMMING;
      case ActivityType.rowing:
        return HealthWorkoutActivityType.ROWING;
      case ActivityType.elliptical:
        return HealthWorkoutActivityType.ELLIPTICAL;
      case ActivityType.skiing:
        return HealthWorkoutActivityType.DOWNHILL_SKIING;
      case ActivityType.snowboarding:
        return HealthWorkoutActivityType.SNOWBOARDING;
      case ActivityType.skating:
        return HealthWorkoutActivityType.SKATING;
      case ActivityType.soccer:
        return HealthWorkoutActivityType.SOCCER;
      case ActivityType.strengthTraining:
        return isIos
            ? HealthWorkoutActivityType.TRADITIONAL_STRENGTH_TRAINING
            : HealthWorkoutActivityType.STRENGTH_TRAINING;
      case ActivityType.yoga:
        return HealthWorkoutActivityType.YOGA;
      case ActivityType.workout:
        return HealthWorkoutActivityType.HIGH_INTENSITY_INTERVAL_TRAINING;
      case ActivityType.other:
        return HealthWorkoutActivityType.OTHER;
    }
  }

  static int estimateEnergyBurnedKcal(TrainingSession session) {
    if (session.duration.inSeconds <= 0) return 0;
    final activeSeconds = session.movingTime.inSeconds > 0
        ? session.movingTime.inSeconds
        : session.duration.inSeconds;
    final activeMinutes = activeSeconds / 60.0;
    final distanceKm = session.distance;

    double rawKcal;
    switch (session.activityType) {
      case ActivityType.running:
      case ActivityType.trailRunning:
      case ActivityType.treadmill:
        rawKcal = distanceKm > 0 ? distanceKm * 65.0 : activeMinutes * 10.5;
      case ActivityType.walking:
      case ActivityType.hiking:
        rawKcal = distanceKm > 0 ? distanceKm * 44.0 : activeMinutes * 5.0;
      case ActivityType.cycling:
      case ActivityType.mountainBiking:
        rawKcal = distanceKm > 0 ? distanceKm * 28.0 : activeMinutes * 8.5;
      case ActivityType.swimming:
      case ActivityType.rowing:
      case ActivityType.workout:
        rawKcal = activeMinutes * 9.0;
      case ActivityType.yoga:
        rawKcal = activeMinutes * 3.5;
      case ActivityType.elliptical:
      case ActivityType.skiing:
      case ActivityType.snowboarding:
      case ActivityType.skating:
      case ActivityType.soccer:
      case ActivityType.strengthTraining:
      case ActivityType.other:
        rawKcal = activeMinutes * 6.5;
    }

    return rawKcal.round() < 1 ? 1 : rawKcal.round();
  }

  /// Writes a completed [TrainingSession] back to Apple HealthKit / Health Connect.
  Future<bool> writeWorkoutSession(
    TrainingSession session, {
    @visibleForTesting bool? platformSupportedOverride,
    @visibleForTesting bool? isIosOverride,
    @visibleForTesting bool? hasAccessOverride,
  }) async {
    if (!(await _hasHealthConsent())) {
      return false;
    }
    final supported = platformSupportedOverride ?? isSupportedPlatform;
    if (!supported) {
      return false;
    }
    if (session.duration.inSeconds <= 0) {
      return false;
    }
    if (!(await isAutoWriteWorkoutsEnabled())) {
      return false;
    }
    final authorized = hasAccessOverride ?? await hasPlatformAccess();
    if (!authorized) {
      return false;
    }

    try {
      if (platformSupportedOverride == null) {
        await ensureConfigured();
      }
      final effectiveIsIos = isIosOverride ?? isIos;
      final activityType = mapWorkoutActivityType(
        session.activityType,
        isIos: effectiveIsIos,
      );
      final start = session.dateTime;
      final end = start.add(session.duration);
      final totalDistanceMeters = session.distance > 0
          ? (session.distance * 1000).round()
          : null;
      final totalEnergyBurned = estimateEnergyBurnedKcal(session);
      final workoutTitle =
          (session.notes != null && session.notes!.trim().isNotEmpty)
          ? session.notes!.trim()
          : (session.activityTypeLabel ?? session.activityType.displayName);

      final writer = workoutWriterOverride ?? _health.writeWorkoutData;
      return await writer(
            activityType: activityType,
            start: start,
            end: end,
            totalEnergyBurned: totalEnergyBurned,
            totalEnergyBurnedUnit: HealthDataUnit.KILOCALORIE,
            totalDistance: totalDistanceMeters,
            totalDistanceUnit: HealthDataUnit.METER,
            title: workoutTitle,
            recordingMethod: RecordingMethod.automatic,
          )
          .then<bool>((value) => value)
          .timeout(_healthTimeout, onTimeout: () => false);
    } catch (e) {
      debugPrint('[PlatformHealthReader] writeWorkoutSession error: $e');
      return false;
    }
  }
}

class _HealthPointKey {
  const _HealthPointKey({
    required this.type,
    required this.uuid,
    required this.fromMs,
    required this.toMs,
    required this.sourceId,
    required this.value,
  });

  final HealthDataType type;
  final String uuid;
  final int fromMs;
  final int toMs;
  final String sourceId;
  final Object? value;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is _HealthPointKey &&
            other.type == type &&
            other.uuid == uuid &&
            other.fromMs == fromMs &&
            other.toMs == toMs &&
            other.sourceId == sourceId &&
            other.value == value);
  }

  @override
  int get hashCode => Object.hash(type, uuid, fromMs, toMs, sourceId, value);
}
