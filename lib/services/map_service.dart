import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart' as ll;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/map_area.dart';
import '../models/training_session.dart';
import 'aws/aws_backup_service.dart';
import 'privacy/privacy_geofence_service.dart';
import 'security/secure_storage_service.dart';
import 'training/training_service.dart';
import 'crash_reporting_service.dart';

bool _shouldOffloadRouteEncode(List<GpsRoute> routes) {
  if (routes.length >= 10) return true;
  var points = 0;
  for (final r in routes) {
    points += r.points.length;
    if (points >= 200) return true;
  }
  return false;
}

List<String> _encodeGpsRoutesIsolate(List<GpsRoute> routes) =>
    routes.map((r) => jsonEncode(r.toJson())).toList(growable: false);

({Map<String, String> entries, int corruptCount, String? firstError})
_buildMapShardedByIdIsolate(({List<String> rawItems, String prefix}) args) {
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

({List<GpsRoute> routes, int corruptCount, String? firstError})
_decodeGpsRoutesIsolate(List<String> routesJson) {
  final routes = <GpsRoute>[];
  int corruptCount = 0;
  String? firstError;
  for (final jsonStr in routesJson) {
    try {
      routes.add(GpsRoute.fromJson(jsonDecode(jsonStr)));
    } catch (e) {
      corruptCount++;
      firstError ??= e is FormatException
          ? 'FormatException (redacted payload)'
          : e.runtimeType.toString();
    }
  }
  return (routes: routes, corruptCount: corruptCount, firstError: firstError);
}

({List<MapArea> areas, int corruptCount, String? firstError})
_decodeMapAreasIsolate(List<String> areasJson) {
  final areas = <MapArea>[];
  int corruptCount = 0;
  String? firstError;
  for (final jsonStr in areasJson) {
    try {
      areas.add(MapArea.fromJson(jsonDecode(jsonStr)));
    } catch (e) {
      corruptCount++;
      firstError ??= e is FormatException
          ? 'FormatException (redacted payload)'
          : e.runtimeType.toString();
    }
  }
  return (areas: areas, corruptCount: corruptCount, firstError: firstError);
}

int _totalChars(List<String> items) {
  int total = 0;
  for (final s in items) {
    total += s.length;
  }
  return total;
}

class MapService {
  static const String _mapAreasKey = 'map_areas';
  static const String _gpsRoutesKey = 'gps_routes';
  static const String _routeKeyPrefix = 'route_';
  static const String _areaKeyPrefix = 'area_';
  static const int _isolateDecodeThresholdChars = 4096;
  static String _routeStorageKey(String id) => '$_routeKeyPrefix$id';
  static String _areaStorageKey(String id) => '$_areaKeyPrefix$id';
  static List<GpsRoute>? _routesCache;
  static List<MapArea>? _areasCache;
  static int _cacheEpoch = 0;

  static void clearCache() {
    _cacheEpoch++;
    _routesCache = null;
    _areasCache = null;
  }

  final TrainingService _trainingService = TrainingService();

  Future<void> _migrateLegacyListIfNeeded(
    String legacyKey,
    String prefix,
  ) async {
    final epoch = _cacheEpoch;
    final secureStorage = SecureStorageService.instance;
    await secureStorage.init();
    final storageEpoch = secureStorage.clearEpoch;
    List<String>? legacy = secureStorage.getStringList(legacyKey);
    if (legacy == null || legacy.isEmpty) {
      final prefs = await SharedPreferences.getInstance();
      if (epoch != _cacheEpoch || storageEpoch != secureStorage.clearEpoch) {
        return;
      }
      legacy = prefs.getStringList(legacyKey);
    }
    if (legacy == null || legacy.isEmpty) return;
    final args = (rawItems: legacy, prefix: prefix);
    final result =
        legacy.length >= 10 ||
            _totalChars(legacy) >= _isolateDecodeThresholdChars
        ? await compute(_buildMapShardedByIdIsolate, args)
        : _buildMapShardedByIdIsolate(args);
    if (result.corruptCount > 0) {
      unawaited(
        CrashReportingService.instance.recordError(
          StateError(
            'Legacy map migration saw ${result.corruptCount} corrupt entries '
            '(${result.firstError ?? 'unknown'})',
          ),
          StackTrace.current,
          reason: 'map_legacy_migration_corrupt_entries',
        ),
      );
    }
    final entries = result.entries;
    if (epoch != _cacheEpoch || storageEpoch != secureStorage.clearEpoch) {
      return;
    }
    await secureStorage.domainPutAll(
      SecureStorageDomain.mapRoutes,
      entries,
      expectedEpoch: storageEpoch,
    );
    if (epoch != _cacheEpoch || storageEpoch != secureStorage.clearEpoch) {
      return;
    }
    if (secureStorage.isHealthy) {
      await secureStorage.removeBoth(legacyKey);
    }
  }

  /// Get all GPS routes from training sessions
  Future<List<GpsRoute>> getAllRoutes() async {
    final cached = _routesCache;
    if (cached != null) {
      return List<GpsRoute>.from(cached, growable: false);
    }

    try {
      final epoch = _cacheEpoch;
      await _migrateLegacyListIfNeeded(_gpsRoutesKey, _routeKeyPrefix);
      final stored = await SecureStorageService.instance.domainGetAllStrings(
        SecureStorageDomain.mapRoutes,
        prefix: _routeKeyPrefix,
      );
      final routesJson = stored.values.toList(growable: false);
      final decoded = _totalChars(routesJson) >= _isolateDecodeThresholdChars
          ? await compute(_decodeGpsRoutesIsolate, routesJson)
          : _decodeGpsRoutesIsolate(routesJson);
      if (decoded.corruptCount > 0) {
        unawaited(
          CrashReportingService.instance.recordError(
            StateError(
              'Skipped ${decoded.corruptCount} corrupt GPS route entries: ${decoded.firstError}',
            ),
            StackTrace.current,
            reason: 'map_service_corrupt_gps_routes',
          ),
        );
      }
      final routes = decoded.routes;
      if (epoch == _cacheEpoch) {
        _routesCache = routes;
      }
      return List<GpsRoute>.from(routes, growable: false);
    } catch (e, st) {
      CrashReportingService.instance.recordError(
        e,
        st,
        reason: 'MapService getAllRoutes failed',
      );
      return [];
    }
  }

  /// Get all map areas
  Future<List<MapArea>> getAllAreas() async {
    final cached = _areasCache;
    if (cached != null) {
      return List<MapArea>.from(cached, growable: false);
    }

    try {
      final epoch = _cacheEpoch;
      await _migrateLegacyListIfNeeded(_mapAreasKey, _areaKeyPrefix);
      final stored = await SecureStorageService.instance.domainGetAllStrings(
        SecureStorageDomain.mapRoutes,
        prefix: _areaKeyPrefix,
      );
      final areasJson = stored.values.toList(growable: false);
      final decoded = _totalChars(areasJson) >= _isolateDecodeThresholdChars
          ? await compute(_decodeMapAreasIsolate, areasJson)
          : _decodeMapAreasIsolate(areasJson);
      if (decoded.corruptCount > 0) {
        unawaited(
          CrashReportingService.instance.recordError(
            StateError(
              'Skipped ${decoded.corruptCount} corrupt map area entries: ${decoded.firstError}',
            ),
            StackTrace.current,
            reason: 'map_service_corrupt_map_areas',
          ),
        );
      }
      final areas = decoded.areas;
      if (epoch == _cacheEpoch) {
        _areasCache = areas;
      }
      return List<MapArea>.from(areas, growable: false);
    } catch (e, st) {
      CrashReportingService.instance.recordError(
        e,
        st,
        reason: 'MapService getAllAreas failed',
      );
      return [];
    }
  }

  /// Save all GPS routes
  Future<void> saveRoutes(
    List<GpsRoute> routes, {
    int? expectedEpoch,
    int? expectedStorageEpoch,
    int? expectedWipeEpoch,
  }) async {
    final epoch = expectedEpoch ?? _cacheEpoch;
    final storageEpoch =
        expectedStorageEpoch ?? SecureStorageService.instance.clearEpoch;
    final wipeEpoch = expectedWipeEpoch ?? AwsBackupService.instance.wipeEpoch;
    if (epoch != _cacheEpoch) return;
    final snapshot = List<GpsRoute>.from(routes, growable: false);
    final routesJson = _shouldOffloadRouteEncode(snapshot)
        ? await compute(_encodeGpsRoutesIsolate, snapshot)
        : _encodeGpsRoutesIsolate(snapshot);
    if (epoch != _cacheEpoch) return;
    final secureStorage = SecureStorageService.instance;
    final desired = <String, String>{};
    for (var i = 0; i < snapshot.length; i++) {
      desired[_routeStorageKey(snapshot[i].id)] = routesJson[i];
    }
    final existingKeys = await secureStorage.domainKeys(
      SecureStorageDomain.mapRoutes,
      prefix: _routeKeyPrefix,
    );
    if (epoch != _cacheEpoch) return;
    final staleKeys = existingKeys
        .where((key) => !desired.containsKey(key))
        .toList(growable: false);
    await secureStorage.domainPutAll(
      SecureStorageDomain.mapRoutes,
      desired,
      expectedEpoch: storageEpoch,
    );
    if (epoch != _cacheEpoch) return;
    if (staleKeys.isNotEmpty) {
      await secureStorage.domainRemoveAll(
        SecureStorageDomain.mapRoutes,
        staleKeys,
      );
    }
    if (epoch != _cacheEpoch) return;
    if (secureStorage.isHealthy) {
      await secureStorage.removeBoth(_gpsRoutesKey);
    }
    if (epoch != _cacheEpoch) return;
    _routesCache = List<GpsRoute>.from(routes, growable: false);
    AwsBackupService.instance.scheduleSync(expectedWipeEpoch: wipeEpoch);
  }

  /// Incrementally inserts or updates a single session's GPS route without
  /// rewriting all unrelated routes in storage.
  Future<void> upsertRouteFromSession(TrainingSession session) async {
    final sessionRoute = session.route;
    if (sessionRoute == null || sessionRoute.isEmpty) return;
    final epoch = _cacheEpoch;
    final storageEpoch = SecureStorageService.instance.clearEpoch;
    final wipeEpoch = AwsBackupService.instance.wipeEpoch;

    final latlongPoints = sessionRoute
        .map((p) => ll.LatLng(p.latitude, p.longitude))
        .toList(growable: false);
    final nextRoute = GpsRoute(
      id: session.id,
      points: latlongPoints,
      isClosedLoop: _isClosedLoop(latlongPoints),
      recordedAt: session.dateTime,
      sessionId: session.id,
      trainingType: null,
      activityType: session.activityType.storageKey,
    );

    final singleList = <GpsRoute>[nextRoute];
    final encodedRoute = _shouldOffloadRouteEncode(singleList)
        ? (await compute(_encodeGpsRoutesIsolate, singleList)).first
        : _encodeGpsRoutesIsolate(singleList).first;
    if (epoch != _cacheEpoch) return;
    final secureStorage = SecureStorageService.instance;
    await secureStorage.domainPut(
      SecureStorageDomain.mapRoutes,
      _routeStorageKey(nextRoute.id),
      encodedRoute,
      expectedEpoch: storageEpoch,
    );
    if (epoch != _cacheEpoch) return;
    final cached = _routesCache;
    if (cached != null) {
      final updated = List<GpsRoute>.from(cached);
      final idx = updated.indexWhere((r) => r.id == session.id);
      if (idx >= 0) {
        updated[idx] = nextRoute;
      } else {
        updated.add(nextRoute);
      }
      _routesCache = updated;
    }
    AwsBackupService.instance.scheduleSync(expectedWipeEpoch: wipeEpoch);
  }

  /// Extract routes from training sessions
  Future<void> syncRoutesFromSessions() async {
    final epoch = _cacheEpoch;
    final storageEpoch = SecureStorageService.instance.clearEpoch;
    final wipeEpoch = AwsBackupService.instance.wipeEpoch;
    final sessions = await _trainingService.getAllTrainingSessions();
    if (epoch != _cacheEpoch) return;
    final routes = <GpsRoute>[];

    for (final session in sessions) {
      if (session.route != null && session.route!.isNotEmpty) {
        final latlongPoints = session.route!
            .map((p) => ll.LatLng(p.latitude, p.longitude))
            .toList();

        routes.add(
          GpsRoute(
            id: session.id,
            points: latlongPoints,
            isClosedLoop: _isClosedLoop(latlongPoints),
            recordedAt: session.dateTime,
            sessionId: session.id,
            trainingType: null,
            activityType: session.activityType.storageKey,
          ),
        );
      }
    }

    await saveRoutes(
      routes,
      expectedEpoch: epoch,
      expectedStorageEpoch: storageEpoch,
      expectedWipeEpoch: wipeEpoch,
    );
  }

  bool _isClosedLoop(List<ll.LatLng> route, {double toleranceMeters = 50}) {
    if (route.length < 3) return false;
    final first = route.first;
    final last = route.last;
    final distance = const ll.Distance();
    final dist = distance.as(ll.LengthUnit.Meter, first, last);
    return dist < toleranceMeters;
  }

  /// Detect closed areas from routes, stripping privacy-zone coordinates before persisting polygons
  Future<List<MapArea>> detectAreas() async {
    await PrivacyGeofenceService.instance.init();
    final geofence = PrivacyGeofenceService.instance;
    final routes = await getAllRoutes();
    final areas = <MapArea>[];

    for (final route in routes) {
      final maskedPoints = route.points
          .where(
            (pt) => !geofence.isPointInsideAnyZone(pt.latitude, pt.longitude),
          )
          .toList(growable: false);
      if (maskedPoints.length < 3) continue;

      if (route.isClosedLoop) {
        final area = MapArea(
          id: 'area_${route.id}',
          boundary: maskedPoints,
          areaKm2: GeometryUtils.calculatePolygonArea(maskedPoints),
          createdAt: DateTime.now(),
          color: TrainingTypeColors.getColor(route.trainingType),
        );
        areas.add(area);
      } else if (maskedPoints.length >= 4) {
        final intersections = GeometryUtils.findSelfIntersections(maskedPoints);
        if (intersections.isNotEmpty) {
          final maskedIntersections = intersections
              .where(
                (pt) =>
                    !geofence.isPointInsideAnyZone(pt.latitude, pt.longitude),
              )
              .toList(growable: false);
          if (maskedIntersections.length >= 3) {
            final area = MapArea(
              id: 'area_self_${route.id}',
              boundary: _getConvexHull(maskedIntersections),
              areaKm2: 0,
              createdAt: DateTime.now(),
              color: TrainingTypeColors.getColor(route.trainingType),
            );
            areas.add(area);
          }
        }
      }
    }

    final intersectingAreas = _detectIntersectingAreas(
      routes,
      geofence: geofence,
    );
    areas.addAll(intersectingAreas);

    return areas;
  }

  HexTerritory buildHexTerritory(
    List<GpsRoute> routes, {
    List<double> levelSizesMeters = const [60, 300, 1500],
  }) {
    return HexGridUtils.buildTerritory(
      routes,
      levelSizesMeters: levelSizesMeters,
    );
  }

  List<ll.LatLng> _getConvexHull(List<ll.LatLng> points) {
    if (points.length < 3) return points;

    final sorted = List<ll.LatLng>.from(points)
      ..sort((a, b) => a.longitude.compareTo(b.longitude));

    final hull = <ll.LatLng>[];

    for (final p in sorted) {
      while (hull.length >= 2 &&
          _cross(hull[hull.length - 2], hull[hull.length - 1], p) <= 0) {
        hull.removeLast();
      }
      hull.add(p);
    }

    int lowerLength = hull.length;
    for (int i = sorted.length - 2; i >= 0; i--) {
      while (hull.length > lowerLength &&
          _cross(hull[hull.length - 2], hull[hull.length - 1], sorted[i]) <=
              0) {
        hull.removeLast();
      }
      hull.add(sorted[i]);
    }

    hull.removeLast();
    return hull;
  }

  double _cross(ll.LatLng o, ll.LatLng a, ll.LatLng b) {
    return (a.longitude - o.longitude) * (b.latitude - o.latitude) -
        (a.latitude - o.latitude) * (b.longitude - o.longitude);
  }

  List<MapArea> _detectIntersectingAreas(
    List<GpsRoute> routes, {
    PrivacyGeofenceService? geofence,
  }) {
    final areas = <MapArea>[];
    final processed = <String>{};

    for (int i = 0; i < routes.length; i++) {
      for (int j = i + 1; j < routes.length; j++) {
        final route1 = routes[i];
        final route2 = routes[j];

        final intersectionPoints = <ll.LatLng>[];
        for (int a = 0; a < route1.points.length - 1; a++) {
          for (int b = 0; b < route2.points.length - 1; b++) {
            if (GeometryUtils.segmentsIntersect(
              route1.points[a],
              route1.points[a + 1],
              route2.points[b],
              route2.points[b + 1],
            )) {
              final pt = _midpoint(route1.points[a], route2.points[b]);
              if (geofence == null ||
                  !geofence.isPointInsideAnyZone(pt.latitude, pt.longitude)) {
                intersectionPoints.add(pt);
              }
            }
          }
        }

        if (intersectionPoints.length >= 3) {
          final key = '${route1.id}_${route2.id}';
          if (!processed.contains(key)) {
            processed.add(key);
            areas.add(
              MapArea(
                id: 'area_intersect_$key',
                boundary: _getConvexHull(intersectionPoints),
                areaKm2: 0,
                createdAt: DateTime.now(),
                color: TrainingTypeColors.getColor(route1.trainingType),
              ),
            );
          }
        }
      }
    }

    return areas;
  }

  ll.LatLng _midpoint(ll.LatLng a, ll.LatLng b) {
    return ll.LatLng(
      (a.latitude + b.latitude) / 2,
      (a.longitude + b.longitude) / 2,
    );
  }

  /// Save detected areas
  Future<void> saveAreas(
    List<MapArea> areas, {
    int? expectedEpoch,
    int? expectedStorageEpoch,
    int? expectedWipeEpoch,
  }) async {
    final epoch = expectedEpoch ?? _cacheEpoch;
    final secureStorage = SecureStorageService.instance;
    final storageEpoch = expectedStorageEpoch ?? secureStorage.clearEpoch;
    final wipeEpoch = expectedWipeEpoch ?? AwsBackupService.instance.wipeEpoch;
    if (epoch != _cacheEpoch || storageEpoch != secureStorage.clearEpoch) {
      return;
    }
    final desired = <String, String>{
      for (final area in areas)
        _areaStorageKey(area.id): jsonEncode(area.toJson()),
    };
    final existingKeys = await secureStorage.domainKeys(
      SecureStorageDomain.mapRoutes,
      prefix: _areaKeyPrefix,
    );
    if (epoch != _cacheEpoch || storageEpoch != secureStorage.clearEpoch) {
      return;
    }
    final staleKeys = existingKeys
        .where((key) => !desired.containsKey(key))
        .toList(growable: false);
    await secureStorage.domainPutAll(
      SecureStorageDomain.mapRoutes,
      desired,
      expectedEpoch: storageEpoch,
    );
    if (epoch != _cacheEpoch || storageEpoch != secureStorage.clearEpoch) {
      return;
    }
    if (staleKeys.isNotEmpty) {
      await secureStorage.domainRemoveAll(
        SecureStorageDomain.mapRoutes,
        staleKeys,
        expectedEpoch: storageEpoch,
      );
    }
    if (epoch != _cacheEpoch || storageEpoch != secureStorage.clearEpoch) {
      return;
    }
    if (secureStorage.isHealthy) {
      await secureStorage.removeBoth(_mapAreasKey);
    }
    if (epoch != _cacheEpoch || storageEpoch != secureStorage.clearEpoch) {
      return;
    }
    _areasCache = List<MapArea>.from(areas, growable: false);
    AwsBackupService.instance.scheduleSync(expectedWipeEpoch: wipeEpoch);
  }

  /// Get routes for a specific session
  Future<GpsRoute?> getRouteForSession(String sessionId) async {
    final routes = await getAllRoutes();
    try {
      return routes.firstWhere((r) => r.sessionId == sessionId);
    } catch (_) {
      return null;
    }
  }

  /// Clear all data
  Future<void> clearAll() async {
    await SecureStorageService.instance.domainClear(
      SecureStorageDomain.mapRoutes,
    );
    await SecureStorageService.instance.removeBoth(_mapAreasKey);
    await SecureStorageService.instance.removeBoth(_gpsRoutesKey);
    _areasCache = const <MapArea>[];
    _routesCache = const <GpsRoute>[];
    AwsBackupService.instance.scheduleSync();
  }
}
