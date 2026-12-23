import 'dart:math' as math;

import 'package:latlong2/latlong.dart' as ll;

class MapArea {
  final String id;
  final List<ll.LatLng> boundary;
  final List<List<ll.LatLng>> innerBoundaries; // holes
  final double areaKm2;
  final DateTime createdAt;
  final String color; // hex color

  MapArea({
    required this.id,
    required this.boundary,
    this.innerBoundaries = const [],
    required this.areaKm2,
    required this.createdAt,
    required this.color,
  });

  factory MapArea.fromJson(Map<String, dynamic> json) {
    return MapArea(
      id: json['id'] as String,
      boundary: _parseBoundary(json['boundary']),
      innerBoundaries: _parseInnerBoundaries(json['innerBoundaries']),
      areaKm2: (json['areaKm2'] as num).toDouble(),
      createdAt: DateTime.parse(json['createdAt'] as String),
      color: json['color'] as String,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'boundary': boundary
          .map((p) => {'lat': p.latitude, 'lng': p.longitude})
          .toList(),
      'innerBoundaries': innerBoundaries
          .map(
            (hole) => hole
                .map((p) => {'lat': p.latitude, 'lng': p.longitude})
                .toList(),
          )
          .toList(),
      'areaKm2': areaKm2,
      'createdAt': createdAt.toIso8601String(),
      'color': color,
    };
  }
}

class HexCell {
  final String id;
  final int level;
  final double radiusMeters;
  final int q;
  final int r;
  final ll.LatLng center;
  final List<ll.LatLng> polygon;
  final int visitCount;
  final bool isBoundary;
  final bool isFilled;
  final Set<String> activityTypes;

  const HexCell({
    required this.id,
    required this.level,
    required this.radiusMeters,
    required this.q,
    required this.r,
    required this.center,
    required this.polygon,
    required this.visitCount,
    required this.isBoundary,
    required this.isFilled,
    required this.activityTypes,
  });
}

class HexTerritory {
  final List<HexCell> cells;
  final List<MapArea> filledAreas;
  final List<double> levelSizesMeters;

  const HexTerritory({
    required this.cells,
    required this.filledAreas,
    required this.levelSizesMeters,
  });

  List<HexCell> get boundaryCells =>
      cells.where((cell) => cell.isBoundary).toList(growable: false);

  List<HexCell> get filledCells =>
      cells.where((cell) => cell.isFilled).toList(growable: false);
}

class GpsRoute {
  final String id;
  final List<ll.LatLng> points;
  final bool isClosedLoop;
  final DateTime? recordedAt;
  final String? sessionId;
  final String? trainingType;
  final String activityType; // 'running' or 'cycling'

  GpsRoute({
    required this.id,
    required this.points,
    required this.isClosedLoop,
    this.recordedAt,
    this.sessionId,
    this.trainingType,
    this.activityType = 'running',
  });

  factory GpsRoute.fromJson(Map<String, dynamic> json) {
    return GpsRoute(
      id: json['id'] as String,
      points: _parsePoints(json['points']),
      isClosedLoop: json['isClosedLoop'] as bool,
      recordedAt: json['recordedAt'] != null
          ? DateTime.tryParse(json['recordedAt'] as String)
          : null,
      sessionId: json['sessionId'] as String?,
      trainingType: json['trainingType'] as String?,
      activityType: json['activityType'] as String? ?? 'running',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'points': points
          .map((p) => {'lat': p.latitude, 'lng': p.longitude})
          .toList(),
      'isClosedLoop': isClosedLoop,
      'recordedAt': recordedAt?.toIso8601String(),
      'sessionId': sessionId,
      'trainingType': trainingType,
      'activityType': activityType,
    };
  }
}

List<ll.LatLng> _parseBoundary(dynamic value) {
  if (value is! List) return <ll.LatLng>[];
  return value.whereType<Map>().map((p) {
    final point = Map<String, dynamic>.from(p);
    return ll.LatLng(
      (point['lat'] as num?)?.toDouble() ?? 0,
      (point['lng'] as num?)?.toDouble() ?? 0,
    );
  }).toList();
}

List<List<ll.LatLng>> _parseInnerBoundaries(dynamic value) {
  if (value is! List) return <List<ll.LatLng>>[];
  return value
      .whereType<List>()
      .map(
        (hole) => hole.whereType<Map>().map((p) {
          final point = Map<String, dynamic>.from(p);
          return ll.LatLng(
            (point['lat'] as num?)?.toDouble() ?? 0,
            (point['lng'] as num?)?.toDouble() ?? 0,
          );
        }).toList(),
      )
      .toList();
}

List<ll.LatLng> _parsePoints(dynamic value) {
  if (value is! List) return <ll.LatLng>[];
  return value.whereType<Map>().map((p) {
    final point = Map<String, dynamic>.from(p);
    return ll.LatLng(
      (point['lat'] as num?)?.toDouble() ?? 0,
      (point['lng'] as num?)?.toDouble() ?? 0,
    );
  }).toList();
}

// Helper class to detect intersections and create polygons
class GeometryUtils {
  /// Calculate polygon area using Shoelace formula
  static double calculatePolygonArea(List<ll.LatLng> points) {
    if (points.length < 3) return 0;

    // Calculate centroid
    double lat = 0, lng = 0;
    for (final p in points) {
      lat += p.latitude;
      lng += p.longitude;
    }
    lat /= points.length;
    lng /= points.length;
    final centroid = ll.LatLng(lat, lng);

    // Simple approximation using total perimeter
    double area = 0;
    for (int i = 0; i < points.length; i++) {
      final p1 = _toCartesian(points[i], centroid);
      final p2 = _toCartesian(points[(i + 1) % points.length], centroid);
      area += p1.x * p2.y - p1.y * p2.x;
    }
    area = area.abs() / 2;

    // Convert back to km² (rough approximation)
    final avgLatRad = centroid.latitude * 3.14159 / 180;
    const metersPerDegLat = 111320.0;
    final metersPerDegLng =
        metersPerDegLat *
        (1 - 0.00335 * (2 * avgLatRad - avgLatRad * avgLatRad));

    return area / (metersPerDegLat * metersPerDegLng) / 1e6;
  }

  static bool isPointInsidePolygon(ll.LatLng point, List<ll.LatLng> polygon) {
    if (polygon.length < 3) return false;

    var inside = false;
    for (int i = 0, j = polygon.length - 1; i < polygon.length; j = i++) {
      final xi = polygon[i].longitude;
      final yi = polygon[i].latitude;
      final xj = polygon[j].longitude;
      final yj = polygon[j].latitude;

      final intersects =
          ((yi > point.latitude) != (yj > point.latitude)) &&
          (point.longitude <
              (xj - xi) *
                      (point.latitude - yi) /
                      ((yj - yi).abs().clamp(1e-12, double.infinity)) +
                  xi);
      if (intersects) {
        inside = !inside;
      }
    }

    return inside;
  }

  static ll.LatLng centroid(List<ll.LatLng> points) {
    if (points.isEmpty) {
      return const ll.LatLng(0, 0);
    }

    double sumLat = 0;
    double sumLng = 0;
    for (final point in points) {
      sumLat += point.latitude;
      sumLng += point.longitude;
    }
    return ll.LatLng(sumLat / points.length, sumLng / points.length);
  }

  static _Point _toCartesian(ll.LatLng p, ll.LatLng center) {
    const metersPerDegLat = 111320.0;
    final metersPerDegLng =
        metersPerDegLat *
        (1 -
            0.00335 *
                (2 * center.latitude * 3.14159 / 180 -
                    (center.latitude * 3.14159 / 180).abs()));
    return _Point(
      (p.longitude - center.longitude) * metersPerDegLng,
      (p.latitude - center.latitude) * metersPerDegLat,
    );
  }

  /// Check if two line segments intersect
  static bool segmentsIntersect(
    ll.LatLng a1,
    ll.LatLng a2,
    ll.LatLng b1,
    ll.LatLng b2,
  ) {
    final d1 = _crossProduct(a2, a1, b1);
    final d2 = _crossProduct(a2, a1, b2);
    final d3 = _crossProduct(b2, b1, a1);
    final d4 = _crossProduct(b2, b1, a2);

    if (((d1 > 0 && d2 < 0) || (d1 < 0 && d2 > 0)) &&
        ((d3 > 0 && d4 < 0) || (d3 < 0 && d4 > 0))) {
      return true;
    }
    return false;
  }

  static double _crossProduct(ll.LatLng o, ll.LatLng a, ll.LatLng b) {
    return (a.longitude - o.longitude) * (b.latitude - o.latitude) -
        (a.latitude - o.latitude) * (b.longitude - o.longitude);
  }

  /// Find self-intersection points in a route
  static List<ll.LatLng> findSelfIntersections(List<ll.LatLng> points) {
    final intersections = <ll.LatLng>[];

    for (int i = 0; i < points.length - 3; i++) {
      for (int j = i + 2; j < points.length - 1; j++) {
        if (segmentsIntersect(
          points[i],
          points[i + 1],
          points[j],
          points[j + 1],
        )) {
          intersections.add(_midpoint(points[i], points[j]));
        }
      }
    }

    return intersections;
  }

  static ll.LatLng _midpoint(ll.LatLng a, ll.LatLng b) {
    return ll.LatLng(
      (a.latitude + b.latitude) / 2,
      (a.longitude + b.longitude) / 2,
    );
  }
}

class HexGridUtils {
  static const double sqrt3 = 1.7320508075688772;
  static const int _maxProcessedRoutes = 120;
  static const int _maxHexCells = 8000;
  static const int _maxFilledAreaCells = 2500;
  static const int _maxCombinedFillOccupiedCells = 1600;
  static const int _maxCombinedFillSpan = 70;
  static const ll.Distance _distance = ll.Distance();
  static const List<(int, int)> _hexNeighbors = [
    (1, 0),
    (1, -1),
    (0, -1),
    (-1, 0),
    (-1, 1),
    (0, 1),
  ];

  static ({int capturedHexes, int filledAreas}) countTerritoryMetrics(
    List<GpsRoute> routes, {
    List<double> levelSizesMeters = const [35, 175, 875],
  }) {
    if (routes.isEmpty) {
      return (capturedHexes: 0, filledAreas: 0);
    }
    final core = _computeTerritoryCore(
      routes,
      levelSizesMeters: levelSizesMeters,
    );
    var capturedHexes = 0;
    for (final id in core.filledIds) {
      if (core.visited.containsKey(id)) {
        capturedHexes++;
      }
    }
    return (capturedHexes: capturedHexes, filledAreas: core.filledAreas.length);
  }

  static HexTerritory buildTerritory(
    List<GpsRoute> routes, {
    List<double> levelSizesMeters = const [35, 175, 875],
  }) {
    if (routes.isEmpty) {
      return HexTerritory(
        cells: const [],
        filledAreas: const [],
        levelSizesMeters: levelSizesMeters,
      );
    }

    final core = _computeTerritoryCore(
      routes,
      levelSizesMeters: levelSizesMeters,
    );
    final centroid = core.centroid;
    final visited = core.visited;
    final filledAreas = core.filledAreas;
    final filledIds = core.filledIds;

    final cells =
        visited.values.map((cell) {
          final polygon = polygonForAxialCell(
            origin: centroid,
            q: cell.q,
            r: cell.r,
            radiusMeters: cell.radiusMeters,
          );
          final cellId = '${cell.level}_${cell.q}_${cell.r}';

          return HexCell(
            id: cellId,
            level: cell.level,
            radiusMeters: cell.radiusMeters,
            q: cell.q,
            r: cell.r,
            center: cell.center,
            polygon: polygon,
            visitCount: cell.visitCount,
            isBoundary: true,
            isFilled: filledIds.contains(cellId),
            activityTypes: Set<String>.unmodifiable(cell.activityTypes),
          );
        }).toList()..sort((a, b) {
          final levelCompare = a.level.compareTo(b.level);
          if (levelCompare != 0) return levelCompare;
          return a.id.compareTo(b.id);
        });

    return HexTerritory(
      cells: cells,
      filledAreas: filledAreas,
      levelSizesMeters: levelSizesMeters,
    );
  }

  static ({
    ll.LatLng centroid,
    Map<String, _HexCellAccumulator> visited,
    List<MapArea> filledAreas,
    Set<String> filledIds,
  })
  _computeTerritoryCore(
    List<GpsRoute> routes, {
    List<double> levelSizesMeters = const [35, 175, 875],
  }) {
    final selectedRoutes = routes.length > _maxProcessedRoutes
        ? routes.sublist(routes.length - _maxProcessedRoutes)
        : routes;

    final centroid = GeometryUtils.centroid(
      selectedRoutes.expand((route) => route.points).toList(growable: false),
    );
    final visited = <String, _HexCellAccumulator>{};
    final filledAreas = <MapArea>[];

    for (final route in selectedRoutes) {
      if (route.points.length < 2) {
        continue;
      }

      for (
        int segmentIndex = 0;
        segmentIndex < route.points.length - 1;
        segmentIndex++
      ) {
        final segmentPoints = _sampleSegmentForHexes(
          route.points[segmentIndex],
          route.points[segmentIndex + 1],
          levelSizesMeters.first,
        );

        for (final point in segmentPoints) {
          for (int level = 0; level < levelSizesMeters.length; level++) {
            if (visited.length >= _maxHexCells) {
              break;
            }
            final radius = levelSizesMeters[level];
            final axial = _pixelToAxial(_project(point, centroid), radius);
            final rounded = _hexRound(axial.q, axial.r);
            final key = '${level}_${rounded.$1}_${rounded.$2}';

            visited.update(
              key,
              (existing) => existing.addVisit(route.activityType),
              ifAbsent: () => _HexCellAccumulator(
                level: level,
                radiusMeters: radius,
                q: rounded.$1,
                r: rounded.$2,
                center: _unproject(
                  _hexToPixel(rounded.$1, rounded.$2, radius),
                  centroid,
                ),
                activityTypes: {route.activityType},
              ),
            );
          }
          if (visited.length >= _maxHexCells) {
            break;
          }
        }

        if (visited.length >= _maxHexCells) {
          break;
        }
      }

      if (visited.length >= _maxHexCells) {
        break;
      }

      if (route.isClosedLoop &&
          route.points.length >= 3 &&
          route.points.length <= 300 &&
          _estimateBoundingBoxAreaKm2(route.points) <= 6) {
        filledAreas.addAll(
          _buildFilledAreasForRoute(
            route: route,
            centroid: centroid,
            radiusMeters: levelSizesMeters.first,
          ),
        );
      }
    }

    filledAreas.addAll(
      _buildEnclosedAreasFromVisited(
        visited: visited,
        centroid: centroid,
        radiusMeters: levelSizesMeters.first,
      ),
    );

    final filledIds = <String>{};
    for (final area in filledAreas) {
      final centerPoint = GeometryUtils.centroid(area.boundary);
      final axial = _pixelToAxial(
        _project(centerPoint, centroid),
        levelSizesMeters.first,
      );
      final rounded = _hexRound(axial.q, axial.r);
      filledIds.add('0_${rounded.$1}_${rounded.$2}');
    }

    return (
      centroid: centroid,
      visited: visited,
      filledAreas: filledAreas,
      filledIds: filledIds,
    );
  }

  static List<MapArea> _buildEnclosedAreasFromVisited({
    required Map<String, _HexCellAccumulator> visited,
    required ll.LatLng centroid,
    required double radiusMeters,
  }) {
    final occupied = <String, _HexCellAccumulator>{
      for (final cell in visited.values.where((cell) => cell.level == 0))
        '${cell.q}_${cell.r}': cell,
    };

    if (occupied.length < 6) {
      return const [];
    }

    if (occupied.length > _maxCombinedFillOccupiedCells) {
      return const [];
    }

    final first = occupied.values.first;
    int minQ = first.q;
    int maxQ = first.q;
    int minR = first.r;
    int maxR = first.r;

    for (final cell in occupied.values.skip(1)) {
      minQ = math.min(minQ, cell.q);
      maxQ = math.max(maxQ, cell.q);
      minR = math.min(minR, cell.r);
      maxR = math.max(maxR, cell.r);
    }

    if (maxQ - minQ > _maxCombinedFillSpan ||
        maxR - minR > _maxCombinedFillSpan) {
      return const [];
    }

    const padding = 3;
    minQ -= padding;
    maxQ += padding;
    minR -= padding;
    maxR += padding;

    final outside = <String>{};
    final queue = <(int, int)>[];

    void enqueueIfEmpty(int q, int r) {
      final key = '${q}_$r';
      if (occupied.containsKey(key) || outside.contains(key)) {
        return;
      }
      outside.add(key);
      queue.add((q, r));
    }

    for (int q = minQ; q <= maxQ; q++) {
      enqueueIfEmpty(q, minR);
      enqueueIfEmpty(q, maxR);
    }
    for (int r = minR; r <= maxR; r++) {
      enqueueIfEmpty(minQ, r);
      enqueueIfEmpty(maxQ, r);
    }

    var cursor = 0;
    while (cursor < queue.length) {
      final current = queue[cursor++];
      for (final neighbor in _hexNeighbors) {
        final nq = current.$1 + neighbor.$1;
        final nr = current.$2 + neighbor.$2;
        if (nq < minQ || nq > maxQ || nr < minR || nr > maxR) {
          continue;
        }
        enqueueIfEmpty(nq, nr);
      }
    }

    final filledAreas = <MapArea>[];
    final enclosed = <String>{};

    for (int q = minQ + 1; q < maxQ; q++) {
      for (int r = minR + 1; r < maxR; r++) {
        final key = '${q}_$r';
        if (occupied.containsKey(key) || outside.contains(key)) {
          continue;
        }
        enclosed.add(key);
      }
    }

    if (enclosed.isEmpty) {
      return const [];
    }

    if (enclosed.length > _maxFilledAreaCells) {
      return const [];
    }

    final processed = <String>{};
    for (final seed in enclosed) {
      if (processed.contains(seed)) {
        continue;
      }

      final component = <(int, int)>[];
      final componentActivities = <String>{};
      final localQueue = <String>[seed];
      processed.add(seed);

      while (localQueue.isNotEmpty) {
        final key = localQueue.removeLast();
        final parts = key.split('_');
        final q = int.parse(parts[0]);
        final r = int.parse(parts[1]);
        component.add((q, r));

        for (final neighbor in _hexNeighbors) {
          final nq = q + neighbor.$1;
          final nr = r + neighbor.$2;
          final neighborKey = '${nq}_$nr';

          final occupiedNeighbor = occupied[neighborKey];
          if (occupiedNeighbor != null) {
            componentActivities.addAll(occupiedNeighbor.activityTypes);
          }

          if (!enclosed.contains(neighborKey) ||
              processed.contains(neighborKey)) {
            continue;
          }
          processed.add(neighborKey);
          localQueue.add(neighborKey);
        }

        if (filledAreas.length + component.length >= _maxFilledAreaCells) {
          break;
        }
      }

      final color = _colorForActivityTypes(componentActivities);
      for (final cell in component) {
        filledAreas.add(
          MapArea(
            id: 'filled_combo_${cell.$1}_${cell.$2}',
            boundary: polygonForAxialCell(
              origin: centroid,
              q: cell.$1,
              r: cell.$2,
              radiusMeters: radiusMeters,
            ),
            areaKm2: _hexAreaKm2(radiusMeters),
            createdAt: DateTime.now(),
            color: color,
          ),
        );
        if (filledAreas.length >= _maxFilledAreaCells) {
          return filledAreas;
        }
      }
    }

    return filledAreas;
  }

  static List<ll.LatLng> _sampleSegmentForHexes(
    ll.LatLng start,
    ll.LatLng end,
    double smallestRadiusMeters,
  ) {
    final segmentLengthMeters = _distance.as(ll.LengthUnit.Meter, start, end);
    if (segmentLengthMeters <= 0.1) {
      return [start];
    }

    final stepMeters = math.max(8.0, smallestRadiusMeters * 0.55);
    final steps = math.max(1, (segmentLengthMeters / stepMeters).ceil());
    final points = <ll.LatLng>[];

    for (int i = 0; i <= steps; i++) {
      final t = i / steps;
      points.add(
        ll.LatLng(
          start.latitude + (end.latitude - start.latitude) * t,
          start.longitude + (end.longitude - start.longitude) * t,
        ),
      );
    }

    return points;
  }

  static List<ll.LatLng> polygonForCell({
    required ll.LatLng center,
    required double radiusMeters,
  }) {
    final points = <ll.LatLng>[];
    for (int i = 0; i < 6; i++) {
      final angle = (math.pi / 180) * (60 * i - 30);
      final dx = radiusMeters * math.cos(angle);
      final dy = radiusMeters * math.sin(angle);
      points.add(_offset(center, dx, dy));
    }
    return points;
  }

  static List<ll.LatLng> polygonForAxialCell({
    required ll.LatLng origin,
    required int q,
    required int r,
    required double radiusMeters,
  }) {
    final center = _hexToPixel(q, r, radiusMeters);
    final points = <ll.LatLng>[];

    for (int i = 0; i < 6; i++) {
      final angle = (math.pi / 180) * (60 * i - 30);
      final vertex = (
        x: center.x + radiusMeters * math.cos(angle),
        y: center.y + radiusMeters * math.sin(angle),
      );
      points.add(_unproject(vertex, origin));
    }

    return points;
  }

  static List<MapArea> _buildFilledAreasForRoute({
    required GpsRoute route,
    required ll.LatLng centroid,
    required double radiusMeters,
  }) {
    final polygon = _thinRoute(route.points, targetMaxPoints: 160);

    double minLat = polygon.first.latitude;
    double maxLat = polygon.first.latitude;
    double minLng = polygon.first.longitude;
    double maxLng = polygon.first.longitude;
    for (final point in polygon) {
      minLat = math.min(minLat, point.latitude);
      maxLat = math.max(maxLat, point.latitude);
      minLng = math.min(minLng, point.longitude);
      maxLng = math.max(maxLng, point.longitude);
    }

    final latStep = radiusMeters / 111320 * 1.2;
    final lngMetersPerDegree = math.max(
      1e-6,
      (111320 * math.cos(centroid.latitude * math.pi / 180)).abs(),
    );
    final lngStep = radiusMeters / lngMetersPerDegree * 1.2;

    final fillHexes = <String, List<ll.LatLng>>{};
    var scannedPoints = 0;
    for (double lat = minLat; lat <= maxLat; lat += latStep) {
      for (double lng = minLng; lng <= maxLng; lng += lngStep) {
        scannedPoints += 1;
        if (scannedPoints > _maxFilledAreaCells) {
          break;
        }
        final point = ll.LatLng(lat, lng);
        if (!GeometryUtils.isPointInsidePolygon(point, polygon)) {
          continue;
        }

        final axial = _pixelToAxial(_project(point, centroid), radiusMeters);
        final rounded = _hexRound(axial.q, axial.r);
        fillHexes.putIfAbsent(
          '${rounded.$1}_${rounded.$2}',
          () => polygonForAxialCell(
            origin: centroid,
            q: rounded.$1,
            r: rounded.$2,
            radiusMeters: radiusMeters,
          ),
        );
      }
      if (scannedPoints > _maxFilledAreaCells) {
        break;
      }
    }

    if (fillHexes.isEmpty) {
      return const [];
    }

    return fillHexes.entries
        .map((entry) {
          return MapArea(
            id: 'filled_${route.id}_${entry.key}',
            boundary: entry.value,
            areaKm2: GeometryUtils.calculatePolygonArea(entry.value),
            createdAt: DateTime.now(),
            color: TrainingTypeColors.getColor(route.trainingType),
          );
        })
        .toList(growable: false);
  }

  static List<ll.LatLng> _thinRoute(
    List<ll.LatLng> points, {
    required int targetMaxPoints,
  }) {
    if (points.length <= targetMaxPoints) {
      return List<ll.LatLng>.from(points);
    }

    final result = <ll.LatLng>[];
    final step = math.max(1, (points.length / targetMaxPoints).ceil());
    for (int i = 0; i < points.length; i += step) {
      result.add(points[i]);
    }
    if (result.last != points.last) {
      result.add(points.last);
    }
    return result;
  }

  static double _estimateBoundingBoxAreaKm2(List<ll.LatLng> points) {
    if (points.isEmpty) return 0;
    double minLat = points.first.latitude;
    double maxLat = points.first.latitude;
    double minLng = points.first.longitude;
    double maxLng = points.first.longitude;

    for (final point in points) {
      minLat = math.min(minLat, point.latitude);
      maxLat = math.max(maxLat, point.latitude);
      minLng = math.min(minLng, point.longitude);
      maxLng = math.max(maxLng, point.longitude);
    }

    final midLatRad = ((minLat + maxLat) / 2) * math.pi / 180;
    final widthKm = (maxLng - minLng).abs() * 111.32 * math.cos(midLatRad);
    final heightKm = (maxLat - minLat).abs() * 111.32;
    return widthKm * heightKm;
  }

  static double _hexAreaKm2(double radiusMeters) {
    final areaM2 = (3 * sqrt3 / 2) * radiusMeters * radiusMeters;
    return areaM2 / 1000000;
  }

  static String _colorForActivityTypes(Set<String> activityTypes) {
    final hasRunning = activityTypes.any(
      (type) =>
          type == 'running' ||
          type == 'trailRunning' ||
          type == 'walking' ||
          type == 'hiking',
    );
    final hasCycling = activityTypes.any(
      (type) => type == 'cycling' || type == 'mountainBiking',
    );

    if (hasRunning && hasCycling) {
      return '#3D74C5';
    }
    if (hasCycling) {
      return '#2E8B74';
    }
    return '#CB6A3C';
  }

  static ({double x, double y}) _project(ll.LatLng point, ll.LatLng origin) {
    final latRad = origin.latitude * math.pi / 180;
    final metersPerDegLat = 111320.0;
    final metersPerDegLng = 111320.0 * math.cos(latRad);

    return (
      x: (point.longitude - origin.longitude) * metersPerDegLng,
      y: (point.latitude - origin.latitude) * metersPerDegLat,
    );
  }

  static ({double x, double y}) projectPoint(
    ll.LatLng point,
    ll.LatLng origin,
  ) {
    return _project(point, origin);
  }

  static ll.LatLng _unproject(({double x, double y}) point, ll.LatLng origin) {
    final latRad = origin.latitude * math.pi / 180;
    final metersPerDegLat = 111320.0;
    final metersPerDegLng = 111320.0 * math.cos(latRad);

    return ll.LatLng(
      origin.latitude + point.y / metersPerDegLat,
      origin.longitude + point.x / metersPerDegLng,
    );
  }

  static ll.LatLng unprojectPoint(
    ({double x, double y}) point,
    ll.LatLng origin,
  ) {
    return _unproject(point, origin);
  }

  static ({double q, double r}) _pixelToAxial(
    ({double x, double y}) point,
    double radiusMeters,
  ) {
    final q = ((sqrt3 / 3) * point.x - point.y / 3) / radiusMeters;
    final r = ((2 / 3) * point.y) / radiusMeters;
    return (q: q, r: r);
  }

  static ({double x, double y}) _hexToPixel(int q, int r, double radiusMeters) {
    final x = radiusMeters * sqrt3 * (q + r / 2);
    final y = radiusMeters * 1.5 * r;
    return (x: x, y: y);
  }

  static (int, int) _hexRound(double q, double r) {
    final s = -q - r;

    var rq = q.roundToDouble();
    var rr = r.roundToDouble();
    var rs = s.roundToDouble();

    final qDiff = (rq - q).abs();
    final rDiff = (rr - r).abs();
    final sDiff = (rs - s).abs();

    if (qDiff > rDiff && qDiff > sDiff) {
      rq = -rr - rs;
    } else if (rDiff > sDiff) {
      rr = -rq - rs;
    } else {
      rs = -rq - rr;
    }

    return (rq.toInt(), rr.toInt());
  }

  static ll.LatLng _offset(ll.LatLng center, double dxMeters, double dyMeters) {
    final metersPerDegLat = 111320.0;
    final metersPerDegLng =
        111320.0 * math.cos(center.latitude * math.pi / 180);

    return ll.LatLng(
      center.latitude + dyMeters / metersPerDegLat,
      center.longitude + dxMeters / metersPerDegLng,
    );
  }
}

class _HexCellAccumulator {
  final int level;
  final double radiusMeters;
  final int q;
  final int r;
  final ll.LatLng center;
  final Set<String> activityTypes;
  int visitCount = 1;

  _HexCellAccumulator({
    required this.level,
    required this.radiusMeters,
    required this.q,
    required this.r,
    required this.center,
    required this.activityTypes,
  });

  _HexCellAccumulator addVisit(String activityType) {
    activityTypes.add(activityType);
    visitCount += 1;
    return this;
  }
}

class _Point {
  final double x, y;
  _Point(this.x, this.y);
}

// Training type to color mapping
class TrainingTypeColors {
  static String getColor(String? trainingType) {
    switch (trainingType) {
      case 'rest':
      case 'recovery':
        return '#9E9E9E';
      case 'easyRun':
        return '#2196F3';
      case 'tempoRun':
        return '#FF9800';
      case 'intervals':
        return '#F44336';
      case 'longRun':
        return '#9C27B0';
      case 'race':
        return '#FFD700';
      case 'strength':
        return '#009688';
      case 'crossTraining':
        return '#3F51B5';
      default:
        return '#2196F3';
    }
  }
}
