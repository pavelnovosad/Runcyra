import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/glucose_command_models.dart';
import '../../models/nutrition_models.dart';
import '../../models/training_session.dart';
import '../app_refresh_service.dart';
import '../command_snapshot_cache.dart';
import '../aws/aws_backup_service.dart';
import '../crash_reporting_service.dart';
import '../security/secure_storage_service.dart';
import '../training/training_service.dart';
import 'nutrition_service.dart';

({List<GlucoseCheckpoint> items, int corruptCount, String? firstError})
_decodeAndSortGlucoseCheckpointsIsolate(List<String> raw) {
  final items = <GlucoseCheckpoint>[];
  int corruptCount = 0;
  String? firstError;
  for (final item in raw) {
    try {
      items.add(
        GlucoseCheckpoint.fromJson(jsonDecode(item) as Map<String, dynamic>),
      );
    } catch (e) {
      corruptCount++;
      firstError ??= e is FormatException
          ? 'FormatException (redacted payload)'
          : '${e.runtimeType}';
    }
  }
  items.sort((a, b) => b.timestamp.compareTo(a.timestamp));
  return (items: items, corruptCount: corruptCount, firstError: firstError);
}

({Map<String, String> entries, int corruptCount, String? firstError})
_buildCheckpointShardedMapIsolate(
  ({List<String> rawItems, String prefix}) args,
) {
  final entries = <String, String>{};
  int corruptCount = 0;
  String? firstError;
  for (var i = 0; i < args.rawItems.length; i++) {
    final jsonStr = args.rawItems[i];
    try {
      final decoded = jsonDecode(jsonStr);
      if (decoded is Map<String, dynamic>) {
        final id = decoded['id'];
        final key = (id is String && id.isNotEmpty)
            ? '${args.prefix}$id'
            : '${args.prefix}legacy_$i';
        entries[key] = jsonStr;
      } else {
        corruptCount++;
        firstError ??= 'UnexpectedJsonType (redacted payload)';
      }
    } catch (e) {
      corruptCount++;
      firstError ??= e is FormatException
          ? 'FormatException (redacted payload)'
          : '${e.runtimeType}';
    }
  }
  return (entries: entries, corruptCount: corruptCount, firstError: firstError);
}

enum GlucoseTemplateKind { fastingCheck, steadyDay, postMealCheck }

class GlucoseCommandService {
  GlucoseCommandService({TrainingService? trainingService})
    : _trainingService = trainingService ?? TrainingService();

  static const String _storageKey = 'glucose_checkpoints_v1';
  static const String _cgmKey = 'glucose_cgm_connection_v1';
  static final CommandSnapshotCache<GlucoseCommandSnapshot> _cache =
      CommandCacheRegistry.register(
        CommandSnapshotCache<GlucoseCommandSnapshot>(
          ttl: const Duration(seconds: 60),
        ),
        const {RefreshDomain.nutrition, RefreshDomain.wellness},
      );
  static List<GlucoseCheckpoint>? _cachedCheckpoints;
  static int? _cachedCheckpointsStorageEpoch;
  static SharedPreferences? _cachedPrefs;

  static void clearCache() {
    _cache.clear();
    _cachedCheckpoints = null;
    _cachedCheckpointsStorageEpoch = null;
    _cachedPrefs = null;
  }

  final TrainingService _trainingService;

  Future<GlucoseCommandSnapshot> build({bool forceRefresh = false}) {
    return _cache.getOrBuild(
      forceRefresh: forceRefresh,
      compute: (_) => _computeBuild(),
    );
  }

  Future<GlucoseCommandSnapshot> _computeBuild() async {
    final prefsFuture = SharedPreferences.getInstance();
    final sessionsFuture = _trainingService.getAllTrainingSessions();
    final checkpointsFuture = loadCheckpoints();
    final cgmFuture = loadCgmConnection();
    await Future.wait([
      prefsFuture,
      sessionsFuture,
      checkpointsFuture,
      cgmFuture,
    ]);
    final prefs = await prefsFuture;
    final sessions = await sessionsFuture;
    final checkpoints = await checkpointsFuture;
    final cgmConnection = await cgmFuture;

    final now = DateTime.now();
    final today = _day(now);
    final nutritionService = NutritionService(prefs);
    final meals = await nutritionService.getMealEntries(date: today);
    final todaysMeals =
        meals.where((entry) => _isSameDay(entry.timestamp, today)).toList()
          ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
    final todaysSessions = sessions
        .where((entry) => _isSameDay(entry.dateTime, today))
        .toList(growable: false);
    final todaysCheckpoints = checkpoints
        .where((entry) => _isSameDay(entry.timestamp, today))
        .toList(growable: false);

    final average = todaysCheckpoints.isEmpty
        ? 0
        : (todaysCheckpoints.fold<int>(0, (sum, item) => sum + item.mgDl) /
                  todaysCheckpoints.length)
              .round();
    final maxValue = todaysCheckpoints.isEmpty
        ? 0
        : todaysCheckpoints
              .map((item) => item.mgDl)
              .reduce((value, element) => math.max(value, element));
    final minValue = todaysCheckpoints.isEmpty
        ? 0
        : todaysCheckpoints
              .map((item) => item.mgDl)
              .reduce((value, element) => math.min(value, element));
    final spread = todaysCheckpoints.isEmpty ? 0 : maxValue - minValue;
    final cgmFreshness = cgmConnection == null
        ? 0
        : (100 - cgmConnection.streamMinutesFresh.clamp(0, 60) * 1.4)
              .round()
              .clamp(0, 100);
    final cgmWearTrust = cgmConnection == null
        ? 0
        : (35 + cgmConnection.wearHours.clamp(0, 24) * 2).clamp(0, 100);
    final cgmTrustScore = cgmConnection == null
        ? 0
        : ((cgmFreshness * 0.56) + (cgmWearTrust * 0.44)).round().clamp(0, 100);
    final cgmLiveValue = cgmConnection == null
        ? null
        : _estimateLiveValue(
            average: average,
            spread: spread,
            mealImpactsCountHint: todaysMeals.length,
            wearHours: cgmConnection.wearHours,
            todaysSessionsCount: todaysSessions.length,
          );

    final mealImpacts = todaysMeals
        .take(4)
        .map((meal) => _mealImpactCard(meal, todaysSessions))
        .toList(growable: false);

    final mealStabilityScore = mealImpacts.isEmpty
        ? 68
        : (mealImpacts
                      .where((item) => item.impactLabel == 'Stable release')
                      .length /
                  mealImpacts.length *
                  100)
              .round()
              .clamp(0, 100);
    final checkpointQuality = (todaysCheckpoints.length.clamp(0, 3) / 3 * 100)
        .round();
    final spreadScore = todaysCheckpoints.isEmpty
        ? 60
        : (100 - (spread.clamp(0, 55) / 55 * 100)).round().clamp(0, 100);
    final trainingProtection = todaysSessions.isEmpty
        ? 72
        : mealImpacts.any((item) => item.impactLabel == 'Crash risk')
        ? 44
        : 86;

    final stabilityScore =
        ((mealStabilityScore * 0.32) +
                (checkpointQuality * 0.22) +
                (spreadScore * 0.24) +
                (trainingProtection * 0.22))
            .round()
            .clamp(0, 100);
    final signalTrustScore =
        (((cgmConnection == null ? checkpointQuality : cgmTrustScore) * 0.44) +
                (checkpointQuality * 0.24) +
                ((mealImpacts.isEmpty ? 50 : 82) * 0.32))
            .round()
            .clamp(0, 100);

    final metrics = <GlucoseCommandMetric>[
      GlucoseCommandMetric(
        label: 'Glucose stability',
        value: '$stabilityScore',
        unit: '/100',
        status: stabilityScore >= 80
            ? 'Calm'
            : stabilityScore >= 62
            ? 'Manageable'
            : 'Volatile',
        summary:
            'This score blends meal impact, checkpoint coverage, and spread so glucose becomes a performance signal instead of a raw number stream.',
        progress: stabilityScore / 100,
        accent: const Color(0xFF14B8A6),
      ),
      GlucoseCommandMetric(
        label: 'CGM trust',
        value: cgmConnection == null ? 'Off' : '$cgmTrustScore',
        unit: cgmConnection == null ? '' : '/100',
        status: cgmConnection == null
            ? 'Not connected'
            : cgmTrustScore >= 82
            ? 'Live'
            : cgmTrustScore >= 64
            ? 'Usable'
            : 'Thin',
        summary:
            'Distinguishes a real continuous signal from spot-check inference, so the user sees exactly when glucose guidance is truly live.',
        progress: cgmConnection == null ? 0.16 : cgmTrustScore / 100,
        accent: const Color(0xFF6366F1),
      ),
      GlucoseCommandMetric(
        label: 'Signal trust',
        value: '$signalTrustScore',
        unit: '/100',
        status: signalTrustScore >= 80
            ? 'Strong'
            : signalTrustScore >= 60
            ? 'Building'
            : 'Thin',
        summary:
            'Makes it obvious whether today is driven by actual checkpoints, inferred meal physics, or both.',
        progress: signalTrustScore / 100,
        accent: const Color(0xFF38BDF8),
      ),
      GlucoseCommandMetric(
        label: 'Daily spread',
        value: todaysCheckpoints.isEmpty ? 'N/A' : '$spread',
        unit: todaysCheckpoints.isEmpty ? '' : 'mg/dL',
        status: todaysCheckpoints.isEmpty
            ? 'Add checks'
            : spread <= 22
            ? 'Tight'
            : spread <= 35
            ? 'Watch'
            : 'Wide',
        summary:
            'Wide intraday swings are where crashes and late-day appetite chaos often start showing up.',
        progress: todaysCheckpoints.isEmpty ? 0.4 : spreadScore / 100,
        accent: const Color(0xFFF97316),
      ),
      GlucoseCommandMetric(
        label: 'Average checkpoint',
        value: todaysCheckpoints.isEmpty ? 'N/A' : '$average',
        unit: todaysCheckpoints.isEmpty ? '' : 'mg/dL',
        status: todaysCheckpoints.isEmpty
            ? 'Missing'
            : average <= 100
            ? 'Balanced'
            : average <= 110
            ? 'Slight drift'
            : 'Elevated',
        summary:
            'Pairs with meal interpretation so one isolated reading does not overrun the whole day.',
        progress: todaysCheckpoints.isEmpty
            ? 0.4
            : (1 - ((average - 95).abs().clamp(0, 35) / 35)),
        accent: const Color(0xFFA855F7),
      ),
    ];

    final cgmCards = _buildCgmCards(
      connection: cgmConnection,
      liveValue: cgmLiveValue,
      trustScore: cgmTrustScore,
    );
    final actionCards = _buildActionCards(
      mealImpacts: mealImpacts,
      checkpoints: todaysCheckpoints,
      sessions: todaysSessions,
      cgmConnection: cgmConnection,
    );

    return GlucoseCommandSnapshot(
      stabilityScore: stabilityScore,
      stabilityLabel: stabilityScore >= 80
          ? 'Stable Control'
          : stabilityScore >= 62
          ? 'Recoverable Drift'
          : 'Needs Smoother Fueling',
      stabilitySummary: _stabilitySummary(
        score: stabilityScore,
        mealImpacts: mealImpacts,
        checkpoints: todaysCheckpoints,
      ),
      signalTrustScore: signalTrustScore,
      checkpointsToday: todaysCheckpoints.length,
      cgmConnection: cgmConnection,
      cgmTrustScore: cgmTrustScore,
      cgmLiveValue: cgmLiveValue,
      metrics: metrics,
      cgmCards: cgmCards,
      mealImpacts: mealImpacts,
      actionCards: actionCards,
      recentCheckpoints: checkpoints.take(6).toList(growable: false),
    );
  }

  static const String _checkpointKeyPrefix = 'checkpoint_';
  static String _checkpointStorageKey(String id) => '$_checkpointKeyPrefix$id';

  Future<void> _migrateLegacyCheckpointsIfNeeded(
    SecureStorageService secureStorage,
  ) async {
    final epoch = _cache.epoch;
    final storageEpoch = secureStorage.clearEpoch;
    var raw = secureStorage.getStringList(_storageKey);
    if (raw == null || raw.isEmpty) {
      final prefs = _cachedPrefs ??= await SharedPreferences.getInstance();
      if (_cache.epoch != epoch || storageEpoch != secureStorage.clearEpoch) {
        return;
      }
      final legacy = prefs.getStringList(_storageKey);
      if (legacy != null && legacy.isNotEmpty) {
        raw = legacy;
      }
    }
    if (raw == null || raw.isEmpty) return;

    final args = (rawItems: raw, prefix: _checkpointKeyPrefix);
    final result = raw.length >= 25
        ? await compute(_buildCheckpointShardedMapIsolate, args)
        : _buildCheckpointShardedMapIsolate(args);
    if (result.corruptCount > 0) {
      unawaited(
        CrashReportingService.instance.recordError(
          StateError(
            'Legacy glucose migration skipped ${result.corruptCount} corrupt entries '
            '(${result.firstError ?? 'unknown'})',
          ),
          StackTrace.current,
          reason: 'glucose_legacy_migration_corrupt_entries',
        ),
      );
    }
    final entries = result.entries;
    if (_cache.epoch != epoch || storageEpoch != secureStorage.clearEpoch) {
      return;
    }
    await secureStorage.domainPutAll(
      SecureStorageDomain.glucoseHistory,
      entries,
      expectedEpoch: storageEpoch,
    );
    if (_cache.epoch != epoch || storageEpoch != secureStorage.clearEpoch) {
      return;
    }
    if (secureStorage.isHealthy) {
      await secureStorage.removeBoth(_storageKey);
    }
  }

  Future<List<GlucoseCheckpoint>> loadCheckpoints() async {
    final secureStorage = SecureStorageService.instance;
    final storageEpoch = secureStorage.clearEpoch;
    final cached = _cachedCheckpoints;
    if (cached != null && _cachedCheckpointsStorageEpoch == storageEpoch) {
      return List<GlucoseCheckpoint>.from(cached);
    }
    if (cached != null) {
      _cachedCheckpoints = null;
      _cachedCheckpointsStorageEpoch = null;
    }
    final epoch = _cache.epoch;
    await secureStorage.init();
    if (secureStorage.clearEpoch != storageEpoch) {
      return <GlucoseCheckpoint>[];
    }
    await _migrateLegacyCheckpointsIfNeeded(secureStorage);
    if (secureStorage.clearEpoch != storageEpoch) {
      return <GlucoseCheckpoint>[];
    }
    final stored = await secureStorage.domainGetAllStrings(
      SecureStorageDomain.glucoseHistory,
      prefix: _checkpointKeyPrefix,
    );
    if (secureStorage.clearEpoch != storageEpoch) {
      return <GlucoseCheckpoint>[];
    }
    final raw = stored.values.toList(growable: false);
    if (raw.isEmpty) {
      if (_cache.epoch == epoch && secureStorage.clearEpoch == storageEpoch) {
        _cachedCheckpoints = const <GlucoseCheckpoint>[];
        _cachedCheckpointsStorageEpoch = storageEpoch;
      }
      return <GlucoseCheckpoint>[];
    }
    final decoded = raw.length >= 25
        ? await compute(_decodeAndSortGlucoseCheckpointsIsolate, raw)
        : _decodeAndSortGlucoseCheckpointsIsolate(raw);
    if (decoded.corruptCount > 0) {
      unawaited(
        CrashReportingService.instance.recordError(
          StateError(
            'Glucose checkpoint decode skipped ${decoded.corruptCount} corrupt entries '
            '(${decoded.firstError ?? 'unknown'})',
          ),
          StackTrace.current,
          reason: 'glucose_checkpoint_decode_corrupt_entries',
        ),
      );
    }
    final items = decoded.items;
    if (_cache.epoch == epoch && secureStorage.clearEpoch == storageEpoch) {
      _cachedCheckpoints = List<GlucoseCheckpoint>.unmodifiable(items);
      _cachedCheckpointsStorageEpoch = storageEpoch;
    }
    return List<GlucoseCheckpoint>.from(items);
  }

  Future<bool> _saveSingleCheckpoint(GlucoseCheckpoint checkpoint) async {
    final epoch = _cache.epoch;
    final storageEpoch = SecureStorageService.instance.clearEpoch;
    final secureStorage = SecureStorageService.instance;
    await secureStorage.init();
    if (_cache.epoch != epoch || secureStorage.clearEpoch != storageEpoch) {
      return false;
    }
    await _migrateLegacyCheckpointsIfNeeded(secureStorage);
    if (_cache.epoch != epoch || secureStorage.clearEpoch != storageEpoch) {
      return false;
    }
    await secureStorage.domainPut(
      SecureStorageDomain.glucoseHistory,
      _checkpointStorageKey(checkpoint.id),
      jsonEncode(checkpoint.toJson()),
      expectedEpoch: storageEpoch,
    );
    if (_cache.epoch != epoch || secureStorage.clearEpoch != storageEpoch) {
      return false;
    }
    final cached = _cachedCheckpointsStorageEpoch == storageEpoch
        ? _cachedCheckpoints
        : null;
    final next = cached == null
        ? null
        : (List<GlucoseCheckpoint>.from(cached)
            ..removeWhere((c) => c.id == checkpoint.id)
            ..add(checkpoint)
            ..sort((a, b) => b.timestamp.compareTo(a.timestamp)));
    _cache.clear();
    if (next != null && secureStorage.clearEpoch == storageEpoch) {
      _cachedCheckpoints = List<GlucoseCheckpoint>.unmodifiable(next);
      _cachedCheckpointsStorageEpoch = storageEpoch;
    } else {
      _cachedCheckpoints = null;
      _cachedCheckpointsStorageEpoch = null;
    }
    return true;
  }

  Future<void> addTemplateCheckpoint(GlucoseTemplateKind kind) async {
    final now = DateTime.now();
    final checkpoint = switch (kind) {
      GlucoseTemplateKind.fastingCheck => GlucoseCheckpoint(
        id: now.microsecondsSinceEpoch.toString(),
        timestamp: now,
        mgDl: 92,
        contextLabel: 'Fasting baseline',
        note: 'Morning checkpoint before breakfast.',
      ),
      GlucoseTemplateKind.steadyDay => GlucoseCheckpoint(
        id: now.microsecondsSinceEpoch.toString(),
        timestamp: now,
        mgDl: 101,
        contextLabel: 'Stable mid-day',
        note: 'Mid-day spot check after a balanced meal.',
      ),
      GlucoseTemplateKind.postMealCheck => GlucoseCheckpoint(
        id: now.microsecondsSinceEpoch.toString(),
        timestamp: now,
        mgDl: 124,
        contextLabel: 'Post-meal check',
        note: 'One-hour check after a higher-carb meal.',
      ),
    };

    if (await _saveSingleCheckpoint(checkpoint)) {
      AwsBackupService.instance.scheduleSync();
    }
  }

  Future<void> addCustomCheckpoint({
    required int mgDl,
    required String contextLabel,
    required String note,
  }) async {
    final now = DateTime.now();
    final checkpoint = GlucoseCheckpoint(
      id: now.microsecondsSinceEpoch.toString(),
      timestamp: now,
      mgDl: mgDl,
      contextLabel: contextLabel,
      note: note,
    );

    if (await _saveSingleCheckpoint(checkpoint)) {
      AwsBackupService.instance.scheduleSync();
    }
  }

  Future<CgmConnection?> loadCgmConnection() async {
    final secureStorage = SecureStorageService.instance;
    await secureStorage.init();
    var raw = secureStorage.getString(_cgmKey);
    if (raw == null || raw.isEmpty) {
      final prefs = await SharedPreferences.getInstance();
      final legacy = prefs.getString(_cgmKey);
      if (legacy != null && legacy.isNotEmpty) {
        raw = legacy;
        await secureStorage.put(_cgmKey, legacy);
        await prefs.remove(_cgmKey);
      }
    }
    if (raw == null || raw.isEmpty) {
      return null;
    }
    try {
      return CgmConnection.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  /// Records the athlete's chosen CGM provider.
  ///
  /// There is no vendor integration behind this yet — no BLE, no vendor SDK,
  /// no HTTP call — so the connection is flagged simulated and the values it
  /// implies are inferred, never measured. The flag is what keeps a made-up
  /// number from firing a hypoglycemia warning.
  Future<void> connectCgm(CgmProvider provider) async {
    final now = DateTime.now();
    final connection = CgmConnection(
      provider: provider,
      connectedAt: now,
      isSimulated: true,
      sensorLabel: switch (provider) {
        CgmProvider.dexcom => 'Dexcom G7 (odhad)',
        CgmProvider.libre => 'Libre 3 (odhad)',
        CgmProvider.stelo => 'Stelo (odhad)',
        CgmProvider.lingo => 'Lingo (odhad)',
      },
      streamMinutesFresh: 8 + provider.index * 3,
      wearHours: 6 + provider.index * 5,
    );
    final secureStorage = SecureStorageService.instance;
    await secureStorage.init();
    await secureStorage.put(_cgmKey, jsonEncode(connection.toJson()));
    final prefs = await SharedPreferences.getInstance();
    if (prefs.containsKey(_cgmKey)) {
      await prefs.remove(_cgmKey);
    }
    clearCache();
    AwsBackupService.instance.scheduleSync();
  }

  Future<void> disconnectCgm() async {
    await SecureStorageService.instance.remove(_cgmKey);
    final prefs = await SharedPreferences.getInstance();
    if (prefs.containsKey(_cgmKey)) {
      await prefs.remove(_cgmKey);
    }
    clearCache();
    AwsBackupService.instance.scheduleSync();
  }

  MealImpactCard _mealImpactCard(
    FoodEntry meal,
    List<TrainingSession> todaysSessions,
  ) {
    final carbDensity = meal.carbs;
    final proteinBrake = meal.protein;
    final fatBrake = meal.fat;
    final totalBrake = proteinBrake + (fatBrake * 0.7);
    final trainingNearby = todaysSessions.any((session) {
      final diff = session.dateTime.difference(meal.timestamp).inMinutes.abs();
      return diff <= 150;
    });

    var impactScore = carbDensity - (totalBrake * 0.45);
    if (trainingNearby) {
      impactScore -= 10;
    }

    late final String impactLabel;
    late final String summary;
    late final Color accent;

    if (impactScore <= 8) {
      impactLabel = 'Stable release';
      summary =
          'This meal looks buffered enough to support energy without a harsh rise-and-drop pattern.';
      accent = const Color(0xFF22C55E);
    } else if (impactScore <= 22) {
      impactLabel = 'Fast rise';
      summary =
          'This meal probably moves quickly. Fine around training, but less ideal if you wanted steady focus.';
      accent = const Color(0xFFF59E0B);
    } else {
      impactLabel = 'Crash risk';
      summary =
          'High-carb load with too little braking support. This is where later hunger and flatness often show up.';
      accent = const Color(0xFFEF4444);
    }

    return MealImpactCard(
      title: meal.food.name,
      timeLabel: DateFormat.Hm().format(meal.timestamp),
      impactLabel: impactLabel,
      summary: summary,
      accent: accent,
    );
  }

  List<GlucoseActionCard> _buildActionCards({
    required List<MealImpactCard> mealImpacts,
    required List<GlucoseCheckpoint> checkpoints,
    required List<TrainingSession> sessions,
    required CgmConnection? cgmConnection,
  }) {
    final cards = <GlucoseActionCard>[];

    if (cgmConnection == null) {
      cards.add(
        const GlucoseActionCard(
          title: 'Connect one continuous signal',
          summary:
              'CGM does not replace meal decoding. It upgrades trust by showing whether the predicted swing actually happened in the body.',
          accent: Color(0xFF6366F1),
          positive: false,
        ),
      );
    } else {
      cards.add(
        GlucoseActionCard(
          title: 'Continuous stream is live',
          summary:
              '${cgmConnection.provider.label} is connected, so glucose guidance now blends meal logic with an active body signal.',
          accent: const Color(0xFF6366F1),
          positive: true,
        ),
      );
    }

    final crashMeals = mealImpacts.where(
      (item) => item.impactLabel == 'Crash risk',
    );
    if (crashMeals.isNotEmpty) {
      cards.add(
        const GlucoseActionCard(
          title: 'Slow one aggressive meal down',
          summary:
              'Pair the sharpest carb-heavy meal with more protein, fiber, or training proximity so the day stops swinging as hard.',
          accent: Color(0xFFEF4444),
          positive: false,
        ),
      );
    } else {
      cards.add(
        const GlucoseActionCard(
          title: 'Meal architecture is helping',
          summary:
              'Your logged meals look more buffered than spiky, which gives you a steadier base for focus and recovery.',
          accent: Color(0xFF22C55E),
          positive: true,
        ),
      );
    }

    if (checkpoints.isEmpty) {
      cards.add(
        const GlucoseActionCard(
          title: 'Add one real checkpoint',
          summary:
              'A single fasting or post-meal check is enough to turn meal-impact guesses into a much more trustworthy signal.',
          accent: Color(0xFF38BDF8),
          positive: false,
        ),
      );
    } else if (checkpoints.length >= 2) {
      cards.add(
        const GlucoseActionCard(
          title: 'Signal trust is building',
          summary:
              'You already have enough spot checks to separate a genuine glucose issue from a logging artifact.',
          accent: Color(0xFF14B8A6),
          positive: true,
        ),
      );
    }

    if (sessions.isNotEmpty) {
      cards.add(
        const GlucoseActionCard(
          title: 'Use training as a glucose ally',
          summary:
              'Carb-heavy meals are less risky when they are wrapped around real output instead of parked in a sedentary window.',
          accent: Color(0xFFA855F7),
          positive: true,
        ),
      );
    }

    return cards;
  }

  List<CgmStreamCard> _buildCgmCards({
    required CgmConnection? connection,
    required int? liveValue,
    required int trustScore,
  }) {
    if (connection == null) {
      return const <CgmStreamCard>[
        CgmStreamCard(
          title: 'CGM layer offline',
          primaryValue: 'Inference mode',
          secondaryValue: 'Meal log + checkpoints',
          summary:
              'The app can still decode likely meal impact, but it is not yet validating those guesses against a live interstitial glucose stream.',
          accent: Color(0xFF6366F1),
        ),
      ];
    }

    return <CgmStreamCard>[
      CgmStreamCard(
        title: connection.sensorLabel,
        primaryValue: liveValue == null ? 'N/A' : '$liveValue mg/dL',
        secondaryValue: '${connection.streamMinutesFresh} min freshness',
        summary:
            'This card shows whether the live stream is recent enough to treat the day as true glucose telemetry instead of delayed context.',
        accent: const Color(0xFF6366F1),
      ),
      CgmStreamCard(
        title: 'Sensor wear continuity',
        primaryValue: '${connection.wearHours} h',
        secondaryValue: '$trustScore/100 trust',
        summary:
            'A stronger glucose product makes sensor continuity visible because a broken stream quietly weakens every downstream conclusion.',
        accent: const Color(0xFF14B8A6),
      ),
    ];
  }

  String _stabilitySummary({
    required int score,
    required List<MealImpactCard> mealImpacts,
    required List<GlucoseCheckpoint> checkpoints,
  }) {
    if (checkpoints.isEmpty && mealImpacts.isEmpty) {
      return 'Start with one checkpoint and a few logged meals, and the app can already begin reading glucose stability as a performance layer.';
    }
    if (score >= 80) {
      return 'Today looks relatively calm: meal structure is supportive and the glucose picture is not showing major instability.';
    }
    if (score >= 62) {
      return 'There is some drift, but it still looks correctable through meal architecture and one or two better-timed checks.';
    }
    return 'The current day pattern suggests sharper swings. The product now points to where those swings likely start instead of leaving you with generic advice.';
  }

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  DateTime _day(DateTime value) => DateTime(value.year, value.month, value.day);

  int _estimateLiveValue({
    required int average,
    required int spread,
    required int mealImpactsCountHint,
    required int wearHours,
    required int todaysSessionsCount,
  }) {
    final base = average == 0 ? 97 : average;
    final swingPressure = spread == 0 ? 4 : (spread / 4).round();
    final mealPressure = mealImpactsCountHint * 2;
    final wearCalm = (wearHours / 3).round();

    // Simulate glycogen depletion drop if there are active workouts today but zero meals logged
    int depletionDrop = 0;
    if (todaysSessionsCount > 0 && mealImpactsCountHint == 0) {
      depletionDrop = todaysSessionsCount * 32; // Drop by 32 mg/dL per workout
    }

    return (base + mealPressure - wearCalm + swingPressure - depletionDrop)
        .clamp(55, 185);
  }
}
