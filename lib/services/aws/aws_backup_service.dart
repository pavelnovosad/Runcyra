import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/user_profile.dart';
import '../app_refresh_service.dart';
import 'aws_auth_service.dart';
import '../sync/activity_sync_service.dart';
import '../sync/aws_sync_service.dart';
import '../sync/health_sync_worker.dart';
import '../training/adaptive_plan_companion_service.dart';
import '../security/app_security_service.dart';
import '../security/secure_storage_service.dart';
import '../offline/offline_mode_service.dart';
import '../offline/offline_mutation_queue.dart';
import '../crash_reporting_service.dart';
import '../ai/ai_chat_service.dart';
import '../alerts/adaptive_alert_routing_service.dart';
import '../alerts/adaptive_alert_service.dart';
import '../autopilot/autopilot_day_service.dart';
import '../autopilot/weekly_autopilot_service.dart';
import '../challenges/challenge_hub_service.dart';
import '../coach/coach_ops_service.dart';
import '../coach/coach_weekly_orchestration_service.dart';
import '../command_deck_service.dart';
import '../community/community_command_service.dart';
import '../day_planner/day_planner_command_service.dart';
import '../decisions/decision_replay_service.dart';
import '../equipment_intelligence_service.dart';
import '../experiment/experiment_sprint_service.dart';
import '../forecast/forecast_command_service.dart';
import '../game_leaderboard_service.dart';
import '../game_mode/shop_preferences.dart';
import '../game_mode/unity_sync_queue_service.dart';
import '../game_mode_service.dart';
import '../gamification/streak_wager_service.dart';
import '../gamification/weekly_league_service.dart';
import '../garmin/garmin_auth_service.dart';
import '../habits/habit_impact_service.dart';
import '../habits/habit_service.dart';
import '../health/cycle_command_service.dart';
import '../health/health_records_service.dart';
import '../intervention/intervention_impact_service.dart';
import '../map/mapy_route_planner_service.dart';
import '../map/personal_heatmap_service.dart';
import '../map/saved_routes_service.dart';
import '../map/territory_capture_service.dart';
import '../map_service.dart';
import '../meet_calendar_service.dart';
import '../monetization/athlete_wealth_service.dart';
import '../monetization/monetization_service.dart';
import '../native_surface_export_service.dart';
import '../analytics/metabolic_ramp_test_service.dart';
import '../native/metrickit_telemetry_service.dart';
import '../native/watch_connectivity_service.dart';
import '../native/widgetkit_sync_service.dart';
import '../sensors/ble_heart_rate_service.dart';
import '../live/live_activity_service.dart';
import '../live/live_beacon_service.dart';
import '../live/live_broadcast_service.dart';
import '../athlete/athlete_trophy_case_service.dart';
import '../athlete_academy_service.dart';
import '../community/team_challenge_service.dart';
import '../map/live_segment_service.dart';
import '../social/athlete_connection_service.dart';
import '../training/activity_recording_service.dart';
import '../training/best_efforts_calculator.dart';
import '../training/export/watch_export_bridge.dart';
import '../training/recording_checkpoint_store.dart';
import '../notifications/notification_preferences_service.dart';
import '../push_notification_handler.dart';
import '../nutrition/food_api_service.dart';
import '../nutrition/glucose_command_service.dart';
import '../nutrition/nutrition_command_service.dart';
import '../nutrition/nutrition_service.dart';
import '../outcomes/outcome_timeline_service.dart';
import '../preferences/unit_preferences_service.dart';
import '../performance/performance_center_service.dart';
import '../privacy/privacy_consent_service.dart';
import '../privacy/privacy_geofence_service.dart';
import '../protocol/protocol_command_service.dart';
import '../resources/resource_vault_service.dart';
import '../review/review_inbox_service.dart';
import '../rules/rule_engine_service.dart';
import '../scenario/scenario_command_service.dart';
import '../setup/adaptive_setup_service.dart';
import '../setup/athlete_identity_service.dart';
import '../social/feed_service.dart';
import '../streak_service.dart';
import '../strava/strava_auth_service.dart';
import '../training/garmin_race_time_predictor_service.dart';
import '../training/gym_workout_service.dart';
import '../training/training_plan_service.dart';
import '../training/training_service.dart';
import '../truth/data_truth_service.dart';
import '../weekly/weekly_os_service.dart';
import '../wellness/device_signal_command_service.dart';
import '../wellness/sleep_command_service.dart';
import '../training/route_fingerprint_matcher.dart';
import '../wellness/wellness_service.dart';

class BackupDiagnostics {
  const BackupDiagnostics({
    required this.exists,
    required this.totalKeys,
    required this.meaningfulKeys,
    required this.keys,
    this.updatedAt,
    this.lastRestoredAt,
  });

  final bool exists;
  final int totalKeys;
  final int meaningfulKeys;
  final List<String> keys;
  final DateTime? updatedAt;
  final DateTime? lastRestoredAt;
}

class BackupReconcileResult {
  const BackupReconcileResult({
    required this.action,
    required this.restored,
    required this.synced,
    required this.local,
    required this.cloud,
  });

  final String action;
  final bool restored;
  final bool synced;
  final BackupDiagnostics local;
  final BackupDiagnostics cloud;
}

class BackupWriteResult {
  const BackupWriteResult({
    required this.success,
    required this.skipped,
    required this.payloadKeys,
    this.error,
  });

  final bool success;
  final bool skipped;
  final int payloadKeys;
  final String? error;
}

class BackupSyncStatus {
  const BackupSyncStatus({
    required this.pendingChanges,
    this.lastSuccessfulSyncAt,
    this.lastAttemptedSyncAt,
    this.lastError,
    this.lastSyncedHash,
  });

  final bool pendingChanges;
  final DateTime? lastSuccessfulSyncAt;
  final DateTime? lastAttemptedSyncAt;
  final String? lastError;
  final String? lastSyncedHash;
}

class AwsBackupService {
  AwsBackupService._();

  static final AwsBackupService instance = AwsBackupService._();

  static const String _authProfileKey = 'cloud_account_profile_v1';
  static const String _backupMarkerKey = 'aws_backup_restored_at';
  static const String _pendingRestoreKey = 'aws_pending_restore_after_sign_out';
  static const String _pendingSyncKey = 'aws_backup_pending_sync';
  static const String _lastSyncHashKey = 'aws_backup_last_sync_hash';
  static const String _lastSyncAtKey = 'aws_backup_last_sync_at';
  static const String _lastSyncAttemptAtKey = 'aws_backup_last_attempt_at';
  static const String _lastSyncErrorKey = 'aws_backup_last_sync_error';
  static const String _localChangedAtKey = 'aws_backup_local_changed_at';

  static const Map<String, String> _legacyBackupKeyMap = <String, String>{
    'supabase_backup_restored_at': _backupMarkerKey,
    'supabase_pending_restore_after_sign_out': _pendingRestoreKey,
    'supabase_backup_pending_sync': _pendingSyncKey,
    'supabase_backup_last_sync_hash': _lastSyncHashKey,
    'supabase_backup_last_sync_at': _lastSyncAtKey,
    'supabase_backup_last_attempt_at': _lastSyncAttemptAtKey,
    'supabase_backup_last_sync_error': _lastSyncErrorKey,
    'supabase_backup_local_changed_at': _localChangedAtKey,
  };

  static Future<SharedPreferences> _getMigratedPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    for (final entry in _legacyBackupKeyMap.entries) {
      final legacyKey = entry.key;
      final newKey = entry.value;
      if (!prefs.containsKey(legacyKey)) continue;
      if (!prefs.containsKey(newKey)) {
        final raw = prefs.get(legacyKey);
        if (raw is bool) {
          await prefs.setBool(newKey, raw);
        } else if (raw is String) {
          await prefs.setString(newKey, raw);
        }
      }
      await prefs.remove(legacyKey);
    }
    return prefs;
  }

  static const Set<String> _meaningfulKeys = {
    'user_profile',
    'user_id',
    'training_sessions',
    'weekly_plans',
    'coach_profile_v2',
    'coach_data_changed_at_v1',
    'coach_replan_reason_v1',
    'coach_daily_checkins_v1',
    'game_mode_athlete_v2',
    'game_mode_leaderboard_cache_v2',
    'nutrition_meals',
    'nutrition_goals',
    'nutrition_my_foods',
    'nutrition_favorites',
    'nutrition_profile',
    'nutrition_personal_library',
    'nutrition_recent_items',
    'hydration_entries',
    'supplement_entries',
    'current_streak',
    'longest_streak',
    'free_xp_day_key',
    'free_xp_claimed_today',
    'free_xp_earned_today',
    'free_xp_history_json',
    'challenge_unlock_day',
    'challenge_unlock_used',
    'last_seen_level',
    'isPerformanceMode',
    'api_base_url',
    'wa_toplist_last_sync',
    _authProfileKey,
  };
  static const List<String> _meaningfulKeyPrefixes = ['wa_toplist_'];

  static const Set<String> _excludedKeys = {
    _backupMarkerKey,
    _pendingRestoreKey,
    _pendingSyncKey,
    _lastSyncHashKey,
    _lastSyncAtKey,
    _lastSyncAttemptAtKey,
    _lastSyncErrorKey,
    _localChangedAtKey,
    'strava_access_token',
    'strava_user_id',
    'strava_athlete_data',
    'strava_refresh_token',
    'strava_auth_state',
    'strava_auth_code',
    'strava_auth_mode',
    'strava_token_expires_at',
    'auth_token',
    'app_offline_mode_enabled',
    'runcyra_privacy_zones_v1',
    'glucose_readings_v1',
    'training_sessions',
    'gps_routes',
    'coach_daily_checkins_v1',
    'nutrition_meals',
    'nutrition_profile',
    'hydration_entries',
    'supplement_entries',
    'cycle_command_settings_v1',
    'cycle_command_logs_v1',
    'glucose_checkpoints_v1',
    'glucose_cgm_connection_v1',
    'hrv_readiness_history_v1',
    'wellness_last_detected_sources',
    'habit_definitions_v1',
    'habit_logs_v1',
    'recovery_checkins_v1',
    'runcyra_plan_life_mode_v1',
    'review_submissions_v1',
    'athlete_identity_profile_v2',
    'runcyra_gym_workouts_v1',
    'map_areas',
    'runcyra_saved_routes_v1',
    'active_recording_checkpoint_v1',
    'runcyra_matched_route_clusters_v1',
    'territory_capture_v1_player',
    'territory_capture_v1_rivals',
    'territory_capture_v1_events',
    'territory_capture_v1_processed',
    'territory_capture_v1_color',
    'territory_capture_v1_stolen_m2',
    'territory_capture_v2_anchor',
    'ai_chat_local_user_id',
    'ai_chat_sessions_cache',
    'ai_athlete_story_cache',
    'whoop_habit_impact_checkins_v1',
    'runcyra_offline_mutation_queue_v1',
    'runcyra_offline_conflicts_log_v1',
  };
  static const List<String> _excludedKeyPrefixes = [
    'supabase.',
    'sb-',
    'flutter.',
    'athlete_wealth_',
    'wellness_day_annotation_',
    'ai_chat_messages_cache_',
  ];
  static const Set<String> _backgroundCheckReasons = {
    'periodic_flush',
    'app_resumed',
    'app_backgrounded',
    'service_init',
  };

  static const Set<String> _stringListKeys = {
    'training_sessions',
    'weekly_plans',
  };
  static const Set<String> _jsonStringKeys = {
    'user_profile',
    'game_mode_athlete_v2',
    'game_mode_leaderboard_cache_v2',
    'nutrition_meals',
    'nutrition_goals',
    'nutrition_my_foods',
    'nutrition_favorites',
    'nutrition_profile',
    'nutrition_personal_library',
    'nutrition_recent_items',
    'hydration_entries',
    'supplement_entries',
    'coach_profile_v2',
    'coach_data_changed_at_v1',
    'coach_replan_reason_v1',
    'coach_daily_checkins_v1',
    'free_xp_history_json',
    'wa_toplist_last_sync',
    _authProfileKey,
  };

  Timer? _debounceTimer;
  Timer? _retryTimer;
  Timer? _periodicFlushTimer;
  bool _syncInProgress = false;
  bool _initialized = false;
  int _wipeEpoch = 0;

  int get wipeEpoch => _wipeEpoch;
  Duration _nextRetryDelay = const Duration(seconds: 5);
  Future<BackupWriteResult>? _activeSyncFuture;

  bool disableSyncForTesting = false;

  @visibleForTesting
  void cancelTimers() {
    disableSyncForTesting = true;
    _debounceTimer?.cancel();
    _debounceTimer = null;
    _retryTimer?.cancel();
    _retryTimer = null;
    _periodicFlushTimer?.cancel();
    _periodicFlushTimer = null;
  }

  bool get isAvailable =>
      !OfflineModeService.instance.isOfflineMode &&
      AwsSyncService.instance.isEndpointConfigured &&
      AwsAuthService.instance.isReady &&
      AwsAuthService.instance.isSignedIn;

  void init() {
    if (_initialized) return;
    _initialized = true;

    AwsAuthService.instance.onAuthStateChange.listen((data) {
      unawaited(_handleAuthStateChange(data));
    });

    if (isAvailable) {
      unawaited(_persistCurrentAccountSnapshot());
      _startPeriodicFlush();
      unawaited(flushPendingSync(reason: 'service_init'));
    }
  }

  void _startPeriodicFlush() {
    _periodicFlushTimer ??= Timer.periodic(const Duration(minutes: 5), (_) {
      if (!isAvailable) return;
      unawaited(flushPendingSync(reason: 'periodic_flush'));
    });
  }

  Future<void> _handleAuthStateChange(AuthState data) async {
    if (data.event == AuthChangeEvent.signedOut) {
      _debounceTimer?.cancel();
      _retryTimer?.cancel();
      _periodicFlushTimer?.cancel();
      _periodicFlushTimer = null;
      await _removeStoredAccountSnapshot();
      return;
    }

    if (data.event == AuthChangeEvent.signedIn ||
        data.event == AuthChangeEvent.initialSession ||
        data.event == AuthChangeEvent.tokenRefreshed ||
        data.event == AuthChangeEvent.userUpdated) {
      await _persistCurrentAccountSnapshot();
      _startPeriodicFlush();
    }

    if (data.event != AuthChangeEvent.signedIn &&
        data.event != AuthChangeEvent.initialSession &&
        data.event != AuthChangeEvent.tokenRefreshed &&
        data.event != AuthChangeEvent.userUpdated) {
      return;
    }

    if (await hasPendingRestoreAfterSignOut()) {
      return;
    }

    await _markPendingSync(touchLocalChange: false);
    await flushPendingSync(reason: 'auth_state_change');
  }

  void scheduleSync({
    Duration delay = const Duration(seconds: 3),
    bool touchLocalChange = true,
    int? expectedWipeEpoch,
  }) {
    if (disableSyncForTesting) return;
    final effectiveEpoch = expectedWipeEpoch ?? _wipeEpoch;
    if (effectiveEpoch != _wipeEpoch) return;
    unawaited(
      _markPendingSync(
        touchLocalChange: touchLocalChange,
        expectedWipeEpoch: effectiveEpoch,
      ),
    );
    if (OfflineModeService.instance.isOfflineMode) return;

    _debounceTimer?.cancel();
    _debounceTimer = Timer(delay, () {
      if (effectiveEpoch != _wipeEpoch) return;
      unawaited(flushPendingSync(reason: 'scheduled_change'));
    });
  }

  Future<bool> hasLocalData() async {
    final diagnostics = await getLocalDiagnostics();
    return diagnostics.meaningfulKeys > 0;
  }

  Future<void> syncNow() async {
    await syncNowDetailed();
  }

  Future<BackupWriteResult> flushPendingSync({
    String reason = 'manual',
    bool force = false,
  }) async {
    return syncNowDetailed(reason: reason, force: force);
  }

  Future<BackupWriteResult> syncNowDetailed({
    String reason = 'manual',
    bool force = false,
  }) async {
    if (disableSyncForTesting) {
      return const BackupWriteResult(
        success: true,
        skipped: true,
        payloadKeys: 0,
        error: 'Sync disabled for testing.',
      );
    }
    if (!force && await hasPendingRestoreAfterSignOut()) {
      return const BackupWriteResult(
        success: false,
        skipped: true,
        payloadKeys: 0,
        error: 'Cloud restore is pending before local sync can run.',
      );
    }

    if (!isAvailable) {
      // No retry timer here: availability flips on an auth event, never with
      // the passage of time. Scheduling one made a signed-out app wake itself
      // up forever at the 5-minute backoff cap for a sync it could never run.
      // `_handleAuthStateChange` flushes the pending sync when the user signs
      // back in, which is the only thing that can actually unblock this.
      await _markPendingSync(touchLocalChange: false);
      return const BackupWriteResult(
        success: false,
        skipped: true,
        payloadKeys: 0,
        error: 'AWS backup is not available.',
      );
    }
    if (_syncInProgress) {
      return await (_activeSyncFuture ??
          Future<BackupWriteResult>.value(
            const BackupWriteResult(
              success: false,
              skipped: true,
              payloadKeys: 0,
              error: 'A backup sync is already in progress.',
            ),
          ));
    }

    _syncInProgress = true;
    _activeSyncFuture = () async {
      try {
        final prefs = await _getMigratedPrefs();
        // A backup replaces the whole cloud record, so an empty local state
        // does not read as "nothing changed" — it erases the athlete's only
        // remaining copy. When the encrypted box failed to open, every secure
        // key reads back empty, and uploading that would destroy the diary,
        // the coach plans and the personal records in one write.
        await SecureStorageService.instance.init();
        if (!SecureStorageService.instance.isHealthy) {
          await _markPendingSync(touchLocalChange: false);
          await prefs.setString(
            _lastSyncErrorKey,
            'Secure storage is unavailable; refusing to overwrite the cloud copy.',
          );
          return BackupWriteResult(
            success: false,
            skipped: true,
            payloadKeys: 0,
            error: 'Secure storage unavailable — cloud backup left untouched.',
          );
        }

        final pendingSync = prefs.getBool(_pendingSyncKey) ?? false;
        final lastSyncedHash = prefs.getString(_lastSyncHashKey);
        if (!force &&
            !pendingSync &&
            lastSyncedHash != null &&
            _backgroundCheckReasons.contains(reason)) {
          return const BackupWriteResult(
            success: true,
            skipped: true,
            payloadKeys: 0,
            error: 'No pending local changes since last sync.',
          );
        }

        final payload = await _captureLocalState();
        final payloadHash = await _payloadHash(payload);
        final lastSyncAt = _parseStoredDate(prefs.getString(_lastSyncAtKey));
        final localChangedAt = _parseStoredDate(
          prefs.getString(_localChangedAtKey),
        );
        final allowBlindBootstrap = lastSyncedHash == null;
        final userId = AwsAuthService.instance.currentUser?.id;
        await prefs.setString(
          _lastSyncAttemptAtKey,
          DateTime.now().toIso8601String(),
        );
        if (userId == null) {
          // Same reasoning as the `!isAvailable` guard above: a missing user id
          // is an auth state, not a transient failure.
          await _markPendingSync(touchLocalChange: false);
          return BackupWriteResult(
            success: false,
            skipped: true,
            payloadKeys: payload.length,
            error: 'No signed-in AWS user.',
          );
        }

        if (!force && !pendingSync && lastSyncedHash == payloadHash) {
          return BackupWriteResult(
            success: true,
            skipped: true,
            payloadKeys: payload.length,
            error: 'Cloud backup already matches local data.',
          );
        }

        if (!force) {
          // Use lightweight metadata check before downloading the full cloud snapshot
          final meta = !allowBlindBootstrap
              ? await AwsSyncService.instance.fetchCloudBackupMeta()
              : null;
          final needsFullFetch =
              allowBlindBootstrap ||
              meta == null ||
              meta.fetchFailed ||
              (meta.updatedAt != null &&
                  (lastSyncAt == null ||
                      meta.updatedAt!.isAfter(lastSyncAt))) ||
              (meta.payloadHash != null && meta.payloadHash != lastSyncedHash);

          if (needsFullFetch) {
            final remoteRecord = await _fetchBackupRecord();

            // A device that has never synced has nothing to compare against, so
            // if the read failed it cannot know whether the cloud already holds
            // a fuller record. Uploading here would replace it with whatever
            // this install happens to have.
            if (remoteRecord.fetchFailed && allowBlindBootstrap) {
              await _markPendingSync(touchLocalChange: false);
              await prefs.setString(
                _lastSyncErrorKey,
                'Could not read the existing cloud backup; upload deferred.',
              );
              _scheduleRetry();
              return BackupWriteResult(
                success: false,
                skipped: true,
                payloadKeys: payload.length,
                error:
                    'Cloud backup unreadable — upload deferred to protect it.',
              );
            }

            final remoteUpdatedAt = remoteRecord.updatedAt;
            final remotePayload = remoteRecord.payload;
            final cloudChangedAfterLastSync =
                remoteUpdatedAt != null &&
                (lastSyncAt == null || remoteUpdatedAt.isAfter(lastSyncAt));
            final localChangeIsOlderThanCloud =
                localChangedAt == null ||
                (remoteUpdatedAt != null &&
                    localChangedAt.isBefore(remoteUpdatedAt));

            if (remotePayload != null &&
                cloudChangedAfterLastSync &&
                (!pendingSync || localChangeIsOlderThanCloud)) {
              await _applyRestoredPayload(remotePayload);
              return BackupWriteResult(
                success: true,
                skipped: true,
                payloadKeys: remotePayload.length,
                error: 'Cloud was newer; restored cloud data before upload.',
              );
            }
          }
        }

        final syncResult = await _syncBackupItems(
          userId: userId,
          payload: payload,
          allowBlindBootstrap: allowBlindBootstrap,
          payloadHash: payloadHash,
        );

        if (!syncResult.blindBootstrap && !syncResult.hashVerified) {
          final remotePayload = await _fetchBackupPayload();
          if (remotePayload == null ||
              (await _payloadHash(remotePayload)) != payloadHash) {
            await _markPendingSync(touchLocalChange: false);
            await prefs.setString(
              _lastSyncErrorKey,
              'Cloud verification failed after $reason.',
            );
            _scheduleRetry();
            return BackupWriteResult(
              success: false,
              skipped: false,
              payloadKeys: payload.length,
              error: 'Cloud verification failed after sync.',
            );
          }
        }

        _retryTimer?.cancel();
        _nextRetryDelay = const Duration(seconds: 5);
        await prefs.setBool(_pendingSyncKey, syncResult.blindBootstrap);
        await prefs.setString(_lastSyncHashKey, payloadHash);
        await prefs.setString(_lastSyncAtKey, DateTime.now().toIso8601String());
        if (syncResult.blindBootstrap) {
          await prefs.setString(
            _lastSyncErrorKey,
            'Initial cloud upload completed; verification pending.',
          );
          _scheduleRetry();
        } else {
          await prefs.remove(_localChangedAtKey);
          await prefs.remove(_lastSyncErrorKey);
        }

        return BackupWriteResult(
          success: true,
          skipped: false,
          payloadKeys: payload.length,
        );
      } catch (error, stack) {
        await _markPendingSync(touchLocalChange: false);
        await _storeSyncError(error.toString());
        _scheduleRetry(error.toString());
        CrashReportingService.instance.recordError(
          error,
          stack,
          reason: 'AWS backup sync failed',
        );
        if (kDebugMode) {
          debugPrint('AWS backup sync failed: $error');
        }
        return BackupWriteResult(
          success: false,
          skipped: false,
          payloadKeys: 0,
          error: error.toString(),
        );
      }
    }();

    try {
      return await _activeSyncFuture!;
    } finally {
      _syncInProgress = false;
      _activeSyncFuture = null;
    }
  }

  Future<bool> restoreIfLocalDataMissing() async {
    return restoreFromCloud(onlyWhenLocalDataMissing: true);
  }

  Future<bool> restoreFromCloud({bool onlyWhenLocalDataMissing = false}) async {
    if (!isAvailable) return false;

    final hasLocalData = await this.hasLocalData();
    if (onlyWhenLocalDataMissing && hasLocalData) {
      return false;
    }

    final payload = await _fetchBackupPayload();
    if (payload == null) {
      return false;
    }

    await _applyRestoredPayload(payload);
    return true;
  }

  Future<void> _applyRestoredPayload(Map<String, dynamic> payload) async {
    await _restoreLocalState(payload);
    final prefs = await _getMigratedPrefs();
    final now = DateTime.now().toIso8601String();
    final hash = await _payloadHash(payload);
    await Future.wait(<Future<dynamic>>[
      prefs.setString(_backupMarkerKey, now),
      prefs.setBool(_pendingSyncKey, false),
      prefs.setString(_lastSyncHashKey, hash),
      prefs.setString(_lastSyncAtKey, now),
      prefs.remove(_localChangedAtKey),
      prefs.remove(_lastSyncErrorKey),
    ]);
    AppRefreshService.instance.bump();
  }

  Future<bool> hasCloudBackup() async {
    final meta = await AwsSyncService.instance.fetchCloudBackupMeta();
    if (!meta.fetchFailed) {
      return meta.updatedAt != null ||
          (meta.payloadHash != null && meta.payloadHash!.isNotEmpty);
    }
    return (await _fetchBackupPayload()) != null;
  }

  Future<BackupReconcileResult> reconcileAfterSignIn({
    bool preferCloudRestore = false,
  }) async {
    final local = await getLocalDiagnostics();

    if (!isAvailable) {
      return BackupReconcileResult(
        action: 'unavailable',
        restored: false,
        synced: false,
        local: local,
        cloud: const BackupDiagnostics(
          exists: false,
          totalKeys: 0,
          meaningfulKeys: 0,
          keys: <String>[],
        ),
      );
    }

    final record = await _fetchBackupRecord();
    final cloud = _diagnosticsFromPayload(record.payload, record.updatedAt);

    if (!cloud.exists) {
      if (local.meaningfulKeys > 0) {
        final syncResult = await syncNowDetailed(
          force: true,
          reason: 'initial_cloud_bootstrap',
        );
        final refreshedCloud = syncResult.success
            ? BackupDiagnostics(
                exists: true,
                totalKeys: local.totalKeys,
                meaningfulKeys: local.meaningfulKeys,
                keys: local.keys,
                updatedAt: DateTime.now(),
              )
            : cloud;
        return BackupReconcileResult(
          action: 'synced_local_to_new_cloud',
          restored: false,
          synced: syncResult.success,
          local: local,
          cloud: refreshedCloud,
        );
      }

      return BackupReconcileResult(
        action: 'no_local_or_cloud_data',
        restored: false,
        synced: false,
        local: local,
        cloud: cloud,
      );
    }

    final shouldRestore =
        preferCloudRestore ||
        local.meaningfulKeys == 0 ||
        cloud.meaningfulKeys > local.meaningfulKeys;

    if (shouldRestore) {
      final payload = record.payload;
      var restored = false;
      if (payload != null) {
        await _applyRestoredPayload(payload);
        restored = true;
      }
      final refreshedLocal = restored ? await getLocalDiagnostics() : local;
      return BackupReconcileResult(
        action: restored ? 'restored_from_cloud' : 'restore_attempt_failed',
        restored: restored,
        synced: false,
        local: refreshedLocal,
        cloud: cloud,
      );
    }

    final syncStatus = await getSyncStatus();
    final cloudChangedAfterLastSync =
        !syncStatus.pendingChanges &&
        cloud.updatedAt != null &&
        (syncStatus.lastSuccessfulSyncAt == null ||
            cloud.updatedAt!.isAfter(syncStatus.lastSuccessfulSyncAt!));
    if (cloudChangedAfterLastSync) {
      final payload = record.payload;
      var restored = false;
      if (payload != null) {
        await _applyRestoredPayload(payload);
        restored = true;
      }
      final refreshedLocal = restored ? await getLocalDiagnostics() : local;
      return BackupReconcileResult(
        action: restored
            ? 'restored_newer_cloud'
            : 'newer_cloud_restore_failed',
        restored: restored,
        synced: false,
        local: refreshedLocal,
        cloud: cloud,
      );
    }

    await syncNowDetailed(reason: 'sign_in_reconcile');
    return BackupReconcileResult(
      action: 'kept_local_and_synced',
      restored: false,
      synced: true,
      local: local,
      cloud: cloud,
    );
  }

  Future<void> markRestorePendingAfterSignOut() async {
    final prefs = await _getMigratedPrefs();
    await prefs.setBool(_pendingRestoreKey, true);
  }

  Future<bool> hasPendingRestoreAfterSignOut() async {
    final prefs = await _getMigratedPrefs();
    return prefs.getBool(_pendingRestoreKey) ?? false;
  }

  Future<void> clearPendingRestoreAfterSignOut() async {
    final prefs = await _getMigratedPrefs();
    await prefs.remove(_pendingRestoreKey);
  }

  Future<BackupSyncStatus> getSyncStatus() async {
    final prefs = await _getMigratedPrefs();
    return BackupSyncStatus(
      pendingChanges: prefs.getBool(_pendingSyncKey) ?? false,
      lastSuccessfulSyncAt: _parseStoredDate(prefs.getString(_lastSyncAtKey)),
      lastAttemptedSyncAt: _parseStoredDate(
        prefs.getString(_lastSyncAttemptAtKey),
      ),
      lastError: prefs.getString(_lastSyncErrorKey),
      lastSyncedHash: prefs.getString(_lastSyncHashKey),
    );
  }

  Future<BackupDiagnostics> getLocalDiagnostics() async {
    final prefs = await _getMigratedPrefs();
    final keys = <String>[];
    var meaningfulCount = 0;

    for (final key in prefs.getKeys()) {
      if (_shouldExcludeKey(key)) continue;
      final value = _readPreferenceValue(prefs, key);
      if (!_shouldPersistValue(value)) continue;
      keys.add(key);
      if (_isMeaningfulKey(key) && _isMeaningfulValue(value)) {
        meaningfulCount++;
      }
    }

    final restoredAtRaw = prefs.getString(_backupMarkerKey);
    keys.sort();
    return BackupDiagnostics(
      exists: keys.isNotEmpty,
      totalKeys: keys.length,
      meaningfulKeys: meaningfulCount,
      keys: keys,
      lastRestoredAt: restoredAtRaw != null
          ? DateTime.tryParse(restoredAtRaw)
          : null,
    );
  }

  Future<BackupDiagnostics> getCloudDiagnostics() async {
    final record = await _fetchBackupRecord();
    return _diagnosticsFromPayload(record.payload, record.updatedAt);
  }

  BackupDiagnostics _diagnosticsFromPayload(
    Map<String, dynamic>? payload,
    DateTime? updatedAt,
  ) {
    if (payload == null || payload.isEmpty) {
      return const BackupDiagnostics(
        exists: false,
        totalKeys: 0,
        meaningfulKeys: 0,
        keys: <String>[],
      );
    }

    final keys = payload.keys.toList()..sort();
    final meaningfulCount = payload.entries.where((entry) {
      return _isMeaningfulKey(entry.key) && _isMeaningfulValue(entry.value);
    }).length;

    return BackupDiagnostics(
      exists: true,
      totalKeys: keys.length,
      meaningfulKeys: meaningfulCount,
      keys: keys,
      updatedAt: updatedAt,
    );
  }

  static const int _captureChunkSize = 16;

  @visibleForTesting
  Future<Map<String, dynamic>> captureLocalStateForTesting({
    VoidCallback? onChunkYield,
  }) => _captureLocalState(onChunkYield: onChunkYield);

  @visibleForTesting
  Future<void> restoreLocalStateForTesting(Map<String, dynamic> payload) =>
      _restoreLocalState(payload);

  Future<Map<String, dynamic>> _captureLocalState({
    VoidCallback? onChunkYield,
  }) async {
    final prefs = await _getMigratedPrefs();
    final payload = <String, dynamic>{};

    // 1. Capture only explicitly allowlisted non-sensitive SharedPreferences keys
    // in small frame-yielding async chunks to keep UI-isolate work bounded.
    final prefsKeys = prefs.getKeys().toList(growable: false);
    for (var i = 0; i < prefsKeys.length; i++) {
      final key = prefsKeys[i];
      if (_isAllowedBackupKey(key) &&
          !SecureStorageService.instance.isSecureKey(key)) {
        final value = _readPreferenceValue(prefs, key);
        final safeValue = _jsonSafeValue(value);
        if (_shouldPersistValue(safeValue)) {
          payload[key] = safeValue;
        }
      }
      if ((i + 1) % _captureChunkSize == 0 && i + 1 < prefsKeys.length) {
        onChunkYield?.call();
        await Future<void>.delayed(Duration.zero);
      }
    }

    // 2. Capture only allowlisted non-secret keys from secure Hive box (never leak OAuth/health/device secrets)
    await SecureStorageService.instance.init();
    final secureKeys = SecureStorageService.instance.secureKeys.toList(
      growable: false,
    );
    for (var i = 0; i < secureKeys.length; i++) {
      final key = secureKeys[i];
      if (_isAllowedBackupKey(key)) {
        final value = SecureStorageService.instance.get(key);
        final safeValue = _jsonSafeValue(value);
        if (_shouldPersistValue(safeValue)) {
          payload[key] = safeValue;
        }
      }
      if ((i + 1) % _captureChunkSize == 0 && i + 1 < secureKeys.length) {
        onChunkYield?.call();
        await Future<void>.delayed(Duration.zero);
      }
    }

    final accountSnapshot = _buildCurrentAccountSnapshot();
    if (accountSnapshot != null) {
      payload[_authProfileKey] = accountSnapshot;
    }

    return payload;
  }

  Future<void> _restoreLocalState(Map<String, dynamic> payload) async {
    final prefs = await _getMigratedPrefs();
    await SecureStorageService.instance.init();

    // 1. Clear allowlisted non-sensitive SharedPreferences keys and non-secret
    // Hive keys not in payload in parallel (never wipe device-only credentials).
    final removalFutures = <Future<dynamic>>[];
    for (final key in prefs.getKeys().toList(growable: false)) {
      if (!_isAllowedBackupKey(key) ||
          SecureStorageService.instance.isSecureKey(key) ||
          payload.containsKey(key)) {
        continue;
      }
      removalFutures.add(prefs.remove(key));
    }
    for (final key in SecureStorageService.instance.secureKeys) {
      if (SecureStorageService.instance.isDeviceOnlySecretKey(key) ||
          payload.containsKey(key)) {
        continue;
      }
      removalFutures.add(SecureStorageService.instance.remove(key));
    }
    if (removalFutures.isNotEmpty) {
      await Future.wait(removalFutures);
    }

    // 2. Restore permitted keys in parallel (block excluded & secret key injection)
    final writeFutures = <Future<dynamic>>[];
    for (final entry in payload.entries) {
      final key = entry.key;
      final value = entry.value;

      if (!_isAllowedRestoreKey(key)) {
        continue;
      }

      if (SecureStorageService.instance.isSecureKey(key)) {
        writeFutures.add(SecureStorageService.instance.put(key, value));
        continue;
      }

      writeFutures.add(() async {
        try {
          await _restorePreferenceValue(prefs, key, value);
        } catch (error) {
          if (kDebugMode) {
            debugPrint('AWS restore skipped key "$key": $error');
          }
        }
      }());
    }
    if (writeFutures.isNotEmpty) {
      await Future.wait(writeFutures);
    }
  }

  /// Deletes Unity persistentDataPath save files (world state, backups, ghosts, replays).
  Future<void> clearUnityLocalSaves({Directory? directoryOverride}) async {
    final dirs = <Directory>[];
    if (directoryOverride != null) {
      dirs.add(directoryOverride);
    } else {
      try {
        dirs.add(await getApplicationDocumentsDirectory());
      } catch (e, st) {
        await CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'aws_backup_wipe_resolve_docs_dir',
        );
      }
      try {
        dirs.add(await getApplicationSupportDirectory());
      } catch (e, st) {
        await CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'aws_backup_wipe_resolve_support_dir',
        );
      }
      try {
        final extDirs = await getExternalStorageDirectories();
        if (extDirs != null) {
          dirs.addAll(extDirs);
        }
      } catch (e, st) {
        await CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'aws_backup_wipe_resolve_external_dirs',
        );
      }
    }

    const exactFiles = <String>{
      'world_state.json',
      'world_state.bak.json',
      'world_game_state.json',
      'world_game_state.json.bak',
    };
    const unityPrefixes = <String>[
      'ghost_pb_',
      'ghost_last_',
      'pb_run_',
      'photofinish_',
      'RunCyra_Photo_',
      'runcyra_ghost_',
      'runcyra_replay_',
      'runcyra_photofinish_',
      'unity_world_state',
    ];

    for (final dir in dirs) {
      try {
        if (!await dir.exists()) continue;
        final replaySubdir = Directory('${dir.path}/replays');
        if (await replaySubdir.exists()) {
          try {
            await replaySubdir.delete(recursive: true);
          } catch (e, st) {
            await CrashReportingService.instance.recordError(
              e,
              st,
              reason: 'aws_backup_wipe_replay_subdir',
            );
          }
        }
        await for (final entity in dir.list(followLinks: false)) {
          if (entity is! File) continue;
          final name = entity.uri.pathSegments.isEmpty
              ? ''
              : entity.uri.pathSegments.last;
          final isUnitySave =
              exactFiles.contains(name) || unityPrefixes.any(name.startsWith);
          if (isUnitySave) {
            try {
              await entity.delete();
            } catch (e, st) {
              await CrashReportingService.instance.recordError(
                e,
                st,
                reason: 'aws_backup_wipe_unity_file',
              );
            }
          }
        }
      } catch (e, st) {
        await CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'aws_backup_wipe_unity_dir',
        );
      }
    }
  }

  /// Deletes unencrypted GDPR/GPX/wearable export artifacts staged in temporary storage.
  Future<void> clearTemporaryExportFiles({Directory? directoryOverride}) async {
    final Directory? tempDir;
    if (directoryOverride != null) {
      tempDir = directoryOverride;
    } else {
      Directory? resolved;
      try {
        resolved = await getTemporaryDirectory();
      } catch (e, st) {
        await CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'aws_backup_wipe_resolve_temp_dir',
        );
      }
      tempDir = resolved;
    }
    if (tempDir == null) return;

    try {
      if (!await tempDir.exists()) return;
      await for (final entity in tempDir.list(followLinks: false)) {
        if (entity is! File) continue;
        final name = entity.uri.pathSegments.isEmpty
            ? ''
            : entity.uri.pathSegments.last;
        final lower = name.toLowerCase();
        final isExportFile =
            name.startsWith('RUNCYRA_Data_Export_') ||
            (name.startsWith('runcyra_') && lower.endsWith('.json')) ||
            lower.endsWith('.gpx') ||
            lower.endsWith('.tcx') ||
            lower.endsWith('.fit');
        if (isExportFile) {
          try {
            await entity.delete();
          } catch (e, st) {
            await CrashReportingService.instance.recordError(
              e,
              st,
              reason: 'aws_backup_wipe_temp_export_file',
            );
          }
        }
      }
    } catch (e, st) {
      await CrashReportingService.instance.recordError(
        e,
        st,
        reason: 'aws_backup_wipe_temp_export_dir',
      );
    }
  }

  void _clearAllInMemoryCaches() {
    // Clear all in-memory singleton/static caches to enforce strict account isolation on sign-out.
    _wipeEpoch++;
    _debounceTimer?.cancel();
    _retryTimer?.cancel();
    SecureStorageService.instance.bumpClearEpoch();
    ActivitySyncService.resetForSignOut();
    AthleteWealthService.instance.resetInMemoryState();
    MonetizationService.instance.resetInMemoryState();
    WidgetKitSyncService.instance.clearCache();
    OfflineMutationQueue.instance.resetInMemoryState();
    PrivacyGeofenceService.instance.resetInMemoryState();
    UserProfileService.clearCache();
    EquipmentIntelligenceService.clearCache();
    AthleteIdentityService.clearCache();
    MapService.clearCache();
    MeetCalendarService.clearCache();
    RouteFingerprintMatcher.clearCache();
    MapyRoutePlannerService.clearCache();
    PersonalHeatmapService.instance.clearCache();
    TerritoryCaptureService.instance.resetCache();
    WellnessService.instance.clearCache();
    HabitService.clearCache();
    HabitImpactService.instance.clearCache();
    CommandDeckService.clearCache();
    TrainingService.clearCache();
    TrainingPlanService.clearCache();
    AdaptivePlanCompanionService.instance.clearCache();
    HealthRecordsService.clearCache();
    AiChatService.clearCache();
    GarminRaceTimePredictorService.clearCache();
    NutritionService.clearCache();
    NutritionService.cancelPendingCoachRefresh();
    FoodApiService.clearCache();
    GymWorkoutService.instance.clearCache();
    SavedRoutesService.clearCache();
    FeedService.instance.clearCache();
    StreakService.clearCache();
    UnitPreferencesService.instance.clearCache();
    ShopPreferences.clearCache();
    UnitySyncQueueService.instance.clearCache();
    GameModeService.clearCache();
    StreakWagerService.instance.clearCache();
    WeeklyLeagueService.instance.clearCache();
    GameLeaderboardService.clearCache();
    NutritionCommandService.clearCache();
    SleepCommandService.clearCache();
    DeviceSignalCommandService.clearCache();
    PerformanceCenterService.clearCache();
    ChallengeHubService.clearCache();
    CommunityCommandService.clearCache();
    ReviewInboxService.clearCache();
    ResourceVaultService.clearCache();
    ForecastCommandService.clearCache();
    ProtocolCommandService.clearCache();
    ScenarioCommandService.clearCache();
    AdaptiveSetupService.clearCache();
    DayPlannerCommandService.clearCache();
    WeeklyOsService.clearCache();
    InterventionImpactService.clearCache();
    ExperimentSprintService.clearCache();
    OutcomeTimelineService.clearCache();
    DecisionReplayService.clearCache();
    CoachOpsService.clearCache();
    GlucoseCommandService.clearCache();
    CycleCommandService.clearCache();
    CoachWeeklyOrchestrationService.clearCache();
    DataTruthService.clearCache();
    RuleEngineService.clearCache();
    AutopilotDayService.clearCache();
    WeeklyAutopilotService.clearCache();
    AdaptiveAlertService.clearCache();
    AdaptiveAlertRoutingService.clearCache();
    NotificationPreferencesService.instance.clearCache();
    PushNotificationHandler.instance.clearCache();
    ActivityRecordingService.shared.clearCache();
    LiveBeaconService.instance.clearCache();
    LiveBroadcastService.instance.clearCache();
    LiveActivityService.instance.clearCache();
    AthleteConnectionService.instance.clearCache();
    AthleteTrophyCaseService.instance.clearCache();
    LiveSegmentService.instance.clearCache();
    AthleteAcademyService.clearCache();
    TeamChallengeService.instance.clearCache();
    BestEffortsCalculator.clearCache();
    BleHeartRateService.instance.clearCache();
    MetabolicRampTestService.instance.resetForSignOut();
    CrashReportingService.instance.clearInMemoryReports();
  }

  Future<void> clearLocalData() async {
    // Invalidate all in-memory caches and reset monetization/wealth entitlements
    // synchronously BEFORE the first await so in-flight loads cannot repopulate
    // stale state and subsequent accounts never inherit the signed-out user's data.
    _clearAllInMemoryCaches();
    AppRefreshService.instance.resetAccountSession();
    // Reset active recording BEFORE sending Watch sign-out reset so
    // clearLiveWorkoutTelemetry() cannot overwrite the signedOut context.
    await ActivityRecordingService.shared.resetForSignOut();

    final prefs = await _getMigratedPrefs();
    await prefs.clear();
    await _removeStoredAccountSnapshot();

    // Clear secure encrypted Hive storage
    await SecureStorageService.instance.init();
    await SecureStorageService.instance.clear();

    // Clear clinical health vault, third-party OAuth vaults, widget stores, Unity saves, and temp exports concurrently
    final failedAuthWipes = <String>[];
    await Future.wait([
      HealthRecordsService.clearAll(),
      () async {
        try {
          await GarminAuthService.instance.clearAll();
        } catch (e, st) {
          failedAuthWipes.add('garmin');
          await CrashReportingService.instance.recordError(
            e,
            st,
            reason: 'aws_backup_clear_garmin_auth',
          );
        }
      }(),
      () async {
        try {
          await StravaAuthService.instance.clearAll();
        } catch (e, st) {
          failedAuthWipes.add('strava');
          await CrashReportingService.instance.recordError(
            e,
            st,
            reason: 'aws_backup_clear_strava_auth',
          );
        }
      }(),
      NativeSurfaceExportService().clearAll(),
      PrivacyConsentService.instance.clearConsents(),
      AppSecurityService.instance.clearSession(),
      PushNotificationHandler.instance.cancelAll(),
      HealthSyncWorker.instance.cancelPeriodicSync(),
      const RecordingCheckpointStore().clear(),
      LiveBeaconService.instance.resetForSignOut(),
      LiveBroadcastService.instance.resetForSignOut(),
      LiveActivityService.instance.resetForSignOut(),
      BleHeartRateService.instance.resetForSignOut(),
      MetricKitTelemetryService.instance.clearOutbox(),
      WatchConnectivityService.instance.clearUserContextOnSignOut(),
      WatchExportBridge.clearExportedFiles(),
      clearUnityLocalSaves(),
      clearTemporaryExportFiles(),
    ]);
    if (failedAuthWipes.isNotEmpty) {
      await CrashReportingService.instance.recordError(
        StateError(
          'AwsBackupService.clearLocalData failed auth wipes: ${failedAuthWipes.join(", ")}',
        ),
        StackTrace.current,
        reason: 'aws_backup_clear_auth_partial_failure',
      );
    }

    _clearAllInMemoryCaches();
    await prefs.remove(CrashReportingService.kStorageKey);
    AppRefreshService.instance.bump();
  }

  Map<String, dynamic>? _buildCurrentAccountSnapshot() {
    final user = AwsAuthService.instance.currentUser;
    if (user == null) return null;

    final metadata = user.userMetadata;
    final displayName = pickStringFromMetadata(metadata, const [
      'full_name',
      'name',
    ]);
    final avatarUrl = pickStringFromMetadata(metadata, const [
      'avatar_url',
      'picture',
    ]);

    final snapshot = <String, dynamic>{
      'awsUserId': user.id,
      if ((user.email ?? '').trim().isNotEmpty) 'email': user.email!.trim(),
      'lastSeenAt': DateTime.now().toUtc().toIso8601String(),
    };

    if (displayName != null) {
      snapshot['displayName'] = displayName;
    }
    if (avatarUrl != null) {
      snapshot['avatarUrl'] = avatarUrl;
    }

    return snapshot;
  }

  String? pickStringFromMetadata(
    Map<String, dynamic> metadata,
    List<String> candidates,
  ) {
    for (final key in candidates) {
      final value = metadata[key]?.toString().trim();
      if (value != null && value.isNotEmpty) {
        return value;
      }
    }
    return null;
  }

  Future<void> _persistCurrentAccountSnapshot() async {
    final epoch = SecureStorageService.instance.clearEpoch;
    final snapshot = _buildCurrentAccountSnapshot();
    if (snapshot == null) {
      await SecureStorageService.instance.removeBoth(_authProfileKey);
      return;
    }

    final encoded = jsonEncode(snapshot);
    await SecureStorageService.instance.init();
    if (epoch != SecureStorageService.instance.clearEpoch) return;
    if (SecureStorageService.instance.getString(_authProfileKey) == encoded) {
      return;
    }

    await SecureStorageService.instance.putAndPurgeLegacy(
      _authProfileKey,
      encoded,
      expectedEpoch: epoch,
    );
  }

  Future<void> _removeStoredAccountSnapshot() async {
    await SecureStorageService.instance.removeBoth(_authProfileKey);
  }

  dynamic _readPreferenceValue(SharedPreferences prefs, String key) {
    if (!prefs.containsKey(key)) return null;

    final value = prefs.get(key);
    if (value is List) {
      return value.map((item) => item.toString()).toList(growable: false);
    }

    return value;
  }

  Future<Map<String, dynamic>?> _fetchBackupPayload() async {
    final record = await _fetchBackupRecord();
    return record.payload;
  }

  /// Reads the cloud record, distinguishing "no backup" from "could not read".
  ///
  /// The caller has to tell those apart: after a failed read it must not fall
  /// through to uploading local state, because the upload replaces the whole
  /// remote record rather than merging into it.
  Future<
    ({Map<String, dynamic>? payload, DateTime? updatedAt, bool fetchFailed})
  >
  _fetchBackupRecord() async {
    try {
      final result = await AwsSyncService.instance.restoreCloudDataDetailed();
      if (result.payload != null) {
        final rawUpdatedAt =
            result.payload!['updated_at'] ??
            result.payload!['updatedAt'] ??
            result.payload!['exported_at'];
        final parsedUpdatedAt =
            result.updatedAt ??
            (rawUpdatedAt is String ? DateTime.tryParse(rawUpdatedAt) : null);
        return (
          payload: result.payload,
          updatedAt: parsedUpdatedAt,
          fetchFailed: false,
        );
      }
      return (payload: null, updatedAt: null, fetchFailed: result.fetchFailed);
    } catch (e) {
      debugPrint("AWS Cloud Restore failed in backup service: $e");
      return (payload: null, updatedAt: null, fetchFailed: true);
    }
  }

  Future<({bool blindBootstrap, bool hashVerified})> _syncBackupItems({
    required String userId,
    required Map<String, dynamic> payload,
    required bool allowBlindBootstrap,
    String? payloadHash,
  }) async {
    final result = await AwsSyncService.instance
        .backupCloudDataWithConfirmation(payload, payloadHash: payloadHash);
    if (!result.success) {
      throw StateError("AWS cloud backup failed.");
    }
    return (blindBootstrap: false, hashVerified: result.hashVerified);
  }

  bool _isMeaningfulKey(String key) {
    return _meaningfulKeys.contains(key) ||
        _meaningfulKeyPrefixes.any((prefix) => key.startsWith(prefix));
  }

  bool _shouldExcludeKey(String key) {
    return _excludedKeys.contains(key) ||
        _excludedKeyPrefixes.any((prefix) => key.startsWith(prefix));
  }

  bool _isAllowedBackupKey(String key) {
    if (_shouldExcludeKey(key) ||
        SecureStorageService.instance.isDeviceOnlySecretKey(key)) {
      return false;
    }
    return _isAllowedRestoreKey(key) || _isMeaningfulKey(key);
  }

  bool _isAllowedRestoreKey(String key) {
    if (_shouldExcludeKey(key) ||
        SecureStorageService.instance.isDeviceOnlySecretKey(key)) {
      return false;
    }
    return _stringListKeys.contains(key) ||
        _jsonStringKeys.contains(key) ||
        SecureStorageService.instance.isSecureKey(key);
  }

  bool _isMeaningfulValue(Object? value) {
    if (!_shouldPersistValue(value)) return false;
    if (value is String) {
      final trimmed = value.trim();
      if (trimmed == '[]' || trimmed == '{}') return false;
    }
    if (value is List) return value.isNotEmpty;
    if (value is Map) return value.isNotEmpty;
    return true;
  }

  bool _shouldPersistValue(Object? value) {
    if (value == null) return false;
    if (value is String) return value.trim().isNotEmpty;
    if (value is List) return value.isNotEmpty;
    if (value is Map) return value.isNotEmpty;
    return true;
  }

  Object? _jsonSafeValue(Object? value) {
    if (value == null) return null;
    if (value is String || value is bool || value is int) return value;
    if (value is double) return value.isFinite ? value : null;
    if (value is num) return value.isFinite ? value : null;
    if (value is List) {
      final items = value
          .map(_jsonSafeValue)
          .where((item) => item != null)
          .toList(growable: false);
      return items;
    }
    if (value is Map) {
      final safe = <String, Object?>{};
      for (final entry in value.entries) {
        final safeValue = _jsonSafeValue(entry.value);
        if (safeValue != null) {
          safe[entry.key.toString()] = safeValue;
        }
      }
      return safe;
    }
    return value.toString();
  }

  Future<void> _restorePreferenceValue(
    SharedPreferences prefs,
    String key,
    Object? value,
  ) async {
    if (value == null) return;

    if (_stringListKeys.contains(key)) {
      final normalized = _normalizeStringListValue(value);
      if (normalized != null) {
        await prefs.setStringList(key, normalized);
      }
      return;
    }

    if (_jsonStringKeys.contains(key)) {
      final normalized = _normalizeJsonStringValue(value);
      if (normalized != null && normalized.trim().isNotEmpty) {
        await prefs.setString(key, normalized);
      }
      return;
    }

    if (value is String) {
      await prefs.setString(key, value);
      return;
    }

    if (value is bool) {
      await prefs.setBool(key, value);
      return;
    }

    if (value is int) {
      await prefs.setInt(key, value);
      return;
    }

    if (value is double) {
      if (value.isFinite && value == value.roundToDouble()) {
        await prefs.setInt(key, value.toInt());
      } else {
        await prefs.setDouble(key, value);
      }
      return;
    }

    if (value is num) {
      if (value.toDouble() == value.toDouble().roundToDouble()) {
        await prefs.setInt(key, value.toInt());
      } else {
        await prefs.setDouble(key, value.toDouble());
      }
      return;
    }

    if (value is List) {
      await prefs.setStringList(key, _encodeList(value));
      return;
    }

    if (value is Map) {
      await prefs.setString(key, jsonEncode(value));
      return;
    }

    await prefs.setString(key, value.toString());
  }

  List<String>? _normalizeStringListValue(Object? value) {
    if (value is List) {
      return _encodeList(value);
    }

    if (value is String) {
      final trimmed = value.trim();
      if (trimmed.isEmpty) return <String>[];

      try {
        final decoded = jsonDecode(trimmed);
        if (decoded is List) {
          return _encodeList(decoded);
        }
      } catch (_) {
        // Legacy payloads may store raw string entries instead of JSON arrays.
      }

      return <String>[value];
    }

    return null;
  }

  String? _normalizeJsonStringValue(Object? value) {
    if (value == null) return null;
    if (value is String) return value;
    if (value is Map || value is List) return jsonEncode(value);
    return value.toString();
  }

  Future<void> _markPendingSync({
    bool touchLocalChange = true,
    int? expectedWipeEpoch,
  }) async {
    if (expectedWipeEpoch != null && expectedWipeEpoch != _wipeEpoch) return;
    try {
      final prefs = await _getMigratedPrefs();
      if (expectedWipeEpoch != null && expectedWipeEpoch != _wipeEpoch) return;
      await prefs.setBool(_pendingSyncKey, true);
      if (touchLocalChange) {
        if (expectedWipeEpoch != null && expectedWipeEpoch != _wipeEpoch) {
          return;
        }
        await prefs.setString(
          _localChangedAtKey,
          DateTime.now().toIso8601String(),
        );
      }
    } catch (_) {
      // Ignore unavailable SharedPreferences channel in headless/teardown contexts.
    }
  }

  Future<void> _storeSyncError(String error) async {
    final prefs = await _getMigratedPrefs();
    await prefs.setString(_lastSyncErrorKey, error);
  }

  /// Backoff ceiling. Past this the periodic flush already retries at the same
  /// cadence, so a separate retry timer would just double the wake-ups.
  static const Duration _maxRetryDelay = Duration(seconds: 300);

  void _scheduleRetry([String? error]) {
    _retryTimer?.cancel();
    _retryTimer = null;
    if (disableSyncForTesting) return;

    final retryAfter = _parseRetryAfter(error);

    if (retryAfter == null && _nextRetryDelay >= _maxRetryDelay) {
      // Hand the job over to the 5-minute periodic flush instead of stacking
      // another timer on top of it.
      return;
    }

    final delay = retryAfter != null
        ? Duration(seconds: retryAfter)
        : _nextRetryDelay;
    _retryTimer = Timer(delay, () {
      _retryTimer = null;
      unawaited(flushPendingSync(reason: 'retry_timer'));
    });

    if (retryAfter == null) {
      final nextSeconds = (_nextRetryDelay.inSeconds * 2).clamp(
        5,
        _maxRetryDelay.inSeconds,
      );
      _nextRetryDelay = Duration(seconds: nextSeconds);
    } else {
      _nextRetryDelay = const Duration(seconds: 5);
    }
  }

  int? _parseRetryAfter(String? error) {
    if (error == null || error.isEmpty) return null;
    final match = RegExp(r'"retry_after"\s*:\s*(\d+)').firstMatch(error);
    return match == null ? null : int.tryParse(match.group(1)!);
  }

  Future<String> _payloadHash(Map<String, dynamic> payload) {
    return compute(_computeCanonicalPayloadHash, payload);
  }

  DateTime? _parseStoredDate(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    return DateTime.tryParse(raw);
  }

  List<String> _encodeList(List<dynamic> value) {
    return value
        .map((item) {
          if (item is String) return item;
          if (item is num || item is bool) return item.toString();
          if (item is Map || item is List) return jsonEncode(item);
          return item.toString();
        })
        .toList(growable: false);
  }
}

String _computeCanonicalPayloadHash(Map<String, dynamic> payload) {
  final canonical = _canonicalizeValue(payload);
  final encoded = utf8.encode(jsonEncode(canonical));
  return sha256.convert(encoded).toString();
}

Object? _canonicalizeValue(Object? value) {
  if (value is Map) {
    final sorted = SplayTreeMap<String, Object?>();
    for (final entry in value.entries) {
      sorted[entry.key.toString()] = _canonicalizeValue(entry.value);
    }
    return sorted;
  }

  if (value is List) {
    return value.map(_canonicalizeValue).toList(growable: false);
  }

  return value;
}
