import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../app_refresh_service.dart';
import 'dart:async';
import '../crash_reporting_service.dart';
import '../strava/strava_service.dart';
import '../strava/strava_auth_service.dart';
import '../aws/aws_auth_service.dart';
import '../aws/aws_backup_service.dart';
import '../training/training_service.dart';
import '../training/training_plan_service.dart';
import '../../models/synced_activity.dart';
import '../../models/training_session.dart';
import '../../models/user_zones.dart';

class ActivitySyncProgress {
  final bool isRunning;
  final String stage;
  final int total;
  final int processed;
  final int imported;
  final int replaced;
  final int upgraded;
  final int removedDuplicates;
  final int skipped;
  final String? currentActivityName;
  final int? etaSeconds;

  const ActivitySyncProgress({
    required this.isRunning,
    required this.stage,
    required this.total,
    required this.processed,
    required this.imported,
    required this.replaced,
    required this.upgraded,
    required this.removedDuplicates,
    required this.skipped,
    this.currentActivityName,
    this.etaSeconds,
  });

  const ActivitySyncProgress.idle()
    : isRunning = false,
      stage = 'Idle',
      total = 0,
      processed = 0,
      imported = 0,
      replaced = 0,
      upgraded = 0,
      removedDuplicates = 0,
      skipped = 0,
      currentActivityName = null,
      etaSeconds = null;

  int get remaining => total > processed ? total - processed : 0;

  double get fraction {
    if (total <= 0) return 0;
    return processed / total;
  }

  ActivitySyncProgress copyWith({
    bool? isRunning,
    String? stage,
    int? total,
    int? processed,
    int? imported,
    int? replaced,
    int? upgraded,
    int? removedDuplicates,
    int? skipped,
    String? currentActivityName,
    int? etaSeconds,
    bool clearCurrentActivityName = false,
  }) {
    return ActivitySyncProgress(
      isRunning: isRunning ?? this.isRunning,
      stage: stage ?? this.stage,
      total: total ?? this.total,
      processed: processed ?? this.processed,
      imported: imported ?? this.imported,
      replaced: replaced ?? this.replaced,
      upgraded: upgraded ?? this.upgraded,
      removedDuplicates: removedDuplicates ?? this.removedDuplicates,
      skipped: skipped ?? this.skipped,
      currentActivityName: clearCurrentActivityName
          ? null
          : (currentActivityName ?? this.currentActivityName),
      etaSeconds: etaSeconds ?? this.etaSeconds,
    );
  }
}

class ActivitySyncResult {
  final int importedCount;
  final int replacedCount;
  final int upgradedCount;
  final int removedDuplicatesCount;
  final int skippedCount;
  final int totalProcessed;

  const ActivitySyncResult({
    required this.importedCount,
    required this.replacedCount,
    required this.upgradedCount,
    required this.removedDuplicatesCount,
    required this.skippedCount,
    required this.totalProcessed,
  });
}

/// Service for syncing activities from backend to local storage
class ActivitySyncService {
  static ActivitySyncService? _sharedInstance;
  static ActivitySyncService get instance =>
      _sharedInstance ??= ActivitySyncService(
        authService: StravaAuthService.instance,
        stravaService: StravaService(StravaAuthService.instance),
        trainingService: TrainingService(),
      );

  static const String _lastSyncedAtPrefKey = 'strava_last_synced_at';
  static final ValueNotifier<DateTime?> sharedLastSyncedAt =
      ValueNotifier<DateTime?>(null);
  static final ValueNotifier<String?> sharedLastSyncError =
      ValueNotifier<String?>(null);

  static DateTime? _lastAutoSyncTime;
  static bool _isAutoSyncing = false;
  static int _syncEpoch = 0;

  @visibleForTesting
  static int get syncEpoch => _syncEpoch;

  /// Invalidates all in-flight Strava syncs and clears cached sync metadata
  /// on sign-out or local account wipe.
  static void resetForSignOut() {
    _syncEpoch++;
    _isAutoSyncing = false;
    _lastAutoSyncTime = null;
    sharedLastSyncedAt.value = null;
    sharedLastSyncError.value = null;
    final shared = _sharedInstance;
    if (shared != null) {
      shared._localSessionIds = null;
      shared._syncStopwatch.stop();
      shared._syncStopwatch.reset();
      shared.progress.value = const ActivitySyncProgress.idle();
    }
  }

  bool _isSyncSessionValid({
    required int expectedWipeEpoch,
    required int expectedSyncEpoch,
    required String? expectedUserId,
  }) {
    if (AwsBackupService.instance.wipeEpoch != expectedWipeEpoch) return false;
    if (_syncEpoch != expectedSyncEpoch) return false;
    if (!_authService.isConnected) return false;
    if (expectedUserId != null &&
        AwsAuthService.instance.currentUser?.id != expectedUserId) {
      return false;
    }
    return true;
  }

  ValueNotifier<DateTime?> get lastSyncedAt => sharedLastSyncedAt;
  ValueNotifier<String?> get lastSyncError => sharedLastSyncError;

  final StravaAuthService _authService;
  final StravaService _stravaService;
  final TrainingService _trainingService;

  // Cache of local session IDs for deduplication
  Set<String>? _localSessionIds;
  final Stopwatch _syncStopwatch = Stopwatch();
  final ValueNotifier<ActivitySyncProgress> progress =
      ValueNotifier<ActivitySyncProgress>(const ActivitySyncProgress.idle());

  ActivitySyncService({
    required StravaAuthService authService,
    required StravaService stravaService,
    required TrainingService trainingService,
  }) : _authService = authService,
       _stravaService = stravaService,
       _trainingService = trainingService;

  Future<DateTime?> loadLastSyncedAt() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_lastSyncedAtPrefKey);
      if (raw == null || raw.isEmpty) return sharedLastSyncedAt.value;
      final parsed = DateTime.tryParse(raw);
      if (parsed != null) {
        sharedLastSyncedAt.value = parsed;
      }
      return parsed;
    } catch (_) {
      return sharedLastSyncedAt.value;
    }
  }

  Future<void> _recordSyncSuccess({
    int? expectedWipeEpoch,
    int? expectedSyncEpoch,
    String? expectedUserId,
  }) async {
    if (expectedWipeEpoch != null && expectedSyncEpoch != null) {
      if (!_isSyncSessionValid(
        expectedWipeEpoch: expectedWipeEpoch,
        expectedSyncEpoch: expectedSyncEpoch,
        expectedUserId: expectedUserId,
      )) {
        return;
      }
    }
    final now = DateTime.now();
    sharedLastSyncedAt.value = now;
    sharedLastSyncError.value = null;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (expectedWipeEpoch != null && expectedSyncEpoch != null) {
        if (!_isSyncSessionValid(
          expectedWipeEpoch: expectedWipeEpoch,
          expectedSyncEpoch: expectedSyncEpoch,
          expectedUserId: expectedUserId,
        )) {
          return;
        }
      }
      await prefs.setString(_lastSyncedAtPrefKey, now.toIso8601String());
    } catch (e, st) {
      unawaited(
        CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'activity_sync_persist_last_synced',
        ),
      );
    }
  }

  void _recordSyncError(
    Object error,
    StackTrace stackTrace, {
    required String context,
  }) {
    sharedLastSyncError.value = error.toString();
    debugPrint('[ActivitySyncService] $context: $error');
    CrashReportingService.instance.recordError(
      error,
      stackTrace,
      reason: context,
    );
  }

  /// Syncs recent activities if Strava is connected and at least
  /// [minInterval] has passed since the last sync, recording errors visibly.
  Future<ActivitySyncResult?> autoSyncSilently({
    Duration minInterval = const Duration(minutes: 3),
    bool force = false,
  }) async {
    if (!_authService.isConnected) return null;
    if (_isAutoSyncing) return null;

    final now = DateTime.now();
    if (!force &&
        _lastAutoSyncTime != null &&
        now.difference(_lastAutoSyncTime!) < minInterval) {
      return null;
    }

    _isAutoSyncing = true;
    _lastAutoSyncTime = now;
    try {
      final result = await syncActivitiesToLocal(rethrowOnError: true);
      final hasChanges =
          result.importedCount > 0 ||
          result.replacedCount > 0 ||
          result.upgradedCount > 0 ||
          result.removedDuplicatesCount > 0;
      if (hasChanges) {
        AppRefreshService.instance.bump(
          domains: const {RefreshDomain.training, RefreshDomain.athletics},
        );
      }
      return result;
    } catch (e, st) {
      _recordSyncError(e, st, context: 'activity_auto_sync_failed');
      return null;
    } finally {
      _isAutoSyncing = false;
    }
  }

  /// Ensure local session IDs are cached for dedup
  Future<void> _ensureLocalIdsCached() async {
    if (_localSessionIds != null) return;
    _localSessionIds = {};
    final localSessions = await _trainingService.getAllTrainingSessions();
    for (final s in localSessions) {
      _localSessionIds!.add(s.id);
    }
  }

  bool _isStravaSession(TrainingSession session) {
    return session.id.startsWith('strava_');
  }

  String _localIdForActivityJson(Map<String, dynamic> activityJson) {
    final stravaId = activityJson['stravaActivityId']?.toString() ?? '';
    return stravaId.isEmpty ? '' : 'strava_$stravaId';
  }

  bool _activityJsonHasDetailedPayload(Map<String, dynamic> activityJson) {
    bool hasNonEmptyList(String key) {
      final value = activityJson[key];
      return value is List && value.isNotEmpty;
    }

    return hasNonEmptyList('heartRateBySecond') ||
        hasNonEmptyList('paceBySecond') ||
        hasNonEmptyList('speedBySecond') ||
        hasNonEmptyList('powerBySecond') ||
        hasNonEmptyList('elevationBySecond') ||
        hasNonEmptyList('distanceBySecond');
  }

  bool _sessionHasDetailedData(TrainingSession session) {
    return (session.heartRateBySecond?.isNotEmpty ?? false) ||
        (session.paceBySecond?.isNotEmpty ?? false) ||
        (session.speedBySecond?.isNotEmpty ?? false) ||
        (session.powerBySecond?.isNotEmpty ?? false) ||
        (session.elevationBySecond?.isNotEmpty ?? false) ||
        (session.distanceBySecond?.isNotEmpty ?? false);
  }

  bool _sessionNeedsSplitRefresh(TrainingSession session) {
    return session.id.startsWith('strava_') &&
        !(session.splitsData?.splits.isNotEmpty ?? false);
  }

  bool _isLikelyLegacyMatch(
    TrainingSession session,
    TrainingSession canonical,
  ) {
    if (session.id == canonical.id) return false;
    if (session.activityType != canonical.activityType) return false;

    final sameName =
        (session.notes ?? '').trim().toLowerCase() ==
        (canonical.notes ?? '').trim().toLowerCase();
    final timeDelta = session.dateTime
        .difference(canonical.dateTime)
        .inSeconds
        .abs();
    final distanceDelta = (session.distance - canonical.distance).abs();
    final durationDelta =
        session.duration.inSeconds - canonical.duration.inSeconds;

    return sameName &&
        timeDelta <= 120 &&
        distanceDelta <= 0.25 &&
        durationDelta.abs() <= 180;
  }

  String _legacyBucketKey(TrainingSession session) {
    return '${session.activityType.index}::${(session.notes ?? '').trim().toLowerCase()}';
  }

  List<TrainingSession> _findLegacyMatchesIndexed(
    Map<String, List<TrainingSession>> legacyIndex,
    Set<String> deletedIds,
    TrainingSession canonical,
  ) {
    final bucket = legacyIndex[_legacyBucketKey(canonical)];
    if (bucket == null || bucket.isEmpty) return const <TrainingSession>[];
    final matches = <TrainingSession>[];
    for (final session in bucket) {
      if (deletedIds.contains(session.id)) continue;
      if (_isLikelyLegacyMatch(session, canonical)) {
        matches.add(session);
      }
    }
    return matches;
  }

  int _lastProgressEmitMs = 0;

  void _setProgress(ActivitySyncProgress next, {bool force = true}) {
    final nowMs = _syncStopwatch.elapsedMilliseconds;
    if (!force && (nowMs - _lastProgressEmitMs) < 50) {
      return;
    }
    _lastProgressEmitMs = nowMs;
    progress.value = next;
  }

  Future<void> _flushCloudBackupIfActivitiesChanged({
    required int importedCount,
    required int replacedCount,
    required int upgradedCount,
    required int removedDuplicatesCount,
    int? expectedWipeEpoch,
    int? expectedSyncEpoch,
    String? expectedUserId,
  }) async {
    if (expectedWipeEpoch != null && expectedSyncEpoch != null) {
      if (!_isSyncSessionValid(
        expectedWipeEpoch: expectedWipeEpoch,
        expectedSyncEpoch: expectedSyncEpoch,
        expectedUserId: expectedUserId,
      )) {
        return;
      }
    }
    final hasActivityChanges =
        importedCount > 0 ||
        replacedCount > 0 ||
        upgradedCount > 0 ||
        removedDuplicatesCount > 0;
    if (!hasActivityChanges) {
      return;
    }

    try {
      await AwsBackupService.instance.flushPendingSync(
        reason: 'activity_sync_completed',
      );
    } catch (error) {
      debugPrint('Failed to flush activity backup after sync: $error');
    }
  }

  int? _estimateEtaSeconds({required int processed, required int total}) {
    if (!_syncStopwatch.isRunning || processed <= 0 || total <= processed) {
      return null;
    }
    final avgMillisPerItem = _syncStopwatch.elapsedMilliseconds / processed;
    final remaining = total - processed;
    return (avgMillisPerItem * remaining / 1000).round();
  }

  DateTime? _latestLocalStravaActivityDate(List<TrainingSession> sessions) {
    final now = DateTime.now();
    final maxAllowedDate = now.add(const Duration(days: 1));
    DateTime? latest;
    for (final session in sessions) {
      if (!_isStravaSession(session)) {
        continue;
      }
      final date = session.dateTime;
      if (date.isAfter(maxAllowedDate)) {
        continue;
      }
      if (latest == null || date.isAfter(latest)) {
        latest = date;
      }
    }
    return latest;
  }

  Future<List<SyncedActivity>> _fetchSyncedActivities({
    DateTime? startDate,
    DateTime? endDate,
    bool excludeLocal = false,
    bool hydrateDetails = false,
  }) async {
    if (!_authService.isConnected) {
      return [];
    }

    try {
      if (excludeLocal) {
        await _ensureLocalIdsCached();
      }

      final activityMaps = await _stravaService.getActivities(
        limit: 500,
        startDate: startDate,
        endDate: endDate,
      );

      final filteredMaps = excludeLocal
          ? activityMaps
                .where((activity) {
                  final localId = _localIdForActivityJson(activity);
                  return localId.isEmpty ||
                      !_localSessionIds!.contains(localId);
                })
                .toList(growable: false)
          : activityMaps;

      if (!hydrateDetails) {
        return filteredMaps
            .map((activity) => SyncedActivity.fromJson(activity))
            .toList();
      }

      const chunkSize = 4;
      final hydratedActivities = <SyncedActivity>[];
      for (var i = 0; i < filteredMaps.length; i += chunkSize) {
        final end = (i + chunkSize < filteredMaps.length)
            ? i + chunkSize
            : filteredMaps.length;
        final chunk = filteredMaps.sublist(i, end);
        final hydratedChunk = await Future.wait(
          chunk.map((activity) async {
            if (_activityJsonHasDetailedPayload(activity) ||
                _authService.isRateLimited) {
              return activity;
            }
            return _stravaService.hydrateActivity(activity);
          }),
        );
        hydratedActivities.addAll(
          hydratedChunk.map((item) => SyncedActivity.fromJson(item)),
        );
        if (_authService.isRateLimited) {
          hydratedActivities.addAll(
            filteredMaps.skip(end).map((item) => SyncedActivity.fromJson(item)),
          );
          break;
        }
        if (end < filteredMaps.length) {
          await Future<void>.delayed(Duration.zero);
        }
      }
      return hydratedActivities;
    } catch (e) {
      debugPrint('Failed to get synced activities: $e');
      return [];
    }
  }

  /// Invalidate local session cache (call after saving new sessions)
  void invalidateCache() {
    _localSessionIds = null;
  }

  /// Sync all activities from backend to local storage
  Future<ActivitySyncResult> syncActivitiesToLocal({
    bool rethrowOnError = false,
  }) async {
    if (!_authService.isConnected) {
      return const ActivitySyncResult(
        importedCount: 0,
        replacedCount: 0,
        upgradedCount: 0,
        removedDuplicatesCount: 0,
        skippedCount: 0,
        totalProcessed: 0,
      );
    }

    final startWipeEpoch = AwsBackupService.instance.wipeEpoch;
    final startSyncEpoch = _syncEpoch;
    final startUserId = AwsAuthService.instance.currentUser?.id;
    const emptyResult = ActivitySyncResult(
      importedCount: 0,
      replacedCount: 0,
      upgradedCount: 0,
      removedDuplicatesCount: 0,
      skippedCount: 0,
      totalProcessed: 0,
    );
    bool isStillValid() => _isSyncSessionValid(
      expectedWipeEpoch: startWipeEpoch,
      expectedSyncEpoch: startSyncEpoch,
      expectedUserId: startUserId,
    );

    try {
      _syncStopwatch
        ..reset()
        ..start();
      _setProgress(
        const ActivitySyncProgress.idle().copyWith(
          isRunning: true,
          stage: 'Loading activities',
        ),
      );

      // Single local history load populates both ID cache and O(1) legacy index.
      final localSessions = (await _trainingService.getAllTrainingSessions())
          .toList();
      if (!isStillValid()) return emptyResult;
      _localSessionIds = {for (final session in localSessions) session.id};
      final Map<String, TrainingSession> localSessionsById = {
        for (final session in localSessions) session.id: session,
      };
      final Map<String, List<TrainingSession>> legacyIndex = {};
      for (final session in localSessions) {
        legacyIndex
            .putIfAbsent(_legacyBucketKey(session), () => <TrainingSession>[])
            .add(session);
      }
      final deletedIds = <String>{};
      final localStravaSessionCount = localSessions
          .where((session) => _isStravaSession(session))
          .length;
      final latestLocalStravaDate = _latestLocalStravaActivityDate(
        localSessions,
      );
      final incrementalStartDate = latestLocalStravaDate?.subtract(
        const Duration(days: 14),
      );

      // Fetch only recent/new Strava activities once a local baseline exists.
      var activities = await _stravaService.getActivities(
        limit: latestLocalStravaDate == null ? 500 : 200,
        startDate: incrementalStartDate,
      );
      if (!isStillValid()) return emptyResult;

      if (activities.isEmpty && latestLocalStravaDate != null) {
        activities = await _stravaService.getActivities(limit: 500);
        if (!isStillValid()) return emptyResult;
      }

      int syncedCount = 0;
      int replacedCount = 0;
      int upgradedCount = 0;
      int removedDuplicatesCount = 0;
      int skippedCount = 0;

      _setProgress(
        progress.value.copyWith(
          stage: 'Syncing activities',
          total: activities.length,
          processed: 0,
          imported: 0,
          replaced: 0,
          upgraded: 0,
          removedDuplicates: 0,
          skipped: 0,
        ),
      );

      final sessionsToUpsert = <TrainingSession>[];
      final idsToDelete = <String>[];
      final hydratedByIndex = <int, Map<String, dynamic>>{};

      // Parse each activity once and pre-compute hydration targets using O(1) bucket index.
      final parsedEntries =
          <
            ({
              Map<String, dynamic> activityJson,
              SyncedActivity summaryActivity,
              TrainingSession summarySession,
              String localId,
              bool hasDetailedPayload,
            })
          >[];
      final hydrationIndices = <int>[];
      for (var index = 0; index < activities.length; index++) {
        final activityJson = activities[index];
        final summaryActivity = SyncedActivity.fromJson(activityJson);
        final localId = _localIdForActivityJson(activityJson);
        final summarySession = summaryActivity.toTrainingSession();
        final hasDetailedPayload = _activityJsonHasDetailedPayload(
          activityJson,
        );
        parsedEntries.add((
          activityJson: activityJson,
          summaryActivity: summaryActivity,
          summarySession: summarySession,
          localId: localId,
          hasDetailedPayload: hasDetailedPayload,
        ));
        final existingCanonicalSession = localId.isEmpty
            ? null
            : localSessionsById[localId];
        final legacyMatches = _findLegacyMatchesIndexed(
          legacyIndex,
          deletedIds,
          summarySession,
        );
        final needsCanonicalUpgrade =
            existingCanonicalSession != null &&
            !_sessionHasDetailedData(existingCanonicalSession);
        final needsSplitRefresh =
            existingCanonicalSession != null &&
            _sessionNeedsSplitRefresh(existingCanonicalSession);
        final shouldHydrate =
            !hasDetailedPayload &&
            (existingCanonicalSession == null ||
                needsCanonicalUpgrade ||
                needsSplitRefresh ||
                legacyMatches.isNotEmpty);
        if (shouldHydrate) {
          hydrationIndices.add(index);
        }
      }

      const hydrationChunkSize = 4;
      for (var i = 0; i < hydrationIndices.length; i += hydrationChunkSize) {
        if (!isStillValid()) return emptyResult;
        if (_authService.isRateLimited) {
          debugPrint(
            '[ActivitySyncService] Strava rate limit hit, stopping further activity hydration.',
          );
          break;
        }
        final end = (i + hydrationChunkSize < hydrationIndices.length)
            ? i + hydrationChunkSize
            : hydrationIndices.length;
        final chunk = hydrationIndices.sublist(i, end);
        final results = await Future.wait(
          chunk.map((idx) => _stravaService.hydrateActivity(activities[idx])),
        );
        if (!isStillValid()) return emptyResult;
        for (var j = 0; j < chunk.length; j++) {
          hydratedByIndex[chunk[j]] = results[j];
        }
        if (end < hydrationIndices.length) {
          await Future<void>.delayed(Duration.zero);
        }
      }

      for (var index = 0; index < parsedEntries.length; index++) {
        final entry = parsedEntries[index];
        final localId = entry.localId;
        final summarySession = entry.summarySession;
        final existingCanonicalSession = localId.isEmpty
            ? null
            : localSessionsById[localId];
        final legacyMatches = _findLegacyMatchesIndexed(
          legacyIndex,
          deletedIds,
          summarySession,
        );
        final didHydrate = hydratedByIndex.containsKey(index);
        final hydratedJson = didHydrate
            ? hydratedByIndex[index]!
            : entry.activityJson;
        final hydratedHasDetailedPayload = didHydrate
            ? _activityJsonHasDetailedPayload(hydratedJson)
            : entry.hasDetailedPayload;
        final canonicalSession = didHydrate
            ? SyncedActivity.fromJson(hydratedJson).toTrainingSession()
            : summarySession;
        final isLast = index == parsedEntries.length - 1;

        // Skip if already exists locally
        if (_localSessionIds!.contains(localId)) {
          final existingSession = existingCanonicalSession;
          if (existingSession != null &&
              ((!_sessionHasDetailedData(existingSession) &&
                      _sessionHasDetailedData(canonicalSession)) ||
                  (_sessionNeedsSplitRefresh(existingSession) &&
                      hydratedHasDetailedPayload))) {
            sessionsToUpsert.add(canonicalSession);
            localSessionsById[canonicalSession.id] = canonicalSession;
            upgradedCount++;
          } else {
            skippedCount++;
          }

          if (legacyMatches.isNotEmpty) {
            for (final legacy in legacyMatches) {
              idsToDelete.add(legacy.id);
              deletedIds.add(legacy.id);
              localSessionsById.remove(legacy.id);
              _localSessionIds!.remove(legacy.id);
              removedDuplicatesCount++;
            }
          }
          _setProgress(
            progress.value.copyWith(
              processed: index + 1,
              imported: syncedCount,
              replaced: replacedCount,
              upgraded: upgradedCount,
              removedDuplicates: removedDuplicatesCount,
              skipped: skippedCount,
              etaSeconds: _estimateEtaSeconds(
                processed: index + 1,
                total: activities.length,
              ),
            ),
            force: isLast,
          );
          continue;
        }

        final legacyMatch = legacyMatches.isEmpty ? null : legacyMatches.first;

        if (legacyMatch != null) {
          idsToDelete.add(legacyMatch.id);
          sessionsToUpsert.add(canonicalSession);
          replacedCount++;
          deletedIds.add(legacyMatch.id);
          localSessionsById.remove(legacyMatch.id);
          _localSessionIds!.remove(legacyMatch.id);

          if (legacyMatches.length > 1) {
            for (final duplicate in legacyMatches.skip(1)) {
              idsToDelete.add(duplicate.id);
              deletedIds.add(duplicate.id);
              localSessionsById.remove(duplicate.id);
              _localSessionIds!.remove(duplicate.id);
              removedDuplicatesCount++;
            }
          }
        } else {
          sessionsToUpsert.add(canonicalSession);
          syncedCount++;
        }

        legacyIndex
            .putIfAbsent(
              _legacyBucketKey(canonicalSession),
              () => <TrainingSession>[],
            )
            .add(canonicalSession);
        localSessionsById[canonicalSession.id] = canonicalSession;
        _localSessionIds!.add(localId);

        _setProgress(
          progress.value.copyWith(
            processed: index + 1,
            imported: syncedCount,
            replaced: replacedCount,
            upgraded: upgradedCount,
            removedDuplicates: removedDuplicatesCount,
            skipped: skippedCount,
            etaSeconds: _estimateEtaSeconds(
              processed: index + 1,
              total: activities.length,
            ),
          ),
          force: isLast,
        );
      }

      if (!isStillValid()) return emptyResult;
      if (sessionsToUpsert.isNotEmpty || idsToDelete.isNotEmpty) {
        await _trainingService.applySyncBatch(
          upserts: sessionsToUpsert,
          deleteIds: idsToDelete,
          refreshCoach: false,
          reason: 'Strava sync updated training history',
          expectedWipeEpoch: startWipeEpoch,
        );
      }
      if (!isStillValid()) return emptyResult;

      final result = ActivitySyncResult(
        importedCount: syncedCount,
        replacedCount: replacedCount,
        upgradedCount: upgradedCount,
        removedDuplicatesCount: removedDuplicatesCount,
        skippedCount: skippedCount,
        totalProcessed: activities.length,
      );

      if (syncedCount == 0 &&
          replacedCount == 0 &&
          upgradedCount == 0 &&
          localStravaSessionCount == 0 &&
          activities.isNotEmpty) {
        final forceImported = <TrainingSession>[];
        for (var i = 0; i < activities.length; i += hydrationChunkSize) {
          if (!isStillValid()) return emptyResult;
          final end = (i + hydrationChunkSize < activities.length)
              ? i + hydrationChunkSize
              : activities.length;
          final chunk = activities.sublist(i, end);
          final hydratedChunk = await Future.wait(
            chunk.map((activityJson) async {
              if (_activityJsonHasDetailedPayload(activityJson) ||
                  _authService.isRateLimited) {
                return activityJson;
              }
              return _stravaService.hydrateActivity(activityJson);
            }),
          );
          if (!isStillValid()) return emptyResult;
          for (final hydratedJson in hydratedChunk) {
            final session = SyncedActivity.fromJson(
              hydratedJson,
            ).toTrainingSession();
            forceImported.add(session);
            _localSessionIds!.add(session.id);
          }
          if (end < activities.length) {
            await Future<void>.delayed(Duration.zero);
          }
        }

        if (!isStillValid()) return emptyResult;
        await _trainingService.saveTrainingSessionsBatchWithCoachSync(
          forceImported,
          refreshCoach: false,
          reason: 'Strava sync imported new activities',
          expectedWipeEpoch: startWipeEpoch,
        );
        if (!isStillValid()) return emptyResult;

        _syncStopwatch.stop();
        _setProgress(
          progress.value.copyWith(
            isRunning: false,
            stage: 'Completed',
            processed: activities.length,
            imported: forceImported.length,
            replaced: replacedCount,
            upgraded: upgradedCount,
            removedDuplicates: removedDuplicatesCount,
            skipped: skippedCount,
            clearCurrentActivityName: true,
            etaSeconds: 0,
          ),
        );

        await TrainingPlanService().autoRefreshCurrentCoachWeek(
          reason: 'Strava sync imported new activities',
        );
        if (!isStillValid()) return emptyResult;
        await _flushCloudBackupIfActivitiesChanged(
          importedCount: forceImported.length,
          replacedCount: replacedCount,
          upgradedCount: upgradedCount,
          removedDuplicatesCount: removedDuplicatesCount,
          expectedWipeEpoch: startWipeEpoch,
          expectedSyncEpoch: startSyncEpoch,
          expectedUserId: startUserId,
        );
        await _recordSyncSuccess(
          expectedWipeEpoch: startWipeEpoch,
          expectedSyncEpoch: startSyncEpoch,
          expectedUserId: startUserId,
        );
        return ActivitySyncResult(
          importedCount: forceImported.length,
          replacedCount: replacedCount,
          upgradedCount: upgradedCount,
          removedDuplicatesCount: removedDuplicatesCount,
          skippedCount: skippedCount,
          totalProcessed: activities.length,
        );
      }

      if (!isStillValid()) return emptyResult;
      _setProgress(
        progress.value.copyWith(
          isRunning: false,
          stage: 'Completed',
          processed: activities.length,
          imported: syncedCount,
          replaced: replacedCount,
          upgraded: upgradedCount,
          removedDuplicates: removedDuplicatesCount,
          skipped: skippedCount,
          clearCurrentActivityName: true,
          etaSeconds: 0,
        ),
      );
      _syncStopwatch.stop();

      if (syncedCount > 0 ||
          replacedCount > 0 ||
          upgradedCount > 0 ||
          removedDuplicatesCount > 0) {
        await TrainingPlanService().autoRefreshCurrentCoachWeek(
          reason: 'Strava sync updated training history',
        );
        if (!isStillValid()) return emptyResult;
      }
      await _flushCloudBackupIfActivitiesChanged(
        importedCount: syncedCount,
        replacedCount: replacedCount,
        upgradedCount: upgradedCount,
        removedDuplicatesCount: removedDuplicatesCount,
        expectedWipeEpoch: startWipeEpoch,
        expectedSyncEpoch: startSyncEpoch,
        expectedUserId: startUserId,
      );
      await _recordSyncSuccess(
        expectedWipeEpoch: startWipeEpoch,
        expectedSyncEpoch: startSyncEpoch,
        expectedUserId: startUserId,
      );
      return result;
    } catch (e, st) {
      _recordSyncError(e, st, context: 'activity_sync_failed');
      _syncStopwatch.stop();
      _setProgress(
        progress.value.copyWith(
          isRunning: false,
          stage: 'Failed',
          clearCurrentActivityName: true,
          etaSeconds: null,
        ),
      );
      if (rethrowOnError) {
        rethrow;
      }
      return const ActivitySyncResult(
        importedCount: 0,
        replacedCount: 0,
        upgradedCount: 0,
        removedDuplicatesCount: 0,
        skippedCount: 0,
        totalProcessed: 0,
      );
    }
  }

  Future<int> syncActivitiesForRangeToLocal({
    required DateTime startDate,
    required DateTime endDate,
    bool hydrateDetails = false,
  }) async {
    if (!_authService.isConnected) {
      return 0;
    }

    final startWipeEpoch = AwsBackupService.instance.wipeEpoch;
    final startSyncEpoch = _syncEpoch;
    final startUserId = AwsAuthService.instance.currentUser?.id;
    bool isStillValid() => _isSyncSessionValid(
      expectedWipeEpoch: startWipeEpoch,
      expectedSyncEpoch: startSyncEpoch,
      expectedUserId: startUserId,
    );

    try {
      _localSessionIds = null;
      await _ensureLocalIdsCached();
      if (!isStillValid()) return 0;

      final syncedActivities = await _fetchSyncedActivities(
        startDate: startDate,
        endDate: endDate,
        excludeLocal: true,
        hydrateDetails: hydrateDetails,
      );
      if (!isStillValid()) return 0;

      if (syncedActivities.isEmpty) {
        return 0;
      }

      final sessionsToImport = <TrainingSession>[];
      for (final activity in syncedActivities) {
        final session = activity.toTrainingSession();
        if (_localSessionIds!.contains(session.id)) {
          continue;
        }
        sessionsToImport.add(session);
        _localSessionIds!.add(session.id);
      }

      if (sessionsToImport.isNotEmpty) {
        if (!isStillValid()) return 0;
        await _trainingService.saveTrainingSessionsBatchWithCoachSync(
          sessionsToImport,
          refreshCoach: false,
          reason: 'Strava range sync updated training history',
          expectedWipeEpoch: startWipeEpoch,
        );
        if (!isStillValid()) return 0;
      }

      final importedCount = sessionsToImport.length;
      if (importedCount > 0) {
        await TrainingPlanService().autoRefreshCurrentCoachWeek(
          reason: 'Strava range sync updated training history',
        );
        if (!isStillValid()) return 0;
        await _flushCloudBackupIfActivitiesChanged(
          importedCount: importedCount,
          replacedCount: 0,
          upgradedCount: 0,
          removedDuplicatesCount: 0,
          expectedWipeEpoch: startWipeEpoch,
          expectedSyncEpoch: startSyncEpoch,
          expectedUserId: startUserId,
        );
      }

      return importedCount;
    } catch (error) {
      debugPrint('Failed to sync activities for range: $error');
      return 0;
    }
  }

  /// Get all synced activities (from backend)
  Future<List<SyncedActivity>> getSyncedActivities({
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    return _fetchSyncedActivities(startDate: startDate, endDate: endDate);
  }

  /// Get activities for a specific date
  Future<List<SyncedActivity>> getActivitiesForDate(
    DateTime date, {
    bool hydrateDetails = false,
  }) async {
    final startOfDay = DateTime(date.year, date.month, date.day);
    final endOfDay = startOfDay.add(const Duration(days: 1));

    return _fetchSyncedActivities(
      startDate: startOfDay,
      endDate: endOfDay,
      excludeLocal: true,
      hydrateDetails: hydrateDetails,
    );
  }

  /// Get activities for a week
  Future<List<SyncedActivity>> getActivitiesForWeek(
    DateTime date, {
    bool hydrateDetails = false,
  }) async {
    final startOfWeek = date.subtract(Duration(days: date.weekday - 1));
    final endOfWeek = startOfWeek.add(const Duration(days: 7));

    return _fetchSyncedActivities(
      startDate: startOfWeek,
      endDate: endOfWeek,
      excludeLocal: true,
      hydrateDetails: hydrateDetails,
    );
  }

  /// Get activities for a month - filtered to exclude already-local ones
  Future<List<SyncedActivity>> getActivitiesForMonth(
    int year,
    int month, {
    bool hydrateDetails = false,
  }) async {
    final startOfMonth = DateTime(year, month, 1);
    final endOfMonth = DateTime(year, month + 1, 1);

    return _fetchSyncedActivities(
      startDate: startOfMonth,
      endDate: endOfMonth,
      excludeLocal: true,
      hydrateDetails: hydrateDetails,
    );
  }

  /// Convert synced activities to TrainingSession for UI compatibility
  List<TrainingSession> toTrainingSessions(
    List<SyncedActivity> activities, {
    UserZoneConfig? zoneConfig,
  }) {
    return activities
        .map((activity) => activity.toTrainingSession(zoneConfig: zoneConfig))
        .toList();
  }
}
