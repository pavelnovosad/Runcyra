import '../../localization/app_strings.dart';
import '../crash_reporting_service.dart';
import '../privacy/privacy_consent_service.dart';
import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:health/health.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../models/wellness_snapshot.dart';
import '../../models/user_profile.dart';
import '../app_refresh_service.dart';
import '../garmin/garmin_auth_service.dart';
import '../garmin/garmin_service.dart';
import '../security/secure_storage_service.dart';
import 'platform_health_reader.dart';
import 'wellness_score_calculator.dart';

class WellnessConnectResult {
  const WellnessConnectResult({required this.success, required this.message});

  final bool success;
  final String message;
}

WellnessSnapshot _buildWellnessSnapshotIsolate(
  ({
    List<HealthDataPoint> points,
    List<String> detectedSources,
    DateTime now,
    UserProfile profile,
  })
  args,
) {
  return WellnessScoreCalculator.instance.buildSnapshotFromData(
    points: args.points,
    detectedSources: args.detectedSources,
    now: args.now,
    profile: args.profile,
  );
}

class WellnessService {
  WellnessService._internal();

  static final WellnessService instance = WellnessService._internal();

  static const String _lastDetectedSourcesKey =
      'wellness_last_detected_sources';
  static const String _annotationPrefix = 'wellness_day_annotation_';
  static const Duration _cacheTtl = Duration(minutes: 5);

  static const List<String> availableTags = <String>[
    'Alcohol',
    'Late meal',
    'Travel',
    'Illness',
    'Heavy training',
    'High stress',
    'Soreness',
    'Nap',
    'Good routine',
  ];

  List<String>? _detectedSourcesCache;
  WellnessSnapshot? _snapshotCache;
  DateTime? _snapshotCachedAt;
  Future<WellnessSnapshot>? _snapshotFuture;
  List<WellnessSourceInfo>? _sourcesCache;
  DateTime? _sourcesCachedAt;
  Future<List<WellnessSourceInfo>>? _sourcesFuture;
  final Map<String, WellnessDayAnnotation> _annotationCache =
      <String, WellnessDayAnnotation>{};

  /// Clears all cached wellness snapshots, sources, and annotations in memory.
  void clearCache() {
    _detectedSourcesCache = null;
    _snapshotCache = null;
    _snapshotCachedAt = null;
    _snapshotFuture = null;
    _sourcesCache = null;
    _sourcesCachedAt = null;
    _sourcesFuture = null;
    _annotationCache.clear();
  }

  Future<SharedPreferences> _prefs() {
    return SharedPreferences.getInstance();
  }

  final PlatformHealthReader _reader = PlatformHealthReader.instance;
  final WellnessScoreCalculator _calculator = WellnessScoreCalculator.instance;

  @visibleForTesting
  Future<bool> Function()? healthConsentCheckerOverride;

  Future<bool> _hasHealthConsent() {
    final override = healthConsentCheckerOverride;
    if (override != null) return override();
    return PrivacyConsentService.instance.canSyncHealthData;
  }

  WellnessSnapshot _consentDisabledSnapshot() {
    return _calculator.disconnectedSnapshot(
      title: 'Health sync is disabled in Privacy & Data'.tr(),
      summary:
          'Enable Health metrics consent in Privacy & Data to read recovery data from Apple Health or Health Connect.'
              .tr(),
    );
  }

  Future<WellnessSnapshot> getSnapshot({bool forceRefresh = false}) async {
    if (!(await _hasHealthConsent())) {
      _snapshotCache = null;
      _snapshotCachedAt = null;
      return _consentDisabledSnapshot();
    }
    if (!forceRefresh &&
        _snapshotCache != null &&
        _snapshotCachedAt != null &&
        DateTime.now().difference(_snapshotCachedAt!) < _cacheTtl) {
      return _snapshotCache!;
    }
    final inFlight = _snapshotFuture;
    if (inFlight != null) {
      return inFlight;
    }

    final future = _loadSnapshot();
    _snapshotFuture = future;
    try {
      final snapshot = await future;
      _snapshotCache = snapshot;
      _snapshotCachedAt = DateTime.now();
      return snapshot;
    } finally {
      if (identical(_snapshotFuture, future)) {
        _snapshotFuture = null;
      }
    }
  }

  Future<WellnessSnapshot> _loadSnapshot() async {
    if (!(await _hasHealthConsent())) {
      return _consentDisabledSnapshot();
    }
    final hasGarminDirect = GarminAuthService.instance.isConnected;
    final profile = await UserProfileService().getProfile();
    try {
      await _reader.ensureConfigured();
    } catch (_) {
      if (hasGarminDirect) {
        final now = DateTime.now();
        final dailySummaries = GarminService.instance
            .getWellnessDailySummaries();
        return _calculator.buildSnapshotFromData(
          points: const [],
          detectedSources: const ['Garmin'],
          now: now,
          profile: profile,
          customDailySummaries: dailySummaries,
        );
      }
      return _calculator.disconnectedSnapshot(
        title: 'Health data are unavailable right now',
        summary:
            'The wellness layer could not initialize the platform health service, so the app is falling back to a disconnected state.',
      );
    }

    if (!_reader.isSupportedPlatform) {
      if (hasGarminDirect) {
        final now = DateTime.now();
        final dailySummaries = GarminService.instance
            .getWellnessDailySummaries();
        return _calculator.buildSnapshotFromData(
          points: const [],
          detectedSources: const ['Garmin'],
          now: now,
          profile: profile,
          customDailySummaries: dailySummaries,
        );
      }
      return _calculator.disconnectedSnapshot(
        title: 'Mobile health sync is available on iPhone and Android only',
        summary:
            'Open the app on a phone to connect Apple Health or Health Connect and start pulling real recovery data.',
      );
    }

    final hasAccess = await _reader.hasPlatformAccess();
    if (!hasAccess && !_reader.isIos) {
      if (hasGarminDirect) {
        final now = DateTime.now();
        final dailySummaries = GarminService.instance
            .getWellnessDailySummaries();
        return _calculator.buildSnapshotFromData(
          points: const [],
          detectedSources: const ['Garmin'],
          now: now,
          profile: profile,
          customDailySummaries: dailySummaries,
        );
      }
      return _calculator.disconnectedSnapshot(
        title: _reader.isIos
            ? 'Connect Apple Health to unlock your recovery feed'
            : 'Connect Health Connect to unlock your recovery feed',
        summary:
            'Once permissions are granted, the app can read sleep, HRV, steps, resting heart rate, exercise time, and other recovery signals.',
      );
    }

    final now = DateTime.now();
    final start = now.subtract(const Duration(days: 35));

    try {
      final points = await _reader.readHealthPoints(
        start: start,
        end: now,
        types: PlatformHealthReader.wellnessSummaryTypes,
      );

      if (_reader.isIos && points.isNotEmpty) {
        final prefs = await _prefs();
        await prefs.setBool('wellness_platform_authorized', true);
      }

      final detectedSources = _detectSources(points);
      if (hasGarminDirect && !detectedSources.contains('Garmin')) {
        detectedSources.add('Garmin');
      }
      await _storeDetectedSources(detectedSources);

      if (points.length >= 200 && !(points.isEmpty && hasGarminDirect)) {
        return await compute(_buildWellnessSnapshotIsolate, (
          points: points,
          detectedSources: detectedSources,
          now: now,
          profile: profile,
        ));
      }
      return _calculator.buildSnapshotFromData(
        points: points,
        detectedSources: detectedSources,
        now: now,
        profile: profile,
        customDailySummaries: (points.isEmpty && hasGarminDirect)
            ? GarminService.instance.getWellnessDailySummaries()
            : null,
      );
    } catch (_) {
      if (hasGarminDirect) {
        final now = DateTime.now();
        final dailySummaries = GarminService.instance
            .getWellnessDailySummaries();
        return _calculator.buildSnapshotFromData(
          points: const [],
          detectedSources: const ['Garmin'],
          now: now,
          profile: profile,
          customDailySummaries: dailySummaries,
        );
      }
      return _calculator.disconnectedSnapshot(
        title: 'Health data are connected but not readable right now',
        summary:
            'This can happen if the phone is locked, the source app has not synced yet, or the selected watch has not written data into the system health store.',
      );
    }
  }

  Future<List<WellnessSourceInfo>> getSources() async {
    if (!(await _hasHealthConsent())) {
      _sourcesCache = null;
      _sourcesCachedAt = null;
      return _consentDisabledSources();
    }
    if (_sourcesCache != null &&
        _sourcesCachedAt != null &&
        DateTime.now().difference(_sourcesCachedAt!) < _cacheTtl) {
      return _sourcesCache!;
    }
    final inFlight = _sourcesFuture;
    if (inFlight != null) {
      return inFlight;
    }

    final future = _loadSources();
    _sourcesFuture = future;
    try {
      final sources = await future;
      _sourcesCache = sources;
      _sourcesCachedAt = DateTime.now();
      return sources;
    } finally {
      if (identical(_sourcesFuture, future)) {
        _sourcesFuture = null;
      }
    }
  }

  List<WellnessSourceInfo> _consentDisabledSources() {
    final hasGarminDirect = GarminAuthService.instance.isConnected;
    return <WellnessSourceInfo>[
      WellnessSourceInfo(
        type: WellnessSourceType.appleHealth,
        name: 'Apple Health',
        status: WellnessSourceStatus.partial,
        summary: 'Health sync is disabled in Privacy & Data'.tr(),
        detail:
            'Enable Health metrics consent in Privacy & Data to read recovery data from Apple Health or Health Connect.'
                .tr(),
        isConnected: false,
        isDetected: _reader.isIos,
      ),
      WellnessSourceInfo(
        type: WellnessSourceType.healthConnect,
        name: 'Health Connect',
        status: WellnessSourceStatus.partial,
        summary: 'Health sync is disabled in Privacy & Data'.tr(),
        detail:
            'Enable Health metrics consent in Privacy & Data to read recovery data from Apple Health or Health Connect.'
                .tr(),
        isConnected: false,
        isDetected: _reader.isAndroid,
      ),
      WellnessSourceInfo(
        type: WellnessSourceType.garmin,
        name: 'Garmin Connect',
        status: hasGarminDirect
            ? WellnessSourceStatus.available
            : WellnessSourceStatus.partial,
        summary: hasGarminDirect
            ? 'Garmin Connect je úspěšně připojen a synchronizuje wellness data.'
            : 'Health sync is disabled in Privacy & Data'.tr(),
        detail: hasGarminDirect
            ? 'Spánek, kroky, HRV a klidový tep se stahují přímo z vašeho účtu Garmin.'
            : 'Enable Health metrics consent in Privacy & Data to read recovery data from Apple Health or Health Connect.'
                  .tr(),
        isConnected: hasGarminDirect,
        isDetected: hasGarminDirect,
      ),
      const WellnessSourceInfo(
        type: WellnessSourceType.coros,
        name: 'COROS',
        status: WellnessSourceStatus.partial,
        summary: 'Waiting for platform health sync.',
        detail: 'Vendor feeds are resolved through the OS health layer.',
        isConnected: false,
        isDetected: false,
      ),
    ];
  }

  Future<List<WellnessSourceInfo>> _loadSources() async {
    if (!(await _hasHealthConsent())) {
      return _consentDisabledSources();
    }
    try {
      await _reader.ensureConfigured();
    } catch (_) {
      return _disconnectedSources();
    }

    var platformConnected = await _reader.hasPlatformAccess();
    if (_reader.isIos && !platformConnected) {
      final inFlightSnapshot = _snapshotFuture;
      if (inFlightSnapshot != null) {
        try {
          await inFlightSnapshot;
        } catch (e, st) {
          unawaited(
            CrashReportingService.instance.recordError(
              e,
              st,
              reason: 'wellness_service_error',
            ),
          );
        }
        platformConnected = await _reader.hasPlatformAccess();
      }
      if (!platformConnected) {
        try {
          final probe = await _reader.readHealthPoints(
            start: DateTime.now().subtract(const Duration(days: 7)),
            end: DateTime.now(),
            types: const <HealthDataType>[HealthDataType.STEPS],
          );
          if (probe.isNotEmpty) {
            platformConnected = true;
            final prefs = await _prefs();
            await prefs.setBool('wellness_platform_authorized', true);
          }
        } catch (e, st) {
          unawaited(
            CrashReportingService.instance.recordError(
              e,
              st,
              reason: 'wellness_service_error',
            ),
          );
        }
      }
    }
    final platformAvailable =
        _reader.isIos ||
        (_reader.isAndroid && await _reader.isHealthConnectAvailable());
    final detectedSources = await _loadDetectedSources();
    final hasGarminDirect = GarminAuthService.instance.isConnected;
    final hasGarmin =
        detectedSources.any((source) => _matchesVendor(source, 'garmin')) ||
        hasGarminDirect;
    final hasCoros = detectedSources.any(
      (source) => _matchesVendor(source, 'coros'),
    );

    final platformSummary = _reader.isIos
        ? (platformConnected
              ? 'Apple Health is connected and actively feeding your wellness dashboard.'
              : 'Best path for Apple Watch and iPhone health data on iOS.')
        : (platformConnected
              ? 'Health Connect is connected and aggregating Android wellness data.'
              : platformAvailable
              ? 'Recommended Android aggregation layer for cross-device health data.'
              : 'Install Health Connect first, then grant access to your wellness data.');

    final platformDetail = _reader.isIos
        ? 'Apple Health exposes sleep, steps, resting heart rate, HRV, respiratory rate, exercise time, and workouts through HealthKit.'
        : 'Health Connect can aggregate sleep, steps, heart rate, resting heart rate, HRV, exercise time, and workouts from supported Android apps and devices.';

    return <WellnessSourceInfo>[
      WellnessSourceInfo(
        type: WellnessSourceType.appleHealth,
        name: 'Apple Health',
        status: _reader.isIos
            ? (platformConnected
                  ? WellnessSourceStatus.available
                  : WellnessSourceStatus.partial)
            : WellnessSourceStatus.planned,
        summary: _reader.isIos ? platformSummary : 'Used only on iOS devices.',
        detail: _reader.isIos
            ? platformDetail
            : 'If you keep Android support as well, this source should stay iOS-only.',
        isConnected: _reader.isIos && platformConnected,
        isDetected: _reader.isIos && platformConnected,
      ),
      WellnessSourceInfo(
        type: WellnessSourceType.healthConnect,
        name: 'Health Connect',
        status: _reader.isAndroid
            ? (platformConnected
                  ? WellnessSourceStatus.available
                  : WellnessSourceStatus.partial)
            : WellnessSourceStatus.planned,
        summary: _reader.isAndroid
            ? platformSummary
            : 'Recommended Android wellness hub.',
        detail: _reader.isAndroid
            ? platformDetail
            : 'This becomes the main Android ingestion path once you ship native Android health sync.',
        isConnected: _reader.isAndroid && platformConnected,
        isDetected: _reader.isAndroid && platformAvailable,
      ),
      WellnessSourceInfo(
        type: WellnessSourceType.garmin,
        name: 'Garmin Connect',
        status: hasGarmin
            ? WellnessSourceStatus.available
            : WellnessSourceStatus.partial,
        summary: hasGarmin
            ? (hasGarminDirect
                  ? 'Garmin Connect je úspěšně připojen a synchronizuje wellness data.'
                  : 'Garmin-origin data were detected in your synced wellness feed.')
            : 'Garmin works well here once it syncs into Apple Health or Health Connect.',
        detail: hasGarmin
            ? (hasGarminDirect
                  ? 'Spánek, kroky, HRV a klidový tep se stahují přímo z vašeho účtu Garmin.'
                  : 'Steps, sleep, HR, and similar signals are already flowing through the platform health layer.')
            : 'In this version, Garmin is handled only through the OS health store. Metrics Garmin does not push there will stay unavailable.',
        isConnected: hasGarminDirect || hasGarmin,
        isDetected: hasGarminDirect || hasGarmin,
      ),
      WellnessSourceInfo(
        type: WellnessSourceType.coros,
        name: 'COROS',
        status: hasCoros
            ? WellnessSourceStatus.available
            : WellnessSourceStatus.partial,
        summary: hasCoros
            ? 'COROS-origin data were detected in your synced wellness feed.'
            : 'COROS is best handled through Apple Health or Health Connect.',
        detail: hasCoros
            ? 'Sleep, HRV, and daily metrics can flow into the app as soon as COROS writes them into the platform health store.'
            : 'In this version, COROS is handled only through the system health layer.',
        isConnected: hasCoros,
        isDetected: hasCoros,
      ),
    ];
  }

  List<WellnessSourceInfo> _disconnectedSources() {
    final hasGarminDirect = GarminAuthService.instance.isConnected;
    return <WellnessSourceInfo>[
      WellnessSourceInfo(
        type: WellnessSourceType.appleHealth,
        name: 'Apple Health',
        status: WellnessSourceStatus.partial,
        summary: 'Temporarily unavailable.',
        detail: 'The platform health service did not initialize in time.',
        isConnected: false,
        isDetected: _reader.isIos,
      ),
      WellnessSourceInfo(
        type: WellnessSourceType.healthConnect,
        name: 'Health Connect',
        status: WellnessSourceStatus.partial,
        summary: 'Temporarily unavailable.',
        detail: 'The platform health service did not initialize in time.',
        isConnected: false,
        isDetected: _reader.isAndroid,
      ),
      WellnessSourceInfo(
        type: WellnessSourceType.garmin,
        name: 'Garmin Connect',
        status: hasGarminDirect
            ? WellnessSourceStatus.available
            : WellnessSourceStatus.partial,
        summary: hasGarminDirect
            ? 'Garmin Connect je úspěšně připojen a synchronizuje wellness data.'
            : 'Waiting for platform health sync.',
        detail: hasGarminDirect
            ? 'Spánek, kroky, HRV a klidový tep se stahují přímo z vašeho účtu Garmin.'
            : 'Vendor feeds are resolved through the OS health layer.',
        isConnected: hasGarminDirect,
        isDetected: hasGarminDirect,
      ),
      const WellnessSourceInfo(
        type: WellnessSourceType.coros,
        name: 'COROS',
        status: WellnessSourceStatus.partial,
        summary: 'Waiting for platform health sync.',
        detail: 'Vendor feeds are resolved through the OS health layer.',
        isConnected: false,
        isDetected: false,
      ),
    ];
  }

  Future<WellnessConnectResult> authorizePlatformSource() async {
    if (!_reader.isSupportedPlatform) {
      return const WellnessConnectResult(
        success: false,
        message: 'Health sync is only supported on iPhone and Android.',
      );
    }

    if (_reader.isAndroid && !(await _reader.isHealthConnectAvailable())) {
      return const WellnessConnectResult(
        success: false,
        message: 'Health Connect is not installed yet.',
      );
    }

    try {
      final authorized = await _reader.requestPlatformAuthorization();
      return WellnessConnectResult(
        success: authorized,
        message: authorized
            ? (_reader.isIos
                  ? 'Apple Health permissions granted.'
                  : 'Health Connect permissions granted.')
            : 'Permissions were not granted.',
      );
    } catch (error) {
      return WellnessConnectResult(
        success: false,
        message: 'Connection failed: $error',
      );
    }
  }

  Future<WellnessConnectResult> installHealthSource() async {
    if (_reader.isIos) {
      return const WellnessConnectResult(
        success: true,
        message: 'Apple Health is built into iPhone.',
      );
    }

    if (!_reader.isAndroid) {
      return const WellnessConnectResult(
        success: false,
        message: 'Health Connect install is only relevant on Android.',
      );
    }

    await _reader.installHealthConnect();
    return const WellnessConnectResult(
      success: true,
      message: 'Opening Health Connect install flow.',
    );
  }

  Future<bool> openPermissionSettings() {
    return openAppSettings();
  }

  Future<WellnessDayAnnotation> loadDayAnnotation(DateTime date) async {
    final key = _annotationStorageKey(date);
    final cached = _annotationCache[key];
    if (cached != null) {
      return cached;
    }

    final raw = await SecureStorageService.instance.getStringMigrated(key);
    if (raw == null || raw.isEmpty) {
      final annotation = WellnessDayAnnotation(
        date: DateTime(date.year, date.month, date.day),
        tags: const <String>[],
        note: '',
      );
      _annotationCache[key] = annotation;
      return annotation;
    }

    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final tags = ((map['tags'] as List<dynamic>?) ?? const <dynamic>[])
          .map((tag) => tag.toString())
          .toList();
      final note = map['note']?.toString() ?? '';
      final annotation = WellnessDayAnnotation(
        date: DateTime(date.year, date.month, date.day),
        tags: tags,
        note: note,
      );
      _annotationCache[key] = annotation;
      return annotation;
    } catch (_) {
      final annotation = WellnessDayAnnotation(
        date: DateTime(date.year, date.month, date.day),
        tags: const <String>[],
        note: '',
      );
      _annotationCache[key] = annotation;
      return annotation;
    }
  }

  static const int _maxAnnotationCacheEntries = 90;

  Future<void> saveDayAnnotation(WellnessDayAnnotation annotation) async {
    final key = _annotationStorageKey(annotation.date);
    final trimmedNote = annotation.note.trim();
    if (annotation.tags.isEmpty && trimmedNote.isEmpty) {
      await SecureStorageService.instance.removeBoth(key);
      _annotationCache.remove(key);
      AppRefreshService.instance.bump(domains: const {RefreshDomain.wellness});
      return;
    }
    final payload = jsonEncode(<String, Object>{
      'tags': annotation.tags,
      'note': annotation.note,
    });
    await SecureStorageService.instance.putAndPurgeLegacy(key, payload);
    _annotationCache.remove(key);
    _annotationCache[key] = annotation;
    while (_annotationCache.length > _maxAnnotationCacheEntries) {
      _annotationCache.remove(_annotationCache.keys.first);
    }
    await SecureStorageService.instance.pruneKeysWithPrefix(
      _annotationPrefix,
      maxEntries: SecureStorageService.maxWellnessAnnotationKeys,
      sortDescending: true,
    );
    AppRefreshService.instance.bump(domains: const {RefreshDomain.wellness});
  }

  String _annotationStorageKey(DateTime date) {
    final normalized = DateTime(date.year, date.month, date.day);
    final month = normalized.month.toString().padLeft(2, '0');
    final day = normalized.day.toString().padLeft(2, '0');
    return '$_annotationPrefix${normalized.year}-$month-$day';
  }

  Future<void> _storeDetectedSources(List<String> sources) async {
    await SecureStorageService.instance.putAndPurgeLegacy(
      _lastDetectedSourcesKey,
      sources,
    );
    _detectedSourcesCache = List<String>.from(sources, growable: false);
  }

  Future<List<String>> _loadDetectedSources() async {
    final cached = _detectedSourcesCache;
    if (cached != null) {
      return List<String>.from(cached, growable: false);
    }
    final sources =
        await SecureStorageService.instance.getStringListMigrated(
          _lastDetectedSourcesKey,
        ) ??
        const <String>[];
    _detectedSourcesCache = List<String>.from(sources, growable: false);
    return List<String>.from(sources, growable: false);
  }

  List<String> _detectSources(List<HealthDataPoint> points) {
    final sources = <String>{};
    for (final point in points) {
      final names = <String>[
        point.sourceName,
        point.sourceId,
      ].whereType<String>();
      for (final name in names) {
        final normalized = name.toLowerCase();
        if (normalized.contains('garmin')) {
          sources.add('Garmin');
        } else if (normalized.contains('coros')) {
          sources.add('COROS');
        } else if (normalized.contains('apple watch')) {
          sources.add('Apple Watch');
        } else if (normalized.contains('iphone')) {
          sources.add('iPhone');
        } else if (normalized.contains('health connect')) {
          sources.add('Health Connect');
        }
      }
    }
    return sources.toList()..sort();
  }

  bool _matchesVendor(String value, String vendor) {
    return value.toLowerCase().contains(vendor.toLowerCase());
  }
}
