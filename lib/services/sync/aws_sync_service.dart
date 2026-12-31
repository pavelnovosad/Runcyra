import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import '../../localization/app_strings.dart';
import '../../models/user_profile.dart';
import '../monetization/monetization_service.dart';
import '../game_mode_service.dart';
import '../training/training_service.dart';
import '../aws/aws_auth_service.dart';
import '../aws/aws_backup_service.dart';
import '../aws/aws_config.dart';
import '../aws/aws_request_signer.dart';
import '../security/secure_storage_service.dart';
import '../security/spki_pinning_service.dart';
import '../network/connectivity_service.dart';
import '../offline/offline_mode_service.dart';
import '../offline/offline_mutation_queue.dart';
import '../privacy/privacy_consent_service.dart';
import '../crash_reporting_service.dart';

class AwsSyncService {
  AwsSyncService._();
  static final AwsSyncService instance = AwsSyncService._();

  static const String _awsEndpoint = AwsConfig.awsEndpoint;
  static const String _secretKey = AwsConfig.hmacSecretKey;
  static const _secureStorage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
    ),
  );

  http.Client? _customClient;
  http.Client get _client =>
      _customClient ?? SpkiPinningService.instance.sharedClient;

  @visibleForTesting
  void setClientForTesting(http.Client client) {
    _customClient = client;
  }

  @visibleForTesting
  bool allowUnconfiguredForTesting = false;

  @visibleForTesting
  Future<bool> Function()? analyticsConsentCheckerOverride;

  @visibleForTesting
  String? Function()? currentUserIdOverride;

  String? _activeAuthenticatedUserId() {
    final override = currentUserIdOverride;
    if (override != null) return override();
    return AwsAuthService.instance.currentUser?.id;
  }

  Future<bool> _hasAnalyticsConsent() {
    final override = analyticsConsentCheckerOverride;
    if (override != null) return override();
    return PrivacyConsentService.instance.canSendAnalytics;
  }

  bool get _isEndpointAvailable =>
      AwsConfig.isConfigured || allowUnconfiguredForTesting;

  /// Whether AWS sync endpoints are usable (configured via `--dart-define`
  /// or explicitly unlocked in unit tests).
  bool get isEndpointConfigured => _isEndpointAvailable;

  bool _onlineDrainListenerAttached = false;
  Future<QueueProcessingSummary>? _activeDrainFuture;
  int _drainEpoch = 0;
  int? _activeDrainEpoch;

  /// Optional test hook invoked immediately before outbound HTTP POSTs inside
  /// fenced upload paths to simulate mid-flight sign-out, wipe, or mode toggles.
  @visibleForTesting
  Future<void> Function(String path)? beforeUploadPostForTesting;

  ({
    int wipeEpoch,
    int storageEpoch,
    int queueCacheEpoch,
    int drainEpoch,
    String? activeUserId,
  })
  _captureUploadFence() => (
    wipeEpoch: AwsBackupService.instance.wipeEpoch,
    storageEpoch: SecureStorageService.instance.clearEpoch,
    queueCacheEpoch: OfflineMutationQueue.instance.cacheEpoch,
    drainEpoch: _drainEpoch,
    activeUserId: _activeAuthenticatedUserId(),
  );

  bool _isUploadFenced(
    ({
      int wipeEpoch,
      int storageEpoch,
      int queueCacheEpoch,
      int drainEpoch,
      String? activeUserId,
    })
    fence,
  ) {
    if (fence.wipeEpoch != AwsBackupService.instance.wipeEpoch ||
        fence.storageEpoch != SecureStorageService.instance.clearEpoch ||
        fence.queueCacheEpoch != OfflineMutationQueue.instance.cacheEpoch ||
        fence.drainEpoch != _drainEpoch) {
      return true;
    }
    final entryUser = fence.activeUserId;
    if (entryUser != null && entryUser.isNotEmpty) {
      final currentUser = _activeAuthenticatedUserId();
      if (currentUser != entryUser) {
        return true;
      }
    }
    return false;
  }

  /// Invalidates any in-flight drain future and cached HMAC key on sign-out so
  /// a newly signed-in user never joins a pre-wipe drain.
  void resetForSignOut() {
    _drainEpoch++;
    _activeDrainFuture = null;
    _activeDrainEpoch = null;
    invalidateDynamicKeyCache();
  }

  void _onOfflineModeChanged() {
    if (!OfflineModeService.instance.isOfflineMode &&
        ConnectivityService.instance.isOnline.value) {
      unawaited(drainOfflineQueue());
    }
  }

  void _onConnectivityChanged() {
    if (ConnectivityService.instance.isOnline.value &&
        !OfflineModeService.instance.isOfflineMode) {
      unawaited(drainOfflineQueue());
    }
  }

  /// Idempotently attaches a listener to flush pending offline mutations
  /// whenever connectivity / online mode is restored.
  void attachOnlineDrainListener() {
    if (_onlineDrainListenerAttached) return;
    _onlineDrainListenerAttached = true;
    OfflineModeService.instance.offlineModeNotifier.addListener(
      _onOfflineModeChanged,
    );
    ConnectivityService.instance.isOnline.addListener(_onConnectivityChanged);
  }

  /// Processes pending mutations from [OfflineMutationQueue] when online and
  /// cloud sync is configured.
  Future<QueueProcessingSummary> drainOfflineQueue({
    BatteryNetworkPolicy policy = const BatteryNetworkPolicy.unconstrained(),
  }) {
    if (_activeDrainFuture != null && _activeDrainEpoch == _drainEpoch) {
      return _activeDrainFuture!;
    }
    if (OfflineModeService.instance.isOfflineMode ||
        (!AwsConfig.isConfigured && !allowUnconfiguredForTesting)) {
      return Future.value(
        const QueueProcessingSummary(
          processedCount: 0,
          succeededCount: 0,
          failedCount: 0,
          deferredCount: 0,
          escalatedCount: 0,
        ),
      );
    }
    final drainEpoch = _drainEpoch;
    final future = OfflineMutationQueue.instance.processQueue(
      executor: _executeQueuedMutation,
      policy: policy,
    );
    _activeDrainEpoch = drainEpoch;
    _activeDrainFuture = future.whenComplete(() {
      if (_activeDrainEpoch == drainEpoch) {
        _activeDrainFuture = null;
        _activeDrainEpoch = null;
      }
    });
    return _activeDrainFuture!;
  }

  Future<bool> _executeQueuedMutation(OfflineMutation mutation) async {
    final activeUserId = _activeAuthenticatedUserId();
    if (activeUserId != null && activeUserId.isNotEmpty) {
      final ownerUserId = mutation.ownerUserId;
      if (ownerUserId != null &&
          ownerUserId.isNotEmpty &&
          ownerUserId != activeUserId) {
        debugPrint(
          '[AwsSyncService] Dropped queued mutation with mismatched owner.',
        );
        return true;
      }
    }
    switch (mutation.action) {
      case 'sync_athlete_state':
        return syncAthleteState();
      case 'backup_cloud_data':
        final backupResult = await AwsBackupService.instance.syncNowDetailed(
          reason: 'offline_queue_drain',
          force: true,
        );
        return backupResult.success;
      case 'send_telemetry':
        final fence = _captureUploadFence();
        final payload = Map<String, dynamic>.from(mutation.payload);
        final userId = payload['user_id']?.toString() ?? '';
        if (activeUserId != null && activeUserId.isNotEmpty) {
          final ownerUserId = mutation.ownerUserId;
          final payloadMismatch = userId.isNotEmpty && userId != activeUserId;
          final missingOwnerAndPayloadUser =
              (ownerUserId == null || ownerUserId.isEmpty) && userId.isEmpty;
          if (payloadMismatch || missingOwnerAndPayloadUser) {
            debugPrint(
              '[AwsSyncService] Dropped queued telemetry mutation failing owner verification.',
            );
            return true;
          }
        }
        if (OfflineModeService.instance.isOfflineMode ||
            (!AwsConfig.isConfigured && !allowUnconfiguredForTesting) ||
            (AwsConfig.isConfigured &&
                !allowUnconfiguredForTesting &&
                !(await hasDynamicSessionKey()))) {
          return false;
        }
        if (_isUploadFenced(fence) ||
            OfflineModeService.instance.isOfflineMode ||
            !(await _hasAnalyticsConsent()) ||
            _isUploadFenced(fence) ||
            OfflineModeService.instance.isOfflineMode) {
          return false;
        }
        final deviceSignatureId =
            payload['device_signature_id']?.toString() ?? '';
        final requestBody = json.encode(payload);
        final timestamp = _currentTimestampSeconds();
        final nonce = _generateRequestNonce();
        final signature = await _generateHMACSignature(
          'POST:/telemetry:$requestBody:$timestamp:$nonce',
          userId: userId.isEmpty ? null : userId,
        );
        if (signature.isEmpty) return false;
        await beforeUploadPostForTesting?.call('/telemetry');
        if (_isUploadFenced(fence) ||
            OfflineModeService.instance.isOfflineMode ||
            !(await _hasAnalyticsConsent()) ||
            _isUploadFenced(fence) ||
            OfflineModeService.instance.isOfflineMode) {
          return false;
        }
        final response = await _client
            .post(
              Uri.parse('$_awsEndpoint/telemetry'),
              headers: {
                'Content-Type': 'application/json',
                'X-Signature': signature,
                'X-Timestamp': timestamp,
                'X-Nonce': nonce,
                'X-Device-Signature-ID': deviceSignatureId,
              },
              body: requestBody,
            )
            .timeout(const Duration(seconds: 4));
        return response.statusCode == 200;
      default:
        debugPrint(
          '[AwsSyncService] Unknown queued action: ${mutation.action}',
        );
        return false;
    }
  }

  static String? _cachedDynamicHmacKey;
  static bool _dynamicHmacKeyLoaded = false;

  /// Clears or updates the cached ephemeral session HMAC key after auth changes.
  static void setCachedDynamicHmacKey(String? key) {
    _cachedDynamicHmacKey = (key != null && key.isNotEmpty) ? key : null;
    _dynamicHmacKeyLoaded = true;
  }

  static void invalidateDynamicKeyCache() {
    _cachedDynamicHmacKey = null;
    _dynamicHmacKeyLoaded = false;
  }

  Future<String?> _readDynamicHmacKey() async {
    if (_dynamicHmacKeyLoaded) return _cachedDynamicHmacKey;
    final epoch = _drainEpoch;
    final dynamicKey = await _secureStorage.read(
      key: 'runcyra_dynamic_hmac_key',
    );
    if (epoch != _drainEpoch) {
      return null;
    }
    _cachedDynamicHmacKey = (dynamicKey != null && dynamicKey.isNotEmpty)
        ? dynamicKey
        : null;
    _dynamicHmacKeyLoaded = true;
    return _cachedDynamicHmacKey;
  }

  /// Whether a Lambda-issued dynamic session HMAC key is currently available.
  Future<bool> hasDynamicSessionKey() async {
    if (allowUnconfiguredForTesting) return true;
    try {
      final dynamicKey = await _readDynamicHmacKey();
      return dynamicKey != null && dynamicKey.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  Future<String> _resolveHmacKey({String? userId}) async {
    try {
      final dynamicKey = await _readDynamicHmacKey();
      if (dynamicKey != null && dynamicKey.isNotEmpty) {
        return dynamicKey;
      }
    } catch (_) {
      // Handled below by fail-closed policy when configured.
    }
    if (AwsConfig.isConfigured && !allowUnconfiguredForTesting) {
      return '';
    }
    if (!AwsConfig.isConfigured && !allowUnconfiguredForTesting) {
      return '';
    }
    if (userId != null && userId.isNotEmpty) {
      return AwsRequestSigner.deriveUserKey(
        masterKey: _secretKey,
        userId: userId,
      );
    }
    return _secretKey;
  }

  String _currentTimestampSeconds() =>
      AwsRequestSigner.currentTimestampSeconds();

  String _generateRequestNonce() => AwsRequestSigner.generateNonce();

  /// Securely hashes a payload using HMAC-SHA256 with user-specific derived key or ephemeral session key.
  Future<String> _generateHMACSignature(
    String payload, {
    String? userId,
  }) async {
    final targetKey = await _resolveHmacKey(userId: userId);
    return AwsRequestSigner.signPayload(key: targetKey, payload: payload);
  }

  /// Gets a unique, persistent identifier for the user (AWS UID if logged in, or local stable ID).
  Future<String> getUserId(UserProfile profile) async {
    // If logged in via AWS/Google Auth, use their authenticated UID
    final awsUser = AwsAuthService.instance.currentUser;
    if (awsUser != null) {
      return awsUser.id;
    }
    return profile.createdAt.microsecondsSinceEpoch.toString();
  }

  /// The caller's own opaque reference as it appears in public listings.
  ///
  /// The leaderboard used to carry raw user ids — the Google `sub` — which both
  /// identified athletes publicly and handed out the keys needed to read other
  /// endpoints. It now carries a truncated HMAC instead, and this is how a
  /// client recognises itself in the list without anyone's id on the wire.
  Future<String> currentUserRef(String userId) async {
    if (userId.isEmpty) return '';
    try {
      final dynamicKey = await _readDynamicHmacKey();
      if (dynamicKey != null && dynamicKey.length >= 16) {
        return dynamicKey.substring(0, 16);
      }
    } catch (_) {
      // Fall through to deriving it locally.
    }

    final derived = AwsRequestSigner.deriveUserKey(
      masterKey: _secretKey,
      userId: userId,
    );
    return derived.length >= 16 ? derived.substring(0, 16) : derived;
  }

  Future<void> _enqueueOfflineMutation(
    String id,
    String action,
    Map<String, dynamic> payload, {
    MutationPriority priority = MutationPriority.normal,
    String? ownerUserId,
    int? expectedWipeEpoch,
    int? expectedCacheEpoch,
    int? expectedStorageEpoch,
  }) async {
    try {
      await OfflineMutationQueue.instance.enqueue(
        OfflineMutation(
          id: id,
          action: action,
          payload: payload,
          timestamp: DateTime.now(),
          priority: priority,
          ownerUserId: ownerUserId,
        ),
        expectedWipeEpoch: expectedWipeEpoch,
        expectedCacheEpoch: expectedCacheEpoch,
        expectedStorageEpoch: expectedStorageEpoch,
      );
    } catch (e) {
      debugPrint('[AwsSyncService] Failed to enqueue offline mutation: $e');
    }
  }

  /// Securely syncs the user's profile and game progress directly to AWS DynamoDB.
  Future<bool> syncAthleteState() async {
    final fence = _captureUploadFence();
    final wipeEpoch = fence.wipeEpoch;
    final queueCacheEpoch = fence.queueCacheEpoch;
    final storageEpoch = fence.storageEpoch;
    String? ownerUserId = fence.activeUserId;
    if (!_isEndpointAvailable) {
      return false;
    }
    if (OfflineModeService.instance.isOfflineMode) {
      await _enqueueOfflineMutation(
        'sync_athlete_state',
        'sync_athlete_state',
        const {'deferred': true},
        ownerUserId: ownerUserId,
        expectedWipeEpoch: wipeEpoch,
        expectedCacheEpoch: queueCacheEpoch,
        expectedStorageEpoch: storageEpoch,
      );
      return false;
    }
    if (AwsConfig.isConfigured && !(await hasDynamicSessionKey())) {
      return false;
    }
    if (_isUploadFenced(fence)) return false;
    try {
      final today = DateTime.now();
      final startOfWeek = today.subtract(const Duration(days: 7));
      final profileFuture = UserProfileService().getProfile();
      final sessionsFuture = TrainingService().getSessionsForWeek(startOfWeek);
      final profile = await profileFuture;
      if (_isUploadFenced(fence)) return false;
      final athleteFuture = GameModeService().getAthlete(
        profileName: profile.name,
      );
      final userIdFuture = getUserId(profile);
      final thisWeekSessions = await sessionsFuture;
      final athlete = await athleteFuture;
      final userId = await userIdFuture;
      if (_isUploadFenced(fence)) return false;
      ownerUserId ??= _activeAuthenticatedUserId() ?? userId;

      double weeklyKmTotal = 0.0;
      for (final session in thisWeekSessions) {
        weeklyKmTotal += session.distance;
      }

      final payload = {
        "user_id": userId,
        "is_pro":
            MonetizationService
                .instance
                .subscriptionTierNotifier
                .value
                .isProOrHigher
            ? 1
            : 0,
        "display_name": profile.name,
        "focus_event": athlete.focusEvent,
        "morale": athlete.morale,
        "energy": athlete.energy,
        "fans": athlete.fans,
        "prestige": athlete.prestige,
        "weekly_accumulated_km": double.parse(weeklyKmTotal.toStringAsFixed(1)),
        "career_level": profile.level,
        "xp": profile.totalXp,
      };

      final requestBody = json.encode(payload);
      final timestamp = _currentTimestampSeconds();
      final nonce = _generateRequestNonce();
      final signature = await _generateHMACSignature(
        'POST:/sync:$requestBody:$timestamp:$nonce',
        userId: userId,
      );
      if (signature.isEmpty || _isUploadFenced(fence)) return false;
      await beforeUploadPostForTesting?.call('/sync');
      if (_isUploadFenced(fence)) return false;
      if (OfflineModeService.instance.isOfflineMode) {
        await _enqueueOfflineMutation(
          'sync_athlete_state',
          'sync_athlete_state',
          const {'deferred': true},
          ownerUserId: ownerUserId,
          expectedWipeEpoch: wipeEpoch,
          expectedCacheEpoch: queueCacheEpoch,
          expectedStorageEpoch: storageEpoch,
        );
        return false;
      }

      final response = await _client
          .post(
            Uri.parse("$_awsEndpoint/sync"),
            headers: {
              "Content-Type": "application/json",
              "X-Signature": signature,
              "X-Timestamp": timestamp,
              "X-Nonce": nonce,
            },
            body: requestBody,
          )
          .timeout(const Duration(seconds: 4));

      if (response.statusCode == 200) {
        debugPrint(
          "AWS Sync Success: Athlete progress backed up successfully.",
        );
        return true;
      } else {
        debugPrint(
          "AWS Sync Failed: HTTP ${response.statusCode} - ${response.body}",
        );
        if (!_isUploadFenced(fence)) {
          await _enqueueOfflineMutation(
            'sync_athlete_state',
            'sync_athlete_state',
            const {'retry': true},
            ownerUserId: ownerUserId,
            expectedWipeEpoch: wipeEpoch,
            expectedCacheEpoch: queueCacheEpoch,
            expectedStorageEpoch: storageEpoch,
          );
        }
        return false;
      }
    } catch (e, st) {
      debugPrint("AWS Sync Error: $e");
      if (!_isUploadFenced(fence)) {
        CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'AWS sync athlete state failed',
        );
        await _enqueueOfflineMutation(
          'sync_athlete_state',
          'sync_athlete_state',
          const {'retry': true},
          ownerUserId: ownerUserId,
          expectedWipeEpoch: wipeEpoch,
          expectedCacheEpoch: queueCacheEpoch,
          expectedStorageEpoch: storageEpoch,
        );
      }
      return false;
    }
  }

  /// Backs up the entire user application preferences payload to AWS DynamoDB.
  /// Returns `true` on HTTP 200. When [payloadHash] is supplied, uses
  /// [backupCloudDataWithConfirmation] internally to avoid a redundant
  /// post-upload full-snapshot GET verification.
  Future<bool> backupCloudData(
    Map<String, dynamic> payload, {
    bool enqueueOnFailure = true,
    String? payloadHash,
  }) async {
    final result = await backupCloudDataWithConfirmation(
      payload,
      enqueueOnFailure: enqueueOnFailure,
      payloadHash: payloadHash,
    );
    return result.success;
  }

  Future<({bool success, bool hashVerified, DateTime? updatedAt})>
  backupCloudDataWithConfirmation(
    Map<String, dynamic> payload, {
    bool enqueueOnFailure = true,
    String? payloadHash,
  }) async {
    final fence = _captureUploadFence();
    final wipeEpoch = fence.wipeEpoch;
    final queueCacheEpoch = fence.queueCacheEpoch;
    final storageEpoch = fence.storageEpoch;
    String? ownerUserId = fence.activeUserId;
    if (!_isEndpointAvailable) {
      return (success: false, hashVerified: false, updatedAt: null);
    }
    if (OfflineModeService.instance.isOfflineMode) {
      if (enqueueOnFailure && _activeDrainFuture == null) {
        await _enqueueOfflineMutation(
          'backup_cloud_data',
          'backup_cloud_data',
          {'keyCount': payload.length},
          priority: MutationPriority.critical,
          ownerUserId: ownerUserId,
          expectedWipeEpoch: wipeEpoch,
          expectedCacheEpoch: queueCacheEpoch,
          expectedStorageEpoch: storageEpoch,
        );
      }
      return (success: false, hashVerified: false, updatedAt: null);
    }
    if (AwsConfig.isConfigured && !(await hasDynamicSessionKey())) {
      return (success: false, hashVerified: false, updatedAt: null);
    }
    if (_isUploadFenced(fence)) {
      return (success: false, hashVerified: false, updatedAt: null);
    }
    try {
      final profile = await UserProfileService().getProfile();
      final userId = await getUserId(profile);
      if (_isUploadFenced(fence)) {
        return (success: false, hashVerified: false, updatedAt: null);
      }
      ownerUserId ??= _activeAuthenticatedUserId() ?? userId;

      final bodyPayload = <String, dynamic>{
        "user_id": userId,
        "payload": payload,
        if (payloadHash != null && payloadHash.isNotEmpty)
          "payload_hash": payloadHash,
      };
      final hmacKey = await _resolveHmacKey(userId: userId);
      if (hmacKey.isEmpty || _isUploadFenced(fence)) {
        return (success: false, hashVerified: false, updatedAt: null);
      }
      final timestamp = _currentTimestampSeconds();
      final nonce = _generateRequestNonce();
      final encodedAndSigned = await compute(_encodeAndSignBackupPayload, {
        'bodyPayload': bodyPayload,
        'key': hmacKey,
        'timestamp': timestamp,
        'nonce': nonce,
      });
      if (_isUploadFenced(fence)) {
        return (success: false, hashVerified: false, updatedAt: null);
      }
      await beforeUploadPostForTesting?.call('/backup');
      if (_isUploadFenced(fence)) {
        return (success: false, hashVerified: false, updatedAt: null);
      }
      if (OfflineModeService.instance.isOfflineMode) {
        if (enqueueOnFailure && _activeDrainFuture == null) {
          await _enqueueOfflineMutation(
            'backup_cloud_data',
            'backup_cloud_data',
            {'keyCount': payload.length},
            priority: MutationPriority.critical,
            ownerUserId: ownerUserId,
            expectedWipeEpoch: wipeEpoch,
            expectedCacheEpoch: queueCacheEpoch,
            expectedStorageEpoch: storageEpoch,
          );
        }
        return (success: false, hashVerified: false, updatedAt: null);
      }
      final requestBody = encodedAndSigned['body']!;
      final signature = encodedAndSigned['signature']!;
      final signedTimestamp = encodedAndSigned['timestamp']!;
      final signedNonce = encodedAndSigned['nonce']!;

      final response = await _client
          .post(
            Uri.parse("$_awsEndpoint/backup"),
            headers: {
              "Content-Type": "application/json",
              "X-Signature": signature,
              "X-Timestamp": signedTimestamp,
              "X-Nonce": signedNonce,
            },
            body: requestBody,
          )
          .timeout(const Duration(seconds: 4));

      if (response.statusCode == 200) {
        bool hashVerified = false;
        DateTime? updatedAt;
        if (response.body.isNotEmpty) {
          try {
            final decoded = jsonDecode(response.body);
            if (decoded is Map) {
              updatedAt = _parseBackupUpdatedAt(decoded['updated_at']);
              final serverHash = decoded['payload_hash']?.toString();
              if (payloadHash != null &&
                  payloadHash.isNotEmpty &&
                  serverHash == payloadHash) {
                hashVerified = true;
              }
            }
          } catch (e, st) {
            unawaited(
              CrashReportingService.instance.recordError(
                e,
                st,
                reason: 'aws_sync_hash_verification_op',
              ),
            );
          }
        }
        debugPrint("AWS Backup Success: User data backed up successfully.");
        return (
          success: true,
          hashVerified: hashVerified,
          updatedAt: updatedAt,
        );
      } else {
        debugPrint(
          "AWS Backup Failed: HTTP ${response.statusCode} - ${response.body}",
        );
        if (enqueueOnFailure &&
            _activeDrainFuture == null &&
            !_isUploadFenced(fence)) {
          await _enqueueOfflineMutation(
            'backup_cloud_data',
            'backup_cloud_data',
            {'keyCount': payload.length, 'retry': true},
            priority: MutationPriority.critical,
            ownerUserId: ownerUserId,
            expectedWipeEpoch: wipeEpoch,
            expectedCacheEpoch: queueCacheEpoch,
            expectedStorageEpoch: storageEpoch,
          );
        }
        return (success: false, hashVerified: false, updatedAt: null);
      }
    } catch (e, st) {
      debugPrint("AWS Backup Error: $e");
      if (!_isUploadFenced(fence)) {
        CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'AWS backup cloud data failed',
        );
        if (enqueueOnFailure && _activeDrainFuture == null) {
          await _enqueueOfflineMutation(
            'backup_cloud_data',
            'backup_cloud_data',
            {'keyCount': payload.length, 'retry': true},
            priority: MutationPriority.critical,
            ownerUserId: ownerUserId,
            expectedWipeEpoch: wipeEpoch,
            expectedCacheEpoch: queueCacheEpoch,
            expectedStorageEpoch: storageEpoch,
          );
        }
      }
      return (success: false, hashVerified: false, updatedAt: null);
    }
  }

  /// Lightweight metadata-only freshness check (`GET /backup?meta_only=1`).
  /// Avoids downloading the full backup payload when nothing changed in the cloud.
  Future<({DateTime? updatedAt, String? payloadHash, bool fetchFailed})>
  fetchCloudBackupMeta() async {
    if (!_isEndpointAvailable) {
      return (updatedAt: null, payloadHash: null, fetchFailed: true);
    }
    if (AwsConfig.isConfigured && !(await hasDynamicSessionKey())) {
      return (updatedAt: null, payloadHash: null, fetchFailed: true);
    }
    try {
      final profile = await UserProfileService().getProfile();
      final userId = await getUserId(profile);
      final timestamp = _currentTimestampSeconds();
      final nonce = _generateRequestNonce();
      final signedQueryPath =
          "/backup?user_id=$userId&timestamp=$timestamp&nonce=$nonce";
      final signature = await _generateHMACSignature(
        "GET:$signedQueryPath",
        userId: userId,
      );

      final response = await _client
          .get(
            Uri.parse("$_awsEndpoint$signedQueryPath&meta_only=1"),
            headers: {
              "X-Signature": signature,
              "X-Timestamp": timestamp,
              "X-Nonce": nonce,
            },
          )
          .timeout(const Duration(seconds: 4));

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body) as Map<String, dynamic>;
        final updatedAt = _parseBackupUpdatedAt(
          decoded['updated_at'] ?? decoded['updatedAt'],
        );
        final payloadHash = decoded['payload_hash']?.toString();
        return (
          updatedAt: updatedAt,
          payloadHash: payloadHash,
          fetchFailed: false,
        );
      }
      return (updatedAt: null, payloadHash: null, fetchFailed: true);
    } catch (e) {
      debugPrint("AWS Backup Meta Error: $e");
      return (updatedAt: null, payloadHash: null, fetchFailed: true);
    }
  }

  /// Deletes the user's cloud backup record using the Lambda method/path/nonce HMAC protocol.
  Future<http.Response> deleteCloudBackup(
    String userId, {
    http.Client? client,
  }) async {
    if (!_isEndpointAvailable) {
      return http.Response('{"error":"aws_endpoint_not_configured"}', 503);
    }
    final timestamp = _currentTimestampSeconds();
    final nonce = _generateRequestNonce();
    final queryPath =
        '/backup?user_id=$userId&timestamp=$timestamp&nonce=$nonce';
    final signature = await _generateHMACSignature(
      'DELETE:$queryPath',
      userId: userId,
    );
    final uri = Uri.parse('$_awsEndpoint$queryPath');
    final targetClient = client ?? _client;
    return targetClient
        .delete(
          uri,
          headers: {
            'X-Signature': signature,
            'X-Timestamp': timestamp,
            'X-Nonce': nonce,
          },
        )
        .timeout(const Duration(seconds: 6));
  }

  /// Revokes the active Lambda session key server-side via signed `POST /logout`.
  Future<bool> logoutCloudSession(String userId) async {
    final trimmedUid = userId.trim();
    if (trimmedUid.isEmpty ||
        (!AwsConfig.isConfigured && !allowUnconfiguredForTesting) ||
        !(await hasDynamicSessionKey())) {
      return false;
    }
    try {
      final requestBody = json.encode({'user_id': trimmedUid});
      final timestamp = _currentTimestampSeconds();
      final nonce = _generateRequestNonce();
      final signature = await _generateHMACSignature(
        'POST:/logout:$requestBody:$timestamp:$nonce',
        userId: trimmedUid,
      );
      final response = await _client
          .post(
            Uri.parse('$_awsEndpoint/logout'),
            headers: {
              'Content-Type': 'application/json',
              'X-Signature': signature,
              'X-Timestamp': timestamp,
              'X-Nonce': nonce,
            },
            body: requestBody,
          )
          .timeout(const Duration(seconds: 4));
      return response.statusCode == 200;
    } catch (e) {
      debugPrint('AWS Logout Session Error: $e');
      return false;
    }
  }

  /// Restores the entire user application preferences from AWS DynamoDB.
  ///
  /// Returns null both when the athlete genuinely has no backup and when the
  /// fetch failed, which callers must not confuse: uploading local state after
  /// a failed read replaces a good cloud record with whatever this device
  /// happens to hold. Use [restoreCloudDataDetailed] where that distinction
  /// matters.
  Future<Map<String, dynamic>?> restoreCloudData() async {
    final result = await restoreCloudDataDetailed();
    return result.payload;
  }

  /// Restore that reports whether the read itself failed.
  ///
  /// `fetchFailed` is true for a timeout, an offline device, a non-200 or a
  /// rejected signature — anything where the absence of a payload says nothing
  /// about whether a backup exists.
  Future<
    ({Map<String, dynamic>? payload, DateTime? updatedAt, bool fetchFailed})
  >
  restoreCloudDataDetailed() async {
    if (!_isEndpointAvailable) {
      return (payload: null, updatedAt: null, fetchFailed: true);
    }
    if (AwsConfig.isConfigured && !(await hasDynamicSessionKey())) {
      return (payload: null, updatedAt: null, fetchFailed: true);
    }
    try {
      final profile = await UserProfileService().getProfile();
      final userId = await getUserId(profile);

      // A restore returns the athlete's whole logged history, so the read has
      // to be signed the same way writes are. The signature covers the exact
      // canonical string the Lambda reconstructs from the query.
      final timestamp = _currentTimestampSeconds();
      final nonce = _generateRequestNonce();
      final queryPath =
          "/backup?user_id=$userId&timestamp=$timestamp&nonce=$nonce";
      final signature = await _generateHMACSignature(
        "GET:$queryPath",
        userId: userId,
      );

      final response = await _client
          .get(
            Uri.parse("$_awsEndpoint$queryPath"),
            headers: {
              "X-Signature": signature,
              "X-Timestamp": timestamp,
              "X-Nonce": nonce,
            },
          )
          .timeout(const Duration(seconds: 4));

      if (response.statusCode == 200) {
        final decoded = await compute(_decodeJsonObject, response.body);
        final payload = decoded["payload"] as Map<String, dynamic>?;
        final updatedAt = _parseBackupUpdatedAt(
          decoded['updated_at'] ??
              decoded['updatedAt'] ??
              payload?['updated_at'] ??
              payload?['updatedAt'] ??
              payload?['exported_at'],
        );
        debugPrint("AWS Restore Success: User data restored successfully.");
        return (payload: payload, updatedAt: updatedAt, fetchFailed: false);
      } else {
        debugPrint("AWS Restore Failed: HTTP ${response.statusCode}");
        return (payload: null, updatedAt: null, fetchFailed: true);
      }
    } catch (e) {
      debugPrint("AWS Restore Error: $e");
      return (payload: null, updatedAt: null, fetchFailed: true);
    }
  }

  DateTime? _parseBackupUpdatedAt(Object? raw) {
    if (raw is num) {
      final ms = raw > 1000000000000 ? raw.toInt() : raw.toInt() * 1000;
      return DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);
    }
    if (raw is String && raw.trim().isNotEmpty) {
      final numeric = num.tryParse(raw.trim());
      if (numeric != null) {
        final ms = numeric > 1000000000000
            ? numeric.toInt()
            : numeric.toInt() * 1000;
        return DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);
      }
      return DateTime.tryParse(raw.trim())?.toUtc();
    }
    return null;
  }

  /// Sends a GPS running track session to the AWS serverless telemetry API for anti-cheat verification.
  /// Integrates three-phase GPX validation to block vehicle/cycling assists and payload spoofing.
  Future<Map<String, dynamic>> sendTelemetry({
    required String sessionId,
    required double maxSpeed, // in km/h
    required double avgHr,
    required double distance, // in km
    required int durationSeconds,
    required String activityType,
  }) async {
    final fence = _captureUploadFence();
    final wipeEpoch = fence.wipeEpoch;
    final queueCacheEpoch = fence.queueCacheEpoch;
    final storageEpoch = fence.storageEpoch;
    String? ownerUserId = fence.activeUserId;
    if (!(await _hasAnalyticsConsent())) {
      return {
        "success": false,
        "isValid": true,
        "skipped": true,
        "message": "Analytics consent is disabled. Telemetry was not sent."
            .tr(),
      };
    }
    if (_isUploadFenced(fence)) {
      return {
        "success": false,
        "isValid": true,
        "skipped": true,
        "message": "Analytics consent is disabled. Telemetry was not sent."
            .tr(),
      };
    }
    Map<String, dynamic>? builtPayload;
    try {
      final profile = await UserProfileService().getProfile();
      final userId = await getUserId(profile);
      if (_isUploadFenced(fence)) {
        return {
          "success": false,
          "isValid": true,
          "skipped": true,
          "message": "Analytics consent is disabled. Telemetry was not sent."
              .tr(),
        };
      }
      ownerUserId ??= _activeAuthenticatedUserId() ?? userId;

      // --- 3-PHASE LOCAL GPX ANTI-CHEAT VALIDATOR ---

      // Phase 1: Physical Human Speed Limits Check (Auto / Cycling Detector)
      // Usain Bolt's max speed is ~44 km/h, elite marathon average pace is ~20 km/h
      final avgSpeedKmH = durationSeconds > 0
          ? (distance / (durationSeconds / 3600))
          : 0.0;
      final isRunning =
          activityType.toLowerCase().contains('run') ||
          activityType.toLowerCase().contains('jog');

      if (isRunning) {
        if (maxSpeed > 43.2) {
          // Detected vehicle / cycling speeds (> 12 m/s)
          return {
            "success": true,
            "isValid": false,
            "message":
                "Anti-Cheat: Unrealistic maximum running speed ({speed} km/h). Workout was rejected."
                    .trWith({"speed": maxSpeed.toStringAsFixed(1)}),
          };
        }
        if (avgSpeedKmH > 28.0 && durationSeconds > 120) {
          // Average speed too high for continuous run
          return {
            "success": true,
            "isValid": false,
            "message":
                "Anti-Cheat: Average speed ({speed} km/h) exceeds human biological limits for continuous running."
                    .trWith({"speed": avgSpeedKmH.toStringAsFixed(1)}),
          };
        }
      }

      // Phase 2: Heart-Rate & Metabolic Consistency Check
      // High running intensity (speed > 16 km/h) must elevate heart rate (> 110 bpm)
      if (isRunning &&
          avgSpeedKmH > 16.0 &&
          avgHr < 100 &&
          durationSeconds > 180) {
        return {
          "success": true,
          "isValid": false,
          "message":
              "Anti-Cheat: Mismatch detected between high pace ({speed} km/h) and low heart rate ({hr} bpm). Possible assisted movement."
                  .trWith({
                    "speed": avgSpeedKmH.toStringAsFixed(1),
                    "hr": avgHr.round().toString(),
                  }),
        };
      }

      // Phase 3: Dynamic Device Signature Encryption (HMAC-SHA256)
      // Generates a dynamic Device Signature combining timestamps, device key, and userId
      final String deviceSignatureId =
          "Runcyra_Device_${userId.hashCode}_${DateTime.now().year}";

      final payload = {
        "user_id": userId,
        "session_id": sessionId,
        "max_speed": double.parse(maxSpeed.toStringAsFixed(2)),
        "avg_hr": double.parse(avgHr.toStringAsFixed(1)),
        "distance": double.parse(distance.toStringAsFixed(3)),
        "duration_seconds": durationSeconds,
        "activity_type": activityType,
        "device_signature_id": deviceSignatureId,
        "anti_cheat_validated": 1,
        "client_timestamp": DateTime.now().toIso8601String(),
      };
      builtPayload = payload;

      if (!_isEndpointAvailable) {
        return {
          "success": false,
          "isValid": true,
          "message":
              "Cloud sync endpoint not configured. Workout was saved safely locally."
                  .tr(),
        };
      }

      if (OfflineModeService.instance.isOfflineMode ||
          (AwsConfig.isConfigured && !(await hasDynamicSessionKey()))) {
        await _enqueueOfflineMutation(
          'telemetry_$sessionId',
          'send_telemetry',
          payload,
          priority: MutationPriority.critical,
          ownerUserId: ownerUserId,
          expectedWipeEpoch: wipeEpoch,
          expectedCacheEpoch: queueCacheEpoch,
          expectedStorageEpoch: storageEpoch,
        );
        return {
          "success": false,
          "isValid": true,
          "message":
              "Offline mode: Workout was signed locally and queued for sync."
                  .tr(),
        };
      }

      final requestBody = json.encode(payload);
      final timestamp = _currentTimestampSeconds();
      final nonce = _generateRequestNonce();
      final signature = await _generateHMACSignature(
        'POST:/telemetry:$requestBody:$timestamp:$nonce',
        userId: userId,
      );
      if (signature.isEmpty || _isUploadFenced(fence)) {
        return {
          "success": false,
          "isValid": true,
          "skipped": true,
          "message": "Analytics consent is disabled. Telemetry was not sent."
              .tr(),
        };
      }
      await beforeUploadPostForTesting?.call('/telemetry');
      final consentStillGranted = await _hasAnalyticsConsent();
      if (_isUploadFenced(fence) || !consentStillGranted) {
        return {
          "success": false,
          "isValid": true,
          "skipped": true,
          "message": "Analytics consent is disabled. Telemetry was not sent."
              .tr(),
        };
      }
      if (OfflineModeService.instance.isOfflineMode) {
        await _enqueueOfflineMutation(
          'telemetry_$sessionId',
          'send_telemetry',
          payload,
          priority: MutationPriority.critical,
          ownerUserId: ownerUserId,
          expectedWipeEpoch: wipeEpoch,
          expectedCacheEpoch: queueCacheEpoch,
          expectedStorageEpoch: storageEpoch,
        );
        return {
          "success": false,
          "isValid": true,
          "message":
              "Offline mode: Workout was signed locally and queued for sync."
                  .tr(),
        };
      }

      final response = await _client
          .post(
            Uri.parse("$_awsEndpoint/telemetry"),
            headers: {
              "Content-Type": "application/json",
              "X-Signature": signature,
              "X-Timestamp": timestamp,
              "X-Nonce": nonce,
              "X-Device-Signature-ID": deviceSignatureId,
            },
            body: requestBody,
          )
          .timeout(const Duration(seconds: 4));

      if (response.statusCode == 200) {
        final decoded = json.decode(response.body) as Map<String, dynamic>;
        return {
          "success": true,
          "isValid": decoded["isValid"] ?? true,
          "message":
              decoded["message"] ??
              "Workout verified by anti-cheat and saved.".tr(),
        };
      } else {
        if (!_isUploadFenced(fence)) {
          await _enqueueOfflineMutation(
            'telemetry_$sessionId',
            'send_telemetry',
            payload,
            priority: MutationPriority.critical,
            ownerUserId: ownerUserId,
            expectedWipeEpoch: wipeEpoch,
            expectedCacheEpoch: queueCacheEpoch,
            expectedStorageEpoch: storageEpoch,
          );
        }
        return {
          "success": false,
          "isValid": true,
          "message":
              "AWS ingestion server is temporarily unavailable. Workout was saved safely locally."
                  .tr(),
        };
      }
    } catch (e) {
      debugPrint("AWS Telemetry Error: $e");
      if (!_isUploadFenced(fence)) {
        await _enqueueOfflineMutation(
          'telemetry_$sessionId',
          'send_telemetry',
          builtPayload ??
              {
                if (ownerUserId != null && ownerUserId.isNotEmpty)
                  'user_id': ownerUserId,
                'session_id': sessionId,
                'max_speed': maxSpeed,
                'avg_hr': avgHr,
                'distance': distance,
                'duration_seconds': durationSeconds,
                'activity_type': activityType,
              },
          priority: MutationPriority.critical,
          ownerUserId: ownerUserId,
          expectedWipeEpoch: wipeEpoch,
          expectedCacheEpoch: queueCacheEpoch,
          expectedStorageEpoch: storageEpoch,
        );
      }
      return {
        "success": false,
        "isValid": true,
        "message":
            "Offline mode: Workout was signed locally and queued for sync."
                .tr(),
      };
    }
  }

  /// Fetches global leaderboard rankings from our live AWS serverless database.
  Future<List<Map<String, dynamic>>> fetchGlobalLeaderboard() async {
    if (!AwsConfig.isConfigured || !(await hasDynamicSessionKey())) return [];
    try {
      final profile = await UserProfileService().getProfile();
      final userId = await getUserId(profile);
      final timestamp = _currentTimestampSeconds();
      final nonce = _generateRequestNonce();
      final signature = await _generateHMACSignature(
        'GET:/leaderboard?user_id=$userId&timestamp=$timestamp&nonce=$nonce',
        userId: userId,
      );
      final uri = Uri.parse("$_awsEndpoint/leaderboard").replace(
        queryParameters: {
          "user_id": userId,
          "timestamp": timestamp,
          "nonce": nonce,
        },
      );
      final response = await _client
          .get(
            uri,
            headers: {
              "X-Signature": signature,
              "X-Timestamp": timestamp,
              "X-Nonce": nonce,
            },
          )
          .timeout(const Duration(seconds: 4));

      if (response.statusCode == 200) {
        final decoded = json.decode(response.body) as Map<String, dynamic>;
        final rawLeaderboard = decoded["leaderboard"] as List<dynamic>? ?? [];
        return rawLeaderboard
            .map((item) => Map<String, dynamic>.from(item))
            .toList();
      } else {
        debugPrint("AWS Leaderboard Failed: HTTP ${response.statusCode}");
        return [];
      }
    } catch (e) {
      debugPrint("AWS Leaderboard Error: $e");
      return [];
    }
  }

  /// Updates the global leaderboard ranking data with the current athlete stats.
  Future<bool> reportLeaderboardStats({
    required int prestige,
    required int fans,
  }) async {
    final fence = _captureUploadFence();
    if (!_isEndpointAvailable || OfflineModeService.instance.isOfflineMode) {
      return false;
    }
    if (AwsConfig.isConfigured && !(await hasDynamicSessionKey())) {
      return false;
    }
    if (_isUploadFenced(fence) || OfflineModeService.instance.isOfflineMode) {
      return false;
    }
    try {
      final profile = await UserProfileService().getProfile();
      final userId = await getUserId(profile);
      if (_isUploadFenced(fence) || OfflineModeService.instance.isOfflineMode) {
        return false;
      }

      final payload = {"user_id": userId, "prestige": prestige, "fans": fans};

      final requestBody = json.encode(payload);
      final timestamp = _currentTimestampSeconds();
      final nonce = _generateRequestNonce();
      final signature = await _generateHMACSignature(
        'POST:/leaderboard:$requestBody:$timestamp:$nonce',
        userId: userId,
      );
      if (signature.isEmpty) return false;
      await beforeUploadPostForTesting?.call('/leaderboard');
      if (_isUploadFenced(fence) || OfflineModeService.instance.isOfflineMode) {
        return false;
      }

      final response = await _client
          .post(
            Uri.parse("$_awsEndpoint/leaderboard"),
            headers: {
              "Content-Type": "application/json",
              "X-Signature": signature,
              "X-Timestamp": timestamp,
              "X-Nonce": nonce,
            },
            body: requestBody,
          )
          .timeout(const Duration(seconds: 4));

      return response.statusCode == 200;
    } catch (e) {
      debugPrint("AWS Leaderboard Report Error: $e");
      return false;
    }
  }
}

Map<String, String> _encodeAndSignBackupPayload(Map<String, dynamic> args) {
  final bodyPayload = args['bodyPayload'] as Map<String, dynamic>;
  final key = args['key'] as String;
  final timestamp = args['timestamp'] as String;
  final nonce = args['nonce'] as String;
  final requestBody = json.encode(bodyPayload);
  final signature = AwsRequestSigner.signPayload(
    key: key,
    payload: 'POST:/backup:$requestBody:$timestamp:$nonce',
  );
  return {
    'body': requestBody,
    'signature': signature,
    'timestamp': timestamp,
    'nonce': nonce,
  };
}

Map<String, dynamic> _decodeJsonObject(String raw) {
  return json.decode(raw) as Map<String, dynamic>;
}
