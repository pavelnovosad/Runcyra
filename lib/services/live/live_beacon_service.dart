import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:share_plus/share_plus.dart';

import '../../localization/app_strings.dart';
import '../api/api_client.dart';
import '../api/api_config.dart';
import '../audio/ai_pace_audio_coach_service.dart';
import '../aws/aws_auth_service.dart';
import '../crash_reporting_service.dart';
import '../privacy/privacy_geofence_service.dart';
import '../security/secure_storage_service.dart';

/// Live spectator cheer delivered to the runner during a Live Beacon session.
@immutable
class BeaconCheer {
  final String id;
  final String senderName;
  final String message;
  final DateTime createdAt;

  const BeaconCheer({
    required this.id,
    required this.senderName,
    required this.message,
    required this.createdAt,
  });

  factory BeaconCheer.fromJson(Map<String, dynamic> json) {
    final rawCreated = json['created_at'] ?? json['createdAt'];
    final parsedDate = rawCreated is String
        ? DateTime.tryParse(rawCreated)
        : null;
    return BeaconCheer(
      id: (json['id'] as String? ?? '').trim(),
      senderName: (json['sender_name'] ?? json['senderName'] ?? 'Fan'.tr())
          .toString()
          .trim(),
      message: (json['message'] ?? '').toString().trim(),
      createdAt: parsedDate ?? DateTime.now(),
    );
  }
}

/// Network synchronization state of the active Live Beacon session.
enum LiveBeaconSyncState { idle, syncing, synced, offline, error }

/// Active Strava-style safety Live Beacon session shared via public web link.
@immutable
class LiveBeaconSession {
  final String token;
  final String athleteName;
  final String activityType;
  final String shareUrl;
  final DateTime startedAt;
  final DateTime lastUpdatedAt;
  final double? lastLatitude;
  final double? lastLongitude;
  final double distanceKm;
  final Duration elapsed;
  final bool isActive;
  final bool serverMinted;

  const LiveBeaconSession({
    required this.token,
    required this.athleteName,
    required this.activityType,
    required this.shareUrl,
    required this.startedAt,
    required this.lastUpdatedAt,
    this.lastLatitude,
    this.lastLongitude,
    this.distanceKm = 0.0,
    this.elapsed = Duration.zero,
    this.isActive = true,
    this.serverMinted = false,
  });

  LiveBeaconSession copyWith({
    String? token,
    String? shareUrl,
    DateTime? lastUpdatedAt,
    double? lastLatitude,
    double? lastLongitude,
    double? distanceKm,
    Duration? elapsed,
    bool? isActive,
    bool? serverMinted,
  }) {
    return LiveBeaconSession(
      token: token ?? this.token,
      athleteName: athleteName,
      activityType: activityType,
      shareUrl: shareUrl ?? this.shareUrl,
      startedAt: startedAt,
      lastUpdatedAt: lastUpdatedAt ?? this.lastUpdatedAt,
      lastLatitude: lastLatitude ?? this.lastLatitude,
      lastLongitude: lastLongitude ?? this.lastLongitude,
      distanceKm: distanceKm ?? this.distanceKm,
      elapsed: elapsed ?? this.elapsed,
      isActive: isActive ?? this.isActive,
      serverMinted: serverMinted ?? this.serverMinted,
    );
  }
}

/// Manages real-time Live Beacon safety link generation, throttled coordinate
/// updates, and OS sharing.
class LiveBeaconService {
  LiveBeaconService._({
    ApiClient? apiClient,
    Future<void> Function(String text, {String? subject})? shareCallback,
  }) : _apiClient = apiClient,
       _shareCallback = shareCallback;

  @visibleForTesting
  LiveBeaconService.forTesting({
    required ApiClient apiClient,
    Future<void> Function(String text, {String? subject})? shareCallback,
  }) : _apiClient = apiClient,
       _shareCallback = shareCallback;

  static final LiveBeaconService instance = LiveBeaconService._();

  final ApiClient? _apiClient;
  final Future<void> Function(String text, {String? subject})? _shareCallback;
  ApiClient? _defaultClient;
  ApiClient get _client => _apiClient ?? (_defaultClient ??= ApiClient.shared);

  final ValueNotifier<LiveBeaconSession?> activeBeacon =
      ValueNotifier<LiveBeaconSession?>(null);
  final ValueNotifier<LiveBeaconSyncState> syncState =
      ValueNotifier<LiveBeaconSyncState>(LiveBeaconSyncState.idle);
  final ValueNotifier<String?> lastSyncError = ValueNotifier<String?>(null);
  final ValueNotifier<List<BeaconCheer>> receivedCheers =
      ValueNotifier<List<BeaconCheer>>(const []);
  final StreamController<BeaconCheer> _cheerStreamController =
      StreamController<BeaconCheer>.broadcast();
  final Set<String> _seenCheerIds = <String>{};

  Stream<BeaconCheer> get cheerStream => _cheerStreamController.stream;

  bool get isBackendReachable =>
      ApiConfig.isBackendConfigured && !ApiConfig.isOfflineMode;

  int _cacheEpoch = 0;
  double? _homeLat;
  double? _homeLng;
  double _homeRadiusMeters = 250.0;

  DateTime? _lastNetworkPushAt;
  DateTime? _lastCheerSeenAt;
  Timer? _cheerPollTimer;
  Future<bool>? _pendingSyncFuture;
  bool _hasQueuedPositionUpdate = false;

  /// Synchronously stops polling and wipes all in-memory beacon, cheer, and
  /// home-geofence state on sign-out / account deletion.
  void clearCache() {
    _cacheEpoch++;
    _cheerPollTimer?.cancel();
    _cheerPollTimer = null;
    _pendingSyncFuture = null;
    _hasQueuedPositionUpdate = false;
    _lastNetworkPushAt = null;
    _lastCheerSeenAt = null;
    _seenCheerIds.clear();
    _homeLat = null;
    _homeLng = null;
    _homeRadiusMeters = 250.0;
    activeBeacon.value = null;
    syncState.value = LiveBeaconSyncState.idle;
    lastSyncError.value = null;
    receivedCheers.value = const [];
    _cheerPollInFlight = false;
  }

  Future<void> resetForSignOut() async {
    clearCache();
  }

  /// Configures optional home-zone privacy masking so coordinates inside
  /// [radiusMeters] are suppressed from public backend beacon uploads.
  void setHomeGeofence({
    required double lat,
    required double lng,
    double radiusMeters = 250.0,
  }) {
    _homeLat = lat;
    _homeLng = lng;
    _homeRadiusMeters = math.max(50.0, radiusMeters);
  }

  void clearHomeGeofence() {
    _homeLat = null;
    _homeLng = null;
  }

  bool isInsideHomeGeofence(double? lat, double? lng) {
    if (lat == null || lng == null) {
      return false;
    }
    if (_homeLat != null &&
        _homeLng != null &&
        _haversineMeters(lat, lng, _homeLat!, _homeLng!) <= _homeRadiusMeters) {
      return true;
    }
    for (final zone in PrivacyGeofenceService.instance.zones) {
      if (zone.isEnabled &&
          _haversineMeters(lat, lng, zone.latitude, zone.longitude) <=
              zone.radiusMeters) {
        return true;
      }
    }
    return false;
  }

  double _haversineMeters(double lat1, double lon1, double lat2, double lon2) {
    const earthRadiusM = 6371000.0;
    final dLat = (lat2 - lat1) * math.pi / 180.0;
    final dLon = (lon2 - lon1) * math.pi / 180.0;
    final a =
        math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(lat1 * math.pi / 180.0) *
            math.cos(lat2 * math.pi / 180.0) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return earthRadiusM * c;
  }

  String _buildShareUrl(String token) {
    final resolvedApi = ApiConfig.resolvedBaseUrl?.trim() ?? '';
    return (resolvedApi.isNotEmpty && !resolvedApi.contains('localhost'))
        ? 'https://runcyra.app/live/$token?api=${Uri.encodeQueryComponent(resolvedApi)}'
        : 'https://runcyra.app/live/$token';
  }

  LiveBeaconSession startBeacon({
    required String athleteName,
    required String activityType,
  }) {
    final token = _generateToken();
    final now = DateTime.now();
    unawaited(PrivacyGeofenceService.instance.init());
    final shareUrl = _buildShareUrl(token);
    final session = LiveBeaconSession(
      token: token,
      athleteName: athleteName.trim().isEmpty ? 'RunCyra Atlet' : athleteName,
      activityType: activityType,
      shareUrl: shareUrl,
      startedAt: now,
      lastUpdatedAt: now,
      isActive: true,
      serverMinted: false,
    );
    _seenCheerIds.clear();
    _lastCheerSeenAt = null;
    _hasQueuedPositionUpdate = false;
    receivedCheers.value = const [];
    lastSyncError.value = null;
    activeBeacon.value = session;
    _lastNetworkPushAt = now;
    _syncBeaconToBackend(session);
    _startCheerPolling();
    return session;
  }

  /// Updates live position; throttled to at most once every 15s unless [force] is true.
  void updatePosition({
    required double lat,
    required double lng,
    required double distanceKm,
    required Duration elapsed,
    bool force = false,
  }) {
    final current = activeBeacon.value;
    if (current == null || !current.isActive) return;

    if (_homeLat == null &&
        _homeLng == null &&
        PrivacyGeofenceService.instance.activeZonesCount == 0) {
      setHomeGeofence(lat: lat, lng: lng, radiusMeters: 200.0);
    }

    final now = DateTime.now();
    if (!force &&
        _lastNetworkPushAt != null &&
        now.difference(_lastNetworkPushAt!).inSeconds < 15 &&
        current.lastLatitude != null) {
      return;
    }
    _lastNetworkPushAt = now;

    final updated = current.copyWith(
      lastUpdatedAt: now,
      lastLatitude: lat,
      lastLongitude: lng,
      distanceKm: distanceKm,
      elapsed: elapsed,
    );
    activeBeacon.value = updated;
    if (!current.serverMinted && _pendingSyncFuture != null) {
      _hasQueuedPositionUpdate = true;
      return;
    }
    _syncBeaconToBackend(updated);
  }

  /// Shares the active Live Beacon URL only after backend publish succeeds so
  /// spectators never receive dead 404/OFFLINE tracking links.
  Future<bool> shareBeaconLink() async {
    final initial = activeBeacon.value;
    if (initial == null || !initial.isActive) return false;

    while (syncState.value == LiveBeaconSyncState.syncing &&
        _pendingSyncFuture != null) {
      await _pendingSyncFuture!.timeout(
        const Duration(seconds: 6),
        onTimeout: () => false,
      );
      if (syncState.value == LiveBeaconSyncState.syncing) {
        break;
      }
    }

    final latest = activeBeacon.value;
    if (latest == null ||
        !latest.isActive ||
        syncState.value != LiveBeaconSyncState.synced ||
        !latest.serverMinted) {
      lastSyncError.value ??= syncState.value == LiveBeaconSyncState.offline
          ? 'Live Beacon is unavailable in offline mode.'.tr()
          : 'Failed to publish Live Beacon to server. Link was not shared.'
                .tr();
      return false;
    }

    try {
      final shareFn = _shareCallback ?? _defaultShare;
      await shareFn(
        'Track my live workout ({athlete}) on RunCyra Live Beacon: {url}'
            .trWith({'athlete': latest.athleteName, 'url': latest.shareUrl}),
        subject: 'RunCyra Live Beacon',
      );
      return true;
    } catch (e, st) {
      unawaited(
        CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'live_beacon_share_failed',
        ),
      );
      debugPrint('[LiveBeaconService] Share failed: $e');
      return false;
    }
  }

  static Future<void> _defaultShare(String text, {String? subject}) =>
      SharePlus.instance.share(ShareParams(text: text, subject: subject));

  void stopBeacon() {
    _cheerPollTimer?.cancel();
    _cheerPollTimer = null;
    _hasQueuedPositionUpdate = false;
    final current = activeBeacon.value;
    if (current == null) {
      syncState.value = LiveBeaconSyncState.idle;
      return;
    }
    final ended = current.copyWith(
      isActive: false,
      lastUpdatedAt: DateTime.now(),
    );
    activeBeacon.value = ended;
    _syncBeaconToBackend(ended);
    activeBeacon.value = null;
    syncState.value = LiveBeaconSyncState.idle;
  }

  void _startCheerPolling() {
    _cheerPollTimer?.cancel();
    if (!ApiConfig.isBackendConfigured || ApiConfig.isOfflineMode) return;
    _cheerPollTimer = Timer.periodic(
      const Duration(seconds: 12),
      (_) => unawaited(pollCheers()),
    );
  }

  /// Parses and deduplicates incoming cheers, notifying listeners and
  /// optionally forwarding new cheers to [AiPaceAudioCoachService].
  List<BeaconCheer> ingestCheersJson(
    List<dynamic> rawCheers, {
    bool speakNewCheers = true,
  }) {
    final newlyAdded = <BeaconCheer>[];
    final currentList = List<BeaconCheer>.from(receivedCheers.value);

    for (final item in rawCheers) {
      if (item is! Map) continue;
      final cheer = BeaconCheer.fromJson(Map<String, dynamic>.from(item));
      if (cheer.message.isEmpty) continue;
      final dedupKey = cheer.id.isNotEmpty
          ? cheer.id
          : '${cheer.senderName}:${cheer.message}:${cheer.createdAt.toIso8601String()}';
      if (_seenCheerIds.add(dedupKey)) {
        newlyAdded.add(cheer);
        currentList.add(cheer);
        if (_lastCheerSeenAt == null ||
            cheer.createdAt.isAfter(_lastCheerSeenAt!)) {
          _lastCheerSeenAt = cheer.createdAt;
        }
        _cheerStreamController.add(cheer);
        if (speakNewCheers) {
          unawaited(
            AiPaceAudioCoachService.instance.speakSpectatorCheer(
              senderName: cheer.senderName,
              message: cheer.message,
            ),
          );
        }
      }
    }

    if (newlyAdded.isNotEmpty) {
      receivedCheers.value = List<BeaconCheer>.unmodifiable(currentList);
    }
    return newlyAdded;
  }

  /// Polls backend for new spectator cheers on the active Live Beacon.
  bool _cheerPollInFlight = false;

  Future<List<BeaconCheer>> pollCheers({bool speakNewCheers = true}) async {
    if (_cheerPollInFlight) return const [];
    final current = activeBeacon.value;
    if (current == null || !current.isActive) return const [];
    if (!ApiConfig.isBackendConfigured || ApiConfig.isOfflineMode) {
      return const [];
    }
    _cheerPollInFlight = true;
    final epoch = _cacheEpoch;
    try {
      final queryParams = <String, String>{};
      if (_lastCheerSeenAt != null) {
        queryParams['since'] = _lastCheerSeenAt!.toUtc().toIso8601String();
      }
      final resp = await _client.get(
        '/api/v1/social/beacon/${Uri.encodeComponent(current.token)}/cheers',
        queryParams: queryParams.isEmpty ? null : queryParams,
        requiresAuth: false,
      );
      if (epoch != _cacheEpoch) return const [];
      if (resp is Map && resp['cheers'] is List) {
        return ingestCheersJson(
          resp['cheers'] as List<dynamic>,
          speakNewCheers: speakNewCheers,
        );
      }
    } catch (e) {
      debugPrint('[LiveBeaconService] Cheer polling failed: $e');
    } finally {
      if (epoch == _cacheEpoch) {
        _cheerPollInFlight = false;
      }
    }
    return const [];
  }

  void _syncBeaconToBackend(LiveBeaconSession session) {
    if (!isBackendReachable) {
      if (session.isActive) {
        syncState.value = LiveBeaconSyncState.offline;
        lastSyncError.value =
            'Live Beacon requires an active backend and internet connection.'
                .tr();
      }
      return;
    }
    if (session.isActive) {
      syncState.value = LiveBeaconSyncState.syncing;
      lastSyncError.value = null;
    }
    final Future<bool> syncFuture = _pushBeaconAsync(session);
    _pendingSyncFuture = syncFuture;
    unawaited(
      syncFuture.whenComplete(() {
        if (identical(_pendingSyncFuture, syncFuture)) {
          _pendingSyncFuture = null;
        }
      }),
    );
  }

  Future<bool> _pushBeaconAsync(LiveBeaconSession session) async {
    final epoch = _cacheEpoch;
    // Ensure saved home privacy zones are loaded from encrypted storage BEFORE
    // checking isInsideHomeGeofence, preventing cold-start coordinate leaks.
    await PrivacyGeofenceService.instance.init();
    if (epoch != _cacheEpoch) return false;

    final maskCoords = isInsideHomeGeofence(
      session.lastLatitude,
      session.lastLongitude,
    );
    String? paceLabel;
    if (session.distanceKm > 0.05 && session.elapsed.inSeconds > 0) {
      final secPerKm = (session.elapsed.inSeconds / session.distanceKm).round();
      final m = secPerKm ~/ 60;
      final s = (secPerKm % 60).toString().padLeft(2, '0');
      paceLabel = '$m:$s /km';
    }
    if (_client.authToken == null) {
      String? token = AwsAuthService.instance.currentAccessToken;
      if (token == null || token.isEmpty) {
        try {
          token = SecureStorageService.instance.getString('auth_token');
        } catch (e, st) {
          unawaited(
            CrashReportingService.instance.recordError(
              e,
              st,
              reason: 'live_beacon_token_lookup_failed',
            ),
          );
        }
      }
      if (token != null && token.isNotEmpty) {
        _client.setAuthToken(token);
      }
    }
    if (!session.serverMinted && !session.isActive) {
      return true;
    }
    try {
      final payload = <String, dynamic>{
        if (session.serverMinted) 'token': session.token,
        'athleteName': session.athleteName,
        'activityType': session.activityType,
        'latitude': maskCoords ? null : session.lastLatitude,
        'longitude': maskCoords ? null : session.lastLongitude,
        'distanceKm': session.distanceKm,
        'elapsedSeconds': session.elapsed.inSeconds,
        'currentPaceLabel': paceLabel,
        'isActive': session.isActive,
      };
      final response = await _client.post(
        '/api/v1/social/beacon',
        body: payload,
      );
      if (epoch != _cacheEpoch) return false;
      final serverToken = response is Map
          ? (response['token'] as String?)?.trim()
          : null;
      final current = activeBeacon.value;
      if (current != null &&
          current.token == session.token &&
          session.isActive) {
        if (serverToken != null && serverToken.isNotEmpty) {
          activeBeacon.value = current.copyWith(
            token: serverToken,
            shareUrl: _buildShareUrl(serverToken),
            serverMinted: true,
          );
        }
        syncState.value = LiveBeaconSyncState.synced;
        lastSyncError.value = null;
        final latest = activeBeacon.value;
        if (_hasQueuedPositionUpdate &&
            latest != null &&
            latest.isActive &&
            latest.serverMinted) {
          _hasQueuedPositionUpdate = false;
          _syncBeaconToBackend(latest);
        }
      }
      return true;
    } catch (e, st) {
      if (activeBeacon.value?.token == session.token && session.isActive) {
        syncState.value = LiveBeaconSyncState.error;
        lastSyncError.value =
            'Failed to publish Live Beacon to server. Link was not shared.'
                .tr();
      }
      unawaited(
        CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'live_beacon_backend_sync_failed',
        ),
      );
      debugPrint('[LiveBeaconService] Backend sync failed: $e');
      return false;
    }
  }

  String _generateToken() {
    final rand = math.Random.secure();
    final bytes = List<int>.generate(24, (_) => rand.nextInt(256));
    return base64UrlEncode(bytes).replaceAll('=', '');
  }
}
