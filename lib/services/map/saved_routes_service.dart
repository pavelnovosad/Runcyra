import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart' as ll;
import 'package:xml/xml.dart';

import '../../models/training_session.dart';
import '../privacy/privacy_geofence_service.dart';
import '../security/secure_storage_service.dart';

@immutable
class SavedRoute {
  const SavedRoute({
    required this.id,
    required this.name,
    required this.distanceKm,
    required this.elevationGainMeters,
    required this.activityType,
    required this.savedAt,
    required this.source,
    required this.points,
  });

  static const int maxPersistedPoints = 2000;

  final String id;
  final String name;
  final double distanceKm;
  final double elevationGainMeters;
  final ActivityType activityType;
  final DateTime savedAt;
  final String source; // 'planner' | 'shoewise' | 'gpx'
  final List<LatLng> points;

  SavedRoute compact() {
    final compacted = downsamplePoints(points, maxPersistedPoints);
    if (compacted.length == points.length) return this;
    return SavedRoute(
      id: id,
      name: name,
      distanceKm: distanceKm,
      elevationGainMeters: elevationGainMeters,
      activityType: activityType,
      savedAt: savedAt,
      source: source,
      points: compacted,
    );
  }

  Map<String, dynamic> toJson() {
    final compactPoints = downsamplePoints(points, maxPersistedPoints);
    return <String, dynamic>{
      'id': id,
      'name': name,
      'distanceKm': distanceKm,
      'elevationGainMeters': elevationGainMeters,
      'activityType': activityType.storageKey,
      'savedAt': savedAt.toIso8601String(),
      'source': source,
      'points': compactPoints
          .map((p) => <double>[p.latitude, p.longitude])
          .toList(growable: false),
    };
  }

  static SavedRoute? tryFromJson(Map<String, dynamic> json) {
    try {
      final id = (json['id'] as String?)?.trim();
      final name = (json['name'] as String?)?.trim();
      if (id == null || id.isEmpty || name == null || name.isEmpty) {
        return null;
      }

      final rawPoints = json['points'] as List<dynamic>? ?? const <dynamic>[];
      final parsedPoints = <LatLng>[];
      for (final item in rawPoints) {
        if (item is List && item.length >= 2) {
          final lat = (item[0] as num?)?.toDouble();
          final lon = (item[1] as num?)?.toDouble();
          if (lat != null && lon != null && lat.isFinite && lon.isFinite) {
            parsedPoints.add(LatLng(latitude: lat, longitude: lon));
          }
        } else if (item is Map) {
          final lat = (item['latitude'] as num?)?.toDouble();
          final lon = (item['longitude'] as num?)?.toDouble();
          if (lat != null && lon != null && lat.isFinite && lon.isFinite) {
            parsedPoints.add(LatLng(latitude: lat, longitude: lon));
          }
        }
      }
      if (parsedPoints.length < 2) return null;

      final distanceKm =
          (json['distanceKm'] as num?)?.toDouble() ??
          SavedRoutesService.computeDistanceKm(parsedPoints);
      final elevationGainMeters =
          (json['elevationGainMeters'] as num?)?.toDouble() ?? 0.0;
      final savedAt =
          DateTime.tryParse(json['savedAt']?.toString() ?? '') ??
          DateTime.now();
      final source = (json['source'] as String?)?.trim();

      return SavedRoute(
        id: id,
        name: name,
        distanceKm: math.max(0.0, distanceKm),
        elevationGainMeters: math.max(0.0, elevationGainMeters),
        activityType: ActivityTypeX.fromString(json['activityType'] as String?),
        savedAt: savedAt,
        source: (source != null && source.isNotEmpty) ? source : 'planner',
        points: List<LatLng>.unmodifiable(parsedPoints),
      );
    } catch (_) {
      return null;
    }
  }

  static List<LatLng> downsamplePoints(List<LatLng> input, int maxPoints) {
    if (input.length <= maxPoints) return input;
    if (maxPoints < 2) return input.take(2).toList(growable: false);
    final result = <LatLng>[];
    final step = (input.length - 1) / (maxPoints - 1);
    for (var i = 0; i < maxPoints - 1; i++) {
      final index = (i * step).round().clamp(0, input.length - 1);
      result.add(input[index]);
    }
    result.add(input.last);
    return List<LatLng>.unmodifiable(result);
  }
}

List<SavedRoute> _decodeSavedRoutesIsolate(List<String> rawList) {
  final routes = <SavedRoute>[];
  for (final raw in rawList) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        final parsed = SavedRoute.tryFromJson(
          Map<String, dynamic>.from(decoded),
        );
        if (parsed != null) {
          routes.add(parsed);
        }
      }
    } catch (_) {
      // Skip malformed entries safely.
    }
  }
  routes.sort((a, b) => b.savedAt.compareTo(a.savedAt));
  return routes;
}

List<String> _encodeSavedRoutesIsolate(List<Map<String, dynamic>> payloads) {
  return payloads.map(jsonEncode).toList(growable: false);
}

String _buildGpxXmlIsolate(Map<String, dynamic> payload) {
  final name = payload['name'] as String;
  final savedAtIso = payload['savedAtIso'] as String;
  final coords = payload['points'] as List<dynamic>;

  final builder = XmlBuilder();
  builder.processing('xml', 'version="1.0" encoding="UTF-8"');
  builder.element(
    'gpx',
    attributes: const <String, String>{
      'version': '1.1',
      'creator': 'RUNCYRA',
      'xmlns': 'http://www.topografix.com/GPX/1/1',
    },
    nest: () {
      builder.element(
        'metadata',
        nest: () {
          builder.element('name', nest: name);
          builder.element('time', nest: savedAtIso);
        },
      );
      builder.element(
        'trk',
        nest: () {
          builder.element('name', nest: name);
          builder.element(
            'trkseg',
            nest: () {
              for (final entry in coords) {
                final pair = entry as List<double>;
                builder.element(
                  'trkpt',
                  attributes: <String, String>{
                    'lat': pair[0].toStringAsFixed(6),
                    'lon': pair[1].toStringAsFixed(6),
                  },
                );
              }
            },
          );
        },
      );
    },
  );
  return builder.buildDocument().toXmlString(pretty: true);
}

class SavedRoutesService {
  const SavedRoutesService();

  static const String storageKey = 'runcyra_saved_routes_v1';
  static const int maxSavedRoutes = 50;
  static const int maxGpxBytes = 25 * 1024 * 1024;
  static const int _isolateEncodePointThreshold = 200;

  static List<SavedRoute>? _cachedRoutes;
  static List<String>? _cachedRawList;
  static int _cacheEpoch = 0;

  static int get cacheEpoch => _cacheEpoch;

  static void clearCache() {
    _cacheEpoch++;
    _cachedRoutes = null;
    _cachedRawList = null;
  }

  static bool _rawListsEqual(List<String>? a, List<String> b) {
    if (a == null || a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  static bool _shouldOffloadEncode(List<SavedRoute> routes) {
    if (routes.length >= 2) return true;
    var totalPoints = 0;
    for (final r in routes) {
      totalPoints += r.points.length;
      if (totalPoints >= _isolateEncodePointThreshold) return true;
    }
    return false;
  }

  Future<void> _persistRoutes(
    List<SavedRoute> routes, {
    int? expectedEpoch,
    int? expectedStorageEpoch,
  }) async {
    final epoch = expectedEpoch ?? _cacheEpoch;
    final storageEpoch =
        expectedStorageEpoch ?? SecureStorageService.instance.clearEpoch;
    if (epoch != _cacheEpoch) return;
    final payloads = routes.map((r) => r.toJson()).toList(growable: false);
    final encoded = _shouldOffloadEncode(routes)
        ? await compute(_encodeSavedRoutesIsolate, payloads)
        : _encodeSavedRoutesIsolate(payloads);
    if (epoch != _cacheEpoch) return;
    await SecureStorageService.instance.putAndPurgeLegacy(
      storageKey,
      encoded,
      expectedEpoch: storageEpoch,
    );
    if (epoch != _cacheEpoch) return;
    _cachedRoutes = List<SavedRoute>.unmodifiable(routes);
    _cachedRawList = List<String>.unmodifiable(encoded);
  }

  Future<List<SavedRoute>> loadAll() async {
    try {
      final epoch = _cacheEpoch;
      final rawList =
          await SecureStorageService.instance.getStringListMigrated(
            storageKey,
          ) ??
          const <String>[];
      if (_cachedRoutes != null && _rawListsEqual(_cachedRawList, rawList)) {
        return List<SavedRoute>.from(_cachedRoutes!);
      }
      final routes = rawList.length >= 2
          ? await compute(_decodeSavedRoutesIsolate, rawList)
          : _decodeSavedRoutesIsolate(rawList);
      if (epoch == _cacheEpoch) {
        _cachedRoutes = List<SavedRoute>.unmodifiable(routes);
        _cachedRawList = List<String>.unmodifiable(rawList);
      }
      return List<SavedRoute>.from(routes);
    } catch (e) {
      debugPrint('[SavedRoutesService] loadAll error: $e');
      return const <SavedRoute>[];
    }
  }

  Future<SavedRoute> save(SavedRoute route) async {
    final epoch = _cacheEpoch;
    final storageEpoch = SecureStorageService.instance.clearEpoch;
    final compactRoute = route.compact();
    final existing = await loadAll();
    if (epoch != _cacheEpoch) return compactRoute;
    final updated = <SavedRoute>[
      compactRoute,
      ...existing.where((item) => item.id != compactRoute.id),
    ];
    final capped = updated.take(maxSavedRoutes).toList(growable: false);
    await _persistRoutes(
      capped,
      expectedEpoch: epoch,
      expectedStorageEpoch: storageEpoch,
    );
    return compactRoute;
  }

  Future<void> delete(String id) async {
    final epoch = _cacheEpoch;
    final storageEpoch = SecureStorageService.instance.clearEpoch;
    final existing = await loadAll();
    if (epoch != _cacheEpoch) return;
    final remaining = existing
        .where((item) => item.id != id)
        .toList(growable: false);
    await _persistRoutes(
      remaining,
      expectedEpoch: epoch,
      expectedStorageEpoch: storageEpoch,
    );
  }

  Future<SavedRoute?> rename(String id, String newName) async {
    final trimmed = newName.trim();
    if (trimmed.isEmpty) return null;
    final epoch = _cacheEpoch;
    final storageEpoch = SecureStorageService.instance.clearEpoch;

    final existing = await loadAll();
    if (epoch != _cacheEpoch) return null;
    SavedRoute? updatedRoute;
    final nextList = <SavedRoute>[];
    for (final item in existing) {
      if (item.id == id) {
        updatedRoute = SavedRoute(
          id: item.id,
          name: trimmed,
          distanceKm: item.distanceKm,
          elevationGainMeters: item.elevationGainMeters,
          activityType: item.activityType,
          savedAt: item.savedAt,
          source: item.source,
          points: item.points,
        );
        nextList.add(updatedRoute);
      } else {
        nextList.add(item);
      }
    }
    if (updatedRoute == null) return null;

    await _persistRoutes(
      nextList,
      expectedEpoch: epoch,
      expectedStorageEpoch: storageEpoch,
    );
    return updatedRoute;
  }

  static List<List<double>> _pointsForExport(
    SavedRoute route,
    bool applyPrivacyMask,
  ) {
    final pointsToExport = (applyPrivacyMask && route.points.isNotEmpty)
        ? PrivacyGeofenceService.instance.maskPolylineForExport(
            route.points
                .map((p) => ll.LatLng(p.latitude, p.longitude))
                .toList(growable: false),
          )
        : route.points
              .map((p) => ll.LatLng(p.latitude, p.longitude))
              .toList(growable: false);
    return pointsToExport
        .map((p) => <double>[p.latitude, p.longitude])
        .toList(growable: false);
  }

  static Future<String> toGpxXmlAsync(
    SavedRoute route, {
    bool applyPrivacyMask = true,
  }) async {
    final coords = _pointsForExport(route, applyPrivacyMask);
    final payload = <String, dynamic>{
      'name': route.name,
      'savedAtIso': route.savedAt.toUtc().toIso8601String(),
      'points': coords,
    };
    if (coords.length >= _isolateEncodePointThreshold) {
      return compute(_buildGpxXmlIsolate, payload);
    }
    return _buildGpxXmlIsolate(payload);
  }

  static String toGpxXml(SavedRoute route, {bool applyPrivacyMask = true}) {
    final coords = _pointsForExport(route, applyPrivacyMask);
    return _buildGpxXmlIsolate(<String, dynamic>{
      'name': route.name,
      'savedAtIso': route.savedAt.toUtc().toIso8601String(),
      'points': coords,
    });
  }

  static SavedRoute? parseGpxRoute(
    String xmlContent, {
    String? fallbackName,
    ActivityType activityType = ActivityType.running,
  }) {
    if (xmlContent.length > maxGpxBytes || xmlContent.trim().isEmpty) {
      return null;
    }
    try {
      final document = XmlDocument.parse(xmlContent);
      final rootName = document.rootElement.name.local.toLowerCase();
      if (rootName != 'gpx') return null;

      final trkpts = document.findAllElements('trkpt').toList(growable: false);
      final ptElements = trkpts.isNotEmpty
          ? trkpts
          : document.findAllElements('rtept').toList(growable: false);
      if (ptElements.length < 2) return null;

      final points = <LatLng>[];
      final elevations = <double?>[];
      for (final el in ptElements) {
        final lat = double.tryParse(el.getAttribute('lat') ?? '');
        final lon = double.tryParse(el.getAttribute('lon') ?? '');
        if (lat == null ||
            lon == null ||
            !lat.isFinite ||
            !lon.isFinite ||
            lat < -90 ||
            lat > 90 ||
            lon < -180 ||
            lon > 180) {
          continue;
        }
        points.add(LatLng(latitude: lat, longitude: lon));
        final eleText = el.findElements('ele').firstOrNull?.innerText.trim();
        elevations.add(eleText != null ? double.tryParse(eleText) : null);
      }

      if (points.length < 2) return null;

      String? parsedName;
      for (final candidate in <XmlElement>[
        ...document
            .findAllElements('trk')
            .expand((e) => e.findElements('name')),
        ...document
            .findAllElements('rte')
            .expand((e) => e.findElements('name')),
        ...document
            .findAllElements('metadata')
            .expand((e) => e.findElements('name')),
        ...document.findAllElements('name'),
      ]) {
        final text = candidate.innerText.trim();
        if (text.isNotEmpty) {
          parsedName = text;
          break;
        }
      }

      var elevationGain = 0.0;
      double? prevEle;
      for (final ele in elevations) {
        if (ele == null || !ele.isFinite) continue;
        if (prevEle != null && ele > prevEle) {
          elevationGain += ele - prevEle;
        }
        prevEle = ele;
      }

      final now = DateTime.now();
      return SavedRoute(
        id: 'gpx_${now.microsecondsSinceEpoch}',
        name:
            parsedName ??
            (fallbackName?.trim().isNotEmpty == true
                ? fallbackName!.trim()
                : 'Importovaná GPX trasa'),
        distanceKm: computeDistanceKm(points),
        elevationGainMeters: elevationGain,
        activityType: activityType,
        savedAt: now,
        source: 'gpx',
        points: List<LatLng>.unmodifiable(points),
      );
    } catch (_) {
      return null;
    }
  }

  static double computeDistanceKm(List<LatLng> points) {
    if (points.length < 2) return 0.0;
    var meters = 0.0;
    for (var i = 1; i < points.length; i++) {
      meters += _haversineMeters(
        points[i - 1].latitude,
        points[i - 1].longitude,
        points[i].latitude,
        points[i].longitude,
      );
    }
    return meters / 1000.0;
  }

  static double _haversineMeters(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    const earthRadiusM = 6371000.0;
    final dLat = (lat2 - lat1) * math.pi / 180.0;
    final dLon = (lon2 - lon1) * math.pi / 180.0;
    final rLat1 = lat1 * math.pi / 180.0;
    final rLat2 = lat2 * math.pi / 180.0;

    final a =
        math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(rLat1) *
            math.cos(rLat2) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return earthRadiusM * c;
  }
}
