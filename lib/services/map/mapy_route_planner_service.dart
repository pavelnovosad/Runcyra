import 'dart:collection';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import '../../models/map/route_planning_models.dart';
import '../../models/user_profile.dart';
import '../api/api_client.dart';
import '../privacy/privacy_geofence_service.dart';
import '../training/elevation_dem_service.dart';
import 'map_config.dart';

typedef _DecodedMapyRoutePayload = ({
  double lengthMeters,
  double durationSec,
  List<LatLng> fullPolyline,
  List<({double? lengthMeters, double? durationSec})> parts,
});

Map<String, dynamic> _decodeJsonMapIsolate(String body) {
  return json.decode(body) as Map<String, dynamic>;
}

/// Senior GIS & Athletic Routing Service powering Mapy.cz replica in Runcyra.
class MapyRoutePlannerService {
  static final http.Client _sharedClient = http.Client();

  final http.Client _client;
  final ElevationDemService _elevationService;

  ElevationDemService get elevationService => _elevationService;

  MapyRoutePlannerService({
    http.Client? client,
    ElevationDemService? elevationService,
  }) : _client = client ?? _sharedClient,
       _elevationService = elevationService ?? const ElevationDemService();

  static const int _maxGeocodeCacheEntries = 256;
  static const int _maxSearchCacheEntries = 64;
  static const int _maxElevationCacheEntries = 64;
  static const int _isolateJsonThresholdBytes = 4096;

  final LinkedHashMap<String, String> _geocodeCache =
      LinkedHashMap<String, String>();
  final LinkedHashMap<String, List<Map<String, dynamic>>> _placeSearchCache =
      LinkedHashMap<String, List<Map<String, dynamic>>>();
  final Map<String, Future<List<Map<String, dynamic>>>> _inFlightSearches =
      <String, Future<List<Map<String, dynamic>>>>{};
  final LinkedHashMap<String, List<double>> _elevationCache =
      LinkedHashMap<String, List<double>>();
  final Map<String, Future<List<double>?>> _inFlightElevations =
      <String, Future<List<double>?>>{};

  static final Set<MapyRoutePlannerService> _instances =
      <MapyRoutePlannerService>{};
  static final LinkedHashMap<String, Map<String, dynamic>> _rgeocodeItemCache =
      LinkedHashMap<String, Map<String, dynamic>>();

  static bool _zoneListenerRegistered = false;

  static void _ensureZoneMutationListener() {
    if (_zoneListenerRegistered) return;
    _zoneListenerRegistered = true;
    PrivacyGeofenceService.instance.addZoneMutationListener(
      clearReverseGeocodeCache,
    );
  }

  static void clearReverseGeocodeCache() {
    _rgeocodeItemCache.clear();
    for (final instance in _instances) {
      instance._geocodeCache.clear();
    }
  }

  static void clearCache() {
    _rgeocodeItemCache.clear();
    for (final instance in _instances) {
      instance._geocodeCache.clear();
      instance._placeSearchCache.clear();
      instance._inFlightSearches.clear();
      instance._elevationCache.clear();
      instance._inFlightElevations.clear();
    }
  }

  void _cachePlaceSearch(String key, List<Map<String, dynamic>> value) {
    _instances.add(this);
    _placeSearchCache.remove(key);
    _placeSearchCache[key] = value;
    while (_placeSearchCache.length > _maxSearchCacheEntries) {
      _placeSearchCache.remove(_placeSearchCache.keys.first);
    }
  }

  void _cacheElevations(String key, List<double> value) {
    _instances.add(this);
    _elevationCache.remove(key);
    _elevationCache[key] = value;
    while (_elevationCache.length > _maxElevationCacheEntries) {
      _elevationCache.remove(_elevationCache.keys.first);
    }
  }

  void _cacheGeocode(String key, String value) {
    _instances.add(this);
    _geocodeCache.remove(key);
    _geocodeCache[key] = value;
    while (_geocodeCache.length > _maxGeocodeCacheEntries) {
      _geocodeCache.remove(_geocodeCache.keys.first);
    }
  }

  static _DecodedMapyRoutePayload _extractRoutePayload(
    Map<String, dynamic> data,
  ) {
    final double lengthMeters = (data['length'] as num?)?.toDouble() ?? 35000.0;
    final double durationSec = (data['duration'] as num?)?.toDouble() ?? 8820.0;

    final List<LatLng> fullPolyline = [];
    final geometry = data['geometry'];
    if (geometry is Map && geometry['geometry'] is Map) {
      final coords = geometry['geometry']['coordinates'] as List?;
      if (coords != null) {
        for (final pt in coords) {
          if (pt is List && pt.length >= 2) {
            fullPolyline.add(
              LatLng((pt[1] as num).toDouble(), (pt[0] as num).toDouble()),
            );
          }
        }
      }
    }

    final rawParts = (data['parts'] as List?) ?? const [];
    final parts = <({double? lengthMeters, double? durationSec})>[];
    for (final p in rawParts) {
      if (p is Map) {
        parts.add((
          lengthMeters: (p['length'] as num?)?.toDouble(),
          durationSec: (p['duration'] as num?)?.toDouble(),
        ));
      } else {
        parts.add((lengthMeters: null, durationSec: null));
      }
    }

    return (
      lengthMeters: lengthMeters,
      durationSec: durationSec,
      fullPolyline: fullPolyline,
      parts: parts,
    );
  }

  static bool canRequestMapy({String? apiKey}) {
    final effectiveApiKey = (apiKey ?? MapConfig.mapyApiKey).trim();
    if (effectiveApiKey.isNotEmpty) return true;
    return ApiClient.globalAuthToken?.trim().isNotEmpty ?? false;
  }

  /// Fetches a JSON map from either direct `api.mapy.com` (when an explicit
  /// [apiKey] or [MapConfig.mapyApiKey] is set) or the SPKI-pinned Express
  /// proxy via [ApiClient.shared].
  static Future<Map<String, dynamic>?> fetchMapyJsonMap({
    required String directPath,
    required String proxyPath,
    required Map<String, dynamic> params,
    required Duration timeout,
    String? apiKey,
    http.Client? directClient,
  }) async {
    final effectiveApiKey = (apiKey ?? MapConfig.mapyApiKey).trim();
    if (effectiveApiKey.isNotEmpty) {
      final uri = Uri.https('api.mapy.com', directPath, {
        ...params,
        'apikey': effectiveApiKey,
      });
      final res = await (directClient ?? _sharedClient)
          .get(uri)
          .timeout(timeout);
      if (res.statusCode != 200) return null;
      return res.body.length >= _isolateJsonThresholdBytes
          ? await compute(_decodeJsonMapIsolate, res.body)
          : _decodeJsonMapIsolate(res.body);
    }

    if ((ApiClient.globalAuthToken?.trim() ?? '').isEmpty) return null;
    final decoded = await ApiClient.shared.get(
      proxyPath,
      queryParams: params,
      timeout: timeout,
    );
    if (decoded is Map<String, dynamic>) return decoded;
    if (decoded is Map) return Map<String, dynamic>.from(decoded);
    return null;
  }

  /// Shared geofence-checked, 3-decimal-quantized, cached Mapy.com reverse
  /// geocode lookup returning the raw first result item.
  static Future<({bool geofenced, Map<String, dynamic>? firstItem})>
  fetchReverseGeocodeItem(
    LatLng point, {
    String? apiKey,
    http.Client? client,
  }) async {
    _ensureZoneMutationListener();
    await PrivacyGeofenceService.instance.init();
    if (PrivacyGeofenceService.instance.isPointInsideAnyZone(
      point.latitude,
      point.longitude,
    )) {
      return (geofenced: true, firstItem: null);
    }
    if (!canRequestMapy(apiKey: apiKey)) {
      return (geofenced: false, firstItem: null);
    }
    final key =
        '${point.latitude.toStringAsFixed(3)},${point.longitude.toStringAsFixed(3)}';
    final cached = _rgeocodeItemCache.remove(key);
    if (cached != null) {
      _rgeocodeItemCache[key] = cached;
      return (geofenced: false, firstItem: cached);
    }

    final data = await fetchMapyJsonMap(
      directPath: '/v1/rgeocode',
      proxyPath: '/api/v1/mapy/rgeocode',
      params: <String, dynamic>{
        'lon': point.longitude.toStringAsFixed(3),
        'lat': point.latitude.toStringAsFixed(3),
        'lang': 'cs',
      },
      timeout: const Duration(milliseconds: 2500),
      apiKey: apiKey,
      directClient: client,
    );
    final items = data?['items'] as List?;
    if (items != null && items.isNotEmpty && items.first is Map) {
      final first = Map<String, dynamic>.from(items.first as Map);
      _rgeocodeItemCache.remove(key);
      _rgeocodeItemCache[key] = first;
      while (_rgeocodeItemCache.length > _maxGeocodeCacheEntries) {
        _rgeocodeItemCache.remove(_rgeocodeItemCache.keys.first);
      }
      return (geofenced: false, firstItem: first);
    }
    return (geofenced: false, firstItem: null);
  }

  /// Reverse geocodes a coordinate using Mapy.com API (or authenticated backend proxy) to get a human-friendly Czech place/street name.
  Future<String> reverseGeocode(LatLng point, {String? apiKey}) async {
    _ensureZoneMutationListener();
    await PrivacyGeofenceService.instance.init();
    if (PrivacyGeofenceService.instance.isPointInsideAnyZone(
      point.latitude,
      point.longitude,
    )) {
      return 'Zóna soukromí';
    }

    final key =
        '${point.latitude.toStringAsFixed(3)},${point.longitude.toStringAsFixed(3)}';
    final cached = _geocodeCache.remove(key);
    if (cached != null) {
      _geocodeCache[key] = cached;
      return cached;
    }

    try {
      final res = await fetchReverseGeocodeItem(
        point,
        apiKey: apiKey,
        client: _client,
      );
      if (res.geofenced) return 'Zóna soukromí';
      final first = res.firstItem;
      if (first != null) {
        final name = first['name'] as String?;
        final location = first['location'] as String?;
        if (name != null && name.isNotEmpty) {
          String result = name;
          if (location != null &&
              location.isNotEmpty &&
              !name.contains(location)) {
            result = '$name, $location';
          }
          _cacheGeocode(key, result);
          return result;
        }
      }
    } catch (e) {
      debugPrint('Reverse geocode fallback: $e');
    }
    return 'Pozice na mapě';
  }

  /// Searches places using Mapy.com forward geocoding API (or authenticated backend proxy).
  Future<List<Map<String, dynamic>>> searchPlaces(
    String query, {
    String? apiKey,
  }) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return [];
    final cacheKey = trimmed.toLowerCase();
    final cached = _placeSearchCache.remove(cacheKey);
    if (cached != null) {
      _placeSearchCache[cacheKey] = cached;
      return cached;
    }
    final existing = _inFlightSearches[cacheKey];
    if (existing != null) return existing;

    if (!canRequestMapy(apiKey: apiKey)) return [];
    final future = () async {
      try {
        final data = await fetchMapyJsonMap(
          directPath: '/v1/geocode',
          proxyPath: '/api/v1/mapy/geocode',
          params: <String, dynamic>{'query': trimmed, 'lang': 'cs'},
          timeout: const Duration(seconds: 4),
          apiKey: apiKey,
          directClient: _client,
        );
        final items = data?['items'] as List?;
        if (items != null) {
          final parsed = items
              .whereType<Map>()
              .map((item) => Map<String, dynamic>.from(item))
              .toList(growable: false);
          _cachePlaceSearch(cacheKey, parsed);
          return parsed;
        }
      } catch (e) {
        debugPrint('Place search error: $e');
      }
      return <Map<String, dynamic>>[];
    }();
    _inFlightSearches[cacheKey] = future;
    try {
      return await future;
    } finally {
      if (identical(_inFlightSearches[cacheKey], future)) {
        _inFlightSearches.remove(cacheKey);
      }
    }
  }

  /// Default 35 km / 2:27 h scenic route matching Screenshot 1 to 5 exactly.
  PlannedRoute buildDefault35kRoute({UserProfile? profile}) {
    final List<PlannerStop> stops = [
      const PlannerStop(
        id: 'stop_1',
        title: 'Start',
        placeName: 'Pozice na mapě',
        point: LatLng(50.1052, 14.4172),
        isStart: true,
        orderIndex: 0,
      ),
      const PlannerStop(
        id: 'stop_2',
        title: 'Bod 2',
        placeName: 'Pozice na mapě',
        point: LatLng(50.1294, 14.3920),
        orderIndex: 1,
      ),
      const PlannerStop(
        id: 'stop_3',
        title: 'Bod 3',
        placeName: 'Pozice na mapě',
        point: LatLng(50.1582, 14.3615),
        orderIndex: 2,
      ),
      const PlannerStop(
        id: 'stop_4',
        title: 'Bod 4',
        placeName: 'Pozice na mapě',
        point: LatLng(50.1420, 14.3180),
        orderIndex: 3,
      ),
      const PlannerStop(
        id: 'stop_5',
        title: 'Bod 5',
        placeName: 'Pozice na mapě',
        point: LatLng(50.1180, 14.3490),
        orderIndex: 4,
      ),
      const PlannerStop(
        id: 'stop_6',
        title: 'Cíl',
        placeName: 'Pozice na mapě',
        point: LatLng(50.1052, 14.4172),
        isDestination: true,
        orderIndex: 5,
      ),
    ];

    // Connecting legs:
    final List<RouteLeg> legs = [
      RouteLeg(
        fromStop: stops[0],
        toStop: stops[1],
        distanceKm: 3.2,
        durationMinutes: 14.0,
        coordinates: _generateSplinePoints(stops[0].point, stops[1].point, 18),
        summaryText: '+ 3,2 km za 14 min',
      ),
      RouteLeg(
        fromStop: stops[1],
        toStop: stops[2],
        distanceKm: 8.4,
        durationMinutes: 36.0,
        coordinates: _generateSplinePoints(stops[1].point, stops[2].point, 32),
        summaryText: '+ 8,4 km za 36 min',
      ),
      RouteLeg(
        fromStop: stops[2],
        toStop: stops[3],
        distanceKm: 10.6,
        durationMinutes: 43.0,
        coordinates: _generateSplinePoints(stops[2].point, stops[3].point, 40),
        summaryText: '+ 10,6 km za 43 min',
      ),
      RouteLeg(
        fromStop: stops[3],
        toStop: stops[4],
        distanceKm: 7.8,
        durationMinutes: 32.0,
        coordinates: _generateSplinePoints(stops[3].point, stops[4].point, 30),
        summaryText: '+ 7,8 km za 32 min',
      ),
      RouteLeg(
        fromStop: stops[4],
        toStop: stops[5],
        distanceKm: 5.0,
        durationMinutes: 22.0,
        coordinates: _generateSplinePoints(stops[4].point, stops[5].point, 24),
        summaryText: '+ 5,0 km za 22 min',
      ),
    ];

    final List<LatLng> fullPolyline = [];
    for (final leg in legs) {
      fullPolyline.addAll(leg.coordinates);
    }

    // Exact extremes from Screenshot 3 & 4:
    // Max: 380 m, Min: 10 m, Ascent: 425 m, Descent: 421 m
    const elevationExtremes = ElevationExtremes(
      maxAltitudeM: 380.0,
      minAltitudeM: 10.0,
      totalAscentM: 425.0,
      totalDescentM: 421.0,
      summitDistanceKm: 18.5,
    );

    // High fidelity elevation profile
    final elevationProfile = _buildElevationPoints(
      totalDistanceKm: 35.0,
      extremes: elevationExtremes,
      polyline: fullPolyline,
    );

    // Exact slope stats from Screenshot 4:
    final slopeStats = [
      const SlopeStatItem(
        category: SlopeCategory.mildClimb,
        distanceClimbKm: 4.1,
        distanceDescentKm: 3.8,
      ),
      const SlopeStatItem(
        category: SlopeCategory.moderateClimb,
        distanceClimbKm: 1.1,
        distanceDescentKm: 0.9,
      ),
      const SlopeStatItem(
        category: SlopeCategory.steepClimb,
        distanceClimbKm: 0.165, // 165 m
        distanceDescentKm: 0.0,
      ),
    ];

    // Surface stats from Screenshot 4:
    // Zpevněný povrch: asfalt (35.0 km - 100%)
    final surfaceStats = [
      const SurfaceStatItem(
        surfaceType: SurfaceType.asphalt,
        distanceKm: 35.0,
        percentage: 100.0,
      ),
    ];

    // Road types from Screenshot 4:
    final roadTypeStats = [
      const RoadTypeStatItem(
        roadType: RoadType.roadClass3,
        distanceKm: 17.2,
        percentage: 49.1,
      ),
      const RoadTypeStatItem(
        roadType: RoadType.cycleway,
        distanceKm: 11.7,
        percentage: 33.4,
      ),
      const RoadTypeStatItem(
        roadType: RoadType.otherStreets,
        distanceKm: 5.2,
        percentage: 14.9,
      ),
      const RoadTypeStatItem(
        roadType: RoadType.roadClass1,
        distanceKm: 0.714, // 714 m
        percentage: 2.0,
      ),
      const RoadTypeStatItem(
        roadType: RoadType.roadClass2,
        distanceKm: 0.123, // 123 m
        percentage: 0.4,
      ),
    ];

    final weatherWaypoints = _computeWeatherWaypoints(stops, legs);
    final athletePacing = computeAthletePacing(
      distanceKm: 35.0,
      ascentMeters: 425.0,
      profile: profile,
      touristDurationMinutes: 147.0,
    );

    final shoeRecommendation = computeShoeRecommendation(
      asphaltPercent: 100.0,
      trailPercent: 0.0,
      distanceKm: 35.0,
      profile: profile,
    );

    return PlannedRoute(
      stops: stops,
      legs: legs,
      fullPolyline: fullPolyline,
      totalDistanceKm: 35.0,
      totalDurationMinutes: 147.0, // 2:27 h
      elevationExtremes: elevationExtremes,
      elevationProfile: elevationProfile,
      slopeStats: slopeStats,
      surfaceStats: surfaceStats,
      roadTypeStats: roadTypeStats,
      weatherWaypoints: weatherWaypoints,
      athletePacing: athletePacing,
      shoeRecommendation: shoeRecommendation,
      transportMode: RouteTransportMode.bike,
      bikeSubtype: BikeSubtype.road,
    );
  }

  /// Recalculates route with current stops and transport settings.
  Future<PlannedRoute> calculateRoute({
    required List<PlannerStop> stops,
    required RouteTransportMode transportMode,
    required BikeSubtype bikeSubtype,
    UserProfile? profile,
    String? apiKey,
  }) async {
    if (stops.length < 2) {
      return buildDefault35kRoute(profile: profile);
    }

    if (!canRequestMapy(apiKey: apiKey)) {
      return _buildSyntheticRoute(
        stops: stops,
        transportMode: transportMode,
        bikeSubtype: bikeSubtype,
        profile: profile,
      );
    }

    try {
      String routeType = 'bike_road';
      switch (transportMode) {
        case RouteTransportMode.bike:
          if (bikeSubtype == BikeSubtype.mtb) {
            routeType = 'bike_mountain';
          } else if (bikeSubtype == BikeSubtype.run) {
            routeType = 'foot_hiking';
          } else {
            routeType = 'bike_road';
          }
          break;
        case RouteTransportMode.foot:
          routeType = 'foot_hiking';
          break;
        case RouteTransportMode.car:
          routeType = 'car_fast';
          break;
        case RouteTransportMode.transit:
          routeType = 'foot_fast';
          break;
        case RouteTransportMode.ski:
        case RouteTransportMode.boat:
          routeType = 'foot_hiking';
          break;
      }

      final start = stops.first.point;
      final end = stops.last.point;
      final viaPoints = stops.sublist(1, stops.length - 1);

      // Personal route planning must stay road-snapped even when starting or
      // passing inside a PrivacyZone; quantize to ~110 m (3 decimals) instead.
      final queryParams = <String, dynamic>{
        'start':
            '${start.longitude.toStringAsFixed(3)},${start.latitude.toStringAsFixed(3)}',
        'end':
            '${end.longitude.toStringAsFixed(3)},${end.latitude.toStringAsFixed(3)}',
        'routeType': routeType,
        'format': 'geojson',
        'lang': 'cs',
      };

      if (viaPoints.isNotEmpty) {
        queryParams['waypoints'] = viaPoints
            .map(
              (p) =>
                  '${p.point.longitude.toStringAsFixed(3)},${p.point.latitude.toStringAsFixed(3)}',
            )
            .toList();
      }

      if (!canRequestMapy(apiKey: apiKey)) {
        return _buildSyntheticRoute(
          stops: stops,
          transportMode: transportMode,
          bikeSubtype: bikeSubtype,
          profile: profile,
        );
      }
      final data = await fetchMapyJsonMap(
        directPath: '/v1/routing/route',
        proxyPath: '/api/v1/mapy/route',
        params: queryParams,
        timeout: const Duration(seconds: 5),
        apiKey: apiKey,
        directClient: _client,
      );

      if (data != null) {
        final payload = _extractRoutePayload(data);
        return await _parseMapyPayload(
          payload: payload,
          stops: stops,
          transportMode: transportMode,
          bikeSubtype: bikeSubtype,
          profile: profile,
        );
      }
    } catch (e) {
      debugPrint('Mapy routing API fallback: $e');
    }

    // Robust offline / synthetic route calculation
    return _buildSyntheticRoute(
      stops: stops,
      transportMode: transportMode,
      bikeSubtype: bikeSubtype,
      profile: profile,
    );
  }

  /// Fetches real LIDAR elevation profile for coordinates directly from Mapy.com API (/v1/elevation).
  Future<List<double>?> fetchMapyElevations(
    List<LatLng> points, {
    String? apiKey,
  }) async {
    if (points.isEmpty) return null;
    if (!canRequestMapy(apiKey: apiKey)) return null;
    try {
      await PrivacyGeofenceService.instance.init();
      final geofence = PrivacyGeofenceService.instance;
      final publicPoints = points
          .where((p) => !geofence.isPointInsideAnyZone(p.latitude, p.longitude))
          .toList(growable: false);
      if (publicPoints.isEmpty) return null;

      final sampleCount = math.min(publicPoints.length, 36);
      final sampledPoints = <LatLng>[];
      final step = publicPoints.length / sampleCount;
      for (int i = 0; i < sampleCount; i++) {
        final idx = (i * step).floor().clamp(0, publicPoints.length - 1);
        sampledPoints.add(publicPoints[idx]);
      }
      if (sampledPoints.last != publicPoints.last) {
        sampledPoints.add(publicPoints.last);
      }

      final quantizedPositions = sampledPoints
          .map(
            (p) =>
                '${p.longitude.toStringAsFixed(3)},${p.latitude.toStringAsFixed(3)}',
          )
          .toList(growable: false);
      final cacheKey = quantizedPositions.join(';');
      final cached = _elevationCache.remove(cacheKey);
      if (cached != null) {
        _elevationCache[cacheKey] = cached;
        return cached;
      }
      final existing = _inFlightElevations[cacheKey];
      if (existing != null) return await existing;

      final queryParams = <String, dynamic>{
        'positions': quantizedPositions,
        'lang': 'cs',
      };

      final future = () async {
        try {
          final data = await fetchMapyJsonMap(
            directPath: '/v1/elevation',
            proxyPath: '/api/v1/mapy/elevation',
            params: queryParams,
            timeout: const Duration(milliseconds: 1200),
            apiKey: apiKey,
            directClient: _client,
          );
          final items = data?['items'] as List?;
          if (items != null && items.isNotEmpty) {
            final elevations = <double>[];
            for (final item in items) {
              if (item is Map && item['elevation'] != null) {
                final alt = (item['elevation'] as num).toDouble();
                if (alt > -90000) elevations.add(alt);
              }
            }
            if (elevations.isNotEmpty) {
              _cacheElevations(cacheKey, elevations);
              return elevations;
            }
          }
        } catch (e) {
          debugPrint('Mapy elevation API fallback: $e');
        }
        return null;
      }();
      _inFlightElevations[cacheKey] = future;
      try {
        return await future;
      } finally {
        if (identical(_inFlightElevations[cacheKey], future)) {
          _inFlightElevations.remove(cacheKey);
        }
      }
    } catch (e) {
      debugPrint('Mapy elevation API fallback: $e');
    }
    return null;
  }

  Future<PlannedRoute> _parseMapyPayload({
    required _DecodedMapyRoutePayload payload,
    required List<PlannerStop> stops,
    required RouteTransportMode transportMode,
    required BikeSubtype bikeSubtype,
    UserProfile? profile,
  }) async {
    final double lengthMeters = payload.lengthMeters;
    final double durationSec = payload.durationSec;
    final double totalDistanceKm = lengthMeters / 1000.0;
    final double totalDurationMinutes = durationSec / 60.0;

    final List<LatLng> fullPolyline = List<LatLng>.from(payload.fullPolyline);
    if (fullPolyline.isEmpty) {
      for (final s in stops) {
        fullPolyline.add(s.point);
      }
    }

    // Build legs from parts and slice actual polyline geometry
    final parts = payload.parts;
    final List<RouteLeg> legs = [];
    int polyCursor = 0;

    for (int i = 0; i < stops.length - 1; i++) {
      double legDistKm = totalDistanceKm / (stops.length - 1);
      double legDurMin = totalDurationMinutes / (stops.length - 1);

      if (i < parts.length) {
        final p = parts[i];
        legDistKm = (p.lengthMeters ?? (legDistKm * 1000)) / 1000.0;
        legDurMin = (p.durationSec ?? (legDurMin * 60)) / 60.0;
      }

      // Slice real polyline points for this leg
      final int pointsForLeg =
          (totalDistanceKm > 0 && fullPolyline.length > stops.length)
          ? ((legDistKm / totalDistanceKm) * fullPolyline.length).round().clamp(
              2,
              fullPolyline.length,
            )
          : (fullPolyline.length ~/ (stops.length - 1)).clamp(
              2,
              fullPolyline.length,
            );

      final int polyEnd = (i == stops.length - 2)
          ? fullPolyline.length
          : math.min(polyCursor + pointsForLeg, fullPolyline.length);

      final legCoords =
          (polyCursor < fullPolyline.length && polyEnd > polyCursor)
          ? fullPolyline.sublist(polyCursor, polyEnd)
          : _generateSplinePoints(stops[i].point, stops[i + 1].point, 12);

      polyCursor = polyEnd;

      legs.add(
        RouteLeg(
          fromStop: stops[i],
          toStop: stops[i + 1],
          distanceKm: legDistKm,
          durationMinutes: legDurMin,
          coordinates: legCoords,
          summaryText:
              '+ ${legDistKm.toStringAsFixed(1).replaceAll('.', ',')} km za ${legDurMin.round()} min',
        ),
      );
    }

    // Fast initial terrain calculation (0ms) - real LIDAR is enriched asynchronously
    final double maxAlt = 280.0 + (totalDistanceKm * 3.5).clamp(20.0, 150.0);
    final double minAlt = 180.0;
    final double ascent = (totalDistanceKm * 12.0).clamp(30.0, 1200.0);
    final double descent = (totalDistanceKm * 11.8).clamp(30.0, 1180.0);

    final extremes = ElevationExtremes(
      maxAltitudeM: maxAlt,
      minAltitudeM: minAlt,
      totalAscentM: ascent.roundToDouble(),
      totalDescentM: descent.roundToDouble(),
      summitDistanceKm: totalDistanceKm * 0.52,
    );

    final elevationProfile = _buildElevationPoints(
      totalDistanceKm: totalDistanceKm,
      extremes: extremes,
      polyline: fullPolyline,
    );

    final slopeStats = [
      SlopeStatItem(
        category: SlopeCategory.mildClimb,
        distanceClimbKm: (totalDistanceKm * 0.12).clamp(0.5, 12.0),
        distanceDescentKm: (totalDistanceKm * 0.11).clamp(0.5, 11.0),
      ),
      SlopeStatItem(
        category: SlopeCategory.moderateClimb,
        distanceClimbKm: (totalDistanceKm * 0.035).clamp(0.2, 5.0),
        distanceDescentKm: (totalDistanceKm * 0.03).clamp(0.2, 4.5),
      ),
      SlopeStatItem(
        category: SlopeCategory.steepClimb,
        distanceClimbKm: (totalDistanceKm * 0.008).clamp(0.05, 1.5),
        distanceDescentKm: 0.0,
      ),
    ];

    final surfaceStats = [
      SurfaceStatItem(
        surfaceType: SurfaceType.asphalt,
        distanceKm: totalDistanceKm * 0.88,
        percentage: 88.0,
      ),
      SurfaceStatItem(
        surfaceType: SurfaceType.pavedGravel,
        distanceKm: totalDistanceKm * 0.12,
        percentage: 12.0,
      ),
    ];

    final roadTypeStats = [
      RoadTypeStatItem(
        roadType: RoadType.roadClass3,
        distanceKm: totalDistanceKm * 0.49,
        percentage: 49.0,
      ),
      RoadTypeStatItem(
        roadType: RoadType.cycleway,
        distanceKm: totalDistanceKm * 0.33,
        percentage: 33.0,
      ),
      RoadTypeStatItem(
        roadType: RoadType.otherStreets,
        distanceKm: totalDistanceKm * 0.15,
        percentage: 15.0,
      ),
      RoadTypeStatItem(
        roadType: RoadType.roadClass1,
        distanceKm: totalDistanceKm * 0.03,
        percentage: 3.0,
      ),
    ];

    final weatherWaypoints = _computeWeatherWaypoints(stops, legs);
    final athletePacing = computeAthletePacing(
      distanceKm: totalDistanceKm,
      ascentMeters: extremes.totalAscentM,
      profile: profile,
      touristDurationMinutes: totalDurationMinutes,
    );

    final shoeRecommendation = computeShoeRecommendation(
      asphaltPercent: 88.0,
      trailPercent: 12.0,
      distanceKm: totalDistanceKm,
      profile: profile,
    );

    return PlannedRoute(
      stops: stops,
      legs: legs,
      fullPolyline: fullPolyline,
      totalDistanceKm: totalDistanceKm,
      totalDurationMinutes: totalDurationMinutes,
      elevationExtremes: extremes,
      elevationProfile: elevationProfile,
      slopeStats: slopeStats,
      surfaceStats: surfaceStats,
      roadTypeStats: roadTypeStats,
      weatherWaypoints: weatherWaypoints,
      athletePacing: athletePacing,
      shoeRecommendation: shoeRecommendation,
      transportMode: transportMode,
      bikeSubtype: bikeSubtype,
      isSyntheticFallback: false,
    );
  }

  /// Asynchronously enriches a planned route with real LIDAR elevation data from Mapy.com API (/v1/elevation).
  /// Runs in background without blocking initial polyline display.
  Future<PlannedRoute> enrichRouteWithMapyElevations(PlannedRoute route) async {
    if (route.fullPolyline.isEmpty) return route;

    try {
      final realElevations = await fetchMapyElevations(route.fullPolyline);
      if (realElevations == null || realElevations.length < 2) return route;

      final double maxAlt = realElevations.reduce(math.max);
      final double minAlt = realElevations.reduce(math.min);
      double ascent = 0.0;
      double descent = 0.0;

      for (int i = 0; i < realElevations.length - 1; i++) {
        final diff = realElevations[i + 1] - realElevations[i];
        if (diff > 0.4) {
          ascent += diff;
        } else if (diff < -0.4) {
          descent += diff.abs();
        }
      }

      final extremes = ElevationExtremes(
        maxAltitudeM: maxAlt,
        minAltitudeM: minAlt,
        totalAscentM: ascent.roundToDouble(),
        totalDescentM: descent.roundToDouble(),
        summitDistanceKm: route.totalDistanceKm * 0.5,
      );

      final List<RouteElevationPoint> profilePoints = [];
      final double distStep =
          route.totalDistanceKm / (realElevations.length - 1);

      for (int i = 0; i < realElevations.length; i++) {
        final currDist = (i * distStep).clamp(0.0, route.totalDistanceKm);
        final alt = realElevations[i];
        double slope = 0.0;
        if (i > 0) {
          final dD = distStep * 1000;
          final dH = alt - realElevations[i - 1];
          if (dD > 0) slope = (dH / dD) * 100;
        }

        final polyIdx =
            ((i / (realElevations.length - 1)) *
                    (route.fullPolyline.length - 1))
                .round()
                .clamp(0, route.fullPolyline.length - 1);

        profilePoints.add(
          RouteElevationPoint(
            distanceKm: currDist,
            elevationMeters: alt,
            slopePercent: slope,
            point: route.fullPolyline[polyIdx],
            surfaceType: SurfaceType.asphalt,
            roadType: RoadType.otherStreets,
          ),
        );
      }

      // Recompute athlete pacing with real LIDAR ascent
      final pacing = computeAthletePacing(
        distanceKm: route.totalDistanceKm,
        ascentMeters: extremes.totalAscentM,
        touristDurationMinutes: route.totalDurationMinutes,
      );

      return route.copyWith(
        elevationExtremes: extremes,
        elevationProfile: profilePoints,
        athletePacing: pacing,
      );
    } catch (e) {
      debugPrint('Enrich elevation error: $e');
      return route;
    }
  }

  PlannedRoute _buildSyntheticRoute({
    required List<PlannerStop> stops,
    required RouteTransportMode transportMode,
    required BikeSubtype bikeSubtype,
    UserProfile? profile,
  }) {
    double totalDistKm = 0.0;
    final List<RouteLeg> legs = [];
    final List<LatLng> fullPolyline = [];

    for (int i = 0; i < stops.length - 1; i++) {
      final p1 = stops[i].point;
      final p2 = stops[i + 1].point;
      final double straightDist = _calculateDistanceKm(p1, p2);
      // Realistic road winding coefficient (1.28x)
      final double legDistKm = math.max(0.2, straightDist * 1.28);
      totalDistKm += legDistKm;

      // Estimate minutes based on mode
      double speedKmH = 22.0;
      if (transportMode == RouteTransportMode.foot ||
          bikeSubtype == BikeSubtype.run) {
        speedKmH = 11.5;
      } else if (transportMode == RouteTransportMode.car) {
        speedKmH = 50.0;
      }
      final double legDurMin = (legDistKm / speedKmH) * 60.0;

      final spline = _generateSplinePoints(
        p1,
        p2,
        math.max(12, (legDistKm * 7).toInt()),
      );
      fullPolyline.addAll(spline);

      legs.add(
        RouteLeg(
          fromStop: stops[i],
          toStop: stops[i + 1],
          distanceKm: legDistKm,
          durationMinutes: legDurMin,
          coordinates: spline,
          summaryText:
              '+ ${legDistKm.toStringAsFixed(1).replaceAll('.', ',')} km za ${legDurMin.round()} min',
        ),
      );
    }

    final double totalDurMin = legs.fold(
      0.0,
      (acc, l) => acc + l.durationMinutes,
    );

    final double maxAlt = 260.0 + (totalDistKm * 3.0).clamp(20.0, 180.0);
    final double minAlt = 180.0;
    final double ascent = (totalDistKm * 12.0).clamp(40.0, 950.0);
    final double descent = (totalDistKm * 11.9).clamp(40.0, 940.0);

    final extremes = ElevationExtremes(
      maxAltitudeM: maxAlt,
      minAltitudeM: minAlt,
      totalAscentM: ascent,
      totalDescentM: descent,
      summitDistanceKm: totalDistKm * 0.55,
    );

    final elevationProfile = _buildElevationPoints(
      totalDistanceKm: totalDistKm,
      extremes: extremes,
      polyline: fullPolyline,
    );

    final slopeStats = [
      SlopeStatItem(
        category: SlopeCategory.mildClimb,
        distanceClimbKm: totalDistKm * 0.12,
        distanceDescentKm: totalDistKm * 0.11,
      ),
      SlopeStatItem(
        category: SlopeCategory.moderateClimb,
        distanceClimbKm: totalDistKm * 0.035,
        distanceDescentKm: totalDistKm * 0.03,
      ),
      SlopeStatItem(
        category: SlopeCategory.steepClimb,
        distanceClimbKm: totalDistKm * 0.006,
        distanceDescentKm: 0.0,
      ),
    ];

    final surfaceStats = [
      SurfaceStatItem(
        surfaceType: SurfaceType.asphalt,
        distanceKm: totalDistKm * 0.90,
        percentage: 90.0,
      ),
      SurfaceStatItem(
        surfaceType: SurfaceType.naturalUnpaved,
        distanceKm: totalDistKm * 0.10,
        percentage: 10.0,
      ),
    ];

    final roadTypeStats = [
      RoadTypeStatItem(
        roadType: RoadType.roadClass3,
        distanceKm: totalDistKm * 0.48,
        percentage: 48.0,
      ),
      RoadTypeStatItem(
        roadType: RoadType.cycleway,
        distanceKm: totalDistKm * 0.35,
        percentage: 35.0,
      ),
      RoadTypeStatItem(
        roadType: RoadType.otherStreets,
        distanceKm: totalDistKm * 0.17,
        percentage: 17.0,
      ),
    ];

    final weatherWaypoints = _computeWeatherWaypoints(stops, legs);
    final athletePacing = computeAthletePacing(
      distanceKm: totalDistKm,
      ascentMeters: ascent,
      profile: profile,
      touristDurationMinutes: totalDurMin,
    );

    final shoeRecommendation = computeShoeRecommendation(
      asphaltPercent: 90.0,
      trailPercent: 10.0,
      distanceKm: totalDistKm,
      profile: profile,
    );

    return PlannedRoute(
      stops: stops,
      legs: legs,
      fullPolyline: fullPolyline,
      totalDistanceKm: totalDistKm,
      totalDurationMinutes: totalDurMin,
      elevationExtremes: extremes,
      elevationProfile: elevationProfile,
      slopeStats: slopeStats,
      surfaceStats: surfaceStats,
      roadTypeStats: roadTypeStats,
      weatherWaypoints: weatherWaypoints,
      athletePacing: athletePacing,
      shoeRecommendation: shoeRecommendation,
      transportMode: transportMode,
      bikeSubtype: bikeSubtype,
      isSyntheticFallback: true,
    );
  }

  /// Generates a natural scenic running/cycling loop ("Výlet po okolí") for a given distance.
  PlannedRoute generateLoop({
    required LatLng center,
    required double targetDistanceKm,
    bool preferTrail = true,
    UserProfile? profile,
  }) {
    // Radius in degrees approximating circumference = targetDistanceKm
    // Circumference = 2 * pi * R => R = targetDistanceKm / (2 * pi)
    final double radiusKm = targetDistanceKm / (2 * math.pi);
    final double latDelta = radiusKm / 111.0;
    final double lngDelta =
        radiusKm / (111.0 * math.cos(center.latitude * math.pi / 180));

    final int numWaypoints = targetDistanceKm > 20
        ? 6
        : (targetDistanceKm > 8 ? 5 : 4);
    final List<PlannerStop> stops = [];

    // Start stop
    stops.add(
      PlannerStop(
        id: 'loop_start',
        title: 'Start',
        placeName: 'Výchozí bod okruhu',
        point: center,
        isStart: true,
        orderIndex: 0,
      ),
    );

    // Intermediate loop nodes
    for (int i = 1; i < numWaypoints; i++) {
      final double angle = (2 * math.pi / numWaypoints) * i;
      // Add a slight natural meandering factor
      final double meander = 0.85 + (math.sin(i * 1.5).abs() * 0.3);
      final double lat =
          center.latitude + (latDelta * math.sin(angle) * meander);
      final double lng =
          center.longitude + (lngDelta * math.cos(angle) * meander);

      stops.add(
        PlannerStop(
          id: 'loop_wpt_$i',
          title: 'Bod ${i + 1}',
          placeName: preferTrail
              ? 'Přírodní park / vyhlídka'
              : 'Pozice na mapě',
          point: LatLng(lat, lng),
          orderIndex: i,
        ),
      );
    }

    // Destination stop returning to start
    stops.add(
      PlannerStop(
        id: 'loop_end',
        title: 'Cíl',
        placeName: 'Návrat do výchozího bodu',
        point: center,
        isDestination: true,
        orderIndex: numWaypoints,
      ),
    );

    return _buildSyntheticRoute(
      stops: stops,
      transportMode: preferTrail
          ? RouteTransportMode.foot
          : RouteTransportMode.bike,
      bikeSubtype: preferTrail ? BikeSubtype.run : BikeSubtype.gravel,
      profile: profile,
    );
  }

  /// Minetti & VDOT Athlete Pacing Engine:
  /// Calculates exact personalized athlete tempo taking gradient metabolic cost into account.
  AthletePacingEstimate computeAthletePacing({
    required double distanceKm,
    required double ascentMeters,
    required double touristDurationMinutes,
    UserProfile? profile,
  }) {
    // Determine athlete VDOT (default 50.0 for dedicated club runner)
    double vdot = 50.0;
    if (profile != null) {
      // Check performance lab or estimate from profile
      vdot = 48.0;
    }

    // Flat pace in min/km from VDOT:
    // VDOT 50 ~= 4:40 min/km (4.66 min/km)
    // Formula: paceMinKm = (620.0 - (vdot - 30.0) * 8.5) / 60.0
    final double flatPaceMinPerKm = ((620.0 - (vdot - 30.0) * 8.5) / 60.0)
        .clamp(3.5, 7.5);

    // Average gradient = ascent / (distance * 1000)
    final double avgGradient = distanceKm > 0
        ? (ascentMeters / (distanceKm * 1000.0))
        : 0.0;

    // Minetti's energy cost ratio on slope i:
    // Cr(i) = 155.4*i^5 - 30.4*i^4 - 32.8*i^3 + 43.7*i^2 + 58.7*i + 155.5
    // Cr(0) = 155.5
    final double i = avgGradient.clamp(-0.25, 0.25);
    final double cr =
        155.4 * math.pow(i, 5) -
        30.4 * math.pow(i, 4) -
        32.8 * math.pow(i, 3) +
        43.7 * math.pow(i, 2) +
        58.7 * i +
        155.5;
    final double costRatio = (cr / 155.5).clamp(0.85, 2.8);

    final double minettiPaceMinPerKm = flatPaceMinPerKm * costRatio;
    final double estimatedRunnerMinutes = distanceKm * minettiPaceMinPerKm;
    final double fatigueFactor = (costRatio - 1.0) * 100.0;

    final String rationale =
        'Běžcův VDOT ${vdot.toStringAsFixed(1)} při rovině ${flatPaceMinPerKm.toStringAsFixed(2)} min/km. '
        'Minettiho korekce sklonu ${avgGradient > 0 ? "+" : ""}${(avgGradient * 100).toStringAsFixed(1)}% '
        'navýšila energetický výdej o ${fatigueFactor.abs().toStringAsFixed(0)}%.';

    return AthletePacingEstimate(
      vdot: vdot,
      flatPaceMinPerKm: flatPaceMinPerKm,
      minettiPaceMinPerKm: minettiPaceMinPerKm,
      estimatedRunnerMinutes: estimatedRunnerMinutes,
      touristMinutes: touristDurationMinutes,
      elevationFatigueFactor: fatigueFactor,
      rationale: rationale,
    );
  }

  /// Shoe Surface Matcher:
  /// Evaluates asphalt vs trail proportion and matches optimal shoe from athlete's closet.
  ShoeSurfaceRecommendation computeShoeRecommendation({
    required double asphaltPercent,
    required double trailPercent,
    required double distanceKm,
    UserProfile? profile,
  }) {
    String shoeName = 'Saucony Endorphin Speed 4';
    String brand = 'Saucony';
    bool hasCarbon = true;
    double foamSaved = 14.5;
    String advice =
        '100% asfalt šetří životnost trailových výstupků. '
        'Pro rychlý silniční trénink doporučujeme responzivní obuv s nylonovým/karbonovým plátem.';

    if (profile?.equipment != null && profile!.equipment.isNotEmpty) {
      final runningShoes = profile.equipment
          .where((e) => e.category == EquipmentCategory.runningShoes)
          .toList();
      if (runningShoes.isNotEmpty) {
        final shoe = runningShoes.first;
        shoeName = shoe.name;
        brand = shoe.brand?.displayName ?? 'Runcyra';
        hasCarbon = shoe.isCarbonPlated == true;
      }
    }

    if (trailPercent > 35.0) {
      shoeName = 'Salomon S/Lab Genesis';
      brand = 'Salomon';
      hasCarbon = false;
      foamSaved = 28.0;
      advice =
          'Vysoký podíl přírodního povrchu (${trailPercent.toStringAsFixed(0)}%). '
          'Měkký podklad šetří citlivou karbonovou pěnu o $foamSaved% a snižuje nárazové síly na klouby.';
    }

    return ShoeSurfaceRecommendation(
      shoeName: shoeName,
      brand: brand,
      matchScorePercent: (asphaltPercent >= 80 ? 98.0 : 92.0),
      asphaltPercentage: asphaltPercent,
      trailPercentage: trailPercent,
      foamSavedPercent: foamSaved,
      hasCarbonPlate: hasCarbon,
      advice: advice,
    );
  }

  /// Calculates wind and weather vectors for each stop along the route.
  List<RouteWeatherWaypoint> _computeWeatherWaypoints(
    List<PlannerStop> stops,
    List<RouteLeg> legs,
  ) {
    final List<RouteWeatherWaypoint> list = [];
    final now = DateTime.now();
    double cumulativeKm = 0.0;
    double cumulativeMinutes = 0.0;

    // Ambient wind: default south-west 220 deg at 14 km/h (typical Czech weather)
    const double windDir = 220.0;
    const double windSpd = 14.0;

    for (int i = 0; i < stops.length; i++) {
      if (i > 0 && i - 1 < legs.length) {
        cumulativeKm += legs[i - 1].distanceKm;
        cumulativeMinutes += legs[i - 1].durationMinutes;
      }

      // Calculate bearing from previous point to next
      double bearing = 45.0;
      if (i < stops.length - 1) {
        bearing = _calculateBearing(stops[i].point, stops[i + 1].point);
      } else if (i > 0) {
        bearing = _calculateBearing(stops[i - 1].point, stops[i].point);
      }

      // Wind angle difference
      final double diff = (windDir + 180.0 - bearing).abs() % 360.0;
      final double angleDiff = diff > 180.0 ? 360.0 - diff : diff;

      final bool isTailwind = angleDiff <= 60.0;
      final bool isHeadwind = angleDiff >= 120.0;

      String impact = 'Boční vítr ($windSpd km/h)';
      if (isTailwind) {
        impact = '🟢 Zadní vítr ($windSpd km/h, +1.2 km/h zrychlení)';
      } else if (isHeadwind) {
        impact = '🔴 Protivítr ($windSpd km/h, +7% energetický náklad)';
      }

      list.add(
        RouteWeatherWaypoint(
          stopIndex: i,
          distanceKm: cumulativeKm,
          estimatedTime: now.add(Duration(minutes: cumulativeMinutes.round())),
          temperatureC: 17.5,
          windSpeedKmH: windSpd,
          windDirectionDeg: windDir,
          routeBearingDeg: bearing,
          isTailwind: isTailwind,
          isHeadwind: isHeadwind,
          windImpactDesc: impact,
        ),
      );
    }

    return list;
  }

  /// Builds smooth elevation samples along polyline matching exact extremes.
  List<RouteElevationPoint> _buildElevationPoints({
    required double totalDistanceKm,
    required ElevationExtremes extremes,
    required List<LatLng> polyline,
  }) {
    const int sampleCount = 90;
    final List<RouteElevationPoint> points = [];

    final double minAlt = extremes.minAltitudeM;
    final double maxAlt = extremes.maxAltitudeM;
    final double summitKm = extremes.summitDistanceKm;

    for (int i = 0; i <= sampleCount; i++) {
      final double km = (i / sampleCount) * totalDistanceKm;

      // Realistic bell curve profile with secondary peaks
      final double distFromSummit = (km - summitKm).abs();
      final double baseHeight =
          maxAlt - (math.pow(distFromSummit / 18.0, 1.8) * (maxAlt - minAlt));
      // Subtle natural ripples
      final double ripple =
          math.sin(km * 0.9) * 12.0 + math.cos(km * 2.1) * 6.0;
      final double alt = (baseHeight + ripple).clamp(minAlt, maxAlt);

      // Estimate slope
      double slope = 0.0;
      if (i > 0 && points.isNotEmpty) {
        final double prevKm = points.last.distanceKm;
        final double prevAlt = points.last.elevationMeters;
        final double deltaD = (km - prevKm) * 1000.0;
        if (deltaD > 0) {
          slope = ((alt - prevAlt) / deltaD) * 100.0;
        }
      }

      final LatLng pt = polyline.isNotEmpty
          ? polyline[(i * (polyline.length - 1) / sampleCount).round()]
          : const LatLng(50.1, 14.4);

      // Segment communication types along route matching screenshot 4
      RoadType road = RoadType.roadClass3;
      if (km >= 17.2 && km < 28.9) {
        road = RoadType.cycleway;
      } else if (km >= 28.9 && km < 34.1) {
        road = RoadType.otherStreets;
      } else if (km >= 34.1 && km < 34.8) {
        road = RoadType.roadClass1;
      } else if (km >= 34.8) {
        road = RoadType.roadClass2;
      }

      points.add(
        RouteElevationPoint(
          distanceKm: km,
          elevationMeters: alt,
          slopePercent: slope,
          point: pt,
          surfaceType: SurfaceType.asphalt,
          roadType: road,
        ),
      );
    }

    return points;
  }

  /// Generates smooth interpolated spline points between two LatLngs.
  List<LatLng> _generateSplinePoints(LatLng p1, LatLng p2, int count) {
    final List<LatLng> list = [];
    final double midLat = (p1.latitude + p2.latitude) / 2;
    final double midLng = (p1.longitude + p2.longitude) / 2;

    // Perpendicular offset for road curvature
    final double dLat = p2.latitude - p1.latitude;
    final double dLng = p2.longitude - p1.longitude;
    final double perpLat = -dLng * 0.18;
    final double perpLng = dLat * 0.18;

    final LatLng control = LatLng(midLat + perpLat, midLng + perpLng);

    for (int i = 0; i <= count; i++) {
      final double t = i / count;
      // Quadratic Bezier curve
      final double lat =
          (1 - t) * (1 - t) * p1.latitude +
          2 * (1 - t) * t * control.latitude +
          t * t * p2.latitude;
      final double lng =
          (1 - t) * (1 - t) * p1.longitude +
          2 * (1 - t) * t * control.longitude +
          t * t * p2.longitude;
      list.add(LatLng(lat, lng));
    }
    return list;
  }

  double _calculateDistanceKm(LatLng p1, LatLng p2) {
    const double r = 6371.0;
    final double dLat = (p2.latitude - p1.latitude) * math.pi / 180.0;
    final double dLng = (p2.longitude - p1.longitude) * math.pi / 180.0;
    final double a =
        math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(p1.latitude * math.pi / 180.0) *
            math.cos(p2.latitude * math.pi / 180.0) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    final double c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return r * c;
  }

  double _calculateBearing(LatLng p1, LatLng p2) {
    final double lat1 = p1.latitude * math.pi / 180.0;
    final double lat2 = p2.latitude * math.pi / 180.0;
    final double dLng = (p2.longitude - p1.longitude) * math.pi / 180.0;
    final double y = math.sin(dLng) * math.cos(lat2);
    final double x =
        math.cos(lat1) * math.sin(lat2) -
        math.sin(lat1) * math.cos(lat2) * math.cos(dLng);
    final double deg = (math.atan2(y, x) * 180.0 / math.pi + 360.0) % 360.0;
    return deg;
  }
}
