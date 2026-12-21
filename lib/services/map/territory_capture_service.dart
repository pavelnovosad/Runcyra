import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart' as ll;

import '../../models/map/territory_models.dart';
import '../../models/map_area.dart';
import '../crash_reporting_service.dart';
import '../api/api_client.dart';
import '../api/api_config.dart';
import '../privacy/privacy_geofence_service.dart';
import '../security/secure_storage_service.dart';
import 'map_config.dart';

typedef _TerritoryCaptureState = ({
  List<CapturedTerritory> playerList,
  List<CapturedTerritory> rivalList,
  List<TerritoryBattleEvent> eventsList,
  double totalStolenM2,
  String playerHex,
});

typedef _SingleCaptureComputeInput = ({
  String routeId,
  List<ll.LatLng> points,
  List<List<ll.LatLng>> precomputedLoops,
  TerritoryLeague league,
  double? paceSecPerKm,
  DateTime recordedAt,
  String? customName,
  bool silentEvents,
  _TerritoryCaptureState state,
});

typedef _SingleCaptureComputeOutput = ({
  TerritoryCaptureResult result,
  List<CapturedTerritory> playerList,
  List<CapturedTerritory> rivalList,
  List<TerritoryBattleEvent> eventsList,
  double totalStolenM2,
});

typedef _BatchCaptureItem = ({
  String routeId,
  List<ll.LatLng> points,
  TerritoryLeague league,
  DateTime? recordedAt,
});

typedef _BatchCaptureComputeInput = ({
  List<_BatchCaptureItem> items,
  _TerritoryCaptureState state,
});

typedef _BatchCaptureComputeOutput = ({
  bool hasChanges,
  List<CapturedTerritory> playerList,
  List<CapturedTerritory> rivalList,
  List<TerritoryBattleEvent> eventsList,
  double totalStolenM2,
});

Map<String, dynamic> _decodeZoneJsonMapIsolate(String raw) {
  return jsonDecode(raw) as Map<String, dynamic>;
}

List<CapturedTerritory> _decodeTerritoryListIsolate(String raw) {
  try {
    final decoded = jsonDecode(raw) as List<dynamic>;
    return decoded
        .whereType<Map>()
        .map((e) => CapturedTerritory.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  } catch (_) {
    return [];
  }
}

List<TerritoryBattleEvent> _decodeEventListIsolate(String raw) {
  try {
    final decoded = jsonDecode(raw) as List<dynamic>;
    return decoded
        .whereType<Map>()
        .map((e) => TerritoryBattleEvent.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  } catch (_) {
    return [];
  }
}

String _encodeTerritoryListIsolate(List<CapturedTerritory> items) {
  return jsonEncode(items.map((e) => e.toJson()).toList(growable: false));
}

String _encodeEventListIsolate(List<TerritoryBattleEvent> items) {
  return jsonEncode(
    items.take(60).map((e) => e.toJson()).toList(growable: false),
  );
}

List<List<ll.LatLng>> _extractCapturableLoopsIsolate(List<ll.LatLng> points) {
  return TerritoryCaptureService.extractCapturableLoops(points);
}

_SingleCaptureComputeOutput _applySingleCaptureIsolate(
  _SingleCaptureComputeInput input,
) {
  final playerList = List<CapturedTerritory>.from(input.state.playerList);
  final rivalList = List<CapturedTerritory>.from(input.state.rivalList);
  final eventsList = List<TerritoryBattleEvent>.from(input.state.eventsList);
  double totalStolen = input.state.totalStolenM2;

  final res = TerritoryCaptureService._applyRunCapturePure(
    routeId: input.routeId,
    points: input.points,
    precomputedLoops: input.precomputedLoops,
    league: input.league,
    paceSecPerKm: input.paceSecPerKm,
    recordedAt: input.recordedAt,
    customName: input.customName,
    silentEvents: input.silentEvents,
    playerList: playerList,
    rivalList: rivalList,
    eventsList: eventsList,
    playerHex: input.state.playerHex,
    onStolenDelta: (delta) => totalStolen += delta,
  );

  return (
    result: res,
    playerList: playerList,
    rivalList: rivalList,
    eventsList: eventsList,
    totalStolenM2: totalStolen,
  );
}

_BatchCaptureComputeOutput _applyBatchCaptureIsolate(
  _BatchCaptureComputeInput input,
) {
  final playerList = List<CapturedTerritory>.from(input.state.playerList);
  final rivalList = List<CapturedTerritory>.from(input.state.rivalList);
  final eventsList = List<TerritoryBattleEvent>.from(input.state.eventsList);
  double totalStolen = input.state.totalStolenM2;
  bool anyChanges = false;

  for (final item in input.items) {
    final res = TerritoryCaptureService._applyRunCapturePure(
      routeId: item.routeId,
      points: item.points,
      league: item.league,
      recordedAt: item.recordedAt,
      playerList: playerList,
      rivalList: rivalList,
      eventsList: eventsList,
      playerHex: input.state.playerHex,
      onStolenDelta: (delta) => totalStolen += delta,
    );
    if (res.hasChanges) {
      anyChanges = true;
    }
  }

  return (
    hasChanges: anyChanges,
    playerList: playerList,
    rivalList: rivalList,
    eventsList: eventsList,
    totalStolenM2: totalStolen,
  );
}

class TerritoryCaptureService {
  TerritoryCaptureService._();

  static final TerritoryCaptureService instance = TerritoryCaptureService._();

  static const String _playerTerritoriesKey = 'territory_capture_v1_player';
  static const String _rivalTerritoriesKey = 'territory_capture_v1_rivals';
  static const String _eventsKey = 'territory_capture_v1_events';
  static const String _processedRouteIdsKey = 'territory_capture_v1_processed';
  static const String _playerColorKey = 'territory_capture_v1_color';
  static const String _totalStolenM2Key = 'territory_capture_v1_stolen_m2';
  static const String _rivalsSeedAnchorKey = 'territory_capture_v2_anchor';

  static const ll.Distance _geoDistance = ll.Distance();

  static const int _isolateDecodeThresholdBytes = 4096;
  static const int _isolateEncodeThresholdItems = 10;
  static const int _isolateLoopPointsThreshold = 60;

  List<CapturedTerritory>? _playerCache;
  List<CapturedTerritory>? _rivalCache;
  List<TerritoryBattleEvent>? _eventsCache;
  Set<String>? _processedIdsCache;
  TerritoryColorPreset? _colorCache;
  double? _totalStolenCache;
  Future<void>? _loadFuture;
  static const int _maxZoneNameCacheEntries = 128;
  int _cacheEpoch = 0;
  final Map<String, String> _zoneNameCache = <String, String>{};
  final Map<String, Future<String?>> _inFlightZoneLookups =
      <String, Future<String?>>{};

  void resetCache() {
    _cacheEpoch++;
    _loadFuture = null;
    _playerCache = null;
    _rivalCache = null;
    _eventsCache = null;
    _processedIdsCache = null;
    _colorCache = null;
    _totalStolenCache = null;
    _zoneNameCache.clear();
    _inFlightZoneLookups.clear();
  }

  // ── Geometry Utilities ───────────────────────────────────────────────────

  static double computePolygonAreaM2(List<ll.LatLng> points) {
    if (points.length < 3) return 0.0;

    double cLat = 0.0;
    double cLng = 0.0;
    for (final p in points) {
      cLat += p.latitude;
      cLng += p.longitude;
    }
    cLat /= points.length;
    cLng /= points.length;

    const metersPerDegLat = 111320.0;
    final metersPerDegLng =
        metersPerDegLat *
        math.cos(cLat * math.pi / 180.0).abs().clamp(0.05, 1.0);

    double area = 0.0;
    for (int i = 0; i < points.length; i++) {
      final p1 = points[i];
      final p2 = points[(i + 1) % points.length];
      final x1 = (p1.longitude - cLng) * metersPerDegLng;
      final y1 = (p1.latitude - cLat) * metersPerDegLat;
      final x2 = (p2.longitude - cLng) * metersPerDegLng;
      final y2 = (p2.latitude - cLat) * metersPerDegLat;
      area += x1 * y2 - x2 * y1;
    }
    return area.abs() * 0.5;
  }

  static bool isPointInPolygon(ll.LatLng point, List<ll.LatLng> polygon) {
    if (polygon.length < 3) return false;

    bool inside = false;
    for (int i = 0, j = polygon.length - 1; i < polygon.length; j = i++) {
      final xi = polygon[i].longitude;
      final yi = polygon[i].latitude;
      final xj = polygon[j].longitude;
      final yj = polygon[j].latitude;

      final dy = yj - yi;
      if (dy.abs() < 1e-12) continue;

      final intersects =
          ((yi > point.latitude) != (yj > point.latitude)) &&
          (point.longitude < (xj - xi) * (point.latitude - yi) / dy + xi);
      if (intersects) {
        inside = !inside;
      }
    }
    return inside;
  }

  static List<ll.LatLng> simplifyPolygon(
    List<ll.LatLng> points, {
    int maxPoints = 160,
  }) {
    if (points.length <= maxPoints) {
      return List<ll.LatLng>.from(points, growable: false);
    }
    final result = <ll.LatLng>[];
    final step = (points.length - 1) / (maxPoints - 1);
    for (int i = 0; i < maxPoints - 1; i++) {
      final idx = (i * step).round().clamp(0, points.length - 1);
      result.add(points[idx]);
    }
    result.add(points.last);
    return result;
  }

  static double _computePerimeterMeters(List<ll.LatLng> points) {
    if (points.length < 2) return 0.0;
    double total = 0.0;
    for (int i = 0; i < points.length - 1; i++) {
      total += _geoDistance.as(ll.LengthUnit.Meter, points[i], points[i + 1]);
    }
    return total;
  }

  static ll.LatLng? _segmentIntersectionPoint(
    ll.LatLng a1,
    ll.LatLng a2,
    ll.LatLng b1,
    ll.LatLng b2,
  ) {
    final dxA = a2.longitude - a1.longitude;
    final dyA = a2.latitude - a1.latitude;
    final dxB = b2.longitude - b1.longitude;
    final dyB = b2.latitude - b1.latitude;

    final denom = dxA * dyB - dyA * dxB;
    if (denom.abs() < 1e-14) return null;

    final dxAB = b1.longitude - a1.longitude;
    final dyAB = b1.latitude - a1.latitude;
    final t = (dxAB * dyB - dyAB * dxB) / denom;
    final u = (dxAB * dyA - dyAB * dxA) / denom;

    if (t > 0.0 && t < 1.0 && u > 0.0 && u < 1.0) {
      return ll.LatLng(a1.latitude + t * dyA, a1.longitude + t * dxA);
    }
    return null;
  }

  static List<List<ll.LatLng>> extractCapturableLoops(
    List<ll.LatLng> route, {
    double closeToleranceMeters = 150.0,
    double minAreaM2 = 1500.0,
    double minPerimeterMeters = 200.0,
  }) {
    if (route.length < 4) return const [];

    final perimeter = _computePerimeterMeters(route);
    if (perimeter < minPerimeterMeters) return const [];

    final endToStart = _geoDistance.as(
      ll.LengthUnit.Meter,
      route.first,
      route.last,
    );

    if (endToStart <= closeToleranceMeters) {
      final candidate = simplifyPolygon(route);
      if (computePolygonAreaM2(candidate) >= minAreaM2) {
        return [candidate];
      }
    }

    // Lollipop / figure-8 self-intersection loop extraction
    final thinned = simplifyPolygon(route, maxPoints: 200);
    final extracted = <({List<ll.LatLng> poly, double area})>[];

    for (int i = 0; i < thinned.length - 3; i++) {
      for (int j = i + 2; j < thinned.length - 1; j++) {
        if (i == 0 && j == thinned.length - 2) continue;

        final ix = _segmentIntersectionPoint(
          thinned[i],
          thinned[i + 1],
          thinned[j],
          thinned[j + 1],
        );
        if (ix == null) continue;

        final sub = <ll.LatLng>[ix, ...thinned.sublist(i + 1, j + 1)];
        if (sub.length < 4) continue;
        final area = computePolygonAreaM2(sub);
        if (area >= minAreaM2) {
          extracted.add((poly: simplifyPolygon(sub), area: area));
          i = j;
          break;
        }
      }
    }

    if (extracted.isEmpty) return const [];
    extracted.sort((a, b) => b.area.compareTo(a.area));
    return extracted.take(3).map((e) => e.poly).toList(growable: false);
  }

  static double estimateOverlapAreaM2(
    List<ll.LatLng> polyA,
    List<ll.LatLng> polyB,
  ) {
    if (polyA.length < 3 || polyB.length < 3) return 0.0;

    final boxA = _boundingBox(polyA);
    final boxB = _boundingBox(polyB);

    final minLat = math.max(boxA.minLat, boxB.minLat);
    final maxLat = math.min(boxA.maxLat, boxB.maxLat);
    final minLng = math.max(boxA.minLng, boxB.minLng);
    final maxLng = math.min(boxA.maxLng, boxB.maxLng);

    if (minLat >= maxLat || minLng >= maxLng) return 0.0;

    final boxPoly = [
      ll.LatLng(minLat, minLng),
      ll.LatLng(minLat, maxLng),
      ll.LatLng(maxLat, maxLng),
      ll.LatLng(maxLat, minLng),
    ];
    final boxAreaM2 = computePolygonAreaM2(boxPoly);
    if (boxAreaM2 <= 0) return 0.0;

    const grid = 24;
    int hits = 0;
    final dLat = (maxLat - minLat) / grid;
    final dLng = (maxLng - minLng) / grid;

    for (int r = 0; r < grid; r++) {
      final lat = minLat + (r + 0.5) * dLat;
      for (int c = 0; c < grid; c++) {
        final lng = minLng + (c + 0.5) * dLng;
        final pt = ll.LatLng(lat, lng);
        if (isPointInPolygon(pt, polyA) && isPointInPolygon(pt, polyB)) {
          hits++;
        }
      }
    }

    if (hits == 0) return 0.0;
    final estimated = boxAreaM2 * (hits / (grid * grid));
    final areaA = computePolygonAreaM2(polyA);
    final areaB = computePolygonAreaM2(polyB);
    return estimated.clamp(0.0, math.min(areaA, areaB));
  }

  /// #3 True 2D Boolean Difference (subject \ clip) with island splitting.
  /// Slices [subject] by [clip] on a [gridSize]x[gridSize] raster, extracts
  /// 4-connected surviving components, and traces each component's outer contour.
  static List<List<ll.LatLng>> carvePolygonDifference(
    List<ll.LatLng> subject,
    List<ll.LatLng> clip, {
    int gridSize = 36,
  }) {
    if (subject.length < 3 || clip.length < 3) return const [];

    final box = _boundingBox(subject);
    final dLat = (box.maxLat - box.minLat) / gridSize;
    final dLng = (box.maxLng - box.minLng) / gridSize;
    if (dLat <= 0 || dLng <= 0) return const [];

    final occ = List.generate(
      gridSize,
      (_) => List<bool>.filled(gridSize, false),
    );
    for (int r = 0; r < gridSize; r++) {
      final lat = box.minLat + (r + 0.5) * dLat;
      for (int c = 0; c < gridSize; c++) {
        final lng = box.minLng + (c + 0.5) * dLng;
        final pt = ll.LatLng(lat, lng);
        if (isPointInPolygon(pt, subject) && !isPointInPolygon(pt, clip)) {
          occ[r][c] = true;
        }
      }
    }

    final components = _findConnectedComponents(occ, gridSize);
    final islands = <({List<ll.LatLng> poly, double area})>[];

    for (final comp in components) {
      if (comp.length < 4) continue;
      final compGrid = List.generate(
        gridSize,
        (_) => List<bool>.filled(gridSize, false),
      );
      for (final cell in comp) {
        compGrid[cell.$1][cell.$2] = true;
      }
      final contour = _traceOuterContour(
        compGrid,
        gridSize,
        box.minLat,
        box.minLng,
        dLat,
        dLng,
      );
      if (contour.length < 3) continue;
      final area = computePolygonAreaM2(contour);
      if (area >= 1000.0) {
        islands.add((poly: contour, area: area));
      }
    }

    islands.sort((a, b) => b.area.compareTo(a.area));
    return islands.map((e) => e.poly).toList(growable: false);
  }

  /// #6 True 2D Boolean Union of two adjacent or overlapping polygons.
  static List<ll.LatLng>? mergePolygonsUnion(
    List<ll.LatLng> polyA,
    List<ll.LatLng> polyB, {
    int gridSize = 36,
  }) {
    if (polyA.length < 3 || polyB.length < 3) return null;

    final boxA = _boundingBox(polyA);
    final boxB = _boundingBox(polyB);
    final minLat = math.min(boxA.minLat, boxB.minLat);
    final maxLat = math.max(boxA.maxLat, boxB.maxLat);
    final minLng = math.min(boxA.minLng, boxB.minLng);
    final maxLng = math.max(boxA.maxLng, boxB.maxLng);

    final dLat = (maxLat - minLat) / gridSize;
    final dLng = (maxLng - minLng) / gridSize;
    if (dLat <= 0 || dLng <= 0) return null;

    final occ = List.generate(
      gridSize,
      (_) => List<bool>.filled(gridSize, false),
    );
    for (int r = 0; r < gridSize; r++) {
      final lat = minLat + (r + 0.5) * dLat;
      for (int c = 0; c < gridSize; c++) {
        final lng = minLng + (c + 0.5) * dLng;
        final pt = ll.LatLng(lat, lng);
        if (isPointInPolygon(pt, polyA) || isPointInPolygon(pt, polyB)) {
          occ[r][c] = true;
        }
      }
    }

    // Bridge any 1-cell gap along the border if polygons are adjacent within ~45m
    final bridged = List.generate(gridSize, (r) => List<bool>.from(occ[r]));
    final comps = _findConnectedComponents(occ, gridSize);
    if (comps.length > 1) {
      // Dilate by 1 cell only at contact points if needed, or trace largest
      for (int r = 1; r < gridSize - 1; r++) {
        for (int c = 1; c < gridSize - 1; c++) {
          if (!occ[r][c]) {
            final horiz = occ[r][c - 1] && occ[r][c + 1];
            final vert = occ[r - 1][c] && occ[r + 1][c];
            if (horiz || vert) {
              bridged[r][c] = true;
            }
          }
        }
      }
    }

    final finalComps = _findConnectedComponents(bridged, gridSize);
    if (finalComps.isEmpty) return null;
    finalComps.sort((a, b) => b.length.compareTo(a.length));
    final mainComp = finalComps.first;
    if (mainComp.length < 4) return null;

    final mainGrid = List.generate(
      gridSize,
      (_) => List<bool>.filled(gridSize, false),
    );
    for (final cell in mainComp) {
      mainGrid[cell.$1][cell.$2] = true;
    }

    final contour = _traceOuterContour(
      mainGrid,
      gridSize,
      minLat,
      minLng,
      dLat,
      dLng,
    );
    if (contour.length < 3) return null;
    return contour;
  }

  static bool _polygonsAreAdjacent(
    List<ll.LatLng> polyA,
    List<ll.LatLng> polyB, {
    double maxGapMeters = 45.0,
  }) {
    if (polyA.isEmpty || polyB.isEmpty) return false;
    final stepA = math.max(1, polyA.length ~/ 24);
    final stepB = math.max(1, polyB.length ~/ 24);
    for (int i = 0; i < polyA.length; i += stepA) {
      for (int j = 0; j < polyB.length; j += stepB) {
        if (_geoDistance.as(ll.LengthUnit.Meter, polyA[i], polyB[j]) <=
            maxGapMeters) {
          return true;
        }
      }
    }
    return false;
  }

  static List<List<(int, int)>> _findConnectedComponents(
    List<List<bool>> occ,
    int gridSize,
  ) {
    final visited = List.generate(
      gridSize,
      (_) => List<bool>.filled(gridSize, false),
    );
    final components = <List<(int, int)>>[];
    const dirs = [(1, 0), (-1, 0), (0, 1), (0, -1)];

    for (int r = 0; r < gridSize; r++) {
      for (int c = 0; c < gridSize; c++) {
        if (!occ[r][c] || visited[r][c]) continue;
        final comp = <(int, int)>[];
        final queue = <(int, int)>[(r, c)];
        visited[r][c] = true;
        int head = 0;
        while (head < queue.length) {
          final curr = queue[head++];
          comp.add(curr);
          for (final d in dirs) {
            final nr = curr.$1 + d.$1;
            final nc = curr.$2 + d.$2;
            if (nr < 0 || nr >= gridSize || nc < 0 || nc >= gridSize) continue;
            if (!occ[nr][nc] || visited[nr][nc]) continue;
            visited[nr][nc] = true;
            queue.add((nr, nc));
          }
        }
        components.add(comp);
      }
    }
    return components;
  }

  static List<ll.LatLng> _traceOuterContour(
    List<List<bool>> occ,
    int gridSize,
    double minLat,
    double minLng,
    double dLat,
    double dLng,
  ) {
    // Directed boundary edges around occupied cells (CCW in (c, r) grid coords)
    // Edge key: from (x0, y0) -> (x1, y1)
    final outgoing = <(int, int), List<(int, int)>>{};

    void addEdge((int, int) start, (int, int) end) {
      outgoing.putIfAbsent(start, () => <(int, int)>[]).add(end);
    }

    bool isOcc(int r, int c) {
      if (r < 0 || r >= gridSize || c < 0 || c >= gridSize) return false;
      return occ[r][c];
    }

    for (int r = 0; r < gridSize; r++) {
      for (int c = 0; c < gridSize; c++) {
        if (!occ[r][c]) continue;
        // Bottom edge (r - 1 empty): (c, r) -> (c + 1, r)
        if (!isOcc(r - 1, c)) addEdge((c, r), (c + 1, r));
        // Right edge (c + 1 empty): (c + 1, r) -> (c + 1, r + 1)
        if (!isOcc(r, c + 1)) addEdge((c + 1, r), (c + 1, r + 1));
        // Top edge (r + 1 empty): (c + 1, r + 1) -> (c, r + 1)
        if (!isOcc(r + 1, c)) addEdge((c + 1, r + 1), (c, r + 1));
        // Left edge (c - 1 empty): (c, r + 1) -> (c, r)
        if (!isOcc(r, c - 1)) addEdge((c, r + 1), (c, r));
      }
    }

    if (outgoing.isEmpty) return const [];

    List<(int, int)> bestLoop = const [];
    while (outgoing.isNotEmpty) {
      final start = outgoing.keys.first;
      final loop = <(int, int)>[start];
      var current = start;
      int guard = 0;
      final maxSteps = gridSize * gridSize * 4 + 16;

      while (guard++ < maxSteps) {
        final nextList = outgoing[current];
        if (nextList == null || nextList.isEmpty) {
          outgoing.remove(current);
          break;
        }
        final next = nextList.removeAt(0);
        if (nextList.isEmpty) {
          outgoing.remove(current);
        }
        if (next == start) {
          break;
        }
        loop.add(next);
        current = next;
      }

      if (loop.length > bestLoop.length) {
        bestLoop = loop;
      }
    }

    if (bestLoop.length < 3) return const [];

    // Remove collinear mid-points along straight grid runs
    final compacted = <(int, int)>[];
    for (int i = 0; i < bestLoop.length; i++) {
      final prev = bestLoop[(i - 1 + bestLoop.length) % bestLoop.length];
      final curr = bestLoop[i];
      final next = bestLoop[(i + 1) % bestLoop.length];
      final dx1 = curr.$1 - prev.$1;
      final dy1 = curr.$2 - prev.$2;
      final dx2 = next.$1 - curr.$1;
      final dy2 = next.$2 - curr.$2;
      if (dx1 * dy2 - dy1 * dx2 != 0) {
        compacted.add(curr);
      }
    }

    final pts = (compacted.length >= 3 ? compacted : bestLoop)
        .map((v) => ll.LatLng(minLat + v.$2 * dLat, minLng + v.$1 * dLng))
        .toList(growable: false);

    // One Chaikin smoothing pass for natural non-staircase borders
    if (pts.length >= 4 && pts.length <= 80) {
      final smoothed = <ll.LatLng>[];
      for (int i = 0; i < pts.length; i++) {
        final p0 = pts[i];
        final p1 = pts[(i + 1) % pts.length];
        smoothed.add(
          ll.LatLng(
            p0.latitude * 0.75 + p1.latitude * 0.25,
            p0.longitude * 0.75 + p1.longitude * 0.25,
          ),
        );
        smoothed.add(
          ll.LatLng(
            p0.latitude * 0.25 + p1.latitude * 0.75,
            p0.longitude * 0.25 + p1.longitude * 0.75,
          ),
        );
      }
      return simplifyPolygon(smoothed, maxPoints: 120);
    }

    return simplifyPolygon(pts, maxPoints: 120);
  }

  static ({double minLat, double maxLat, double minLng, double maxLng})
  _boundingBox(List<ll.LatLng> poly) {
    double minLat = poly.first.latitude;
    double maxLat = poly.first.latitude;
    double minLng = poly.first.longitude;
    double maxLng = poly.first.longitude;
    for (final p in poly.skip(1)) {
      if (p.latitude < minLat) minLat = p.latitude;
      if (p.latitude > maxLat) maxLat = p.latitude;
      if (p.longitude < minLng) minLng = p.longitude;
      if (p.longitude > maxLng) maxLng = p.longitude;
    }
    return (minLat: minLat, maxLat: maxLat, minLng: minLng, maxLng: maxLng);
  }

  static ll.LatLng _offsetMeters(
    ll.LatLng origin,
    double dxMeters,
    double dyMeters,
  ) {
    const metersPerDegLat = 111320.0;
    final metersPerDegLng =
        metersPerDegLat *
        math.cos(origin.latitude * math.pi / 180.0).abs().clamp(0.05, 1.0);
    return ll.LatLng(
      origin.latitude + dyMeters / metersPerDegLat,
      origin.longitude + dxMeters / metersPerDegLng,
    );
  }

  // ── #1 Mapy.com Reverse Geocoding ────────────────────────────────────────

  static final http.Client _sharedZoneClient = http.Client();

  Future<String?> resolveZoneName(
    ll.LatLng point, {
    http.Client? client,
    String? apiKey,
  }) async {
    final effectiveApiKey = (apiKey ?? MapConfig.mapyApiKey).trim();
    final params = <String, String>{
      'lon': point.longitude.toStringAsFixed(3),
      'lat': point.latitude.toStringAsFixed(3),
      'lang': 'cs',
    };
    Uri uri;
    Map<String, String> headers = const <String, String>{};
    if (effectiveApiKey.isNotEmpty) {
      uri = Uri.https('api.mapy.com', '/v1/rgeocode', {
        ...params,
        'apikey': effectiveApiKey,
      });
    } else {
      if (ApiConfig.isOfflineMode) return null;
      final baseUrl = ApiConfig.resolvedBaseUrl?.trim() ?? '';
      final bearer = ApiClient.globalAuthToken?.trim() ?? '';
      final baseUri = baseUrl.isNotEmpty ? Uri.tryParse(baseUrl) : null;
      if (baseUri == null ||
          !baseUri.hasScheme ||
          baseUri.host.isEmpty ||
          bearer.isEmpty) {
        return null;
      }
      final basePath = baseUri.path.endsWith('/')
          ? baseUri.path.substring(0, baseUri.path.length - 1)
          : baseUri.path;
      uri = baseUri.replace(
        path: '$basePath/api/v1/mapy/rgeocode',
        queryParameters: params,
      );
      headers = <String, String>{
        'Authorization': 'Bearer $bearer',
        'Accept': 'application/json',
      };
    }
    await PrivacyGeofenceService.instance.init();
    if (PrivacyGeofenceService.instance.isPointInsideAnyZone(
      point.latitude,
      point.longitude,
    )) {
      return null;
    }
    final cacheKey =
        '${point.latitude.toStringAsFixed(3)},${point.longitude.toStringAsFixed(3)}';
    final cached = _zoneNameCache.remove(cacheKey);
    if (cached != null) {
      _zoneNameCache[cacheKey] = cached;
      return cached;
    }
    final inFlight = _inFlightZoneLookups[cacheKey];
    if (inFlight != null) return inFlight;

    final epoch = _cacheEpoch;
    final effectiveClient = client ?? _sharedZoneClient;
    final lookup = () async {
      try {
        final res = await effectiveClient
            .get(uri, headers: headers)
            .timeout(const Duration(milliseconds: 2500));
        if (res.statusCode == 200) {
          final data = await compute(_decodeZoneJsonMapIsolate, res.body);
          final items = data['items'] as List?;
          if (items != null && items.isNotEmpty) {
            final first = Map<String, dynamic>.from(items.first as Map);
            final rawName = (first['name'] as String?)?.trim() ?? '';
            final isHouseNumberOnly = RegExp(
              r'^\d+[a-zA-Z]?$',
            ).hasMatch(rawName);

            String resolved = rawName;
            if (resolved.isEmpty || isHouseNumberOnly) {
              final structure = first['regionalStructure'] as List? ?? const [];
              for (final part in structure) {
                if (part is! Map) continue;
                final type = part['type'] as String? ?? '';
                final partName = (part['name'] as String?)?.trim() ?? '';
                if (partName.isNotEmpty &&
                    (type == 'regional.quarter' ||
                        type == 'regional.municipality_part' ||
                        type == 'regional.street')) {
                  resolved = partName;
                  break;
                }
              }
            }

            if (resolved.isEmpty) {
              resolved = (first['location'] as String?)?.trim() ?? '';
            }

            if (resolved.isNotEmpty) {
              if (epoch == _cacheEpoch) {
                _zoneNameCache.remove(cacheKey);
                if (_zoneNameCache.length >= _maxZoneNameCacheEntries) {
                  _zoneNameCache.remove(_zoneNameCache.keys.first);
                }
                _zoneNameCache[cacheKey] = resolved;
              }
              return resolved;
            }
          }
        }
      } catch (e, st) {
        // Gracefully fall back to generated sector names when offline or in tests.
        unawaited(
          CrashReportingService.instance.recordError(
            e,
            st,
            reason: 'territory_zone_name_lookup_failed',
          ),
        );
      } finally {
        if (epoch == _cacheEpoch) {
          _inFlightZoneLookups.remove(cacheKey);
        }
      }
      return null;
    }();
    _inFlightZoneLookups[cacheKey] = lookup;
    return lookup;
  }

  // ── #5 Anti-Cheat Speed Validation ───────────────────────────────────────

  static TerritoryAntiCheatResult validateActivitySpeed({
    required List<ll.LatLng> points,
    required TerritoryLeague league,
    Duration? duration,
    double? paceSecPerKm,
  }) {
    double observedSpeedKmh = 0.0;

    if (paceSecPerKm != null && paceSecPerKm > 0) {
      observedSpeedKmh = math.max(observedSpeedKmh, 3600.0 / paceSecPerKm);
    }

    if (duration != null && duration.inSeconds >= 30 && points.length >= 2) {
      final distKm = _computePerimeterMeters(points) / 1000.0;
      final hours = duration.inSeconds / 3600.0;
      if (hours > 0 && distKm > 0) {
        observedSpeedKmh = math.max(observedSpeedKmh, distKm / hours);
      }
    }

    final limit = league.maxValidSpeedKmh;
    if (observedSpeedKmh > limit) {
      final formattedSpeed = observedSpeedKmh
          .toStringAsFixed(1)
          .replaceAll('.', ',');
      return TerritoryAntiCheatResult(
        isValid: false,
        observedSpeedKmh: observedSpeedKmh,
        limitSpeedKmh: limit,
        reason:
            'Rychlost $formattedSpeed km/h překračuje limit pro ${league.label.toLowerCase()} (${limit.round()} km/h) – zábor neuznán.',
      );
    }

    return TerritoryAntiCheatResult(
      isValid: true,
      observedSpeedKmh: observedSpeedKmh,
      limitSpeedKmh: limit,
    );
  }

  // ── Persistence Helpers ──────────────────────────────────────────────────

  Future<void> _ensureLoaded() async {
    if (_playerCache != null &&
        _rivalCache != null &&
        _eventsCache != null &&
        _processedIdsCache != null &&
        _colorCache != null &&
        _totalStolenCache != null) {
      return;
    }

    final inflight = _loadFuture;
    if (inflight != null) {
      return inflight;
    }

    final epoch = _cacheEpoch;
    final future = _loadFromStorage(epoch);
    _loadFuture = future;
    try {
      await future;
    } finally {
      if (identical(_loadFuture, future)) {
        _loadFuture = null;
      }
    }
  }

  Future<void> _loadFromStorage(int epoch) async {
    final storage = SecureStorageService.instance;

    final playerRawF = storage.getStringMigrated(_playerTerritoriesKey);
    final rivalRawF = storage.getStringMigrated(_rivalTerritoriesKey);
    final eventsRawF = storage.getStringMigrated(_eventsKey);
    final processedRawF = storage.getStringListMigrated(_processedRouteIdsKey);
    final colorRawF = storage.getStringMigrated(_playerColorKey);
    final stolenRawF = storage.getDoubleMigrated(_totalStolenM2Key);

    await Future.wait([
      playerRawF,
      rivalRawF,
      eventsRawF,
      processedRawF,
      colorRawF,
      stolenRawF,
    ]);

    final playerRaw = await playerRawF;
    final rivalRaw = await rivalRawF;
    final eventsRaw = await eventsRawF;
    final processedRaw = await processedRawF;
    final colorRaw = await colorRawF;
    final stolenRaw = await stolenRawF;

    final playersF = _decodeTerritoryListAsync(playerRaw);
    final rivalsF = _decodeTerritoryListAsync(rivalRaw);
    final eventsF = _decodeEventListAsync(eventsRaw);

    await Future.wait([playersF, rivalsF, eventsF]);

    if (epoch != _cacheEpoch) return;

    _playerCache = await playersF;
    _rivalCache = await rivalsF;
    _eventsCache = await eventsF;
    _processedIdsCache = (processedRaw ?? const <String>[]).toSet();
    _colorCache = TerritoryColorPreset.fromHex(
      colorRaw ?? TerritoryColorPreset.electricBlue.hex,
    );
    _totalStolenCache = stolenRaw ?? 0.0;
  }

  Future<List<CapturedTerritory>> _decodeTerritoryListAsync(String? raw) async {
    if (raw == null || raw.isEmpty) return [];
    if (raw.length >= _isolateDecodeThresholdBytes) {
      return compute(_decodeTerritoryListIsolate, raw);
    }
    return _decodeTerritoryListIsolate(raw);
  }

  Future<List<TerritoryBattleEvent>> _decodeEventListAsync(String? raw) async {
    if (raw == null || raw.isEmpty) return [];
    if (raw.length >= _isolateDecodeThresholdBytes) {
      return compute(_decodeEventListIsolate, raw);
    }
    return _decodeEventListIsolate(raw);
  }

  Future<void> _persistState() async {
    final epoch = _cacheEpoch;
    final storage = SecureStorageService.instance;
    final players = List<CapturedTerritory>.from(_playerCache ?? const []);
    final rivals = List<CapturedTerritory>.from(_rivalCache ?? const []);
    final events = List<TerritoryBattleEvent>.from(_eventsCache ?? const []);
    final processed = (_processedIdsCache ?? const <String>{}).toList(
      growable: false,
    );
    final colorHex = (_colorCache ?? TerritoryColorPreset.electricBlue).hex;
    final totalStolen = _totalStolenCache ?? 0.0;

    final playersJsonF = players.length >= _isolateEncodeThresholdItems
        ? compute(_encodeTerritoryListIsolate, players)
        : Future.value(_encodeTerritoryListIsolate(players));
    final rivalsJsonF = rivals.length >= _isolateEncodeThresholdItems
        ? compute(_encodeTerritoryListIsolate, rivals)
        : Future.value(_encodeTerritoryListIsolate(rivals));
    final eventsJsonF = events.length >= _isolateEncodeThresholdItems
        ? compute(_encodeEventListIsolate, events)
        : Future.value(_encodeEventListIsolate(events));

    await Future.wait([playersJsonF, rivalsJsonF, eventsJsonF]);
    if (epoch != _cacheEpoch) return;

    final playersJson = await playersJsonF;
    final rivalsJson = await rivalsJsonF;
    final eventsJson = await eventsJsonF;

    await Future.wait([
      storage.putAndPurgeLegacy(_playerTerritoriesKey, playersJson),
      storage.putAndPurgeLegacy(_rivalTerritoriesKey, rivalsJson),
      storage.putAndPurgeLegacy(_eventsKey, eventsJson),
      storage.putAndPurgeLegacy(_processedRouteIdsKey, processed),
      storage.putAndPurgeLegacy(_playerColorKey, colorHex),
      storage.putAndPurgeLegacy(_totalStolenM2Key, totalStolen),
    ]);
  }

  Future<void> _ensureLocalRivals(ll.LatLng anchor) async {
    final storage = SecureStorageService.instance;
    final hasRunningRivals = (_rivalCache ?? const []).any(
      (r) => r.league == TerritoryLeague.running,
    );
    final hasCyclingRivals = (_rivalCache ?? const []).any(
      (r) => r.league == TerritoryLeague.cycling,
    );
    final alreadySeeded =
        await storage.getBoolMigrated(_rivalsSeedAnchorKey) ?? false;
    if (alreadySeeded && hasRunningRivals && hasCyclingRivals) {
      return;
    }

    // Quantize rival anchor to ~1.1 km grid cell so rival polygons never leak exact home GPS offsets.
    final coarseAnchor = ll.LatLng(
      (anchor.latitude * 100).round() / 100.0,
      (anchor.longitude * 100).round() / 100.0,
    );

    final now = DateTime.now();
    final seeded = List<CapturedTerritory>.from(_rivalCache ?? const []);

    if (!hasRunningRivals) {
      const runSpecs = [
        (
          id: 'rival_matej',
          ownerId: 'rival_matej',
          ownerName: 'Matěj K.',
          name: 'Severní okruh',
          dx: -420.0,
          dy: 460.0,
          rx: 260.0,
          ry: 190.0,
          color: '#E11D48',
          level: 3,
          daysAgo: 1,
          seed: 11,
        ),
        (
          id: 'rival_tereza',
          ownerId: 'rival_tereza',
          ownerName: 'Tereza N.',
          name: 'Parková zóna',
          dx: 540.0,
          dy: 320.0,
          rx: 220.0,
          ry: 210.0,
          color: '#D97706',
          level: 2,
          daysAgo: 2,
          seed: 23,
        ),
        (
          id: 'rival_jakub',
          ownerId: 'rival_jakub',
          ownerName: 'Jakub S.',
          name: 'Říční koridor',
          dx: 480.0,
          dy: -490.0,
          rx: 290.0,
          ry: 170.0,
          color: '#7C3AED',
          level: 2,
          daysAgo: 3,
          seed: 37,
        ),
        (
          id: 'rival_klara',
          ownerId: 'rival_klara',
          ownerName: 'Klára V.',
          name: 'Vyhlídkový hřeben',
          dx: -560.0,
          dy: -380.0,
          rx: 210.0,
          ry: 230.0,
          color: '#0D9488',
          level: 1,
          daysAgo: 4,
          seed: 53,
        ),
        (
          id: 'rival_ondrej',
          ownerId: 'rival_ondrej',
          ownerName: 'Ondřej M.',
          name: 'Stadionový blok',
          dx: 40.0,
          dy: 840.0,
          rx: 240.0,
          ry: 165.0,
          color: '#475569',
          level: 2,
          daysAgo: 5,
          seed: 71,
        ),
      ];

      for (final s in runSpecs) {
        seeded.add(
          _buildRivalPolygon(
            anchor: coarseAnchor,
            now: now,
            league: TerritoryLeague.running,
            id: s.id,
            ownerId: s.ownerId,
            ownerName: s.ownerName,
            name: s.name,
            dx: s.dx,
            dy: s.dy,
            rx: s.rx,
            ry: s.ry,
            color: s.color,
            level: s.level,
            daysAgo: s.daysAgo,
            seed: s.seed,
            paceSecPerKm: 275.0 + (s.seed % 45),
          ),
        );
      }
    }

    if (!hasCyclingRivals) {
      const cycleSpecs = [
        (
          id: 'rival_bike_lukas',
          ownerId: 'rival_bike_lukas',
          ownerName: 'Lukáš D.',
          name: 'Cyklo okruh Západ',
          dx: -780.0,
          dy: 220.0,
          rx: 420.0,
          ry: 310.0,
          color: '#0284C7',
          level: 3,
          daysAgo: 1,
          seed: 83,
        ),
        (
          id: 'rival_bike_petra',
          ownerId: 'rival_bike_petra',
          ownerName: 'Petra H.',
          name: 'Švih podél řeky',
          dx: 820.0,
          dy: -240.0,
          rx: 460.0,
          ry: 280.0,
          color: '#DB2777',
          level: 2,
          daysAgo: 2,
          seed: 97,
        ),
        (
          id: 'rival_bike_filip',
          ownerId: 'rival_bike_filip',
          ownerName: 'Filip R.',
          name: 'Kopcovitá etapa',
          dx: 120.0,
          dy: 980.0,
          rx: 380.0,
          ry: 340.0,
          color: '#65A30D',
          level: 2,
          daysAgo: 3,
          seed: 113,
        ),
      ];

      for (final s in cycleSpecs) {
        seeded.add(
          _buildRivalPolygon(
            anchor: coarseAnchor,
            now: now,
            league: TerritoryLeague.cycling,
            id: s.id,
            ownerId: s.ownerId,
            ownerName: s.ownerName,
            name: s.name,
            dx: s.dx,
            dy: s.dy,
            rx: s.rx,
            ry: s.ry,
            color: s.color,
            level: s.level,
            daysAgo: s.daysAgo,
            seed: s.seed,
            paceSecPerKm: 130.0 + (s.seed % 25),
          ),
        );
      }
    }

    _rivalCache = seeded;
    await storage.putAndPurgeLegacy(_rivalsSeedAnchorKey, true);
    await _persistState();
  }

  CapturedTerritory _buildRivalPolygon({
    required ll.LatLng anchor,
    required DateTime now,
    required TerritoryLeague league,
    required String id,
    required String ownerId,
    required String ownerName,
    required String name,
    required double dx,
    required double dy,
    required double rx,
    required double ry,
    required String color,
    required int level,
    required int daysAgo,
    required int seed,
    required double paceSecPerKm,
  }) {
    final center = _offsetMeters(anchor, dx, dy);
    final poly = <ll.LatLng>[];
    const vertices = 9;
    for (int i = 0; i < vertices; i++) {
      final angle = (2 * math.pi * i) / vertices;
      final wobble = 0.78 + 0.34 * ((math.sin(angle * 2 + seed) + 1) * 0.5);
      poly.add(
        _offsetMeters(
          center,
          math.cos(angle) * rx * wobble,
          math.sin(angle) * ry * wobble,
        ),
      );
    }
    final areaM2 = computePolygonAreaM2(poly);
    final ts = now.subtract(Duration(days: daysAgo));
    return CapturedTerritory(
      id: id,
      name: name,
      ownerId: ownerId,
      ownerName: ownerName,
      ownerType: TerritoryOwnerType.rival,
      league: league,
      polygon: poly,
      areaM2: areaM2,
      capturedAt: ts,
      lastFortifiedAt: ts,
      defenseLevel: level,
      capturePaceSecPerKm: paceSecPerKm,
      colorHex: color,
    );
  }

  // ── Public Gameplay API ──────────────────────────────────────────────────

  Future<TerritorySnapshot> loadSnapshot({
    List<GpsRoute> routes = const [],
    ll.LatLng? anchor,
    TerritoryLeague league = TerritoryLeague.running,
  }) async {
    await _ensureLoaded();

    final effectiveAnchor =
        anchor ??
        (routes.isNotEmpty && routes.last.points.isNotEmpty
            ? routes.last.points.first
            : const ll.LatLng(50.0755, 14.4378));
    await _ensureLocalRivals(effectiveAnchor);

    final pendingRoutes = <_BatchCaptureItem>[];
    bool processedNewRoute = false;
    for (final route in routes) {
      if (_processedIdsCache!.contains(route.id)) continue;
      _processedIdsCache!.add(route.id);
      processedNewRoute = true;
      if (route.points.length >= 4) {
        pendingRoutes.add((
          routeId: route.id,
          points: route.points,
          league: TerritoryLeague.fromActivityType(route.activityType),
          recordedAt: route.recordedAt,
        ));
      }
    }

    bool changed = false;
    if (pendingRoutes.isNotEmpty) {
      final epoch = _cacheEpoch;
      final input = (
        items: pendingRoutes,
        state: (
          playerList: List<CapturedTerritory>.from(_playerCache ?? const []),
          rivalList: List<CapturedTerritory>.from(_rivalCache ?? const []),
          eventsList: List<TerritoryBattleEvent>.from(_eventsCache ?? const []),
          totalStolenM2: _totalStolenCache ?? 0.0,
          playerHex: (_colorCache ?? TerritoryColorPreset.electricBlue).hex,
        ),
      );
      final output = await compute(_applyBatchCaptureIsolate, input);
      if (epoch == _cacheEpoch) {
        _playerCache = output.playerList;
        _rivalCache = output.rivalList;
        _eventsCache = output.eventsList;
        _totalStolenCache = output.totalStolenM2;
        changed = output.hasChanges;
      } else {
        return _buildSnapshot(league: league);
      }
    }

    if (changed || processedNewRoute) {
      await _persistState();
    }

    return _buildSnapshot(league: league);
  }

  Future<TerritoryCaptureResult> processRunCapture({
    required String routeId,
    required List<ll.LatLng> points,
    TerritoryLeague league = TerritoryLeague.running,
    Duration? duration,
    double? paceSecPerKm,
    DateTime? recordedAt,
    String? customName,
    ll.LatLng? anchor,
    bool resolveRemoteName = true,
    http.Client? httpClient,
  }) async {
    await _ensureLoaded();
    if (points.isNotEmpty) {
      await _ensureLocalRivals(anchor ?? points.first);
    } else if (anchor != null) {
      await _ensureLocalRivals(anchor);
    }

    if (_processedIdsCache!.contains(routeId)) {
      return const TerritoryCaptureResult();
    }

    final antiCheat = validateActivitySpeed(
      points: points,
      league: league,
      duration: duration,
      paceSecPerKm: paceSecPerKm,
    );
    if (!antiCheat.isValid) {
      _processedIdsCache!.add(routeId);
      await _persistState();
      return TerritoryCaptureResult(
        rejectedByAntiCheat: true,
        antiCheatReason: antiCheat.reason,
        summaryText: antiCheat.reason ?? '',
      );
    }

    final epoch = _cacheEpoch;
    final precomputedLoops = points.length >= 4
        ? (points.length >= _isolateLoopPointsThreshold
              ? await compute(_extractCapturableLoopsIsolate, points)
              : extractCapturableLoops(points))
        : const <List<ll.LatLng>>[];
    if (epoch != _cacheEpoch) {
      return const TerritoryCaptureResult();
    }

    String? resolvedName = customName;
    if ((resolvedName == null || resolvedName.trim().isEmpty) &&
        resolveRemoteName &&
        precomputedLoops.isNotEmpty) {
      final firstLoop = precomputedLoops.first;
      double sumLat = 0;
      double sumLng = 0;
      for (final p in firstLoop) {
        sumLat += p.latitude;
        sumLng += p.longitude;
      }
      final center = ll.LatLng(
        sumLat / firstLoop.length,
        sumLng / firstLoop.length,
      );
      resolvedName = await resolveZoneName(center, client: httpClient);
      if (epoch != _cacheEpoch) {
        return const TerritoryCaptureResult();
      }
    }

    _processedIdsCache!.add(routeId);

    final output = await compute(_applySingleCaptureIsolate, (
      routeId: routeId,
      points: points,
      precomputedLoops: precomputedLoops,
      league: league,
      paceSecPerKm: paceSecPerKm,
      recordedAt: recordedAt ?? DateTime.now(),
      customName: resolvedName,
      silentEvents: false,
      state: (
        playerList: List<CapturedTerritory>.from(_playerCache ?? const []),
        rivalList: List<CapturedTerritory>.from(_rivalCache ?? const []),
        eventsList: List<TerritoryBattleEvent>.from(_eventsCache ?? const []),
        totalStolenM2: _totalStolenCache ?? 0.0,
        playerHex: (_colorCache ?? TerritoryColorPreset.electricBlue).hex,
      ),
    ));

    if (epoch != _cacheEpoch) {
      return const TerritoryCaptureResult();
    }

    _playerCache = output.playerList;
    _rivalCache = output.rivalList;
    _eventsCache = output.eventsList;
    _totalStolenCache = output.totalStolenM2;

    await _persistState();
    return output.result;
  }

  Future<TerritorySnapshot> setPlayerColor(
    TerritoryColorPreset preset, {
    TerritoryLeague league = TerritoryLeague.running,
  }) async {
    await _ensureLoaded();
    _colorCache = preset;
    _playerCache = (_playerCache ?? const [])
        .map((t) => t.copyWith(colorHex: preset.hex))
        .toList();
    await _persistState();
    return _buildSnapshot(league: league);
  }

  static LiveLoopPreview evaluateLiveLoopIsolate(
    ({List<ll.LatLng> currentRoute, List<CapturedTerritory> rivals}) input,
  ) {
    return evaluateLiveLoopPure(input.currentRoute, input.rivals);
  }

  static LiveLoopPreview evaluateLiveLoopPure(
    List<ll.LatLng> currentRoute,
    List<CapturedTerritory> rivals,
  ) {
    if (currentRoute.length < 4) return LiveLoopPreview.empty;

    final perimeter = _computePerimeterMeters(currentRoute);
    final distToStart = _geoDistance.as(
      ll.LengthUnit.Meter,
      currentRoute.first,
      currentRoute.last,
    );

    if (perimeter < 150.0) {
      return LiveLoopPreview(
        isClosable: false,
        distanceToStartMeters: distToStart,
        isClosed: false,
        estimatedAreaM2: 0.0,
        previewPolygon: const [],
      );
    }

    final closedPoly = [...simplifyPolygon(currentRoute), currentRoute.first];
    final areaM2 = computePolygonAreaM2(closedPoly);
    final isClosed = distToStart <= 150.0 && areaM2 >= 1500.0;

    final overlappingRivals = <String>[];
    double stealM2 = 0.0;
    for (final rival in rivals) {
      final overlap = estimateOverlapAreaM2(closedPoly, rival.polygon);
      if (overlap >= 300.0) {
        overlappingRivals.add(rival.ownerName);
        stealM2 += overlap;
      }
    }

    return LiveLoopPreview(
      isClosable: areaM2 >= 1500.0,
      distanceToStartMeters: distToStart,
      isClosed: isClosed,
      estimatedAreaM2: areaM2,
      previewPolygon: closedPoly,
      overlappingRivalNames: overlappingRivals,
      estimatedStealM2: stealM2,
    );
  }

  LiveLoopPreview evaluateLiveLoop(
    List<ll.LatLng> currentRoute,
    List<CapturedTerritory> rivals,
  ) {
    return evaluateLiveLoopPure(currentRoute, rivals);
  }

  static TerritoryCaptureResult _applyRunCapturePure({
    required String routeId,
    required List<ll.LatLng> points,
    List<List<ll.LatLng>>? precomputedLoops,
    TerritoryLeague league = TerritoryLeague.running,
    double? paceSecPerKm,
    DateTime? recordedAt,
    String? customName,
    bool silentEvents = false,
    required List<CapturedTerritory> playerList,
    required List<CapturedTerritory> rivalList,
    required List<TerritoryBattleEvent> eventsList,
    required String playerHex,
    required void Function(double delta) onStolenDelta,
  }) {
    final loops = precomputedLoops ?? extractCapturableLoops(points);
    if (loops.isEmpty) {
      return const TerritoryCaptureResult();
    }

    final now = recordedAt ?? DateTime.now();

    CapturedTerritory? lastCaptured;
    CapturedTerritory? lastFortified;
    double totalStolenThisRun = 0.0;
    bool mergedEmpire = false;
    int splitIslandsTotal = 0;
    final affectedRivals = <String>{};
    final newEvents = <TerritoryBattleEvent>[];

    for (int idx = 0; idx < loops.length; idx++) {
      final loop = loops[idx];
      final loopAreaM2 = computePolygonAreaM2(loop);
      if (loopAreaM2 < 1500.0) continue;

      // 1. Check existing own territories in the same league (Fortify or Merge Empire)
      int fortifyIndex = -1;
      double bestOverlapRatio = 0.0;
      int mergeIndex = -1;

      for (int i = 0; i < playerList.length; i++) {
        final existing = playerList[i];
        if (existing.league != league) continue;
        final overlap = estimateOverlapAreaM2(loop, existing.polygon);
        final ratio = existing.areaM2 > 0 ? overlap / existing.areaM2 : 0.0;
        if (ratio >= 0.55 && ratio > bestOverlapRatio) {
          bestOverlapRatio = ratio;
          fortifyIndex = i;
        } else if (mergeIndex < 0 &&
            (ratio >= 0.05 ||
                _polygonsAreAdjacent(
                  loop,
                  existing.polygon,
                  maxGapMeters: 45.0,
                ))) {
          mergeIndex = i;
        }
      }

      if (fortifyIndex >= 0) {
        final existing = playerList[fortifyIndex];
        final nextLevel = math.min(5, existing.defenseLevel + 1);
        final expanded = loopAreaM2 > existing.areaM2 * 1.15;
        final updated = existing.copyWith(
          lastFortifiedAt: now,
          defenseLevel: nextLevel,
          polygon: expanded ? loop : existing.polygon,
          areaM2: expanded ? loopAreaM2 : existing.areaM2,
          capturePaceSecPerKm: paceSecPerKm ?? existing.capturePaceSecPerKm,
        );
        playerList[fortifyIndex] = updated;
        lastFortified = updated;

        newEvents.add(
          TerritoryBattleEvent(
            id: 'evt_fort_${routeId}_$idx',
            timestamp: now,
            type: expanded
                ? TerritoryEventType.expanded
                : TerritoryEventType.fortified,
            territoryId: updated.id,
            territoryName: updated.name,
            areaDeltaM2: expanded ? (loopAreaM2 - existing.areaM2) : 0.0,
            message: expanded
                ? 'Rozšířil jsi ${updated.name} na ${updated.formattedArea} (Úroveň $nextLevel)'
                : 'Opevnil jsi ${updated.name} na úroveň $nextLevel (${updated.tierLabel})',
          ),
        );
      } else if (mergeIndex >= 0) {
        // #6 Merge adjacent/overlapping zone into unified Empire
        final existing = playerList[mergeIndex];
        final mergedPoly = mergePolygonsUnion(existing.polygon, loop) ?? loop;
        final mergedArea = math.max(
          computePolygonAreaM2(mergedPoly),
          existing.areaM2,
        );
        final nextCount = existing.mergedZoneCount + 1;
        final nextLevel = math.min(5, existing.defenseLevel + 1);
        final updated = existing.copyWith(
          polygon: mergedPoly,
          areaM2: mergedArea,
          lastFortifiedAt: now,
          defenseLevel: nextLevel,
          mergedZoneCount: nextCount,
          capturePaceSecPerKm: paceSecPerKm ?? existing.capturePaceSecPerKm,
        );
        playerList[mergeIndex] = updated;
        lastFortified = updated;
        mergedEmpire = true;

        newEvents.add(
          TerritoryBattleEvent(
            id: 'evt_emp_${routeId}_$idx',
            timestamp: now,
            type: TerritoryEventType.expanded,
            territoryId: updated.id,
            territoryName: updated.name,
            areaDeltaM2: math.max(0.0, mergedArea - existing.areaM2),
            message:
                'Sloučeno Impérium ${updated.name} ($nextCount zóny • ${updated.formattedArea})',
          ),
        );
      } else {
        final sectorNumber =
            playerList.where((t) => t.league == league).length + 1;
        final territoryName =
            (customName != null && customName.trim().isNotEmpty)
            ? customName.trim()
            : 'Sektor #$sectorNumber';
        final created = CapturedTerritory(
          id: 'terr_${routeId}_$idx',
          name: territoryName,
          ownerId: 'player',
          ownerName: 'Ty',
          ownerType: TerritoryOwnerType.player,
          league: league,
          polygon: loop,
          areaM2: loopAreaM2,
          capturedAt: now,
          lastFortifiedAt: now,
          defenseLevel: 1,
          mergedZoneCount: 1,
          capturePaceSecPerKm: paceSecPerKm,
          colorHex: playerHex,
          sourceRouteId: routeId,
        );
        playerList.add(created);
        lastCaptured = created;

        newEvents.add(
          TerritoryBattleEvent(
            id: 'evt_cap_${routeId}_$idx',
            timestamp: now,
            type: TerritoryEventType.captured,
            territoryId: created.id,
            territoryName: created.name,
            areaDeltaM2: loopAreaM2,
            message: 'Obsadil jsi ${created.name} (${created.formattedArea})',
          ),
        );
      }

      // 2. Steal overlapping rival territory in the same league (#3 Boolean Difference + Island Split)
      for (int r = rivalList.length - 1; r >= 0; r--) {
        final rival = rivalList[r];
        if (rival.league != league || rival.areaM2 <= 0) continue;

        final overlapM2 = estimateOverlapAreaM2(loop, rival.polygon);
        final ratio = overlapM2 / rival.areaM2;

        if (ratio >= 0.65) {
          rivalList.removeAt(r);
          totalStolenThisRun += rival.areaM2;
          onStolenDelta(rival.areaM2);
          affectedRivals.add(rival.ownerName);

          newEvents.add(
            TerritoryBattleEvent(
              id: 'evt_steal_${routeId}_${idx}_${rival.id}',
              timestamp: now,
              type: TerritoryEventType.stolen,
              territoryId: rival.id,
              territoryName: rival.name,
              areaDeltaM2: rival.areaM2,
              rivalName: rival.ownerName,
              message:
                  'Dobyl jsi celé území ${rival.name} od ${rival.ownerName} (+${formatTerritoryArea(rival.areaM2)})',
            ),
          );
        } else if (ratio >= 0.08 && overlapM2 >= 400.0) {
          final islands = carvePolygonDifference(rival.polygon, loop);
          if (islands.isEmpty) {
            rivalList.removeAt(r);
            totalStolenThisRun += rival.areaM2;
            onStolenDelta(rival.areaM2);
          } else {
            final primaryArea = computePolygonAreaM2(islands.first);
            rivalList[r] = rival.copyWith(
              polygon: islands.first,
              areaM2: primaryArea,
            );
            for (int k = 1; k < islands.length; k++) {
              final islandArea = computePolygonAreaM2(islands[k]);
              if (islandArea >= 1000.0) {
                splitIslandsTotal++;
                rivalList.add(
                  rival.copyWith(
                    id: '${rival.id}_split_${routeId}_$k',
                    name: '${rival.name} (ostrov)',
                    polygon: islands[k],
                    areaM2: islandArea,
                  ),
                );
              }
            }
            totalStolenThisRun += overlapM2;
            onStolenDelta(overlapM2);
          }

          affectedRivals.add(rival.ownerName);
          newEvents.add(
            TerritoryBattleEvent(
              id: 'evt_steal_${routeId}_${idx}_${rival.id}',
              timestamp: now,
              type: TerritoryEventType.stolen,
              territoryId: rival.id,
              territoryName: rival.name,
              areaDeltaM2: overlapM2,
              rivalName: rival.ownerName,
              message: islands.length > 1
                  ? 'Rozdělil jsi ${rival.name} (${rival.ownerName}) a ukradl ${formatTerritoryArea(overlapM2)}'
                  : 'Ukradl jsi ${formatTerritoryArea(overlapM2)} soupeři ${rival.ownerName}',
            ),
          );
        }
      }
    }

    if (!silentEvents && newEvents.isNotEmpty) {
      eventsList.insertAll(0, newEvents.reversed);
      if (eventsList.length > 60) {
        eventsList.removeRange(60, eventsList.length);
      }
    }

    final summary = _buildSummaryTextStatic(
      captured: lastCaptured,
      fortified: lastFortified,
      wasMerged: mergedEmpire,
      stolenM2: totalStolenThisRun,
      rivals: affectedRivals.toList(growable: false),
    );

    return TerritoryCaptureResult(
      capturedTerritory: lastCaptured,
      fortifiedTerritory: lastFortified,
      stolenAreaM2: totalStolenThisRun,
      affectedRivals: affectedRivals.toList(growable: false),
      events: newEvents,
      summaryText: summary,
      wasMergedIntoEmpire: mergedEmpire,
      splitRivalIslandsCount: splitIslandsTotal,
    );
  }

  static String _buildSummaryTextStatic({
    CapturedTerritory? captured,
    CapturedTerritory? fortified,
    required bool wasMerged,
    required double stolenM2,
    required List<String> rivals,
  }) {
    final parts = <String>[];
    if (captured != null) {
      parts.add('Zabrán ${captured.name} (${captured.formattedArea})');
    } else if (fortified != null) {
      if (wasMerged) {
        parts.add(
          'Impérium ${fortified.name} (${fortified.mergedZoneCount} zóny • ${fortified.formattedArea})',
        );
      } else {
        parts.add('Opevněno ${fortified.name} (Lv. ${fortified.defenseLevel})');
      }
    }
    if (stolenM2 > 0 && rivals.isNotEmpty) {
      parts.add(
        'Ukradeno ${formatTerritoryArea(stolenM2)} (${rivals.join(', ')})',
      );
    }
    return parts.join(' • ');
  }

  TerritorySnapshot _buildSnapshot({
    TerritoryLeague league = TerritoryLeague.running,
  }) {
    final players = (_playerCache ?? const [])
        .where((t) => t.league == league)
        .toList(growable: false);
    final rivals = (_rivalCache ?? const [])
        .where((t) => t.league == league)
        .toList(growable: false);
    final events = List<TerritoryBattleEvent>.from(_eventsCache ?? const []);
    final preset = _colorCache ?? TerritoryColorPreset.electricBlue;
    final totalPlayerArea = players.fold<double>(0.0, (s, t) => s + t.areaM2);
    final totalStolen = _totalStolenCache ?? 0.0;
    final empireBonus = players.isEmpty
        ? 0
        : players.map((t) => t.empireBonusPercent).reduce(math.max);

    final grouped = <String, _LeaderboardAcc>{};
    grouped['player'] = _LeaderboardAcc(
      ownerId: 'player',
      ownerName: 'Ty',
      isPlayer: true,
      colorHex: preset.hex,
      totalAreaM2: totalPlayerArea,
      territoryCount: players.length,
      strongestTier: players.isEmpty
          ? 0
          : players.map((t) => t.defenseLevel).reduce(math.max),
    );

    for (final rival in rivals) {
      grouped.update(
        rival.ownerId,
        (acc) => acc.add(rival),
        ifAbsent: () => _LeaderboardAcc(
          ownerId: rival.ownerId,
          ownerName: rival.ownerName,
          isPlayer: false,
          colorHex: rival.colorHex,
          totalAreaM2: rival.areaM2,
          territoryCount: 1,
          strongestTier: rival.defenseLevel,
        ),
      );
    }

    final sorted = grouped.values.toList()
      ..sort((a, b) => b.totalAreaM2.compareTo(a.totalAreaM2));

    final leaderboard = <TerritoryLeaderboardEntry>[];
    int playerRank = sorted.length;
    for (int i = 0; i < sorted.length; i++) {
      final item = sorted[i];
      final rank = i + 1;
      if (item.isPlayer) playerRank = rank;
      leaderboard.add(
        TerritoryLeaderboardEntry(
          ownerId: item.ownerId,
          ownerName: item.ownerName,
          isPlayer: item.isPlayer,
          colorHex: item.colorHex,
          totalAreaM2: item.totalAreaM2,
          territoryCount: item.territoryCount,
          strongestTier: item.strongestTier,
          rank: rank,
        ),
      );
    }

    return TerritorySnapshot(
      playerTerritories: players,
      rivalTerritories: rivals,
      events: events,
      leaderboard: leaderboard,
      playerColorPreset: preset,
      totalPlayerAreaM2: totalPlayerArea,
      totalStolenAreaM2: totalStolen,
      playerRank: playerRank,
      activeLeague: league,
      empireBonusPercent: empireBonus,
    );
  }
}

class _LeaderboardAcc {
  _LeaderboardAcc({
    required this.ownerId,
    required this.ownerName,
    required this.isPlayer,
    required this.colorHex,
    required this.totalAreaM2,
    required this.territoryCount,
    required this.strongestTier,
  });

  final String ownerId;
  final String ownerName;
  final bool isPlayer;
  final String colorHex;
  final double totalAreaM2;
  final int territoryCount;
  final int strongestTier;

  _LeaderboardAcc add(CapturedTerritory t) {
    return _LeaderboardAcc(
      ownerId: ownerId,
      ownerName: ownerName,
      isPlayer: isPlayer,
      colorHex: colorHex,
      totalAreaM2: totalAreaM2 + t.areaM2,
      territoryCount: territoryCount + 1,
      strongestTier: math.max(strongestTier, t.defenseLevel),
    );
  }
}
