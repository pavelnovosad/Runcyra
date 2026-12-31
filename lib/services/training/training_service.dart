import '../crash_reporting_service.dart';
import 'dart:async';
import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../models/training_session.dart';
import '../../models/user_profile.dart';
import '../../models/user_zones.dart';
import '../../models/wellness_snapshot.dart';
import '../../models/biometrics_models.dart';
import '../../models/pending_sync_transaction.dart';
import '../../utils/calorie_calculator.dart';
import '../game_mode/unity_sync_queue_service.dart';
import 'training_plan_service.dart';
import '../app_refresh_service.dart';
import '../aws/aws_backup_service.dart';
import '../security/secure_storage_service.dart';
import '../aws/aws_config.dart';
import '../gamification/streak_wager_service.dart';
import '../xp_service.dart';
import '../wellness/wellness_service.dart';
import '../wellness/biometrics_analyzer_service.dart';
import 'split_derivation_service.dart';
import 'training_load_model.dart';
import 'vo2max_estimation_service.dart';
import '../native/widgetkit_sync_service.dart';

List<TrainingSession> _decodeTrainingSessionsInBackground(
  List<String> sessionsJson,
) {
  final sessions =
      sessionsJson
          .map((jsonStr) => TrainingSession.fromJson(jsonDecode(jsonStr)))
          .toList(growable: false)
        ..sort((a, b) => b.dateTime.compareTo(a.dateTime));
  return sessions;
}

({TrainingLoadSnapshot loadSnapshot, Vo2TrendSummary vo2Summary})
_computeSportsIntelligenceModelsIsolate(
  ({
    List<TrainingSession> sessions,
    UserProfile profile,
    DateTime referenceDate,
  })
  args,
) {
  final loadSnapshot = TrainingLoadModel.build(
    sessions: args.sessions,
    referenceDate: args.referenceDate,
    zoneConfig: args.profile.zoneConfig,
  );
  final vo2Summary = Vo2MaxEstimationService().buildSummary(
    activities: args.sessions,
    referenceDate: args.referenceDate,
    range: Vo2TrendRange.month,
    profile: args.profile,
  );
  return (loadSnapshot: loadSnapshot, vo2Summary: vo2Summary);
}

class SportsIntelligenceAnalysis {
  final double acuteLoad;
  final double chronicLoad;
  final double acwr;
  final bool isOverloaded;
  final String overloadStatusLabel;
  final bool isStagnating;
  final String stagnationReason;
  final double nextDayReadiness;
  final List<String> readinessDrivers;
  final String weeklySummaryReport;
  final String monthlySummaryReport;

  const SportsIntelligenceAnalysis({
    required this.acuteLoad,
    required this.chronicLoad,
    required this.acwr,
    required this.isOverloaded,
    required this.overloadStatusLabel,
    required this.isStagnating,
    required this.stagnationReason,
    required this.nextDayReadiness,
    required this.readinessDrivers,
    required this.weeklySummaryReport,
    required this.monthlySummaryReport,
  });
}

bool _exceedsJsonCharThreshold(List<String> items, int threshold) {
  var total = 0;
  for (final s in items) {
    total += s.length;
    if (total >= threshold) return true;
  }
  return false;
}

bool _shouldOffloadSessionEncode(List<TrainingSession> sessions) {
  if (sessions.length >= 10) return true;
  var points = 0;
  for (final s in sessions) {
    final len = s.route?.length ?? 0;
    points += len;
    if (points >= 200) return true;
  }
  return false;
}

List<String> _encodeTrainingSessionsInBackground(
  List<TrainingSession> sessions,
) => sessions.map((s) => jsonEncode(s.toJson())).toList(growable: false);

({Map<String, String> entries, int corruptCount, String? firstError})
_buildShardedMapByIdIsolate(({List<String> rawItems, String prefix}) args) {
  final entries = <String, String>{};
  int corruptCount = 0;
  String? firstError;
  for (var i = 0; i < args.rawItems.length; i++) {
    final raw = args.rawItems[i];
    var key = '${args.prefix}legacy_$i';
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        final id = decoded['id'];
        if (id is String && id.isNotEmpty) {
          key = '${args.prefix}$id';
        }
      }
    } catch (e) {
      corruptCount++;
      firstError ??= e is FormatException
          ? 'FormatException (redacted payload)'
          : '${e.runtimeType}';
    }
    entries[key] = raw;
  }
  return (entries: entries, corruptCount: corruptCount, firstError: firstError);
}

Future<List<String>> _encodeSessionsForStorage(List<TrainingSession> sessions) {
  final snapshot = List<TrainingSession>.from(sessions, growable: false);
  if (_shouldOffloadSessionEncode(snapshot)) {
    return compute(_encodeTrainingSessionsInBackground, snapshot);
  }
  return Future.value(_encodeTrainingSessionsInBackground(snapshot));
}

class TrainingService {
  static const String _trainingSessionsKey = 'training_sessions';
  static const String _sessionKeyPrefix = 'session_';
  static const String _userIdKey = 'user_id';
  static String _sessionStorageKey(String id) => '$_sessionKeyPrefix$id';
  static Future<List<TrainingSession>>? _sessionsLoadFuture;
  static Future<void>? _equipmentSyncFuture;
  static Future<void>? _pendingPostSaveFuture;
  static List<TrainingSession>? _sessionsCache;
  static bool _sessionsCacheSynced = false;
  static int _sessionsCacheVersion = 0;
  static int _cacheEpoch = 0;

  static int get cacheEpoch => _cacheEpoch;

  /// Session IDs awaiting dismiss-committed deletion via an active Undo snackbar.
  static final Set<String> pendingDeleteSessionIds = <String>{};

  @visibleForTesting
  static Future<void>? get pendingPostSaveFuture => _pendingPostSaveFuture;

  static const SplitDerivationService _splitDerivation =
      SplitDerivationService();

  static void clearCache() {
    _cacheEpoch++;
    pendingDeleteSessionIds.clear();
    _sessionsCache = null;
    _sessionsCacheSynced = false;
    _sessionsCacheVersion++;
    _sessionsLoadFuture = null;
    _equipmentSyncFuture = null;
  }

  Future<void> clearSessions() async {
    _sessionsCache = [];
    _sessionsCacheSynced = true;
    _sessionsCacheVersion++;
    final secureStorage = SecureStorageService.instance;
    await secureStorage.init();
    await secureStorage.domainClear(SecureStorageDomain.trainingHistory);
    await secureStorage.removeBoth(_trainingSessionsKey);
    AppRefreshService.instance.bump(domains: const {RefreshDomain.training});
  }

  // In a real app, this would connect to Firebase or other backend
  // For now, using local storage with optional cloud sync placeholder

  Future<SharedPreferences> _prefs() {
    return SharedPreferences.getInstance();
  }

  Future<List<TrainingSession>> _decodeSessions(
    List<String> sessionsJson,
  ) async {
    if (sessionsJson.length >= 40 ||
        _exceedsJsonCharThreshold(sessionsJson, 32768)) {
      return compute(_decodeTrainingSessionsInBackground, sessionsJson);
    }
    return _decodeTrainingSessionsInBackground(sessionsJson);
  }

  List<TrainingSession> _copySessions(List<TrainingSession> sessions) {
    return List<TrainingSession>.from(sessions, growable: false);
  }

  void _updateSessionsCache(
    List<TrainingSession> sessions, {
    required bool synced,
  }) {
    _sessionsCache = _copySessions(sessions)
      ..sort((a, b) => b.dateTime.compareTo(a.dateTime));
    _sessionsCacheSynced = synced;
    _sessionsCacheVersion++;
  }

  Future<void> _migrateLegacySessionsIfNeeded(
    SecureStorageService secureStorage,
  ) async {
    final epoch = _cacheEpoch;
    final storageEpoch = secureStorage.clearEpoch;
    List<String>? legacy = secureStorage.getStringList(_trainingSessionsKey);
    if (legacy == null || legacy.isEmpty) {
      final prefs = await _prefs();
      if (epoch != _cacheEpoch || storageEpoch != secureStorage.clearEpoch) {
        return;
      }
      legacy = prefs.getStringList(_trainingSessionsKey);
    }
    if (legacy == null || legacy.isEmpty) return;

    final args = (rawItems: legacy, prefix: _sessionKeyPrefix);
    final result =
        legacy.length >= 10 || _exceedsJsonCharThreshold(legacy, 8192)
        ? await compute(_buildShardedMapByIdIsolate, args)
        : _buildShardedMapByIdIsolate(args);
    if (result.corruptCount > 0) {
      unawaited(
        CrashReportingService.instance.recordError(
          StateError(
            'Legacy training migration saw ${result.corruptCount} corrupt entries '
            '(${result.firstError ?? 'unknown'})',
          ),
          StackTrace.current,
          reason: 'training_legacy_migration_corrupt_entries',
        ),
      );
    }
    final entries = result.entries;
    if (epoch != _cacheEpoch || storageEpoch != secureStorage.clearEpoch) {
      return;
    }
    await secureStorage.domainPutAll(
      SecureStorageDomain.trainingHistory,
      entries,
      expectedEpoch: storageEpoch,
    );
    if (epoch != _cacheEpoch || storageEpoch != secureStorage.clearEpoch) {
      return;
    }
    if (secureStorage.isHealthy) {
      await secureStorage.removeBoth(_trainingSessionsKey);
    }
  }

  Future<List<String>> _loadRawSessionsJson() async {
    final secureStorage = SecureStorageService.instance;
    await secureStorage.init();
    await _migrateLegacySessionsIfNeeded(secureStorage);
    final entries = await secureStorage.domainGetAllStrings(
      SecureStorageDomain.trainingHistory,
      prefix: _sessionKeyPrefix,
    );
    return entries.values.toList(growable: false);
  }

  Future<void> _saveSessionsSharded(
    List<TrainingSession> sessionsToWrite, {
    Iterable<String> removeSessionIds = const <String>[],
    int? expectedEpoch,
    int? expectedStorageEpoch,
  }) async {
    if (expectedEpoch != null && expectedEpoch != _cacheEpoch) return;
    final secureStorage = SecureStorageService.instance;
    await secureStorage.init();
    if (expectedEpoch != null && expectedEpoch != _cacheEpoch) return;

    if (sessionsToWrite.length == 1) {
      final single = sessionsToWrite.first;
      final encodedList = await _encodeSessionsForStorage(sessionsToWrite);
      if (expectedEpoch != null && expectedEpoch != _cacheEpoch) return;
      await secureStorage.domainPut(
        SecureStorageDomain.trainingHistory,
        _sessionStorageKey(single.id),
        encodedList.first,
        expectedEpoch: expectedStorageEpoch,
      );
    } else if (sessionsToWrite.isNotEmpty) {
      final encoded = await _encodeSessionsForStorage(sessionsToWrite);
      if (expectedEpoch != null && expectedEpoch != _cacheEpoch) return;
      final batch = <String, String>{};
      for (var i = 0; i < sessionsToWrite.length; i++) {
        batch[_sessionStorageKey(sessionsToWrite[i].id)] = encoded[i];
      }
      await secureStorage.domainPutAll(
        SecureStorageDomain.trainingHistory,
        batch,
        expectedEpoch: expectedStorageEpoch,
      );
    }
    if (expectedEpoch != null && expectedEpoch != _cacheEpoch) return;
    final keysToRemove = removeSessionIds
        .map(_sessionStorageKey)
        .toList(growable: false);
    if (keysToRemove.isNotEmpty) {
      await secureStorage.domainRemoveAll(
        SecureStorageDomain.trainingHistory,
        keysToRemove,
      );
    }
    if (expectedEpoch != null && expectedEpoch != _cacheEpoch) return;
    if (secureStorage.isHealthy) {
      await secureStorage.removeBoth(_trainingSessionsKey);
    }
  }

  Future<List<TrainingSession>> _loadSessionsFromStorage() async {
    final sessionsJson = await _loadRawSessionsJson();
    return _decodeSessions(sessionsJson);
  }

  Future<
    ({
      bool saved,
      bool isNewSession,
      TrainingSession? normalizedSession,
      List<TrainingSession> repairedSessions,
      List<TrainingSession> sessions,
      ({EquipmentItem? running, EquipmentItem? cycling})? defaults,
      int epoch,
      int storageEpoch,
    })
  >
  _persistTrainingSession(
    TrainingSession session, {
    String? replaceSessionId,
  }) async {
    final epoch = _cacheEpoch;
    final storageEpoch = SecureStorageService.instance.clearEpoch;
    final wipeEpoch = AwsBackupService.instance.wipeEpoch;
    final sessions = _sessionsCache == null
        ? List<TrainingSession>.from(await _loadSessionsFromStorage())
        : List<TrainingSession>.from(_sessionsCache!);
    if (epoch != _cacheEpoch) {
      return (
        saved: false,
        isNewSession: false,
        normalizedSession: null,
        repairedSessions: const <TrainingSession>[],
        sessions: const <TrainingSession>[],
        defaults: null,
        epoch: epoch,
        storageEpoch: storageEpoch,
      );
    }
    final normalizedSession = await _normalizeForPersistence(session);
    if (epoch != _cacheEpoch) {
      return (
        saved: false,
        isNewSession: false,
        normalizedSession: null,
        repairedSessions: const <TrainingSession>[],
        sessions: const <TrainingSession>[],
        defaults: null,
        epoch: epoch,
        storageEpoch: storageEpoch,
      );
    }

    final existingIndex = sessions.indexWhere((existing) {
      if (replaceSessionId != null && existing.id == replaceSessionId) {
        return true;
      }
      return existing.id == normalizedSession.id;
    });

    bool isNewSession = false;
    if (existingIndex >= 0) {
      sessions[existingIndex] = normalizedSession;
    } else {
      sessions.add(normalizedSession);
      isNewSession = true;
    }

    sessions.sort((a, b) => b.dateTime.compareTo(a.dateTime));
    final defaults = await _loadDefaultEquipmentByFamily();
    final equipmentProfile = await UserProfileService().getProfile();
    final repairedSessions = await _repairEquipmentAssignments(
      sessions,
      runningDefault: defaults.running,
      cyclingDefault: defaults.cycling,
      defaultsPreloaded: true,
      knownEquipmentIds: {
        for (final item in equipmentProfile.equipment) item.id,
      },
      externalGearToEquipmentId: _buildExternalGearMap(
        equipmentProfile.equipment,
      ),
    );
    final previousById = <String, TrainingSession>{
      for (final existing in sessions) existing.id: existing,
    };
    final changedSessions = <TrainingSession>[];
    for (final item in repairedSessions) {
      final prev = previousById[item.id];
      if (prev == null || !identical(prev, item)) {
        changedSessions.add(item);
      }
    }
    final removeIds = <String>[
      if (replaceSessionId != null && replaceSessionId != normalizedSession.id)
        replaceSessionId,
    ];
    if (epoch != _cacheEpoch) {
      return (
        saved: false,
        isNewSession: false,
        normalizedSession: null,
        repairedSessions: const <TrainingSession>[],
        sessions: const <TrainingSession>[],
        defaults: null,
        epoch: epoch,
        storageEpoch: storageEpoch,
      );
    }
    await _saveSessionsSharded(
      changedSessions.isEmpty
          ? <TrainingSession>[normalizedSession]
          : changedSessions,
      removeSessionIds: removeIds,
      expectedEpoch: epoch,
      expectedStorageEpoch: storageEpoch,
    );
    if (epoch != _cacheEpoch) {
      return (
        saved: false,
        isNewSession: false,
        normalizedSession: null,
        repairedSessions: const <TrainingSession>[],
        sessions: const <TrainingSession>[],
        defaults: null,
        epoch: epoch,
        storageEpoch: storageEpoch,
      );
    }
    AwsBackupService.instance.scheduleSync(expectedWipeEpoch: wipeEpoch);
    _updateSessionsCache(repairedSessions, synced: false);
    return (
      saved: true,
      isNewSession: isNewSession,
      normalizedSession: normalizedSession,
      repairedSessions: repairedSessions,
      sessions: sessions,
      defaults: defaults,
      epoch: epoch,
      storageEpoch: storageEpoch,
    );
  }

  Future<void> _runPostSaveEffects({
    required TrainingSession normalizedSession,
    required List<TrainingSession> repairedSessions,
    required List<TrainingSession> sessions,
    required ({EquipmentItem? running, EquipmentItem? cycling}) defaults,
    required int epoch,
    required int storageEpoch,
    required int coachEpoch,
    required bool awardXp,
    required bool isNewSession,
    required bool refreshCoach,
    required String coachReason,
  }) async {
    final wipeEpoch = AwsBackupService.instance.wipeEpoch;
    final profileEpoch = UserProfileService.cacheEpoch;
    try {
      if (epoch != _cacheEpoch ||
          wipeEpoch != AwsBackupService.instance.wipeEpoch) {
        return;
      }
      await _syncEquipmentState(
        repairedSessions,
        alreadyRepaired: true,
        preloadedDefaults: defaults,
        expectedEpoch: epoch,
        expectedStorageEpoch: storageEpoch,
      );
      if (epoch != _cacheEpoch ||
          wipeEpoch != AwsBackupService.instance.wipeEpoch) {
        return;
      }

      // Queue transaction for Unity Game mode sync
      try {
        final calories = CalorieCalculator.estimate(normalizedSession);
        final signaturePayload =
            '${normalizedSession.id}:$calories:${normalizedSession.distance}:${normalizedSession.dateTime.toIso8601String()}';

        final keyBytes = utf8.encode(AwsConfig.hmacSecretKey);
        final payloadBytes = utf8.encode(signaturePayload);
        final hmacSha256 = Hmac(sha256, keyBytes);
        final digest = hmacSha256.convert(payloadBytes);
        final signature = digest.toString();

        final transaction = PendingSyncTransaction(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          workoutId: normalizedSession.id,
          calories: calories,
          distance: normalizedSession.distance,
          timestamp: DateTime.now(),
          isProcessed: false,
          hmacSignature: signature,
        );
        if (epoch != _cacheEpoch ||
            wipeEpoch != AwsBackupService.instance.wipeEpoch) {
          return;
        }
        await UnitySyncQueueService.instance.addTransaction(transaction);
      } catch (e) {
        debugPrint(
          '[TrainingService] Failed to queue Unity sync transaction: $e',
        );
      }
      if (epoch != _cacheEpoch ||
          wipeEpoch != AwsBackupService.instance.wipeEpoch) {
        return;
      }

      if (awardXp && isNewSession) {
        final profileService = UserProfileService();
        final xpService = XpService(profileService, this);
        await xpService.processNewWorkout(
          normalizedSession,
          allSessionsOverride: sessions,
          expectedWipeEpoch: wipeEpoch,
          expectedProfileEpoch: profileEpoch,
        );
      }
      if (epoch != _cacheEpoch ||
          wipeEpoch != AwsBackupService.instance.wipeEpoch) {
        return;
      }
      try {
        await StreakWagerService.instance.syncWagerProgress(
          sessions: sessions,
          profileService: UserProfileService(),
        );
      } catch (e) {
        debugPrint(
          '[TrainingService] Failed to sync streak wager progress: $e',
        );
      }
      if (epoch != _cacheEpoch ||
          wipeEpoch != AwsBackupService.instance.wipeEpoch ||
          coachEpoch != TrainingPlanService.cacheEpoch) {
        return;
      }

      final coachService = TrainingPlanService();
      if (refreshCoach) {
        await coachService.autoRefreshCurrentCoachWeek(reason: coachReason);
      } else {
        await coachService.markCoachDataChanged(
          coachReason,
          expectedEpoch: coachEpoch,
        );
      }
      if (epoch == _cacheEpoch) {
        AppRefreshService.instance.bump(
          domains: const {RefreshDomain.training},
        );
      }
    } catch (e) {
      debugPrint('[TrainingService] Post-save background effect failed: $e');
    }
  }

  Future<({EquipmentItem? running, EquipmentItem? cycling})>
  _loadDefaultEquipmentByFamily() async {
    final profileService = UserProfileService();
    final results = await Future.wait<EquipmentItem?>([
      profileService.getDefaultEquipmentForActivityAsync(ActivityType.running),
      profileService.getDefaultEquipmentForActivityAsync(ActivityType.cycling),
    ]);
    return (running: results[0], cycling: results[1]);
  }

  /// Everything that must be true of a session before it is written to disk.
  ///
  /// Splits are derived here so that recorded and manually enriched sessions
  /// get the same lap table as imported ones — the splits table, the
  /// fastest/slowest kilometre and the VO2max estimator all read from it.
  Future<TrainingSession> _normalizeForPersistence(
    TrainingSession session, {
    ({EquipmentItem? running, EquipmentItem? cycling})? preloadedDefaults,
  }) async {
    final withEquipment = await _attachDefaultEquipmentIfNeeded(
      session,
      preloadedDefaults: preloadedDefaults,
    );
    return _splitDerivation.enrich(withEquipment);
  }

  Future<TrainingSession> _attachDefaultEquipmentIfNeeded(
    TrainingSession session, {
    ({EquipmentItem? running, EquipmentItem? cycling})? preloadedDefaults,
  }) async {
    if (session.equipmentId != null ||
        (session.externalGearId?.trim().isNotEmpty ?? false) ||
        session.distance <= 0) {
      return session;
    }

    if (!session.activityType.isRunningLike &&
        !session.activityType.isCyclingLike) {
      return session;
    }

    final EquipmentItem? defaultEquipment;
    if (preloadedDefaults != null) {
      defaultEquipment = session.activityType.isRunningLike
          ? preloadedDefaults.running
          : preloadedDefaults.cycling;
    } else {
      final profileService = UserProfileService();
      defaultEquipment = await profileService
          .getDefaultEquipmentForActivityAsync(session.activityType);
    }
    if (defaultEquipment == null) {
      return session;
    }

    if (!_isSessionWithinEquipmentWindow(session, defaultEquipment)) {
      return session;
    }

    return session.copyWith(equipmentId: defaultEquipment.id);
  }

  bool _isSessionWithinEquipmentWindow(
    TrainingSession session,
    EquipmentItem equipment,
  ) {
    if (session.dateTime.isBefore(equipment.addedAt)) {
      return false;
    }

    final retiredAt = equipment.retiredAt;
    if (retiredAt != null && session.dateTime.isAfter(retiredAt)) {
      return false;
    }

    return true;
  }

  static Map<String, String> _buildExternalGearMap(
    Iterable<EquipmentItem> equipment,
  ) {
    return {
      for (final item in equipment)
        if (item.externalGearId != null &&
            item.externalGearId!.trim().isNotEmpty)
          item.externalGearId!.trim(): item.id,
    };
  }

  Future<List<TrainingSession>> _repairEquipmentAssignments(
    List<TrainingSession> sessions, {
    EquipmentItem? runningDefault,
    EquipmentItem? cyclingDefault,
    bool defaultsPreloaded = false,
    Set<String>? knownEquipmentIds,
    Map<String, String>? externalGearToEquipmentId,
  }) async {
    if (sessions.isEmpty) {
      return sessions;
    }

    final EquipmentItem? resolvedRunning;
    final EquipmentItem? resolvedCycling;
    if (defaultsPreloaded || runningDefault != null || cyclingDefault != null) {
      resolvedRunning = runningDefault;
      resolvedCycling = cyclingDefault;
    } else {
      final loaded = await _loadDefaultEquipmentByFamily();
      resolvedRunning = loaded.running;
      resolvedCycling = loaded.cycling;
    }

    return sessions
        .map((session) {
          final existingId = session.equipmentId;
          final hasKnownEquipment =
              existingId != null &&
              existingId.isNotEmpty &&
              (knownEquipmentIds == null ||
                  knownEquipmentIds.contains(existingId));
          if (hasKnownEquipment || session.distance <= 0) {
            return session;
          }

          final rawExternalGearId = session.externalGearId?.trim();
          if (rawExternalGearId != null && rawExternalGearId.isNotEmpty) {
            final mappedId = externalGearToEquipmentId?[rawExternalGearId];
            if (mappedId != null &&
                mappedId.isNotEmpty &&
                (knownEquipmentIds == null ||
                    knownEquipmentIds.contains(mappedId))) {
              return session.copyWith(equipmentId: mappedId);
            }
            // Preserve unmapped external Strava gear IDs instead of collapsing
            // multi-shoe rotations onto the single default shoe.
            return session;
          }

          if (existingId != null && existingId.isNotEmpty) {
            final legacyMappedId = externalGearToEquipmentId?[existingId];
            if (legacyMappedId != null &&
                legacyMappedId.isNotEmpty &&
                (knownEquipmentIds == null ||
                    knownEquipmentIds.contains(legacyMappedId))) {
              return session.copyWith(equipmentId: legacyMappedId);
            }
          }

          if (session.activityType.isRunningLike &&
              resolvedRunning != null &&
              _isSessionWithinEquipmentWindow(session, resolvedRunning)) {
            return session.copyWith(equipmentId: resolvedRunning.id);
          }

          if (session.activityType.isCyclingLike &&
              resolvedCycling != null &&
              _isSessionWithinEquipmentWindow(session, resolvedCycling)) {
            return session.copyWith(equipmentId: resolvedCycling.id);
          }

          return session;
        })
        .toList(growable: false);
  }

  Future<void> _syncEquipmentState(
    List<TrainingSession> sessions, {
    int? expectedCacheVersion,
    int? expectedEpoch,
    int? expectedStorageEpoch,
    int? expectedProfileEpoch,
    int? expectedWipeEpoch,
    bool alreadyRepaired = false,
    ({EquipmentItem? running, EquipmentItem? cycling})? preloadedDefaults,
  }) async {
    final epoch = expectedEpoch ?? _cacheEpoch;
    final storageEpoch =
        expectedStorageEpoch ?? SecureStorageService.instance.clearEpoch;
    final profileEpoch = expectedProfileEpoch ?? UserProfileService.cacheEpoch;
    final wipeEpoch = expectedWipeEpoch ?? AwsBackupService.instance.wipeEpoch;
    bool isStale() =>
        epoch != _cacheEpoch ||
        storageEpoch != SecureStorageService.instance.clearEpoch ||
        profileEpoch != UserProfileService.cacheEpoch ||
        wipeEpoch != AwsBackupService.instance.wipeEpoch ||
        (expectedCacheVersion != null &&
            expectedCacheVersion != _sessionsCacheVersion);
    if (isStale()) return;
    final profileService = UserProfileService();
    final profile = await profileService.getProfile();
    if (isStale()) return;
    final equipmentById = {for (final item in profile.equipment) item.id: item};
    final externalGearToEquipmentId = _buildExternalGearMap(profile.equipment);
    final repairedSessions = alreadyRepaired
        ? sessions
        : await _repairEquipmentAssignments(
            sessions,
            runningDefault: preloadedDefaults?.running,
            cyclingDefault: preloadedDefaults?.cycling,
            defaultsPreloaded: preloadedDefaults != null,
            knownEquipmentIds: equipmentById.keys.toSet(),
            externalGearToEquipmentId: externalGearToEquipmentId,
          );
    if (isStale()) return;

    if (!alreadyRepaired) {
      final changedSessions = <TrainingSession>[];
      for (var index = 0; index < repairedSessions.length; index++) {
        if (index >= sessions.length ||
            !identical(repairedSessions[index], sessions[index])) {
          changedSessions.add(repairedSessions[index]);
        }
      }
      if (changedSessions.isNotEmpty) {
        if (isStale()) return;
        await _saveSessionsSharded(
          changedSessions,
          expectedEpoch: epoch,
          expectedStorageEpoch: storageEpoch,
        );
        if (isStale()) return;
      }
    }

    final distanceByEquipmentId = <String, double>{};
    for (final session in repairedSessions) {
      final equipmentId = session.equipmentId;
      if (equipmentId == null) {
        continue;
      }
      if (!equipmentById.containsKey(equipmentId)) {
        continue;
      }
      distanceByEquipmentId.update(
        equipmentId,
        (value) => value + session.distance,
        ifAbsent: () => session.distance,
      );
    }

    var hasEquipmentChanges = false;
    final updatedEquipment = profile.equipment
        .map((item) {
          final linkedDistance = distanceByEquipmentId[item.id] ?? 0;
          final expectedTotalDistance = item.initialDistance + linkedDistance;
          if ((item.totalDistance - expectedTotalDistance).abs() < 0.01) {
            return item;
          }
          hasEquipmentChanges = true;
          return item.copyWith(totalDistance: expectedTotalDistance);
        })
        .toList(growable: false);

    if (hasEquipmentChanges) {
      if (isStale()) return;
      await profileService.saveProfile(
        profile.copyWith(equipment: updatedEquipment),
        expectedEpoch: profileEpoch,
        expectedWipeEpoch: wipeEpoch,
      );
      if (isStale()) return;
    }

    if (isStale()) return;
    _updateSessionsCache(repairedSessions, synced: true);
  }

  void _scheduleEquipmentSyncIfNeeded() {
    if (_sessionsCacheSynced || _sessionsCache == null) {
      return;
    }

    final expectedVersion = _sessionsCacheVersion;
    final expectedEpoch = _cacheEpoch;
    final sessionsSnapshot = _copySessions(_sessionsCache!);
    _equipmentSyncFuture ??= _syncEquipmentState(
      sessionsSnapshot,
      expectedCacheVersion: expectedVersion,
      expectedEpoch: expectedEpoch,
    ).whenComplete(() => _equipmentSyncFuture = null);
    unawaited(_equipmentSyncFuture);
  }

  /// Recalculates equipment assignment fallbacks and total mileage across all
  /// stored sessions (e.g. after editing a shoe's start date `addedAt`).
  Future<void> recalculateEquipmentMileage() async {
    final epoch = _cacheEpoch;
    final storageEpoch = SecureStorageService.instance.clearEpoch;
    final profileEpoch = UserProfileService.cacheEpoch;
    final wipeEpoch = AwsBackupService.instance.wipeEpoch;
    bool isStale() =>
        epoch != _cacheEpoch ||
        storageEpoch != SecureStorageService.instance.clearEpoch ||
        profileEpoch != UserProfileService.cacheEpoch ||
        wipeEpoch != AwsBackupService.instance.wipeEpoch;
    final sessions = await getAllTrainingSessions();
    if (isStale()) return;
    await _syncEquipmentState(
      sessions,
      alreadyRepaired: false,
      expectedEpoch: epoch,
      expectedStorageEpoch: storageEpoch,
      expectedProfileEpoch: profileEpoch,
      expectedWipeEpoch: wipeEpoch,
    );
    if (isStale()) return;
    AppRefreshService.instance.bump(domains: const {RefreshDomain.training});
  }

  /// Returns summaries of external Strava gear IDs present on stored sessions
  /// that are not yet linked to any local [EquipmentItem].
  Future<
    List<
      ({
        String externalGearId,
        String? displayName,
        int sessionCount,
        double totalDistanceKm,
      })
    >
  >
  getUnlinkedExternalGearSummaries() async {
    final profile = await UserProfileService().getProfile();
    final mappedExternalIds = <String>{
      for (final item in profile.equipment)
        if (item.externalGearId != null &&
            item.externalGearId!.trim().isNotEmpty)
          item.externalGearId!.trim(),
    };
    final sessions = await getAllTrainingSessions();
    final counts = <String, int>{};
    final distances = <String, double>{};
    final names = <String, String>{};
    for (final session in sessions) {
      final extId = session.externalGearId?.trim();
      if (extId == null || extId.isEmpty || mappedExternalIds.contains(extId)) {
        continue;
      }
      counts.update(extId, (v) => v + 1, ifAbsent: () => 1);
      distances.update(
        extId,
        (v) => v + session.distance,
        ifAbsent: () => session.distance,
      );
      final name = session.externalGearName?.trim();
      if (name != null && name.isNotEmpty && !names.containsKey(extId)) {
        names[extId] = name;
      }
    }
    final result = [
      for (final entry in counts.entries)
        (
          externalGearId: entry.key,
          displayName: names[entry.key],
          sessionCount: entry.value,
          totalDistanceKm: distances[entry.key] ?? 0.0,
        ),
    ]..sort((a, b) => b.totalDistanceKm.compareTo(a.totalDistanceKm));
    return result;
  }

  /// Binds an external Strava gear ID to a local [EquipmentItem] and
  /// retroactively reassigns all matching sessions, updating shoe mileage.
  Future<({int updatedSessions, double totalDistanceKm})>
  linkExternalGearToEquipment({
    required String externalGearId,
    required String equipmentId,
  }) async {
    final trimmedExternalId = externalGearId.trim();
    if (trimmedExternalId.isEmpty || equipmentId.trim().isEmpty) {
      return (updatedSessions: 0, totalDistanceKm: 0.0);
    }

    final epoch = _cacheEpoch;
    final storageEpoch = SecureStorageService.instance.clearEpoch;
    final profileEpoch = UserProfileService.cacheEpoch;
    final wipeEpoch = AwsBackupService.instance.wipeEpoch;
    bool isStale() =>
        epoch != _cacheEpoch ||
        storageEpoch != SecureStorageService.instance.clearEpoch ||
        profileEpoch != UserProfileService.cacheEpoch ||
        wipeEpoch != AwsBackupService.instance.wipeEpoch;
    final profileService = UserProfileService();
    final profile = await profileService.getProfile();
    if (isStale()) return (updatedSessions: 0, totalDistanceKm: 0.0);
    final updatedProfileEquipment = profile.equipment
        .map((item) {
          if (item.id == equipmentId) {
            return item.copyWith(externalGearId: trimmedExternalId);
          }
          if (item.externalGearId?.trim() == trimmedExternalId) {
            return item.copyWith(clearExternalGearId: true);
          }
          return item;
        })
        .toList(growable: false);
    final updatedProfile = profile.copyWith(equipment: updatedProfileEquipment);
    await profileService.saveProfile(
      updatedProfile,
      expectedEpoch: profileEpoch,
      expectedWipeEpoch: wipeEpoch,
    );
    if (isStale()) return (updatedSessions: 0, totalDistanceKm: 0.0);

    final sessions = await getAllTrainingSessions();
    if (isStale()) return (updatedSessions: 0, totalDistanceKm: 0.0);
    final changedSessions = <TrainingSession>[];
    final nextSessions = sessions
        .map((session) {
          final matchesExternal =
              session.externalGearId?.trim() == trimmedExternalId;
          final matchesLegacy =
              (session.externalGearId?.trim().isEmpty ?? true) &&
              session.equipmentId == trimmedExternalId;
          if ((matchesExternal || matchesLegacy) &&
              session.equipmentId != equipmentId) {
            final updated = session.copyWith(
              equipmentId: equipmentId,
              externalGearId: trimmedExternalId,
            );
            changedSessions.add(updated);
            return updated;
          }
          return session;
        })
        .toList(growable: false);

    if (changedSessions.isNotEmpty) {
      await _saveSessionsSharded(
        changedSessions,
        expectedEpoch: epoch,
        expectedStorageEpoch: storageEpoch,
      );
      if (isStale()) return (updatedSessions: 0, totalDistanceKm: 0.0);
    }

    await _syncEquipmentState(
      nextSessions,
      alreadyRepaired: true,
      expectedEpoch: epoch,
      expectedStorageEpoch: storageEpoch,
      expectedProfileEpoch: profileEpoch,
      expectedWipeEpoch: wipeEpoch,
    );
    if (isStale()) return (updatedSessions: 0, totalDistanceKm: 0.0);
    final refreshedProfile = await profileService.getProfile();
    if (isStale()) return (updatedSessions: 0, totalDistanceKm: 0.0);
    final refreshedItem = refreshedProfile.equipment
        .where((item) => item.id == equipmentId)
        .firstOrNull;
    AppRefreshService.instance.bump(domains: const {RefreshDomain.training});
    return (
      updatedSessions: changedSessions.length,
      totalDistanceKm: refreshedItem?.totalDistance ?? 0.0,
    );
  }

  /// Save training session locally and enqueue encrypted cloud backup sync.
  Future<void> saveTrainingSession(TrainingSession session) async {
    await saveTrainingSessionWithCoachSync(session);
    if (AwsBackupService.instance.isAvailable) {
      unawaited(
        AwsBackupService.instance.flushPendingSync(reason: 'session_saved'),
      );
    }
  }

  Future<void> saveTrainingSessionWithCoachSync(
    TrainingSession session, {
    bool refreshCoach = true,
    bool awaitPostSaveEffects = false,
  }) async {
    final coachEpoch = TrainingPlanService.cacheEpoch;
    final persisted = await _persistTrainingSession(session);
    if (!persisted.saved || persisted.normalizedSession == null) return;
    AppRefreshService.instance.bump(domains: const {RefreshDomain.training});
    unawaited(WidgetKitSyncService.instance.syncAfterSessionSave());

    final postSave = _runPostSaveEffects(
      normalizedSession: persisted.normalizedSession!,
      repairedSessions: persisted.repairedSessions,
      sessions: persisted.sessions,
      defaults: persisted.defaults!,
      epoch: persisted.epoch,
      storageEpoch: persisted.storageEpoch,
      coachEpoch: coachEpoch,
      awardXp: true,
      isNewSession: persisted.isNewSession,
      refreshCoach: refreshCoach,
      coachReason: 'New training session saved',
    );
    _pendingPostSaveFuture = postSave;
    if (awaitPostSaveEffects) {
      await postSave;
    } else {
      unawaited(postSave);
    }
  }

  /// Applies multiple session upserts and deletions in a single storage write
  /// to eliminate O(N²) JSON serialization during bulk Strava imports.
  Future<void> applySyncBatch({
    List<TrainingSession> upserts = const [],
    List<String> deleteIds = const [],
    bool refreshCoach = false,
    String reason = 'Strava sync updated training history',
    int? expectedWipeEpoch,
  }) async {
    if (upserts.isEmpty && deleteIds.isEmpty) return;
    final epoch = _cacheEpoch;
    final storageEpoch = SecureStorageService.instance.clearEpoch;
    final wipeEpoch = expectedWipeEpoch ?? AwsBackupService.instance.wipeEpoch;
    if (AwsBackupService.instance.wipeEpoch != wipeEpoch) return;
    final coachEpoch = TrainingPlanService.cacheEpoch;

    bool isEpochValid() =>
        epoch == _cacheEpoch &&
        AwsBackupService.instance.wipeEpoch == wipeEpoch;

    final existingSessions = _sessionsCache == null
        ? await _loadSessionsFromStorage()
        : _sessionsCache!;
    if (!isEpochValid()) return;
    final deleteSet = deleteIds.toSet();
    final sessionsById = <String, TrainingSession>{
      for (final session in existingSessions)
        if (!deleteSet.contains(session.id)) session.id: session,
    };

    final defaults = await _loadDefaultEquipmentByFamily();
    if (!isEpochValid()) return;
    for (var i = 0; i < upserts.length; i++) {
      if (i > 0 && i % 20 == 0) {
        await Future<void>.delayed(Duration.zero);
        if (!isEpochValid()) return;
      }
      final normalizedSession = await _normalizeForPersistence(
        upserts[i],
        preloadedDefaults: defaults,
      );
      if (!isEpochValid()) return;
      sessionsById[normalizedSession.id] = normalizedSession;
    }

    final updatedSessions = sessionsById.values.toList(growable: false)
      ..sort((a, b) => b.dateTime.compareTo(a.dateTime));
    final equipmentProfile = await UserProfileService().getProfile();
    if (!isEpochValid()) return;
    final repairedSessions = await _repairEquipmentAssignments(
      updatedSessions,
      runningDefault: defaults.running,
      cyclingDefault: defaults.cycling,
      defaultsPreloaded: true,
      knownEquipmentIds: {
        for (final item in equipmentProfile.equipment) item.id,
      },
      externalGearToEquipmentId: _buildExternalGearMap(
        equipmentProfile.equipment,
      ),
    );
    if (!isEpochValid()) return;
    final upsertIds = upserts.map((u) => u.id).toSet();
    final changedUpsertSessions = repairedSessions
        .where(
          (s) => !identical(sessionsById[s.id], s) || upsertIds.contains(s.id),
        )
        .toList(growable: false);
    if (!isEpochValid()) return;

    await _saveSessionsSharded(
      changedUpsertSessions.isEmpty ? repairedSessions : changedUpsertSessions,
      expectedEpoch: epoch,
      expectedStorageEpoch: storageEpoch,
    );
    if (!isEpochValid()) return;
    AwsBackupService.instance.scheduleSync(expectedWipeEpoch: wipeEpoch);
    _updateSessionsCache(repairedSessions, synced: false);
    await _syncEquipmentState(
      repairedSessions,
      alreadyRepaired: true,
      preloadedDefaults: defaults,
      expectedEpoch: epoch,
      expectedStorageEpoch: storageEpoch,
    );
    if (!isEpochValid()) return;

    final coachService = TrainingPlanService();
    if (refreshCoach) {
      await coachService.autoRefreshCurrentCoachWeek(reason: reason);
    } else {
      await coachService.markCoachDataChanged(
        reason,
        expectedEpoch: coachEpoch,
      );
    }
    if (!isEpochValid()) return;
    AppRefreshService.instance.bump(domains: const {RefreshDomain.training});
    unawaited(WidgetKitSyncService.instance.syncAfterSessionSave());
  }

  Future<void> saveTrainingSessionsBatchWithCoachSync(
    List<TrainingSession> sessions, {
    bool refreshCoach = true,
    String reason = 'Training sessions imported',
    int? expectedWipeEpoch,
  }) async {
    if (sessions.isEmpty) {
      return;
    }
    final epoch = _cacheEpoch;
    final storageEpoch = SecureStorageService.instance.clearEpoch;
    final wipeEpoch = expectedWipeEpoch ?? AwsBackupService.instance.wipeEpoch;
    if (AwsBackupService.instance.wipeEpoch != wipeEpoch) return;
    final coachEpoch = TrainingPlanService.cacheEpoch;

    bool isEpochValid() =>
        epoch == _cacheEpoch &&
        AwsBackupService.instance.wipeEpoch == wipeEpoch;

    final currentSessions = _sessionsCache == null
        ? await _loadSessionsFromStorage()
        : _copySessions(_sessionsCache!);
    if (!isEpochValid()) return;
    final sessionsById = <String, TrainingSession>{
      for (final session in currentSessions) session.id: session,
    };
    final newSessions = <TrainingSession>[];

    final defaults = await _loadDefaultEquipmentByFamily();
    if (!isEpochValid()) return;
    for (var i = 0; i < sessions.length; i++) {
      if (i > 0 && i % 20 == 0) {
        await Future<void>.delayed(Duration.zero);
        if (!isEpochValid()) return;
      }
      final normalizedSession = await _normalizeForPersistence(
        sessions[i],
        preloadedDefaults: defaults,
      );
      if (!isEpochValid()) return;
      final existing = sessionsById[normalizedSession.id];
      if (existing == null) {
        newSessions.add(normalizedSession);
      }
      sessionsById[normalizedSession.id] = normalizedSession;
    }

    final updatedSessions = sessionsById.values.toList(growable: false)
      ..sort((a, b) => b.dateTime.compareTo(a.dateTime));
    final equipmentProfile = await UserProfileService().getProfile();
    if (!isEpochValid()) return;
    final repairedSessions = await _repairEquipmentAssignments(
      updatedSessions,
      runningDefault: defaults.running,
      cyclingDefault: defaults.cycling,
      defaultsPreloaded: true,
      knownEquipmentIds: {
        for (final item in equipmentProfile.equipment) item.id,
      },
      externalGearToEquipmentId: _buildExternalGearMap(
        equipmentProfile.equipment,
      ),
    );
    if (!isEpochValid()) return;
    final importIds = sessions.map((s) => s.id).toSet();
    final changedImportSessions = repairedSessions
        .where(
          (s) => !identical(sessionsById[s.id], s) || importIds.contains(s.id),
        )
        .toList(growable: false);
    if (!isEpochValid()) return;

    await _saveSessionsSharded(
      changedImportSessions.isEmpty ? repairedSessions : changedImportSessions,
      expectedEpoch: epoch,
      expectedStorageEpoch: storageEpoch,
    );
    if (!isEpochValid()) return;
    AwsBackupService.instance.scheduleSync(expectedWipeEpoch: wipeEpoch);
    _updateSessionsCache(repairedSessions, synced: false);
    await _syncEquipmentState(
      repairedSessions,
      alreadyRepaired: true,
      preloadedDefaults: defaults,
      expectedEpoch: epoch,
      expectedStorageEpoch: storageEpoch,
    );
    if (!isEpochValid()) return;

    if (newSessions.isNotEmpty) {
      final profileService = UserProfileService();
      final xpService = XpService(profileService, this);
      await xpService.processNewWorkoutsBatch(
        newSessions,
        allSessionsOverride: updatedSessions,
      );
      if (!isEpochValid()) return;
    }

    final coachService = TrainingPlanService();
    if (refreshCoach) {
      await coachService.autoRefreshCurrentCoachWeek(reason: reason);
    } else {
      await coachService.markCoachDataChanged(
        reason,
        expectedEpoch: coachEpoch,
      );
    }
    if (!isEpochValid()) return;
    AppRefreshService.instance.bump(domains: const {RefreshDomain.training});
    unawaited(WidgetKitSyncService.instance.syncAfterSessionSave());
  }

  Future<void> replaceTrainingSession(
    String oldSessionId,
    TrainingSession session,
  ) async {
    await replaceTrainingSessionWithCoachSync(oldSessionId, session);
  }

  Future<void> replaceTrainingSessionWithCoachSync(
    String oldSessionId,
    TrainingSession session, {
    bool refreshCoach = true,
    bool awaitPostSaveEffects = false,
  }) async {
    final epoch = _cacheEpoch;
    final coachEpoch = TrainingPlanService.cacheEpoch;
    final persisted = await _persistTrainingSession(
      session,
      replaceSessionId: oldSessionId,
    );
    if (!persisted.saved ||
        persisted.normalizedSession == null ||
        epoch != _cacheEpoch) {
      return;
    }
    AppRefreshService.instance.bump(domains: const {RefreshDomain.training});

    final postSave = _runPostSaveEffects(
      normalizedSession: persisted.normalizedSession!,
      repairedSessions: persisted.repairedSessions,
      sessions: persisted.sessions,
      defaults: persisted.defaults!,
      epoch: persisted.epoch,
      storageEpoch: persisted.storageEpoch,
      coachEpoch: coachEpoch,
      awardXp: false,
      isNewSession: false,
      refreshCoach: refreshCoach,
      coachReason: 'Training session updated',
    );
    _pendingPostSaveFuture = postSave;
    if (awaitPostSaveEffects) {
      await postSave;
    } else {
      unawaited(postSave);
    }
  }

  /// Get all training sessions
  Future<List<TrainingSession>> getAllTrainingSessions() async {
    final epoch = _cacheEpoch;
    if (_sessionsCache == null) {
      final loadFuture = _sessionsLoadFuture ??= _loadSessionsFromStorage();
      final loadedSessions = await loadFuture.whenComplete(() {
        if (identical(_sessionsLoadFuture, loadFuture)) {
          _sessionsLoadFuture = null;
        }
      });
      if (epoch != _cacheEpoch) {
        return const <TrainingSession>[];
      }
      _updateSessionsCache(loadedSessions, synced: false);
    }

    if (epoch != _cacheEpoch || _sessionsCache == null) {
      return const <TrainingSession>[];
    }

    _scheduleEquipmentSyncIfNeeded();

    return _copySessions(_sessionsCache!);
  }

  Future<List<TrainingSession>> _getSessionsInRange(
    DateTime startInclusive,
    DateTime endExclusive,
  ) async {
    final allSessions = await getAllTrainingSessions();
    final result = <TrainingSession>[];
    for (final session in allSessions) {
      final date = session.dateTime;
      if (!date.isBefore(endExclusive)) {
        continue;
      }
      if (date.isBefore(startInclusive)) {
        break;
      }
      result.add(session);
    }
    return result;
  }

  /// Get training sessions for a specific date
  Future<List<TrainingSession>> getSessionsForDate(DateTime date) async {
    final start = DateTime(date.year, date.month, date.day);
    return _getSessionsInRange(start, start.add(const Duration(days: 1)));
  }

  /// Get training sessions for a specific week (starting Monday)
  Future<List<TrainingSession>> getSessionsForWeek(DateTime startOfWeek) async {
    final start = DateTime(
      startOfWeek.year,
      startOfWeek.month,
      startOfWeek.day,
    );
    return _getSessionsInRange(start, start.add(const Duration(days: 7)));
  }

  /// Get training sessions for a specific month
  Future<List<TrainingSession>> getSessionsForMonth(int year, int month) async {
    final start = DateTime(year, month);
    return _getSessionsInRange(start, DateTime(year, month + 1));
  }

  /// Get training sessions for a specific year
  Future<List<TrainingSession>> getSessionsForYear(int year) async {
    return _getSessionsInRange(DateTime(year), DateTime(year + 1));
  }

  /// Delete a training session
  Future<void> deleteTrainingSession(String sessionId) async {
    await deleteTrainingSessionWithCoachSync(sessionId);
  }

  Future<void> deleteTrainingSessionWithCoachSync(
    String sessionId, {
    bool refreshCoach = true,
  }) async {
    final epoch = _cacheEpoch;
    final storageEpoch = SecureStorageService.instance.clearEpoch;
    final wipeEpoch = AwsBackupService.instance.wipeEpoch;
    final coachEpoch = TrainingPlanService.cacheEpoch;

    final sessions = _sessionsCache == null
        ? await _loadSessionsFromStorage()
        : _copySessions(_sessionsCache!);
    if (epoch != _cacheEpoch) return;
    final remainingSessions = sessions
        .where((session) => session.id != sessionId)
        .toList(growable: false);
    if (epoch != _cacheEpoch) return;

    await _saveSessionsSharded(
      const <TrainingSession>[],
      removeSessionIds: <String>[sessionId],
      expectedEpoch: epoch,
      expectedStorageEpoch: storageEpoch,
    );
    if (epoch != _cacheEpoch) return;
    AwsBackupService.instance.scheduleSync(expectedWipeEpoch: wipeEpoch);
    _updateSessionsCache(remainingSessions, synced: false);
    AppRefreshService.instance.bump(domains: const {RefreshDomain.training});
    await _syncEquipmentState(
      remainingSessions,
      expectedEpoch: epoch,
      expectedStorageEpoch: storageEpoch,
    );
    if (epoch != _cacheEpoch) return;
    final coachService = TrainingPlanService();
    if (refreshCoach) {
      await coachService.autoRefreshCurrentCoachWeek(
        reason: 'Training session deleted',
      );
    } else {
      await coachService.markCoachDataChanged(
        'Training session deleted',
        expectedEpoch: coachEpoch,
      );
    }

    if (AwsBackupService.instance.isAvailable) {
      unawaited(
        AwsBackupService.instance.flushPendingSync(reason: 'session_deleted'),
      );
    }
  }

  /// Get a specific training session by ID
  Future<TrainingSession?> getTrainingSession(String sessionId) async {
    final allSessions = await getAllTrainingSessions();
    try {
      return allSessions.firstWhere((s) => s.id == sessionId);
    } catch (e) {
      return null;
    }
  }

  /// Get training statistics for dashboard
  Future<Map<String, dynamic>> getTrainingStats() async {
    final sessions = await getAllTrainingSessions();

    if (sessions.isEmpty) {
      return {
        'totalSessions': 0,
        'totalDistance': 0.0,
        'totalDuration': Duration.zero,
        'avgDistance': 0.0,
        'avgDuration': Duration.zero,
        'favoriteHRZone': 1,
        'favoritePaceZone': 1,
      };
    }

    final totalDistance = sessions.fold(
      0.0,
      (sum, session) => sum + session.distance,
    );
    final totalDuration = sessions.fold(
      Duration.zero,
      (sum, session) => sum + session.duration,
    );

    // Find most frequent HR zone and pace zone
    final hrZoneCounts = <int, int>{};
    final paceZoneCounts = <int, int>{};

    for (final session in sessions) {
      hrZoneCounts[session.heartRateZone] =
          (hrZoneCounts[session.heartRateZone] ?? 0) + 1;
      paceZoneCounts[session.paceZone] =
          (paceZoneCounts[session.paceZone] ?? 0) + 1;
    }

    final favoriteHRZone = hrZoneCounts.isNotEmpty
        ? hrZoneCounts.entries.reduce((a, b) => a.value > b.value ? a : b).key
        : 1;

    final favoritePaceZone = paceZoneCounts.isNotEmpty
        ? paceZoneCounts.entries.reduce((a, b) => a.value > b.value ? a : b).key
        : 1;

    return {
      'totalSessions': sessions.length,
      'totalDistance': totalDistance,
      'totalDuration': totalDuration,
      'avgDistance': totalDistance / sessions.length,
      'avgDuration': sessions.isEmpty
          ? Duration.zero
          : Duration(
              microseconds: totalDuration.inMicroseconds ~/ sessions.length,
            ),
      'favoriteHRZone': favoriteHRZone,
      'favoritePaceZone': favoritePaceZone,
    };
  }

  // User authentication placeholder
  Future<String?> getUserId() async {
    final prefs = await _prefs();
    return prefs.getString(_userIdKey);
  }

  Future<void> setUserId(String userId) async {
    final prefs = await _prefs();
    await prefs.setString(_userIdKey, userId);
    AwsBackupService.instance.scheduleSync();
    if (AwsBackupService.instance.isAvailable) {
      unawaited(
        AwsBackupService.instance.flushPendingSync(reason: 'user_login_sync'),
      );
    }
  }

  /// Compute a complete sports intelligence report.
  Future<SportsIntelligenceAnalysis> analyzeSportsIntelligence() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final profileService = UserProfileService();
    final results = await Future.wait<Object>([
      getAllTrainingSessions(),
      profileService.getProfile(),
    ]);
    final allSessions = results[0] as List<TrainingSession>;
    final profile = results[1] as UserProfile;
    final zoneConfig = profile.zoneConfig;

    // 1. Calculate acute/chronic training workloads and VO2max trend off the UI
    // isolate so quadratic/history scans never stall frames.
    //
    // Shared with the Load Diagnostics and Chronic Load screens through
    // TrainingLoadModel so the athlete sees one set of numbers, not one per
    // surface.
    final models = await compute(_computeSportsIntelligenceModelsIsolate, (
      sessions: List<TrainingSession>.unmodifiable(allSessions),
      profile: profile,
      referenceDate: now,
    ));
    final loadSnapshot = models.loadSnapshot;

    // Reported as weekly totals, which is how the narrative reports read them.
    final double acuteLoad = loadSnapshot.acuteDailyAverage * 7;
    final double chronicLoad = loadSnapshot.chronicDailyAverage * 7;
    final double acwr = double.parse(loadSnapshot.acwr.toStringAsFixed(2));

    final bool isOverloaded = loadSnapshot.isAcwrReliable && acwr > 1.5;
    String overloadStatusLabel;
    if (!loadSnapshot.isAcwrReliable) {
      overloadStatusLabel = 'Not enough data';
    } else {
      switch (TrainingLoadModel.statusForAcwr(acwr)) {
        case TrainingLoadStatus.undertraining:
          overloadStatusLabel = 'Undertraining';
        case TrainingLoadStatus.optimal:
          overloadStatusLabel = 'Sweet Spot';
        case TrainingLoadStatus.overreaching:
          overloadStatusLabel = 'Warning (Overreach)';
        case TrainingLoadStatus.danger:
          overloadStatusLabel = 'Overload (Danger)';
        case TrainingLoadStatus.unknown:
          overloadStatusLabel = 'Not enough data';
      }
    }

    // 2. Evaluate Stagnation (21 days)
    final days21Cutoff = today.subtract(const Duration(days: 21));

    double load21Sum = 0.0;
    for (final load in loadSnapshot.sessionLoads) {
      if (load.date.isAfter(days21Cutoff)) {
        load21Sum += load.tss;
      }
    }
    final double avgWeeklyLoad21 = load21Sum / 3.0;
    final bool isWorkloadHigh = avgWeeklyLoad21 >= 100.0;

    bool isStagnating = false;
    String stagnationReason = 'Adaptace probíhá optimálně.';

    // Try VO2max trend first
    final vo2Summary = models.vo2Summary;

    if (vo2Summary.points.length >= 2 && isWorkloadHigh) {
      final cutoff21Points = vo2Summary.points
          .where((p) => p.date.isAfter(days21Cutoff))
          .toList();
      if (cutoff21Points.length >= 2) {
        final firstPoint = cutoff21Points.first.vo2max;
        final lastPoint = cutoff21Points.last.vo2max;
        final deltaVo2 = lastPoint - firstPoint;
        if (deltaVo2.abs() < 0.3) {
          isStagnating = true;
          stagnationReason =
              'Indexy VO2max zůstávají ploché (${lastPoint.toStringAsFixed(1)} ml/kg/min) za posledních 21 dní navzdory vysokému tréninkovému objemu (${avgWeeklyLoad21.toStringAsFixed(0)} TSS/týden). Hrozí stagnace kondice z důvodu jednotvárnosti tréninku.';
        }
      }
    }

    // Fallback: Pace Efficiency
    if (!isStagnating && isWorkloadHigh) {
      final week3Cutoff = today.subtract(const Duration(days: 7));
      final week1Start = today.subtract(const Duration(days: 21));
      final week1End = today.subtract(const Duration(days: 14));

      final week1Runs = allSessions
          .where(
            (s) =>
                s.dateTime.isAfter(week1Start) &&
                s.dateTime.isBefore(week1End) &&
                s.activityType.isRunningLike &&
                s.averageHeartRate != null &&
                s.averageHeartRate! > 0 &&
                s.averagePaceMinutesPerKm != null &&
                s.averagePaceMinutesPerKm! > 0,
          )
          .toList();

      final week3Runs = allSessions
          .where(
            (s) =>
                s.dateTime.isAfter(week3Cutoff) &&
                s.activityType.isRunningLike &&
                s.averageHeartRate != null &&
                s.averageHeartRate! > 0 &&
                s.averagePaceMinutesPerKm != null &&
                s.averagePaceMinutesPerKm! > 0,
          )
          .toList();

      if (week1Runs.isNotEmpty && week3Runs.isNotEmpty) {
        double calcAvgEfficiency(List<TrainingSession> runs) {
          double sumEff = 0.0;
          for (final run in runs) {
            final double speedKmh = 60.0 / run.averagePaceMinutesPerKm!;
            sumEff += speedKmh / run.averageHeartRate!;
          }
          return sumEff / runs.length;
        }

        final double effWeek1 = calcAvgEfficiency(week1Runs);
        final double effWeek3 = calcAvgEfficiency(week3Runs);
        final double deltaPct = effWeek3 > 0
            ? (effWeek3 - effWeek1) / effWeek1
            : 0.0;

        if (deltaPct <= 0.015) {
          isStagnating = true;
          stagnationReason =
              'Poměr rychlosti a tepové frekvence (Pace Efficiency) vykazuje nulové zlepšení (${(deltaPct * 100).toStringAsFixed(1)}%) za 21 dní při průměrném zatížení ${avgWeeklyLoad21.toStringAsFixed(0)} TSS/týden. Doporučujeme zařadit polarizovanou intenzitu.';
        }
      }
    }

    if (!isWorkloadHigh) {
      stagnationReason =
          'Nízký tréninkový objem (${avgWeeklyLoad21.toStringAsFixed(0)} TSS/týden). Pro objektivní posouzení stagnace navište konzistentní týdenní zátěž.';
    }

    // 3. Predict Next-day Readiness
    double readiness = 85.0;
    final List<String> drivers = [];

    // ACWR
    //
    // The chronic window is a fixed 28 days, so an athlete with a shorter
    // history divides by zero-padded days and the ratio is mechanically
    // inflated — one hard session in week one used to read as ACWR 4.0 and
    // cost 25 readiness points under the heading "critical overload".
    // Only let the ratio move the score once it is actually meaningful.
    if (!loadSnapshot.isAcwrReliable) {
      drivers.add(
        '+0: Index zatížení (ACWR) potřebuje 4 týdny záznamu — zatím jich máš ${loadSnapshot.historyDays} a ${loadSnapshot.activeDaysLast28} aktivních dní za poslední 4 týdny',
      );
    } else if (acwr >= 0.8 && acwr <= 1.3) {
      readiness += 5.0;
      drivers.add(
        '+5: Tréninková zátěž v ideální zóně stimulace (ACWR: $acwr)',
      );
    } else if (acwr > 1.3 && acwr <= 1.5) {
      readiness -= 12.0;
      drivers.add(
        '-12: Rychlé navýšení tréninkového objemu v zóně varování (ACWR: $acwr)',
      );
    } else if (acwr > 1.5) {
      readiness -= 25.0;
      drivers.add('-25: Kritické přetížení organismu (ACWR: $acwr > 1.5)');
    } else {
      readiness -= 5.0;
      drivers.add('-5: Nedostatečná zátěž / podtrénování (ACWR: $acwr < 0.8)');
    }

    double? lastSleepMinutes;
    HrvStatus hrvStatus = HrvStatus.learning;
    try {
      final WellnessSnapshot wellness = await WellnessService.instance
          .getSnapshot();
      if (wellness.dailySummaries.isNotEmpty) {
        final lastSummary = wellness.dailySummaries.last;
        lastSleepMinutes = lastSummary.sleepMinutes;

        final pastHrvs = wellness.dailySummaries
            .map((s) => s.hrv)
            .whereType<double>()
            .toList();
        final band = BiometricsAnalyzerService.instance
            .calculateHrvBaselineBand(pastHrvs);
        if (lastSummary.hrv != null) {
          hrvStatus = BiometricsAnalyzerService.instance
              .evaluateHrvStatus(lastSummary.hrv!, band)
              .status;
        }
      }
    } catch (e, st) {
      unawaited(
        CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'training_service_error',
        ),
      );
    }

    // Sleep
    if (lastSleepMinutes != null) {
      final double hours = lastSleepMinutes / 60.0;
      if (hours < 6.0) {
        readiness -= 20.0;
        drivers.add(
          '-20: Extrémní spánková deprivace (${hours.toStringAsFixed(1)} hod)',
        );
      } else if (hours < 7.0) {
        readiness -= 10.0;
        drivers.add(
          '-10: Podprůměrná délka spánku (${hours.toStringAsFixed(1)} hod)',
        );
      } else if (hours >= 8.0) {
        readiness += 5.0;
        drivers.add(
          '+5: Vynikající regenerační spánek (${hours.toStringAsFixed(1)} hod)',
        );
      } else {
        drivers.add(
          '+0: Dostatečná délka spánku (${hours.toStringAsFixed(1)} hod)',
        );
      }
    } else {
      drivers.add('+0: Chybějící data o spánku');
    }

    // HRV
    if (hrvStatus == HrvStatus.suppressed) {
      readiness -= 15.0;
      drivers.add('-15: Potlačená variabilita srdečního tepu (vysoký stres)');
    } else if (hrvStatus == HrvStatus.saturated) {
      readiness -= 8.0;
      drivers.add('-8: Přesycení parasympatiku (nervový šok)');
    } else if (hrvStatus == HrvStatus.optimal) {
      readiness += 5.0;
      drivers.add(
        '+5: Optimální stav autonomního nervového systému (HRV v normě)',
      );
    } else {
      drivers.add('+0: Kalibrace biometrické baseline (HRV)');
    }

    // Subjective fatigue
    final days3Cutoff = today.subtract(const Duration(days: 3));
    final recentSessions = allSessions
        .where((s) => s.dateTime.isAfter(days3Cutoff))
        .toList();
    if (recentSessions.isNotEmpty) {
      final double avgRpe =
          recentSessions
              .map((s) => s.perceivedExertion)
              .reduce((a, b) => a + b) /
          recentSessions.length;
      if (avgRpe > 7.0) {
        readiness -= 15.0;
        drivers.add(
          '-15: Vysoká subjektivní únava z posledních tréninků (RPE: ${avgRpe.toStringAsFixed(1)}/10)',
        );
      } else if (avgRpe > 5.0) {
        readiness -= 5.0;
        drivers.add(
          '-5: Mírná svalová únava (RPE: ${avgRpe.toStringAsFixed(1)}/10)',
        );
      } else {
        readiness += 3.0;
        drivers.add('+3: Nízká subjektivní zátěž v posledních dnech');
      }
    }

    final double finalReadiness = readiness.clamp(0.0, 100.0);

    final weeklyReport = _generateWeeklyReportText(
      acuteLoad: acuteLoad,
      chronicLoad: chronicLoad,
      acwr: acwr,
      isAcwrReliable: loadSnapshot.isAcwrReliable,
      historyDays: loadSnapshot.historyDays,
      isOverloaded: isOverloaded,
      isStagnating: isStagnating,
      stagnationReason: stagnationReason,
      readiness: finalReadiness,
      avgWeeklyLoad21: avgWeeklyLoad21,
    );

    final monthlyReport = _generateMonthlyReportText(
      allSessions: allSessions,
      zoneConfig: zoneConfig,
      vo2Summary: vo2Summary,
      acwr: acwr,
      isStagnating: isStagnating,
      stagnationReason: stagnationReason,
    );

    return SportsIntelligenceAnalysis(
      acuteLoad: double.parse(acuteLoad.toStringAsFixed(1)),
      chronicLoad: double.parse(chronicLoad.toStringAsFixed(1)),
      acwr: acwr,
      isOverloaded: isOverloaded,
      overloadStatusLabel: overloadStatusLabel,
      isStagnating: isStagnating,
      stagnationReason: stagnationReason,
      nextDayReadiness: double.parse(finalReadiness.toStringAsFixed(1)),
      readinessDrivers: drivers,
      weeklySummaryReport: weeklyReport,
      monthlySummaryReport: monthlyReport,
    );
  }

  String _generateWeeklyReportText({
    required double acuteLoad,
    required double chronicLoad,
    required double acwr,
    required bool isAcwrReliable,
    required int historyDays,
    required bool isOverloaded,
    required bool isStagnating,
    required String stagnationReason,
    required double readiness,
    required double avgWeeklyLoad21,
  }) {
    final buffer = StringBuffer();
    buffer.writeln('📊 TÝDENNÍ ATHLETIC INTELLIGENCE REPORT');
    buffer.writeln('---------------------------------------');
    // Never quote the ratio while the 28-day denominator is padded with days
    // before the athlete started logging — it reads as a verdict, not a gap.
    if (isAcwrReliable) {
      buffer.writeln(
        'Tento týden jste zaznamenali tréninkový objem ${acuteLoad.toStringAsFixed(1)} TSS (Acute Workload). Vzhledem k dlouhodobému průměru ${chronicLoad.toStringAsFixed(1)} TSS (Chronic Workload) je váš index zatížení ACWR roven $acwr.',
      );
    } else {
      buffer.writeln(
        'Tento týden jste zaznamenali tréninkový objem ${acuteLoad.toStringAsFixed(1)} TSS (Acute Workload). Index zatížení ACWR zatím nepočítáme — porovnává poslední týden se čtyřtýdenním základem a ten máte teprve $historyDays dní dlouhý.',
      );
    }
    buffer.writeln();

    if (!isAcwrReliable) {
      buffer.writeln(
        '📆 ZÁKLAD SE TEPRVE STAVÍ: Po čtyřech týdnech pravidelného záznamu začne index zatížení dávat smysl a report vám řekne, jestli rampa roste bezpečně.',
      );
    } else if (isOverloaded) {
      buffer.writeln(
        '⚠️ VAROVÁNÍ PŘETÍŽENÍ: Tvůj index zatížení ($acwr) je v červené zóně. Došlo k příliš rychlému nárůstu zátěže za posledních 7 dní. Výrazně doporučujeme snížit objem a intenzitu tréninků, jinak hrozí svalové zranění nebo vyhoření.',
      );
    } else if (acwr >= 0.8 && acwr <= 1.3) {
      buffer.writeln(
        '✅ SWEET SPOT: Trénujete v optimální zóně rozvoje (ACWR: $acwr). Dlouhodobá kondice roste bezpečně a tělo se stíhá adaptovat.',
      );
    } else if (acwr < 0.8) {
      buffer.writeln(
        '📉 PODTRÉNOVÁNÍ: Zátěž klesla pod optimální úroveň. Pokud plánujete běžecký posun, je potřeba tréninky zintenzivnit nebo zvýšit týdenní kilometráž, ale postupně.',
      );
    } else {
      buffer.writeln(
        '⚠️ ZVÝŠENÉ RIZIKO: Zatížení stoupá rychleji (ACWR: $acwr). Dbejte na regeneraci, strečink a dostatek proteinů.',
      );
    }
    buffer.writeln();

    buffer.writeln('🛡️ ADAPTACE A STAGNACE:');
    buffer.writeln(stagnationReason);
    buffer.writeln();

    buffer.writeln('🔋 KONDICE K ZÍTŘKU:');
    buffer.writeln(
      'Tvoje predikovaná připravenost k zítřejšímu výkonu je ${readiness.toStringAsFixed(0)}/100. Tato hodnota zohledňuje tvůj zátěžový index, kvalitu spánku z minulé noci, ranní stav HRV a akumulovanou únavu z předešlých 3 dnů.',
    );
    return buffer.toString();
  }

  String _generateMonthlyReportText({
    required List<TrainingSession> allSessions,
    required UserZoneConfig zoneConfig,
    required Vo2TrendSummary vo2Summary,
    required double acwr,
    required bool isStagnating,
    required String stagnationReason,
  }) {
    final buffer = StringBuffer();
    final now = DateTime.now();
    final startOfMonth = DateTime(now.year, now.month, 1);
    final monthSessions = allSessions
        .where((s) => s.dateTime.isAfter(startOfMonth))
        .toList();

    final double totalDistance = monthSessions.fold(
      0.0,
      (sum, s) => sum + s.distance,
    );
    final int runCount = monthSessions
        .where((s) => s.activityType.isRunningLike)
        .length;

    buffer.writeln('📅 MĚSÍČNÍ SUMÁŘ CYKLU');
    buffer.writeln('--------------------');
    buffer.writeln(
      'Za aktuální měsíc jste odběhali $runCount tréninků o celkovém objemu ${totalDistance.toStringAsFixed(1)} km.',
    );
    buffer.writeln();

    buffer.writeln('📈 ESTIMACE VO2MAX A VÝKONNOSTI:');
    if (vo2Summary.currentVo2max != null) {
      buffer.writeln(
        'Aktuální VO2max se drží na hodnotě ${vo2Summary.currentVo2max!.toStringAsFixed(1)} ml/kg/min.',
      );
      if (vo2Summary.delta != null) {
        final sign = vo2Summary.delta! >= 0 ? '+' : '';
        buffer.writeln(
          'Změna za sledované období: $sign${vo2Summary.delta!.toStringAsFixed(1)} ml/kg/min.',
        );
      }
    } else {
      buffer.writeln(
        'Pro přesný výpočet VO2max křivky chybí běhy v zónách 3-5 s měřením srdečního tepu.',
      );
    }
    buffer.writeln();

    buffer.writeln('🚦 FYZIOLOGICKÁ DOPORUČENÍ:');
    if (isStagnating) {
      buffer.writeln(
        'Tvůj pokrok se zastavil. Přidej polarizovanou intenzitu: 80% tréninků velmi lehkých (Aerobní zóna 1-2) a 20% vysoce intenzivních (Threshold/Intervaly). Monotónní tréninky ve středním pásmu (Tempo) vedou k únavě bez rozvoje.',
      );
    } else if (acwr > 1.5) {
      buffer.writeln(
        'Tělo vyžaduje deload týden. Sniž týdenní kilometráž o 40% a vyřaď veškeré rychlostní tréninky. Zaměř se na kvalitu spánku a mobilitu.',
      );
    } else {
      buffer.writeln(
        'Pokračuj v nastaveném tréninkovém schématu. Zátěž roste optimálně, tvůj aerodynamický motor (VO2max) se adaptuje správně.',
      );
    }
    return buffer.toString();
  }
}
