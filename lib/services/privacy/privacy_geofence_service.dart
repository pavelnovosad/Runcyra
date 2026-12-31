import 'dart:async';
import '../crash_reporting_service.dart';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/privacy_zone.dart';
import '../security/secure_storage_service.dart';

/// State of runner's privacy status during an active live broadcast.
enum PrivacyBroadcastStatus {
  /// Runner started within safe zone (<100m). No coordinates sent.
  waitingForExit,

  /// Runner has crossed the 100m safe perimeter. Active telemetry is streamed.
  outsideActive,

  /// Runner has returned back into safe perimeter (<100m). Stream must auto-stop immediately!
  returnedInsideSafeZone,
}

/// Service managing user privacy geofencing (100m - 500m perimeters around home/work/school).
///
/// Ensures 100% local, zero-cloud execution:
/// 1. Geofences are stored strictly on-device in encrypted/local SharedPreferences.
/// 2. During Live Broadcast, suppresses GPS fixes when within 100m of home.
/// 3. Immediately triggers stream disconnection upon returning home.
/// 4. Trims the initial and final 100m of polyline coordinates on public export while
///    leaving total activity distance and duration completely intact.
class PrivacyGeofenceService extends ChangeNotifier {
  static final PrivacyGeofenceService _instance =
      PrivacyGeofenceService._internal();
  static PrivacyGeofenceService get instance => _instance;

  PrivacyGeofenceService._internal();

  static const String _prefZonesKey = 'runcyra_privacy_zones_v1';
  static const int maxZonesLimit = 3;

  final List<VoidCallback> _zoneMutationListeners = <VoidCallback>[];

  /// Registers a callback invoked whenever privacy zone definitions change
  /// or are cleared in memory (add/update, toggle, delete, sign-out reset).
  void addZoneMutationListener(VoidCallback listener) {
    if (!_zoneMutationListeners.contains(listener)) {
      _zoneMutationListeners.add(listener);
    }
  }

  void removeZoneMutationListener(VoidCallback listener) {
    _zoneMutationListeners.remove(listener);
  }

  void _notifyZoneMutationListeners() {
    for (final listener in List<VoidCallback>.of(_zoneMutationListeners)) {
      try {
        listener();
      } catch (e) {
        debugPrint('[PrivacyGeofenceService] Zone listener error: $e');
      }
    }
  }

  final List<PrivacyZone> _zones = [];
  bool _isInitialized = false;

  // Runtime live tracking state
  PrivacyBroadcastStatus _broadcastStatus =
      PrivacyBroadcastStatus.outsideActive;
  bool _hasEverExitedSafeZone = false;
  String? _activeInsideZoneName;

  List<PrivacyZone> get zones => List.unmodifiable(_zones);
  int get activeZonesCount => _zones.where((z) => z.isEnabled).length;
  bool get canAddMoreZones => _zones.length < maxZonesLimit;
  PrivacyBroadcastStatus get broadcastStatus => _broadcastStatus;
  bool get isCurrentlyInsidePrivacyZone =>
      _broadcastStatus == PrivacyBroadcastStatus.waitingForExit ||
      _broadcastStatus == PrivacyBroadcastStatus.returnedInsideSafeZone;
  String? get activeInsideZoneName => _activeInsideZoneName;

  /// Loads saved privacy zones from encrypted storage (with legacy SharedPreferences migration).
  bool get isInitialized => _isInitialized;

  /// Seeds in-memory privacy zones inside a background isolate from a
  /// UI-isolate snapshot before running synchronous export masking.
  void seedZonesForIsolate(List<PrivacyZone> snapshot) {
    _zones
      ..clear()
      ..addAll(snapshot);
    _isInitialized = true;
  }

  Future<void> init() async {
    if (_isInitialized) return;
    try {
      await SecureStorageService.instance.init();
      List<String>? rawList = SecureStorageService.instance.getStringList(
        _prefZonesKey,
      );
      if (rawList == null || rawList.isEmpty) {
        try {
          final prefs = await SharedPreferences.getInstance();
          final legacyList = prefs.getStringList(_prefZonesKey);
          if (legacyList != null && legacyList.isNotEmpty) {
            rawList = legacyList;
            await SecureStorageService.instance.put(_prefZonesKey, legacyList);
          }
          await prefs.remove(_prefZonesKey);
        } catch (e, st) {
          unawaited(
            CrashReportingService.instance.recordError(
              e,
              st,
              reason: 'privacy_geofence_service_error',
            ),
          );
        }
      }
      _zones.clear();
      if (rawList != null && rawList.isNotEmpty) {
        for (final item in rawList) {
          try {
            final json = jsonDecode(item) as Map<String, dynamic>;
            _zones.add(PrivacyZone.fromJson(json));
          } catch (e) {
            debugPrint('[PrivacyGeofenceService] Error parsing zone: $e');
          }
        }
      }
      _isInitialized = true;
      notifyListeners();
    } catch (e) {
      debugPrint('[PrivacyGeofenceService] Error loading zones: $e');
    }
  }

  /// Saves or updates a safe zone. Enforces maximum of 3 zones.
  Future<bool> saveZone(PrivacyZone zone) async {
    await init();
    final index = _zones.indexWhere((z) => z.id == zone.id);
    if (index >= 0) {
      _zones[index] = zone;
    } else {
      if (_zones.length >= maxZonesLimit) {
        debugPrint(
          '[PrivacyGeofenceService] Max $maxZonesLimit zones reached.',
        );
        return false;
      }
      _zones.add(zone);
    }
    await _persist();
    _notifyZoneMutationListeners();
    notifyListeners();
    return true;
  }

  /// Deletes a safe zone by id.
  Future<void> deleteZone(String id) async {
    await init();
    _zones.removeWhere((z) => z.id == id);
    await _persist();
    _notifyZoneMutationListeners();
    notifyListeners();
  }

  /// Toggles safe zone enabled/disabled.
  Future<void> toggleZone(String id, bool isEnabled) async {
    await init();
    final index = _zones.indexWhere((z) => z.id == id);
    if (index >= 0) {
      _zones[index] = _zones[index].copyWith(isEnabled: isEnabled);
      await _persist();
      _notifyZoneMutationListeners();
      notifyListeners();
    }
  }

  Future<void> _persist() async {
    try {
      await SecureStorageService.instance.init();
      final stringList = _zones.map((z) => jsonEncode(z.toJson())).toList();
      await SecureStorageService.instance.put(_prefZonesKey, stringList);
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove(_prefZonesKey);
      } catch (e, st) {
        unawaited(
          CrashReportingService.instance.recordError(
            e,
            st,
            reason: 'privacy_geofence_service_error',
          ),
        );
      }
    } catch (e) {
      debugPrint('[PrivacyGeofenceService] Error persisting zones: $e');
    }
  }

  /// Fast geodesic check whether a GPS point is within any enabled privacy zone.
  bool isPointInsideAnyZone(double lat, double lng) {
    for (final zone in _zones) {
      if (zone.isEnabled && zone.containsPoint(lat, lng)) {
        return true;
      }
    }
    return false;
  }

  /// Returns the matching zone if point is inside, or null if outside.
  PrivacyZone? findEnclosingZone(double lat, double lng) {
    for (final zone in _zones) {
      if (zone.isEnabled && zone.containsPoint(lat, lng)) {
        return zone;
      }
    }
    return null;
  }

  /// Resets live broadcast geofence state machine at start of a run.
  void resetBroadcastSession({
    required double initialLat,
    required double initialLng,
  }) {
    final enclosing = findEnclosingZone(initialLat, initialLng);
    if (enclosing != null) {
      _broadcastStatus = PrivacyBroadcastStatus.waitingForExit;
      _hasEverExitedSafeZone = false;
      _activeInsideZoneName = enclosing.name;
      debugPrint(
        '[PrivacyGeofenceService] Started run INSIDE safe zone "${enclosing.name}". Masking active.',
      );
    } else {
      _broadcastStatus = PrivacyBroadcastStatus.outsideActive;
      _hasEverExitedSafeZone = true;
      _activeInsideZoneName = null;
      debugPrint(
        '[PrivacyGeofenceService] Started run OUTSIDE safe zones. Streaming active.',
      );
    }
    notifyListeners();
  }

  /// Evaluates coordinate against safe perimeters during an ongoing workout.
  ///
  /// Returns a tuple:
  /// - [canBroadcastCoordinate]: whether GPS lat/lng can be sent to the cloud backend
  /// - [shouldAutoStopBroadcast]: true if runner has returned home (<100m) and broadcast should shut down
  ({
    bool canBroadcastCoordinate,
    bool shouldAutoStopBroadcast,
    String? displayMessage,
  })
  processLiveCoordinate({required double latitude, required double longitude}) {
    final enclosing = findEnclosingZone(latitude, longitude);
    final isInside = enclosing != null;

    if (_broadcastStatus == PrivacyBroadcastStatus.waitingForExit) {
      if (!isInside) {
        // Runner has exited the 100m safe perimeter!
        _broadcastStatus = PrivacyBroadcastStatus.outsideActive;
        _hasEverExitedSafeZone = true;
        _activeInsideZoneName = null;
        notifyListeners();
        debugPrint(
          '[PrivacyGeofenceService] Runner EXITED safe zone. Starting real-time GPS transmission.',
        );
        return (
          canBroadcastCoordinate: true,
          shouldAutoStopBroadcast: false,
          displayMessage: null,
        );
      } else {
        // Still inside safe zone
        return (
          canBroadcastCoordinate: false,
          shouldAutoStopBroadcast: false,
          displayMessage:
              '🔴 Běžec vyrazil na trénink (čeká se na opuštění bezpečné zóny)...',
        );
      }
    } else if (_broadcastStatus == PrivacyBroadcastStatus.outsideActive) {
      if (isInside && _hasEverExitedSafeZone) {
        // Runner has returned home into safe zone!
        _broadcastStatus = PrivacyBroadcastStatus.returnedInsideSafeZone;
        _activeInsideZoneName = enclosing.name;
        notifyListeners();
        debugPrint(
          '[PrivacyGeofenceService] Runner RETURNED to safe zone "${enclosing.name}". Auto-stopping broadcast.',
        );
        return (
          canBroadcastCoordinate: false,
          shouldAutoStopBroadcast: true,
          displayMessage:
              '🏁 Běžec dokončil trénink a vstoupil do bezpečné zóny.',
        );
      }
      return (
        canBroadcastCoordinate: true,
        shouldAutoStopBroadcast: false,
        displayMessage: null,
      );
    } else {
      // Already returned inside safe zone
      return (
        canBroadcastCoordinate: false,
        shouldAutoStopBroadcast: true,
        displayMessage:
            '🏁 Běžec dokončil trénink a vstoupil do bezpečné zóny.',
      );
    }
  }

  /// Trims the initial and final 100m of polyline coordinates for public export.
  ///
  /// Requirement 1.3:
  /// "Při uložení běhu a exportu na veřejný profil se prvních a posledních 100 m
  /// souřadnic z polyline odmaže. Celková vzdálenost a čas zůstávají přesné."
  ///
  /// Also protects points that fall inside configured safe zones.
  List<LatLng> maskPolylineForExport(
    List<LatLng> rawPolyline, {
    double minBufferMeters = 100.0,
  }) {
    if (rawPolyline.length < 4) {
      return const <LatLng>[];
    }

    // 1. Calculate cumulative distance along polyline from start
    final List<double> cumulativeDistance = [0.0];
    for (int i = 1; i < rawPolyline.length; i++) {
      final d = _haversineDistance(rawPolyline[i - 1], rawPolyline[i]);
      cumulativeDistance.add(cumulativeDistance.last + d);
    }

    final double totalDist = cumulativeDistance.last;
    if (totalDist <= minBufferMeters * 2.0) {
      // Fail closed: do not leak short track points near home/work
      return const <LatLng>[];
    }

    // 2. Find start cutoff index:
    // Must be at least minBufferMeters (100m) AND outside all safe zones
    int startIndex = 0;
    while (startIndex < rawPolyline.length - 1) {
      final pt = rawPolyline[startIndex];
      final distFromStart = cumulativeDistance[startIndex];
      final isInsideZone = isPointInsideAnyZone(pt.latitude, pt.longitude);

      if (distFromStart >= minBufferMeters && !isInsideZone) {
        break;
      }
      startIndex++;
    }

    // 3. Find end cutoff index:
    // Must be at least minBufferMeters (100m) from finish AND outside all safe zones
    int endIndex = rawPolyline.length - 1;
    while (endIndex > startIndex) {
      final pt = rawPolyline[endIndex];
      final distFromFinish = totalDist - cumulativeDistance[endIndex];
      final isInsideZone = isPointInsideAnyZone(pt.latitude, pt.longitude);

      if (distFromFinish >= minBufferMeters && !isInsideZone) {
        break;
      }
      endIndex--;
    }

    if (startIndex >= endIndex) {
      // Fail closed when the entire track is inside buffers or safe zones
      return const <LatLng>[];
    }

    return rawPolyline
        .sublist(startIndex, endIndex + 1)
        .where((pt) => !isPointInsideAnyZone(pt.latitude, pt.longitude))
        .toList(growable: false);
  }

  /// Isolate-safe polyline masking operating strictly on plain coordinates and
  /// enabled zone tuples (`lat`, `lon`, `radiusMeters`).
  static List<(double, double)> maskLatLonsWithZones({
    required List<double> lats,
    required List<double> lons,
    required List<({double lat, double lon, double radiusMeters})> zones,
    double minBufferMeters = 100.0,
  }) {
    final len = math.min(lats.length, lons.length);
    if (len < 4) return const <(double, double)>[];

    bool insideAny(double lat, double lon) {
      for (final z in zones) {
        if (_haversineMeters(lat, lon, z.lat, z.lon) <= z.radiusMeters) {
          return true;
        }
      }
      return false;
    }

    final cumulative = List<double>.filled(len, 0.0);
    for (int i = 1; i < len; i++) {
      cumulative[i] =
          cumulative[i - 1] +
          _haversineMeters(lats[i - 1], lons[i - 1], lats[i], lons[i]);
    }
    final totalDist = cumulative[len - 1];
    if (totalDist <= minBufferMeters * 2.0) {
      return const <(double, double)>[];
    }

    int startIndex = 0;
    while (startIndex < len - 1) {
      if (cumulative[startIndex] >= minBufferMeters &&
          !insideAny(lats[startIndex], lons[startIndex])) {
        break;
      }
      startIndex++;
    }

    int endIndex = len - 1;
    while (endIndex > startIndex) {
      if ((totalDist - cumulative[endIndex]) >= minBufferMeters &&
          !insideAny(lats[endIndex], lons[endIndex])) {
        break;
      }
      endIndex--;
    }

    if (startIndex >= endIndex) return const <(double, double)>[];

    final out = <(double, double)>[];
    for (int i = startIndex; i <= endIndex; i++) {
      if (!insideAny(lats[i], lons[i])) {
        out.add((lats[i], lons[i]));
      }
    }
    return out;
  }

  static double _haversineMeters(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    const double earthRadiusMeters = 6371000.0;
    final phi1 = lat1 * (math.pi / 180.0);
    final phi2 = lat2 * (math.pi / 180.0);
    final deltaPhi = (lat2 - lat1) * (math.pi / 180.0);
    final deltaLambda = (lon2 - lon1) * (math.pi / 180.0);
    final sinDeltaPhi = math.sin(deltaPhi / 2.0);
    final sinDeltaLambda = math.sin(deltaLambda / 2.0);
    final a =
        sinDeltaPhi * sinDeltaPhi +
        math.cos(phi1) * math.cos(phi2) * sinDeltaLambda * sinDeltaLambda;
    final c = 2.0 * math.atan2(math.sqrt(a), math.sqrt(math.max(0.0, 1.0 - a)));
    return earthRadiusMeters * c;
  }

  /// Internal Haversine distance helper
  double _haversineDistance(LatLng p1, LatLng p2) {
    return _haversineMeters(
      p1.latitude,
      p1.longitude,
      p2.latitude,
      p2.longitude,
    );
  }

  /// Clears cached privacy zones and live broadcast state in memory (used on sign-out).
  void resetInMemoryState() {
    _zones.clear();
    _isInitialized = false;
    _broadcastStatus = PrivacyBroadcastStatus.outsideActive;
    _hasEverExitedSafeZone = false;
    _activeInsideZoneName = null;
    _notifyZoneMutationListeners();
    notifyListeners();
  }
}
