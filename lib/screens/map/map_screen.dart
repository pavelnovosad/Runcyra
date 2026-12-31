import '../../services/crash_reporting_service.dart';
import '../../widgets/cyra/modal_semantics_scope.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart' as ll;

import '../../models/map/territory_models.dart';
import '../../models/map_area.dart';
import '../../services/haptic_service.dart';
import '../../services/preferences/unit_preferences_service.dart';
import '../../services/map/map_config.dart';
import '../../services/map/personal_heatmap_service.dart';
import '../../services/map/territory_capture_service.dart';
import '../../services/map_service.dart';
import '../../services/offline/offline_mode_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/map/map_tile_presets.dart';
import '../../widgets/map/territory_share_card_modal.dart';
import '../../widgets/map/territory_sheets.dart';
import '../training/activity_recording_screen.dart';
import 'mapy_route_planner_screen.dart';
import '../../widgets/cyra/cyra_focusable_tap.dart';
import '../../localization/app_strings.dart';
import '../../widgets/common/accessible_map_scope.dart';
import '../../widgets/common/map_directional_pan_overlay.dart';
import '../../widgets/cyra/cyra_route_title.dart';

enum _MapBaseStyle { outdoor, satellite, terrain }

enum _MapActivityFilter { all, running, cycling }

class _PlaceResult {
  const _PlaceResult({
    required this.name,
    required this.subtitle,
    required this.location,
  });

  final String name;
  final String subtitle;
  final ll.LatLng location;
}

/// Clean Swiss Athletic running & route map — free of conquest game clutter.
class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  static const ll.LatLng _defaultCenter = ll.LatLng(50.0755, 14.4378);
  static const int _maxRenderedRoutes = 150;

  final MapService _mapService = MapService();
  final MapController _mapController = MapController();
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();

  Timer? _searchDebounce;
  List<GpsRoute> _routes = const [];
  List<_PlaceResult> _searchResults = const [];
  Position? _currentPosition;

  bool _isLoadingRoutes = true;
  bool _isSearching = false;
  bool _followLocation = true;
  bool _mapReady = false;

  _MapBaseStyle _baseStyle = _MapBaseStyle.outdoor;
  _MapActivityFilter _activityFilter = _MapActivityFilter.all;
  bool _showRoutes = true;
  bool _showHeatmap = false;
  bool _showHikingOverlay = false;
  bool _showCyclingOverlay = false;
  bool _showTerritories = true;
  bool _showRivalTerritories = true;
  bool _isDarkMap = false;

  TerritorySnapshot? _territorySnapshot;
  TerritoryLeague _activeLeague = TerritoryLeague.running;

  Color get _chromeText => _isDarkMap ? Colors.white : AppTheme.shellText;
  Color get _chromeMuted =>
      _isDarkMap ? const Color(0xFFB0B8C8) : AppTheme.shellMuted;
  Color get _chromeDivider =>
      _isDarkMap ? Colors.white.withValues(alpha: 0.12) : AppTheme.hairline;

  double _currentZoom = 13.5;
  bool _showCompassReset = false;

  List<GpsRoute>? _cachedRoutesSource;
  int _cachedRoutesLength = -1;
  _MapActivityFilter? _cachedActivityFilter;
  List<GpsRoute>? _cachedFilteredRoutes;
  PersonalHeatmapStats? _cachedStats;
  bool? _cachedShowRoutes;
  int? _cachedRouteZoomBucket;
  LatLngBounds? _cachedRouteBounds;
  List<Polyline> _cachedRoutePolylines = const <Polyline>[];
  int _statsComputeToken = 0;
  bool? _cachedShowHeatmap;
  int? _cachedHeatmapZoomBucket;
  LatLngBounds? _cachedHeatmapBounds;
  List<Polyline> _cachedHeatmapPolylines = const <Polyline>[];

  TerritorySnapshot? _cachedTerritorySnapshot;
  bool? _cachedShowTerritories;
  bool? _cachedShowRivalTerritories;
  bool? _cachedIsDarkMap;
  int? _cachedTerritoryZoomTier;
  LatLngBounds? _cachedTerritoryBounds;
  List<Polygon> _cachedTerritoryPolygons = const <Polygon>[];
  List<Marker> _cachedTerritoryMarkers = const <Marker>[];
  final Map<String, ({int length, LatLngBounds bounds})> _territoryBoundsCache =
      <String, ({int length, LatLngBounds bounds})>{};

  static int _territoryZoomTier(double zoom) {
    if (zoom >= 13.0) return 2;
    if (zoom >= 11.2) return 1;
    return 0;
  }

  static bool _boundsIntersect(LatLngBounds a, LatLngBounds b) {
    return !(a.east < b.west ||
        a.west > b.east ||
        a.north < b.south ||
        a.south > b.north);
  }

  static bool _boundsContains(LatLngBounds outer, LatLngBounds inner) {
    return inner.south >= outer.south &&
        inner.north <= outer.north &&
        inner.west >= outer.west &&
        inner.east <= outer.east;
  }

  LatLngBounds? _safeVisibleBounds() {
    if (!_mapReady) return null;
    try {
      return _mapController.camera.visibleBounds;
    } catch (_) {
      return null;
    }
  }

  LatLngBounds? _safePaddedViewportBounds() {
    final visible = _safeVisibleBounds();
    if (visible == null) return null;
    final dLat = (visible.north - visible.south).abs() * 0.35;
    final dLng = (visible.east - visible.west).abs() * 0.35;
    return LatLngBounds(
      ll.LatLng(
        (visible.south - dLat).clamp(-85.0, 85.0),
        (visible.west - dLng).clamp(-180.0, 180.0),
      ),
      ll.LatLng(
        (visible.north + dLat).clamp(-85.0, 85.0),
        (visible.east + dLng).clamp(-180.0, 180.0),
      ),
    );
  }

  LatLngBounds? _boundsForTerritory(CapturedTerritory t) {
    final pts = t.polygon;
    if (pts.length < 3) return null;
    final cached = _territoryBoundsCache[t.id];
    if (cached != null && cached.length == pts.length) {
      return cached.bounds;
    }
    double minLat = pts.first.latitude;
    double maxLat = pts.first.latitude;
    double minLng = pts.first.longitude;
    double maxLng = pts.first.longitude;
    for (int i = 1; i < pts.length; i++) {
      final p = pts[i];
      if (p.latitude < minLat) minLat = p.latitude;
      if (p.latitude > maxLat) maxLat = p.latitude;
      if (p.longitude < minLng) minLng = p.longitude;
      if (p.longitude > maxLng) maxLng = p.longitude;
    }
    final bounds = LatLngBounds(
      ll.LatLng(minLat, minLng),
      ll.LatLng(maxLat, maxLng),
    );
    _territoryBoundsCache[t.id] = (length: pts.length, bounds: bounds);
    return bounds;
  }

  ({
    List<GpsRoute> filteredRoutes,
    PersonalHeatmapStats stats,
    List<Polyline> routePolylines,
    List<Polyline> heatmapPolylines,
  })
  _resolveMemoizedLayers() {
    final bool routesChanged =
        !identical(_routes, _cachedRoutesSource) ||
        _routes.length != _cachedRoutesLength ||
        _activityFilter != _cachedActivityFilter ||
        _cachedFilteredRoutes == null ||
        _cachedStats == null;

    if (routesChanged) {
      _cachedRoutesSource = _routes;
      _cachedRoutesLength = _routes.length;
      _cachedActivityFilter = _activityFilter;
      _cachedFilteredRoutes = _filteredRoutes;
      final filteredForStats = _cachedFilteredRoutes!;
      int totalPts = 0;
      for (final r in filteredForStats) {
        totalPts += r.points.length;
      }
      if (totalPts >= 500) {
        _cachedStats ??= PersonalHeatmapStats.empty;
        final token = ++_statsComputeToken;
        unawaited(
          compute(
            PersonalHeatmapService.calculateStatsIsolate,
            filteredForStats,
          ).then((stats) {
            if (!mounted || token != _statsComputeToken) return;
            setState(() {
              _cachedStats = stats;
            });
          }),
        );
      } else {
        _statsComputeToken++;
        _cachedStats = PersonalHeatmapService.instance.calculateStats(
          filteredForStats,
        );
      }
    }

    final filtered = _cachedFilteredRoutes!;
    final zoomBucket = _currentZoom.round();
    final visibleForRoutes = _showRoutes ? _safeVisibleBounds() : null;
    final bool routeBoundsEscaped =
        _showRoutes &&
        visibleForRoutes != null &&
        (_cachedRouteBounds == null ||
            !_boundsContains(_cachedRouteBounds!, visibleForRoutes));
    if (routesChanged ||
        _showRoutes != _cachedShowRoutes ||
        (_showRoutes && zoomBucket != _cachedRouteZoomBucket) ||
        routeBoundsEscaped) {
      _cachedShowRoutes = _showRoutes;
      _cachedRouteZoomBucket = zoomBucket;
      if (_showRoutes) {
        final padded = _safePaddedViewportBounds();
        _cachedRouteBounds = padded;
        final culled = <Polyline>[];
        for (final r in filtered) {
          if (r.points.length < 2) continue;
          if (padded != null) {
            final b = PersonalHeatmapService.instance.boundsForRoute(r);
            if (b == null ||
                !PersonalHeatmapService.boundsIntersect(b, padded)) {
              continue;
            }
          }
          culled.add(
            Polyline(
              points: PersonalHeatmapService.simplifyForZoom(
                r.points,
                _currentZoom,
              ),
              color: AppTheme.trackOrange,
              strokeWidth: 3.2,
              strokeCap: StrokeCap.round,
              strokeJoin: StrokeJoin.round,
            ),
          );
        }
        _cachedRoutePolylines = culled;
      } else {
        _cachedRouteBounds = null;
        _cachedRoutePolylines = const <Polyline>[];
      }
    }

    final visibleNow = _showHeatmap ? _safeVisibleBounds() : null;
    final bool heatmapBoundsEscaped =
        _showHeatmap &&
        visibleNow != null &&
        (_cachedHeatmapBounds == null ||
            !_boundsContains(_cachedHeatmapBounds!, visibleNow));
    if (routesChanged ||
        _showHeatmap != _cachedShowHeatmap ||
        (_showHeatmap && zoomBucket != _cachedHeatmapZoomBucket) ||
        heatmapBoundsEscaped) {
      _cachedShowHeatmap = _showHeatmap;
      _cachedHeatmapZoomBucket = zoomBucket;
      if (_showHeatmap) {
        final padded = _safePaddedViewportBounds();
        _cachedHeatmapBounds = padded;
        _cachedHeatmapPolylines = PersonalHeatmapService.instance
            .buildHeatmapPolylines(
              filtered,
              currentZoom: _currentZoom,
              viewportBounds: padded,
            );
      } else {
        _cachedHeatmapBounds = null;
        _cachedHeatmapPolylines = const <Polyline>[];
      }
    }

    return (
      filteredRoutes: filtered,
      stats: _cachedStats!,
      routePolylines: _cachedRoutePolylines,
      heatmapPolylines: _cachedHeatmapPolylines,
    );
  }

  ({List<Polygon> polygons, List<Marker> markers})
  _resolveMemoizedTerritories() {
    final snap = _territorySnapshot;
    final zoomTier = _territoryZoomTier(_currentZoom);
    final visibleNow = _showTerritories && snap != null
        ? _safeVisibleBounds()
        : null;
    final bool boundsEscaped =
        _showTerritories &&
        snap != null &&
        visibleNow != null &&
        (_cachedTerritoryBounds == null ||
            !_boundsContains(_cachedTerritoryBounds!, visibleNow));

    final bool dirty =
        !identical(snap, _cachedTerritorySnapshot) ||
        _showTerritories != _cachedShowTerritories ||
        _showRivalTerritories != _cachedShowRivalTerritories ||
        _isDarkMap != _cachedIsDarkMap ||
        zoomTier != _cachedTerritoryZoomTier ||
        boundsEscaped;

    if (!dirty) {
      return (
        polygons: _cachedTerritoryPolygons,
        markers: _cachedTerritoryMarkers,
      );
    }

    _cachedTerritorySnapshot = snap;
    _cachedShowTerritories = _showTerritories;
    _cachedShowRivalTerritories = _showRivalTerritories;
    _cachedIsDarkMap = _isDarkMap;
    _cachedTerritoryZoomTier = zoomTier;

    if (!_showTerritories || snap == null) {
      _cachedTerritoryBounds = null;
      _cachedTerritoryPolygons = const <Polygon>[];
      _cachedTerritoryMarkers = const <Marker>[];
      return (
        polygons: _cachedTerritoryPolygons,
        markers: _cachedTerritoryMarkers,
      );
    }

    final padded = _safePaddedViewportBounds();
    _cachedTerritoryBounds = padded;

    final territoryPolygons = <Polygon>[];
    final territoryMarkers = <Marker>[];

    final kingOwnerId =
        snap.leaderboard.isNotEmpty && snap.leaderboard.first.totalAreaM2 > 0
        ? snap.leaderboard.first.ownerId
        : null;
    String? kingTerritoryId;
    if (kingOwnerId != null) {
      double maxKingArea = -1;
      for (final t in snap.allTerritories) {
        if (t.ownerId == kingOwnerId && t.areaM2 > maxKingArea) {
          maxKingArea = t.areaM2;
          kingTerritoryId = t.id;
        }
      }
    }

    final visibleTerritories = <CapturedTerritory>[
      if (_showRivalTerritories) ...snap.rivalTerritories,
      ...snap.playerTerritories,
    ];
    for (final t in visibleTerritories) {
      if (t.polygon.length < 3) continue;
      if (padded != null) {
        final bounds = _boundsForTerritory(t);
        if (bounds == null || !_boundsIntersect(bounds, padded)) {
          continue;
        }
      }
      final isPlayer = t.ownerType == TerritoryOwnerType.player;
      final isKing = t.id == kingTerritoryId;
      final baseColor = t.color;
      final fillAlpha = isPlayer
          ? (_isDarkMap
                ? (0.28 + 0.14 * t.freshness).clamp(0.22, 0.44)
                : (0.24 + 0.14 * t.freshness).clamp(0.18, 0.40))
          : (0.15 + 0.09 * t.freshness).clamp(0.11, 0.26);

      if (isPlayer) {
        territoryPolygons.add(
          Polygon(
            points: t.polygon,
            color: Colors.transparent,
            borderColor: baseColor.withValues(alpha: _isDarkMap ? 0.38 : 0.24),
            borderStrokeWidth: 7.5,
          ),
        );
      }

      territoryPolygons.add(
        Polygon(
          points: t.polygon,
          color: baseColor.withValues(alpha: fillAlpha),
          borderColor: baseColor.withValues(alpha: isPlayer ? 0.96 : 0.68),
          borderStrokeWidth: isPlayer
              ? (2.4 + (t.defenseLevel - 1) * 0.35)
              : 1.8,
        ),
      );

      if (zoomTier == 2) {
        territoryMarkers.add(
          Marker(
            point: t.centroid,
            width: 132,
            height: 32,
            child: CyraFocusableTap(
              onTap: () => _openTerritoryDetail(t),
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: isPlayer
                        ? baseColor
                        : (_isDarkMap
                              ? const Color(0xFF181D26).withValues(alpha: 0.92)
                              : Colors.white.withValues(alpha: 0.94)),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isKing
                          ? ((isPlayer || _isDarkMap)
                                ? const Color(0xFFF59E0B)
                                : AppTheme.accessibleAmber)
                          : (isPlayer
                                ? Colors.white.withValues(alpha: 0.85)
                                : baseColor.withValues(alpha: 0.55)),
                      width: isKing ? 1.8 : 1.2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: (isKing ? const Color(0xFFF59E0B) : Colors.black)
                            .withValues(alpha: isKing ? 0.28 : 0.14),
                        blurRadius: isKing ? 10 : 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isKing
                            ? Icons.workspace_premium_rounded
                            : (isPlayer
                                  ? Icons.shield_rounded
                                  : Icons.person_rounded),
                        size: 12,
                        color: isKing
                            ? (isPlayer
                                  ? const Color(0xFFFEF08A)
                                  : (_isDarkMap
                                        ? const Color(0xFFF59E0B)
                                        : AppTheme.accessibleAmber))
                            : (isPlayer ? Colors.white : baseColor),
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          isPlayer ? t.formattedArea : t.ownerName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: isPlayer
                                ? Colors.white
                                : (_isDarkMap
                                      ? Colors.white
                                      : AppTheme.shellText),
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      if (t.mergedZoneCount > 1) ...[
                        const SizedBox(width: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF59E0B),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '${t.mergedZoneCount}×',
                            style: const TextStyle(
                              color: Colors.black,
                              fontSize: 9,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      } else if (zoomTier == 1) {
        territoryMarkers.add(
          Marker(
            point: t.centroid,
            width: 26,
            height: 26,
            child: CyraFocusableTap(
              semanticLabel:
                  '${'Territory details'.tr(context)}: ${t.ownerName}',
              onTap: () => _openTerritoryDetail(t),
              child: Container(
                decoration: BoxDecoration(
                  color: baseColor,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isKing ? const Color(0xFFF59E0B) : Colors.white,
                    width: 2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: baseColor.withValues(alpha: 0.38),
                      blurRadius: 8,
                    ),
                  ],
                ),
                child: Icon(
                  isKing
                      ? Icons.workspace_premium_rounded
                      : (isPlayer
                            ? Icons.shield_rounded
                            : Icons.person_rounded),
                  size: 12,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        );
      }
    }

    _cachedTerritoryPolygons = territoryPolygons;
    _cachedTerritoryMarkers = territoryMarkers;
    return (polygons: territoryPolygons, markers: territoryMarkers);
  }

  @override
  void initState() {
    super.initState();
    _loadRoutes();
    _resolveCurrentLocation(moveCamera: false);
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  Future<void> _loadRoutes() async {
    try {
      final routes = await _mapService.getAllRoutes();
      if (!mounted) return;
      setState(() {
        _routes = routes;
        _isLoadingRoutes = false;
      });
      final anchor = _currentPosition != null
          ? ll.LatLng(_currentPosition!.latitude, _currentPosition!.longitude)
          : null;
      final snapshot = await TerritoryCaptureService.instance.loadSnapshot(
        routes: routes,
        anchor: anchor,
        league: _activeLeague,
      );
      if (!mounted) return;
      setState(() {
        _territorySnapshot = snapshot;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoadingRoutes = false);
    }
  }

  Future<void> _refreshTerritories() async {
    try {
      final anchor = _currentPosition != null
          ? ll.LatLng(_currentPosition!.latitude, _currentPosition!.longitude)
          : null;
      final snapshot = await TerritoryCaptureService.instance.loadSnapshot(
        routes: _routes,
        anchor: anchor,
        league: _activeLeague,
      );
      if (!mounted) return;
      setState(() => _territorySnapshot = snapshot);
    } catch (e, st) {
      unawaited(
        CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'map_screen_error',
        ),
      );
    }
  }

  void _handleMapTap(ll.LatLng tapPoint) {
    if (!_showTerritories || _territorySnapshot == null) return;
    final snap = _territorySnapshot!;

    for (final t in snap.playerTerritories) {
      if (TerritoryCaptureService.isPointInPolygon(tapPoint, t.polygon)) {
        _openTerritoryDetail(t);
        return;
      }
    }
    if (_showRivalTerritories) {
      for (final t in snap.rivalTerritories) {
        if (TerritoryCaptureService.isPointInPolygon(tapPoint, t.polygon)) {
          _openTerritoryDetail(t);
          return;
        }
      }
    }
  }

  void _openTerritoryDetail(CapturedTerritory territory) {
    HapticService.selection();
    TerritoryDetailSheet.show(
      context: context,
      territory: territory,
      onPrimaryAction: () {
        Navigator.push(
          context,
          cyraPageRoute(
            routeName: '/activity_recording_screen',
            title: 'Activity Recording',
            builder: (_) => const ActivityRecordingScreen(),
          ),
        ).then((_) => _loadRoutes());
      },
      onPlanRoute: (_) {
        Navigator.push(
          context,
          cyraPageRoute(
            routeName: '/mapy_route_planner_screen',
            title: 'Mapy Route Planner',
            builder: (_) => const MapyRoutePlannerScreen(),
          ),
        );
      },
      onShare: territory.ownerType == TerritoryOwnerType.player
          ? () {
              TerritoryShareCardModal.show(
                context: context,
                territory: territory,
              );
            }
          : null,
    );
  }

  void _openTerritoryCommandSheet() {
    final snap = _territorySnapshot;
    if (snap == null) return;
    HapticService.selection();
    TerritoryCommandSheet.show(
      context: context,
      snapshot: snap,
      onSelectColor: (preset) async {
        final updated = await TerritoryCaptureService.instance.setPlayerColor(
          preset,
          league: _activeLeague,
        );
        if (!mounted) return;
        setState(() => _territorySnapshot = updated);
      },
      onSelectLeague: (league) async {
        final anchor = _currentPosition != null
            ? ll.LatLng(_currentPosition!.latitude, _currentPosition!.longitude)
            : null;
        final updated = await TerritoryCaptureService.instance.loadSnapshot(
          routes: _routes,
          anchor: anchor,
          league: league,
        );
        if (mounted) {
          setState(() {
            _activeLeague = league;
            _territorySnapshot = updated;
          });
        }
        return updated;
      },
      onFocusTerritory: (territory) {
        setState(() => _followLocation = false);
        if (_mapReady) {
          _mapController.move(territory.centroid, math.max(_currentZoom, 14.8));
        }
      },
      onStartRun: () {
        Navigator.push(
          context,
          cyraPageRoute(
            routeName: '/activity_recording_screen',
            title: 'Activity Recording',
            builder: (_) => const ActivityRecordingScreen(),
          ),
        ).then((_) => _loadRoutes());
      },
    );
  }

  Future<void> _resolveCurrentLocation({bool moveCamera = true}) async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) return;

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return;
      }

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 6),
        ),
      );
      if (!mounted) return;
      setState(() {
        _currentPosition = pos;
        if (moveCamera) {
          _followLocation = true;
        }
      });

      if (_mapReady && moveCamera) {
        _mapController.move(
          ll.LatLng(pos.latitude, pos.longitude),
          math.max(_currentZoom, 14.5),
        );
      }
      unawaited(_refreshTerritories());
    } catch (_) {
      // Gracefully ignore missing GPS/permissions on simulator or offline tests.
    }
  }

  List<GpsRoute> get _filteredRoutes {
    final Iterable<GpsRoute> matching;
    switch (_activityFilter) {
      case _MapActivityFilter.running:
        matching = _routes.where(
          (r) => r.activityType.toLowerCase().contains('run'),
        );
      case _MapActivityFilter.cycling:
        matching = _routes.where(
          (r) =>
              r.activityType.toLowerCase().contains('cycl') ||
              r.activityType.toLowerCase().contains('bik'),
        );
      case _MapActivityFilter.all:
        matching = _routes;
    }
    return matching.take(_maxRenderedRoutes).toList(growable: false);
  }

  String get _baseTileUrl {
    switch (_baseStyle) {
      case _MapBaseStyle.satellite:
        return MapConfig.mapyTileUrl('aerial');
      case _MapBaseStyle.terrain:
        return MapConfig.mapyTileUrl('winter');
      case _MapBaseStyle.outdoor:
        return MapConfig.mapyTileUrl('outdoor');
    }
  }

  void _onSearchChanged(String raw) {
    _searchDebounce?.cancel();
    final query = raw.trim();
    if (query.length < 2) {
      if (mounted) {
        setState(() {
          _searchResults = const [];
          _isSearching = false;
        });
      }
      return;
    }

    setState(() => _isSearching = true);
    _searchDebounce = Timer(const Duration(milliseconds: 350), () {
      _performPlaceSearch(query);
    });
  }

  static final http.Client _nominatimClient = http.Client();
  int _placeSearchSeq = 0;

  Future<void> _performPlaceSearch(String query) async {
    final seq = ++_placeSearchSeq;
    if (OfflineModeService.instance.isOfflineMode) {
      if (mounted && seq == _placeSearchSeq) {
        setState(() {
          _searchResults = const [];
          _isSearching = false;
        });
      }
      return;
    }
    try {
      final uri = Uri.https('nominatim.openstreetmap.org', '/search', {
        'q': query,
        'format': 'json',
        'limit': '5',
        'addressdetails': '1',
      });
      final response = await _nominatimClient
          .get(
            uri,
            headers: const {'User-Agent': MapConfig.userAgentPackageName},
          )
          .timeout(const Duration(seconds: 6));

      if (!mounted || seq != _placeSearchSeq) return;
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body) as List<dynamic>;
        final results = decoded
            .map((item) {
              final map = item as Map<String, dynamic>;
              final display = (map['display_name'] as String? ?? '').split(',');
              final name = display.isNotEmpty ? display.first.trim() : query;
              final subtitle = display.length > 1
                  ? display.skip(1).take(2).join(', ').trim()
                  : '';
              final lat = double.tryParse(map['lat']?.toString() ?? '') ?? 0.0;
              final lon = double.tryParse(map['lon']?.toString() ?? '') ?? 0.0;
              return _PlaceResult(
                name: name,
                subtitle: subtitle,
                location: ll.LatLng(lat, lon),
              );
            })
            .toList(growable: false);

        setState(() {
          _searchResults = results;
          _isSearching = false;
        });
        return;
      }
    } catch (_) {
      // Ignore transient network errors during place search.
    }

    if (mounted && seq == _placeSearchSeq) {
      setState(() => _isSearching = false);
    }
  }

  void _selectPlace(_PlaceResult place) {
    HapticService.selection();
    _searchFocusNode.unfocus();
    setState(() {
      _followLocation = false;
      _searchResults = const [];
      _searchController.text = place.name;
    });
    if (_mapReady) {
      _mapController.move(place.location, 14.5);
    }
  }

  void _zoomBy(double delta) {
    if (!_mapReady) return;
    HapticService.light();
    final nextZoom = (_currentZoom + delta).clamp(3.0, 18.5);
    _mapController.move(_mapController.camera.center, nextZoom);
  }

  void _resetNorth() {
    if (!_mapReady) return;
    HapticService.light();
    _mapController.rotate(0.0);
    if (_showCompassReset) {
      setState(() {
        _showCompassReset = false;
      });
    }
  }

  void _fitAllRoutes(List<GpsRoute> routes) {
    if (!_mapReady || routes.isEmpty) return;
    final pts = <ll.LatLng>[];
    for (final route in routes) {
      pts.addAll(route.points);
    }
    if (pts.isEmpty) return;
    HapticService.selection();
    setState(() => _followLocation = false);
    _mapController.fitCamera(
      CameraFit.bounds(
        bounds: LatLngBounds.fromPoints(pts),
        padding: const EdgeInsets.fromLTRB(44, 128, 76, 188),
      ),
    );
  }

  void _showLayersSheet(BuildContext context) {
    HapticService.selection();
    showCyraModalBottomSheet<void>(
      context: context,
      semanticLabel: 'Map layers'.tr(context),
      isScrollControlled: true,
      backgroundColor: AppTheme.shellSurface,
      barrierColor: Colors.black.withValues(alpha: 0.72),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (sheetCtx, setModalState) {
            void updateBoth(VoidCallback fn) {
              setState(fn);
              setModalState(() {});
            }

            return SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'MAP LAYERS'.tr(context),
                      style: const TextStyle(
                        color: AppTheme.accessibleBlue,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.4,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Semantics(
                      header: true,
                      headingLevel: 1,
                      child: Text(
                        'Map layers'.tr(context),
                        style: const TextStyle(
                          color: AppTheme.shellText,
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.4,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    // Base map style selector
                    Semantics(
                      role: SemanticsRole.radioGroup,
                      container: true,
                      explicitChildNodes: true,
                      child: Row(
                        children: [
                          _buildStyleChip(
                            label: 'Outdoor'.tr(context),
                            selected: _baseStyle == _MapBaseStyle.outdoor,
                            onTap: () => updateBoth(
                              () => _baseStyle = _MapBaseStyle.outdoor,
                            ),
                          ),
                          const SizedBox(width: 8),
                          _buildStyleChip(
                            label: 'Satellite'.tr(context),
                            selected: _baseStyle == _MapBaseStyle.satellite,
                            onTap: () => updateBoth(
                              () => _baseStyle = _MapBaseStyle.satellite,
                            ),
                          ),
                          const SizedBox(width: 8),
                          _buildStyleChip(
                            label: 'Terrain'.tr(context),
                            selected: _baseStyle == _MapBaseStyle.terrain,
                            onTap: () => updateBoth(
                              () => _baseStyle = _MapBaseStyle.terrain,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'ACTIVITY FILTER'.tr(context),
                      style: const TextStyle(
                        color: AppTheme.shellMuted,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.2,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Semantics(
                      role: SemanticsRole.radioGroup,
                      container: true,
                      explicitChildNodes: true,
                      child: Row(
                        children: [
                          _buildStyleChip(
                            label: 'All'.tr(context),
                            selected: _activityFilter == _MapActivityFilter.all,
                            onTap: () => updateBoth(
                              () => _activityFilter = _MapActivityFilter.all,
                            ),
                          ),
                          const SizedBox(width: 8),
                          _buildStyleChip(
                            label: 'Running'.tr(context),
                            selected:
                                _activityFilter == _MapActivityFilter.running,
                            onTap: () {
                              updateBoth(() {
                                _activityFilter = _MapActivityFilter.running;
                                _activeLeague = TerritoryLeague.running;
                              });
                              unawaited(_refreshTerritories());
                            },
                          ),
                          const SizedBox(width: 8),
                          _buildStyleChip(
                            label: 'Cycling'.tr(context),
                            selected:
                                _activityFilter == _MapActivityFilter.cycling,
                            onTap: () {
                              updateBoth(() {
                                _activityFilter = _MapActivityFilter.cycling;
                                _activeLeague = TerritoryLeague.cycling;
                              });
                              unawaited(_refreshTerritories());
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    const Divider(color: AppTheme.hairline, height: 1),
                    _buildLayerToggleRow(
                      label: 'My routes'.tr(context),
                      value: _showRoutes,
                      onChanged: (v) => updateBoth(() => _showRoutes = v),
                    ),
                    const Divider(color: AppTheme.hairline, height: 1),
                    _buildLayerToggleRow(
                      label: 'Heatmap',
                      value: _showHeatmap,
                      onChanged: (v) => updateBoth(() => _showHeatmap = v),
                    ),
                    const Divider(color: AppTheme.hairline, height: 1),
                    _buildLayerToggleRow(
                      label: 'Hiking trails'.tr(context),
                      value: _showHikingOverlay,
                      onChanged: (v) =>
                          updateBoth(() => _showHikingOverlay = v),
                    ),
                    const Divider(color: AppTheme.hairline, height: 1),
                    _buildLayerToggleRow(
                      label: 'Cyklotrasy',
                      value: _showCyclingOverlay,
                      onChanged: (v) =>
                          updateBoth(() => _showCyclingOverlay = v),
                    ),
                    const Divider(color: AppTheme.hairline, height: 1),
                    _buildLayerToggleRow(
                      label: 'Claimed territories'.tr(context),
                      value: _showTerritories,
                      onChanged: (v) => updateBoth(() => _showTerritories = v),
                    ),
                    const Divider(color: AppTheme.hairline, height: 1),
                    _buildLayerToggleRow(
                      label: 'Rival territories'.tr(context),
                      value: _showRivalTerritories,
                      onChanged: (v) =>
                          updateBoth(() => _showRivalTerritories = v),
                    ),
                    const Divider(color: AppTheme.hairline, height: 1),
                    _buildLayerToggleRow(
                      label: 'Dark map mode'.tr(context),
                      value: _isDarkMap,
                      onChanged: (v) => updateBoth(() => _isDarkMap = v),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildStyleChip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: CyraFocusableTap(
        selected: selected,
        inMutuallyExclusiveGroup: true,
        onTap: () {
          HapticService.selection();
          onTap();
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: selected
                ? AppTheme.accessibleBlue
                : AppTheme.shellBackground,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected
                  ? AppTheme.accessibleBlue
                  : AppTheme.inputBorderColor,
            ),
          ),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                color: selected ? Colors.white : AppTheme.shellText,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLayerToggleRow({
    required String label,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: AppTheme.shellText,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          Semantics(
            label: label,
            child: Switch.adaptive(
              value: value,
              activeTrackColor: AppTheme.blueAccent,
              onChanged: (v) {
                HapticService.selection();
                onChanged(v);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGlassSurface({
    required Widget child,
    required BorderRadius borderRadius,
    EdgeInsetsGeometry? padding,
    EdgeInsetsGeometry? margin,
    double? width,
    double? height,
    BoxConstraints? constraints,
  }) {
    final bgColor = _isDarkMap
        ? const Color(0xFF141820).withValues(alpha: 0.80)
        : Colors.white.withValues(alpha: 0.80);
    final borderColor = _isDarkMap
        ? Colors.white.withValues(alpha: 0.14)
        : Colors.white.withValues(alpha: 0.72);

    return Container(
      margin: margin,
      width: width,
      height: height,
      constraints: constraints,
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: _isDarkMap ? 0.30 : 0.10),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: borderRadius,
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: borderRadius,
            border: Border.all(color: borderColor, width: 1),
          ),
          child: child,
        ),
      ),
    );
  }

  Widget _buildRailButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
    Color? iconColor,
    bool? toggled,
  }) {
    return Tooltip(
      message: tooltip,
      excludeFromSemantics: true,
      child: CyraFocusableTap(
        semanticLabel: tooltip,
        toggled: toggled,
        onTap: onTap,
        child: _buildGlassSurface(
          width: 44,
          height: 44,
          borderRadius: BorderRadius.circular(13),
          child: Center(
            child: Icon(icon, color: iconColor ?? _chromeText, size: 20),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final layers = _resolveMemoizedLayers();
    final filteredRoutes = layers.filteredRoutes;
    final stats = layers.stats;
    final initialCenter = _currentPosition != null
        ? ll.LatLng(_currentPosition!.latitude, _currentPosition!.longitude)
        : (stats.centerPoint ?? _defaultCenter);

    final routePolylines = layers.routePolylines;
    final heatmapPolylines = layers.heatmapPolylines;

    final snap = _territorySnapshot;
    final territories = _resolveMemoizedTerritories();
    final territoryPolygons = territories.polygons;
    final territoryMarkers = territories.markers;

    return Scaffold(
      backgroundColor: _isDarkMap
          ? const Color(0xFF0A0C10)
          : AppTheme.shellBackground,
      body: Stack(
        children: [
          // 1. Clean Full-Bleed Map
          AccessibleMapScope(
            label: 'Interactive map'.tr(context),
            mapController: _mapController,
            child: FlutterMap(
              mapController: _mapController,
              options: MapOptions(
                initialCenter: initialCenter,
                initialZoom: _currentZoom,
                onTap: (_, latLng) => _handleMapTap(latLng),
                onMapReady: () {
                  if (mounted) {
                    setState(() {
                      _mapReady = true;
                    });
                  }
                },
                onPositionChanged: (pos, hasGesture) {
                  if (!mounted) return;
                  final rot = _mapController.camera.rotation;
                  final zoom = _mapController.camera.zoom;
                  _currentZoom = zoom;

                  final bool nextCompass = rot.abs() > 2.0;
                  final bool compassFlipped = nextCompass != _showCompassReset;
                  final bool followChanged = hasGesture && _followLocation;
                  final bool territoryTierChanged =
                      _showTerritories &&
                      _territorySnapshot != null &&
                      _territoryZoomTier(zoom) != _cachedTerritoryZoomTier;
                  final bool heatmapZoomChanged =
                      _showHeatmap && zoom.round() != _cachedHeatmapZoomBucket;
                  final bool routeZoomChanged =
                      _showRoutes && zoom.round() != _cachedRouteZoomBucket;

                  bool boundsEscaped = false;
                  if (_mapReady &&
                      (_showTerritories || _showHeatmap || _showRoutes)) {
                    final visible = _safeVisibleBounds();
                    if (visible != null) {
                      if (_showTerritories &&
                          _territorySnapshot != null &&
                          (_cachedTerritoryBounds == null ||
                              !_boundsContains(
                                _cachedTerritoryBounds!,
                                visible,
                              ))) {
                        boundsEscaped = true;
                      } else if (_showHeatmap &&
                          (_cachedHeatmapBounds == null ||
                              !_boundsContains(
                                _cachedHeatmapBounds!,
                                visible,
                              ))) {
                        boundsEscaped = true;
                      } else if (_showRoutes &&
                          (_cachedRouteBounds == null ||
                              !_boundsContains(_cachedRouteBounds!, visible))) {
                        boundsEscaped = true;
                      }
                    }
                  }

                  if (followChanged ||
                      compassFlipped ||
                      territoryTierChanged ||
                      heatmapZoomChanged ||
                      routeZoomChanged ||
                      boundsEscaped) {
                    setState(() {
                      if (followChanged) _followLocation = false;
                      _showCompassReset = nextCompass;
                    });
                  }
                },
                interactionOptions: const InteractionOptions(
                  flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                ),
              ),
              children: [
                TileLayer(
                  urlTemplate: _baseTileUrl,
                  userAgentPackageName: MapConfig.userAgentPackageName,
                  maxZoom: 19,
                  minZoom: 2,
                  tileDisplay: const TileDisplay.instantaneous(),
                  tileBuilder:
                      (_isDarkMap && _baseStyle != _MapBaseStyle.satellite)
                      ? MapTilePresets.darkTileBuilder
                      : null,
                ),
                if (_showHikingOverlay)
                  TileLayer(
                    urlTemplate: MapConfig.hikingOverlayUrl,
                    userAgentPackageName: MapConfig.userAgentPackageName,
                    maxZoom: 18,
                    tileDisplay: const TileDisplay.instantaneous(),
                  ),
                if (_showCyclingOverlay)
                  TileLayer(
                    urlTemplate: MapConfig.cyclingOverlayUrl,
                    userAgentPackageName: MapConfig.userAgentPackageName,
                    maxZoom: 18,
                    tileDisplay: const TileDisplay.instantaneous(),
                  ),
                if (territoryPolygons.isNotEmpty)
                  PolygonLayer(polygons: territoryPolygons),
                if (heatmapPolylines.isNotEmpty)
                  PolylineLayer(polylines: heatmapPolylines),
                if (routePolylines.isNotEmpty)
                  PolylineLayer(polylines: routePolylines),
                if (territoryMarkers.isNotEmpty)
                  MarkerLayer(markers: territoryMarkers),
                if (_currentPosition != null)
                  MarkerLayer(
                    markers: [
                      Marker(
                        point: ll.LatLng(
                          _currentPosition!.latitude,
                          _currentPosition!.longitude,
                        ),
                        width: 22,
                        height: 22,
                        child: Container(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: AppTheme.trackOrange,
                            border: Border.all(color: Colors.white, width: 3),
                          ),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),

          // 2. Top Search Bar + Place Autocomplete
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildGlassSurface(
                      constraints: const BoxConstraints(minHeight: 46),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      borderRadius: BorderRadius.circular(14),
                      child: Row(
                        children: [
                          Icon(
                            Icons.search_rounded,
                            color: _chromeMuted,
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              autofillHints: const [AutofillHints.location],
                              controller: _searchController,
                              focusNode: _searchFocusNode,
                              onChanged: _onSearchChanged,
                              style: TextStyle(
                                color: _chromeText,
                                fontSize: 14.5,
                                fontWeight: FontWeight.w500,
                              ),
                              decoration: InputDecoration(
                                labelText: 'Search place or area'.tr(context),
                                hintText: 'Search place or area...'.tr(context),
                                hintStyle: TextStyle(
                                  color: _chromeMuted,
                                  fontSize: 14,
                                ),
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                filled: false,
                                isDense: true,
                                contentPadding: EdgeInsets.zero,
                              ),
                            ),
                          ),
                          if (_isSearching)
                            SizedBox(
                              width: 16,
                              height: 16,
                              child: Semantics(
                                liveRegion: true,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  semanticsLabel: 'Loading'.tr(),
                                  color: _isDarkMap
                                      ? AppTheme.blueAccent
                                      : AppTheme.accessibleBlue,
                                ),
                              ),
                            )
                          else if (_searchController.text.isNotEmpty)
                            IconButton(
                              tooltip: 'Clear'.tr(context),
                              onPressed: () {
                                _searchController.clear();
                                _onSearchChanged('');
                              },
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(
                                minWidth: 32,
                                minHeight: 32,
                              ),
                              icon: Icon(
                                Icons.close_rounded,
                                color: _chromeMuted,
                                size: 18,
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (_searchResults.isEmpty && snap != null) ...[
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: _buildGlassSurface(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          borderRadius: BorderRadius.circular(20),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: CyraFocusableTap(
                                  onTap: _openTerritoryCommandSheet,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.shield_rounded,
                                        size: 16,
                                        color: snap.playerColorPreset.color,
                                      ),
                                      const SizedBox(width: 7),
                                      Flexible(
                                        child: Text(
                                          snap.totalPlayerAreaM2 > 0
                                              ? '{label} • {area} • #{rank}'
                                                    .trWith({
                                                      'label': 'Territory'.tr(
                                                        context,
                                                      ),
                                                      'area': formatTerritoryArea(
                                                        snap.totalPlayerAreaM2,
                                                      ),
                                                      'rank': snap.playerRank,
                                                    }, context)
                                              : '{label} • #{rank}'.trWith({
                                                  'label': 'Territory conquest'
                                                      .tr(context),
                                                  'rank': snap.playerRank,
                                                }, context),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: _chromeText,
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w700,
                                            fontFeatures: const [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              CyraFocusableTap(
                                semanticLabel: _showTerritories
                                    ? 'Hide territories'
                                    : 'Show territories',
                                excludeSemantics: true,
                                toggled: _showTerritories,
                                onTap: () {
                                  HapticService.light();
                                  setState(
                                    () => _showTerritories = !_showTerritories,
                                  );
                                },
                                child: SizedBox(
                                  width: 28,
                                  height: 28,
                                  child: Center(
                                    child: Icon(
                                      _showTerritories
                                          ? Icons.visibility_rounded
                                          : Icons.visibility_off_rounded,
                                      size: 16,
                                      color: _chromeMuted,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                    if (_searchResults.isNotEmpty)
                      _buildGlassSurface(
                        margin: const EdgeInsets.only(top: 6),
                        constraints: const BoxConstraints(maxHeight: 260),
                        borderRadius: BorderRadius.circular(14),
                        child: ListView.separated(
                          shrinkWrap: true,
                          padding: EdgeInsets.zero,
                          itemCount: _searchResults.length,
                          separatorBuilder: (_, _) =>
                              Divider(color: _chromeDivider, height: 1),
                          itemBuilder: (context, index) {
                            final place = _searchResults[index];
                            final largeText =
                                MediaQuery.textScalerOf(context).scale(1.0) >
                                1.3;
                            return ListTile(
                              dense: !largeText,
                              leading: Icon(
                                Icons.place_outlined,
                                color: _isDarkMap
                                    ? AppTheme.blueAccent
                                    : AppTheme.accessibleBlue,
                                size: 18,
                              ),
                              title: Text(
                                place.name,
                                maxLines: largeText ? 2 : 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: _chromeText,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              subtitle: place.subtitle.isEmpty
                                  ? null
                                  : Text(
                                      place.subtitle,
                                      maxLines: largeText ? 2 : 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: _chromeMuted,
                                        fontSize: 11.5,
                                      ),
                                    ),
                              onTap: () => _selectPlace(place),
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),

          // 3. Ergonomic Right-Side Map Controls
          Positioned(
            right: 16,
            bottom: 136,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildRailButton(
                  icon: _isDarkMap
                      ? Icons.light_mode_rounded
                      : Icons.dark_mode_rounded,
                  tooltip: (_isDarkMap ? 'Light map' : 'Dark map').tr(context),
                  iconColor: _isDarkMap ? const Color(0xFFFCD34D) : _chromeText,
                  toggled: _isDarkMap,
                  onTap: () {
                    HapticService.light();
                    setState(() => _isDarkMap = !_isDarkMap);
                  },
                ),
                const SizedBox(height: 8),
                _buildRailButton(
                  icon: Icons.layers_outlined,
                  tooltip: 'Map layers'.tr(context),
                  onTap: () => _showLayersSheet(context),
                ),
                if (_showCompassReset) ...[
                  const SizedBox(height: 8),
                  _buildRailButton(
                    icon: Icons.explore_rounded,
                    tooltip: 'Align north'.tr(context),
                    onTap: _resetNorth,
                    iconColor: _isDarkMap
                        ? AppTheme.trackOrange
                        : AppTheme.resolveLightStatusTone(
                            AppTheme.trackOrange,
                            surface: const Color(0xFFFCFCFD),
                            isNonText: true,
                          ),
                  ),
                ],
                const SizedBox(height: 8),
                _buildGlassSurface(
                  width: 44,
                  borderRadius: BorderRadius.circular(13),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CyraFocusableTap(
                        semanticLabel: 'Zoom in'.tr(context),
                        onTap: () => _zoomBy(1.0),
                        child: SizedBox(
                          width: 44,
                          height: 42,
                          child: Icon(
                            Icons.add_rounded,
                            color: _chromeText,
                            size: 20,
                          ),
                        ),
                      ),
                      Divider(color: _chromeDivider, height: 1),
                      CyraFocusableTap(
                        semanticLabel: 'Zoom out'.tr(context),
                        onTap: () => _zoomBy(-1.0),
                        child: SizedBox(
                          width: 44,
                          height: 42,
                          child: Icon(
                            Icons.remove_rounded,
                            color: _chromeText,
                            size: 20,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (_showTerritories) ...[
                  const SizedBox(height: 8),
                  _buildRailButton(
                    icon: Icons.center_focus_strong_rounded,
                    tooltip: 'Inspect territory at center'.tr(context),
                    onTap: () {
                      if (!_mapReady) return;
                      try {
                        _handleMapTap(_mapController.camera.center);
                      } catch (e, st) {
                        unawaited(
                          CrashReportingService.instance.recordError(
                            e,
                            st,
                            reason: 'map_center_inspect_failed',
                          ),
                        );
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                'Map is not ready yet. Please try again.'.tr(
                                  context,
                                ),
                              ),
                            ),
                          );
                        }
                      }
                    },
                  ),
                ],
                const SizedBox(height: 8),
                MapDirectionalPanOverlay(
                  mapController: _mapController,
                  darkMode: _isDarkMap,
                  onBeforePan: () {
                    if (_followLocation) {
                      setState(() => _followLocation = false);
                    }
                  },
                ),
                const SizedBox(height: 8),
                _buildRailButton(
                  icon: Icons.my_location_rounded,
                  tooltip: 'My location'.tr(context),
                  iconColor: _followLocation
                      ? AppTheme.blueAccent
                      : _chromeText,
                  onTap: () {
                    HapticService.light();
                    _resolveCurrentLocation(moveCamera: true);
                  },
                ),
              ],
            ),
          ),

          // 4. Minimalist Bottom Floating Action Dock
          Positioned(
            left: 16,
            right: 16,
            bottom: 16,
            child: SafeArea(
              top: false,
              child: _buildGlassSurface(
                padding: const EdgeInsets.all(12),
                borderRadius: BorderRadius.circular(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          _isLoadingRoutes
                              ? 'Loading routes...'.tr(context)
                              : '{count} routes • {dist}'.trWith({
                                  'count': filteredRoutes.length,
                                  'dist': UnitPreferencesService.instance
                                      .formatDistance(
                                        stats.estimatedTotalDistanceKm,
                                        decimals: 1,
                                      ),
                                }, context),
                          style: TextStyle(
                            color: _chromeMuted,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        if (filteredRoutes.isNotEmpty)
                          CyraFocusableTap(
                            onTap: () => _fitAllRoutes(filteredRoutes),
                            child: Text(
                              'Show all'.tr(context),
                              style: TextStyle(
                                color: _isDarkMap
                                    ? AppTheme.blueAccent
                                    : AppTheme.accessibleBlue,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: CyraFocusableTap(
                            onTap: () {
                              HapticService.selection();
                              Navigator.push(
                                context,
                                cyraPageRoute(
                                  routeName: '/mapy_route_planner_screen',
                                  title: 'Mapy Route Planner',
                                  builder: (_) =>
                                      const MapyRoutePlannerScreen(),
                                ),
                              );
                            },
                            child: Container(
                              constraints: const BoxConstraints(minHeight: 46),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: _isDarkMap
                                    ? Colors.white.withValues(alpha: 0.10)
                                    : AppTheme.shellBackground,
                                borderRadius: BorderRadius.circular(13),
                                border: Border.all(
                                  color: _isDarkMap
                                      ? Colors.white.withValues(alpha: 0.14)
                                      : AppTheme.inputBorderColor,
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.route_outlined,
                                    color: _chromeText,
                                    size: 17,
                                  ),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      'Route Planner'.tr(context),
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: _chromeText,
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: CyraFocusableTap(
                            onTap: () {
                              HapticService.selection();
                              Navigator.push(
                                context,
                                cyraPageRoute(
                                  routeName: '/activity_recording_screen',
                                  title: 'Activity Recording',
                                  builder: (_) =>
                                      const ActivityRecordingScreen(),
                                ),
                              ).then((_) => _loadRoutes());
                            },
                            child: Container(
                              constraints: const BoxConstraints(minHeight: 46),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: AppTheme.trackOrange,
                                borderRadius: BorderRadius.circular(13),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.bolt_rounded,
                                    color: AppTheme.onSurfaceForBackground(
                                      AppTheme.trackOrange,
                                    ),
                                    size: 18,
                                  ),
                                  const SizedBox(width: 5),
                                  Flexible(
                                    child: Text(
                                      'Start Run'.tr(context),
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: AppTheme.onSurfaceForBackground(
                                          AppTheme.trackOrange,
                                        ),
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
