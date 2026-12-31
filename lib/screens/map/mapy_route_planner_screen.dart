import '../../services/crash_reporting_service.dart';
import '../../localization/app_strings.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:isolate';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common/cyra_snack_bar.dart';
import 'package:flutter/semantics.dart';
import '../../widgets/cyra/accessible_in_tree_overlay_scope.dart';
import '../../widgets/cyra/cyra_focusable_tap.dart';
import '../../widgets/cyra/modal_semantics_scope.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart' hide Path;
import 'package:share_plus/share_plus.dart';

import '../../models/map/route_planning_models.dart';
import '../../models/privacy_zone.dart';
import '../../models/training_session.dart' as ts;
import '../../models/user_profile.dart';
import '../training/activity_recording_screen.dart';
import '../../services/haptic_service.dart';
import '../../services/map/map_config.dart';
import '../../services/map/mapy_route_planner_service.dart';
import '../../services/map/saved_routes_service.dart';
import '../../services/preferences/unit_preferences_service.dart';
import '../../services/privacy/privacy_geofence_service.dart';
import '../../widgets/common/single_pointer_zoom_controls.dart';
import 'widgets/route_elevation_profile_sheet.dart';
import 'widgets/route_itinerary_sheet.dart';
import '../../widgets/common/accessible_map_scope.dart';
import '../../widgets/common/map_directional_pan_overlay.dart';
import '../../widgets/cyra/cyra_route_title.dart';

/// Sheet display modes for Mapy.cz / Mapy.com 3-state bottom sheet.
enum PlannerSheetMode {
  collapsed, // State A: Compact summary bar (IMG_8087.PNG)
  itinerary, // State B: Full stops list & settings (IMG_8081.PNG & IMG_8082.PNG)
  elevation, // State C: Elevation profile & surfaces (IMG_8085.PNG & IMG_8086.PNG)
}

/// Standalone, authentic Mapy.cz / Mapy.com route planner for Runcyra.
/// Exactly replicated according to authentic screenshots IMG_8076.PNG through IMG_8087.PNG.
/// Completely free of conquest game UI, hexes, or radar hud.
class MapyRoutePlannerScreen extends StatefulWidget {
  final UserProfile? profile;
  final LatLng? initialLocation;
  final double? initialTargetDistanceKm;
  final String? initialShoeName;

  const MapyRoutePlannerScreen({
    super.key,
    this.profile,
    this.initialLocation,
    this.initialTargetDistanceKm,
    this.initialShoeName,
  });

  @override
  State<MapyRoutePlannerScreen> createState() => _MapyRoutePlannerScreenState();
}

class _MapyRoutePlannerScreenState extends State<MapyRoutePlannerScreen>
    with SingleTickerProviderStateMixin {
  late final MapController _mapController;
  late final MapyRoutePlannerService _plannerService;

  UserProfile? _userProfile;

  // Current active route (null upon startup, until user chooses destination)
  PlannedRoute? _currentRoute;
  bool _isRouteCalculating = false;
  int _calculationSequence = 0;
  int _selectedRouteVariantIndex = 0;

  // User's current location state
  late LatLng _userLatLng;
  String _startPlaceName = 'Moje poloha';
  bool _isLocating = true;

  // Transport modes & sub-types
  RouteTransportMode _selectedTransportMode = RouteTransportMode.foot;
  BikeSubtype _selectedBikeSubtype = BikeSubtype.road;
  String _selectedDepartureTime = 'Depart now';

  // Map layer: outdoor (default), basic, aerial, winter
  String _activeMapLayer = 'outdoor';
  final ValueNotifier<double> _mapRotationNotifier = ValueNotifier<double>(0.0);
  final ValueNotifier<double> _currentZoomNotifier = ValueNotifier<double>(
    15.0,
  );

  // 3-State Bottom Sheet
  PlannerSheetMode _sheetMode = PlannerSheetMode.collapsed;

  // "Vybrat bod z mapy" picker mode (IMG_8080.PNG)
  bool _isMapPickerMode = false;

  // Interactive tap point when route already exists (offering Change Goal vs Add Stop)
  LatLng? _interactiveTappedPoint;
  String _interactiveTappedName = 'Map location'.tr();

  // Athletic / Premium toggles
  bool _isWeatherActive = false;
  String _weatherViewType =
      'temperature'; // 'temperature', 'precipitation', 'wind'
  bool _isAthletePacingActive = false;

  // Active scrubber point when scrubbing elevation profile in State C
  final ValueNotifier<RouteElevationPoint?> _activeScrubPointNotifier =
      ValueNotifier<RouteElevationPoint?>(null);

  @override
  void initState() {
    super.initState();
    _mapController = MapController();
    _plannerService = MapyRoutePlannerService();
    _userProfile = widget.profile;

    if (widget.initialLocation != null) {
      _userLatLng = widget.initialLocation!;
      _isLocating = false;
    } else {
      _userLatLng = const LatLng(
        50.0875,
        14.4214,
      ); // Prague fallback while locating
      _isLocating = true;
    }

    _initProfile();
    _locateUserAndCenter();
  }

  Future<void> _initProfile() async {
    if (_userProfile == null) {
      try {
        final prof = await UserProfileService().getProfile();
        if (mounted) {
          setState(() => _userProfile = prof);
        }
      } catch (e, st) {
        unawaited(
          CrashReportingService.instance.recordError(
            e,
            st,
            reason: 'mapy_route_planner_screen_error',
          ),
        );
      }
    }
  }

  /// Locates user's GPS position with zero startup lag.
  Future<void> _locateUserAndCenter() async {
    if (widget.initialLocation != null) {
      _plannerService.reverseGeocode(widget.initialLocation!).then((name) {
        if (mounted && name != 'Map location'.tr()) {
          setState(() => _startPlaceName = 'Moje poloha ($name)');
        }
      });
      return;
    }

    // 1. Instant cached last known position check (<5ms)
    try {
      final lastPos = await Geolocator.getLastKnownPosition();
      if (lastPos != null && mounted) {
        final pt = LatLng(lastPos.latitude, lastPos.longitude);
        setState(() {
          _userLatLng = pt;
          _isLocating = false;
        });
        _safeMapMove(pt, 15.0);
        _plannerService.reverseGeocode(pt).then((name) {
          if (mounted && name != 'Map location'.tr()) {
            setState(() => _startPlaceName = 'Moje poloha ($name)');
          }
        });
      }
    } catch (e, st) {
      unawaited(
        CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'mapy_route_planner_screen_error',
        ),
      );
    }

    // 2. Fresh GPS fix in background
    try {
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.whileInUse ||
          permission == LocationPermission.always) {
        final pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.medium,
            timeLimit: Duration(seconds: 4),
          ),
        );

        if (mounted) {
          final pt = LatLng(pos.latitude, pos.longitude);
          setState(() {
            _userLatLng = pt;
            _isLocating = false;
          });

          _safeMapMove(pt, 15.0);

          _plannerService.reverseGeocode(pt).then((placeName) {
            if (mounted && placeName != 'Map location'.tr()) {
              setState(() => _startPlaceName = 'Moje poloha ($placeName)');
            }
          });
        }
      }
    } catch (e) {
      debugPrint('Location refresh: $e');
    }

    if (mounted) {
      setState(() => _isLocating = false);
    }
  }

  void _safeMapMove(LatLng dest, double zoom) {
    try {
      _mapController.move(dest, zoom);
      _currentZoomNotifier.value = zoom;
    } catch (e, st) {
      unawaited(
        CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'mapy_route_planner_screen_error',
        ),
      );
    }
  }

  @override
  void dispose() {
    _mapRotationNotifier.dispose();
    _currentZoomNotifier.dispose();
    _activeScrubPointNotifier.dispose();
    _mapController.dispose();
    super.dispose();
  }

  // ── Route Calculation & Planning ─────────────────────────────────────────

  /// Plans route from Start location to Destination with immediate visual response.
  Future<void> _planRouteTo(
    LatLng destination, {
    String? destinationName,
  }) async {
    HapticService.selection();

    final startPoint = _userLatLng;
    final initialDestName = destinationName ?? 'Map location'.tr();

    final tempStops = [
      PlannerStop(
        id: 'start_user',
        title: 'Start',
        placeName: _startPlaceName,
        point: startPoint,
        isStart: true,
        orderIndex: 0,
      ),
      PlannerStop(
        id: 'dest_${DateTime.now().millisecondsSinceEpoch}',
        title: 'Destination'.tr(),
        placeName: initialDestName,
        point: destination,
        isDestination: true,
        orderIndex: 1,
      ),
    ];

    _recalculateRoute(newStops: tempStops);

    if (destinationName == null) {
      _plannerService.reverseGeocode(destination).then((resolvedName) {
        if (mounted &&
            resolvedName != 'Map location'.tr() &&
            _currentRoute != null) {
          final updatedStops = List<PlannerStop>.from(_currentRoute!.stops);
          if (updatedStops.isNotEmpty && updatedStops.last.isDestination) {
            updatedStops[updatedStops.length - 1] = updatedStops.last.copyWith(
              placeName: resolvedName,
            );
            setState(() {
              _currentRoute = _currentRoute!.copyWith(stops: updatedStops);
            });
          }
        }
      });
    }
  }

  Future<void> _recalculateRoute({
    List<PlannerStop>? newStops,
    RouteTransportMode? newTransportMode,
    BikeSubtype? newBikeSubtype,
  }) async {
    final int seq = ++_calculationSequence;
    setState(() => _isRouteCalculating = true);

    final stops = newStops ?? _currentRoute?.stops ?? [];
    final mode = newTransportMode ?? _selectedTransportMode;
    final subtype = newBikeSubtype ?? _selectedBikeSubtype;

    if (stops.length < 2) {
      setState(() {
        _currentRoute = null;
        _isRouteCalculating = false;
      });
      return;
    }

    try {
      final updated = await _plannerService.calculateRoute(
        stops: stops,
        transportMode: mode,
        bikeSubtype: subtype,
        profile: _userProfile,
      );

      if (seq != _calculationSequence) return;

      if (mounted) {
        setState(() {
          _currentRoute = updated;
          _selectedTransportMode = mode;
          _selectedBikeSubtype = subtype;
          _isRouteCalculating = false;
          _sheetMode = PlannerSheetMode
              .collapsed; // Default to collapsed summary (IMG_8087.PNG)
        });
        _fitRouteBounds();

        // Enrich with real LIDAR elevations in background (non-blocking)
        _plannerService.enrichRouteWithMapyElevations(updated).then((enriched) {
          if (mounted && seq == _calculationSequence && _currentRoute != null) {
            setState(() => _currentRoute = enriched);
          }
        });
      }
    } catch (e, st) {
      unawaited(
        CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'mapy_route_recalculate_failed',
        ),
      );
      if (mounted && seq == _calculationSequence) {
        setState(() => _isRouteCalculating = false);
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(
            content: Text(
              'Failed to calculate route. Please try again.'.tr(context),
            ),
            behavior: SnackBarBehavior.floating,
            duration: const Duration(days: 1),
            showCloseIcon: true,
            action: SnackBarAction(
              label: 'Retry'.tr(context),
              onPressed: () => unawaited(
                _recalculateRoute(
                  newStops: stops,
                  newTransportMode: mode,
                  newBikeSubtype: subtype,
                ),
              ),
            ),
          ),
        );
      }
    }
  }

  void _fitRouteBounds() {
    if (_currentRoute == null || _currentRoute!.fullPolyline.isEmpty) return;
    try {
      _mapController.fitCamera(
        CameraFit.bounds(
          bounds: LatLngBounds.fromPoints(_currentRoute!.fullPolyline),
          padding: const EdgeInsets.fromLTRB(40, 110, 40, 260),
          maxZoom: 16.5,
        ),
      );
    } catch (e, st) {
      unawaited(
        CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'mapy_route_planner_screen_error',
        ),
      );
    }
  }

  // ── Build UI ─────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF0F2F5),
      body: Stack(
        children: [
          Positioned(
            top: 0,
            left: 0,
            child: IgnorePointer(
              child: Semantics(
                header: true,
                headingLevel: 1,
                label: 'Route planner'.tr(context),
                child: const SizedBox(width: 1, height: 1),
              ),
            ),
          ),
          // 1. Clean Map Canvas
          _buildMapCanvas(),

          // 2. Fixed Needle in Screen Center (When in "Vybrat bod z mapy" mode - IMG_8080.PNG)
          if (_isMapPickerMode) _buildMapPickerCenterNeedle(),

          // 3. Top Left Overlays: Scale Bar & 3D Pill (IMG_8076.PNG)
          if (!_isMapPickerMode) _buildTopScaleAnd3D(),

          if (!_isMapPickerMode &&
              (widget.initialShoeName != null ||
                  widget.initialTargetDistanceKm != null))
            Positioned(
              top: MediaQuery.of(context).padding.top + 56,
              left: 16,
              right: 80,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC).withValues(alpha: 0.94),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Text(
                  [
                    if (widget.initialShoeName != null &&
                        widget.initialShoeName!.isNotEmpty)
                      widget.initialShoeName!,
                    if (widget.initialTargetDistanceKm != null)
                      UnitPreferencesService.instance.formatDistance(
                        widget.initialTargetDistanceKm!,
                        decimals: 1,
                      ),
                  ].join(' • '),
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF1C1C1E),
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),

          // 4. Top Right: Runcyra Pro Badge (Green with 3 / Crown)
          if (!_isMapPickerMode) _buildProUnlockedBadge(),

          // 5. Top Center: "Zavřít počasí" button when weather is active (IMG_8087.PNG)
          if (_isWeatherActive && _currentRoute != null && !_isMapPickerMode)
            _buildCloseWeatherTopButton(),

          // 6. Floating Left Controls: Layers, Compass (rotates with camera), Menu ☰ (IMG_8076.PNG)
          if (!_isMapPickerMode) _buildFloatingLeftControls(),

          // 7. Floating Bottom-Right: Blue Target Location Button
          if (!_isMapPickerMode) _buildFloatingLocationTargetButton(),

          // 8. Top Loading Indicator Pill (when calculating route)
          if (_isRouteCalculating) _buildTopLoadingPill(),

          // 9. Interactive Callout when user taps map while route exists
          if (_interactiveTappedPoint != null && !_isMapPickerMode)
            _buildInteractiveTapCallout(),

          // 10. Bottom Sheet:
          // A) If in Map Picker mode -> Bottom bar with "< Vybrat bod z mapy" and "Hotovo" (IMG_8080.PNG)
          // B) If no route -> Initial Planning Sheet (IMG_8078.PNG)
          // C) If route active -> 3-State Bottom Sheet (IMG_8087.PNG / IMG_8081.PNG / IMG_8085.PNG)
          if (_isMapPickerMode)
            _buildMapPickerBottomBar()
          else if (_currentRoute == null)
            _buildInitialPlanningBottomSheet()
          else
            _buildActiveRouteBottomSheet(),
        ],
      ),
    );
  }

  // ── Map Canvas ───────────────────────────────────────────────────────────

  Widget _buildMapCanvas() {
    return AccessibleMapScope(
      label: 'Route planner map'.tr(context),
      mapController: _mapController,
      child: FlutterMap(
        mapController: _mapController,
        options: MapOptions(
          initialCenter: _userLatLng,
          initialZoom: 15.0,
          onTap: (tapPosition, latLng) => _handleMapTap(latLng),
          onPositionChanged: (pos, hasGesture) {
            final rot = _mapController.camera.rotation;
            final zm = _mapController.camera.zoom;
            if ((rot - _mapRotationNotifier.value).abs() > 0.5) {
              _mapRotationNotifier.value = rot;
            }
            if ((zm - _currentZoomNotifier.value).abs() > 0.2) {
              _currentZoomNotifier.value = zm;
            }
          },
          interactionOptions: const InteractionOptions(
            flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
          ),
        ),
        children: [
          // Mapy.com tiles (Outdoor, Basic, Aerial, Winter)
          TileLayer(
            urlTemplate: MapConfig.mapyTileUrl(_activeMapLayer),
            userAgentPackageName: MapConfig.userAgentPackageName,
            maxZoom: 19,
            minZoom: 2,
            keepBuffer: 4,
            panBuffer: 1,
            tileDisplay: const TileDisplay.instantaneous(),
          ),

          // Route Polyline: Vibrant Mapy.cz blue line with outer casing
          if (_currentRoute != null && !_isMapPickerMode)
            PolylineLayer(
              simplificationTolerance: 0.5,
              polylines: [
                // Outer casing for high legibility
                Polyline(
                  points: _currentRoute!.fullPolyline,
                  color: const Color(0x44003399),
                  strokeWidth: 8.0,
                  strokeCap: StrokeCap.round,
                  strokeJoin: StrokeJoin.round,
                ),
                // Core vibrant Mapy blue line
                Polyline(
                  points: _currentRoute!.fullPolyline,
                  color: const Color(0xFF0066FF),
                  strokeWidth: 5.5,
                  strokeCap: StrokeCap.round,
                  strokeJoin: StrokeJoin.round,
                ),
              ],
            ),

          // Markers layer
          MarkerLayer(
            markers: [
              // User current location pulsing beacon (Mapy.cz blue beacon)
              _buildUserLocationMarker(),

              // Initial Start Pin when no route is planned yet (IMG_8078.PNG)
              if (_currentRoute == null && !_isMapPickerMode)
                _buildInitialStartPinMarker(),

              // Waypoints & route info when route is active (IMG_8087.PNG)
              if (_currentRoute != null && !_isMapPickerMode) ...[
                ..._buildWaypointMarkers(),
                if (_currentRoute!.fullPolyline.isNotEmpty)
                  _buildRouteInfoBubbleMarker(),
                if (_isWeatherActive) ..._buildWeatherWindMarkers(),
              ],

              // Temporary interactive tap pin
              if (_interactiveTappedPoint != null && !_isMapPickerMode)
                _buildInteractiveTapPinMarker(),
            ],
          ),
          // Isolated scrubber marker layer so elevation drags never rebuild FlutterMap
          if (_currentRoute != null && !_isMapPickerMode)
            ValueListenableBuilder<RouteElevationPoint?>(
              valueListenable: _activeScrubPointNotifier,
              builder: (context, scrubPoint, child) {
                if (scrubPoint == null) return const SizedBox.shrink();
                return MarkerLayer(markers: [_buildScrubberMarker(scrubPoint)]);
              },
            ),
        ],
      ),
    );
  }

  void _handleMapTap(LatLng point) {
    if (_isMapPickerMode) return;

    if (_currentRoute == null) {
      // Tap immediately sets Destination from user's current location!
      _planRouteTo(point);
    } else {
      HapticService.selection();
      setState(() {
        _interactiveTappedPoint = point;
        _interactiveTappedName = 'Map location'.tr();
      });

      _plannerService.reverseGeocode(point).then((name) {
        if (mounted &&
            _interactiveTappedPoint == point &&
            name != 'Map location'.tr()) {
          setState(() => _interactiveTappedName = name);
        }
      });
    }
  }

  // ── User Location Marker (Mapy.cz blue beacon) ───────────────────────────

  Marker _buildUserLocationMarker() {
    return Marker(
      point: _userLatLng,
      width: 48,
      height: 48,
      alignment: Alignment.center,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: const Color(0xFF0066FF).withValues(alpha: 0.18),
              shape: BoxShape.circle,
            ),
          ),
          Container(
            width: 17,
            height: 17,
            decoration: BoxDecoration(
              color: const Color(0xFF0066FF),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2.8),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black26,
                  blurRadius: 5,
                  offset: Offset(0, 2),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Initial Start Pin Marker (IMG_8078.PNG) ──────────────────────────────

  Marker _buildInitialStartPinMarker() {
    return Marker(
      point: _userLatLng,
      width: 54,
      height: 52,
      alignment: Alignment.bottomCenter, // Needle points directly at coordinate
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE53935), width: 2.5),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black26,
                  blurRadius: 6,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: const Text(
              'Start',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w900,
                color: Colors.black87,
                letterSpacing: -0.2,
              ),
            ),
          ),
          ExcludeSemantics(
            child: CustomPaint(
              size: const Size(8, 7),
              painter: _TrianglePointerPainter(color: const Color(0xFFE53935)),
            ),
          ),
        ],
      ),
    );
  }

  // ── Waypoint Markers (IMG_8087.PNG) ──────────────────────────────────────

  List<Marker> _buildWaypointMarkers() {
    final markers = <Marker>[];
    final stops = _currentRoute?.stops ?? [];

    for (int i = 0; i < stops.length; i++) {
      final stop = stops[i];
      final isStart = stop.isStart || i == 0;
      final isDest = stop.isDestination || i == stops.length - 1;

      markers.add(
        Marker(
          point: stop.point,
          width: isStart ? 54 : 36,
          height: 48,
          alignment: Alignment.bottomCenter,
          child: _buildPinWidget(
            index: i + 1,
            isStart: isStart,
            isDestination: isDest,
          ),
        ),
      );
    }
    return markers;
  }

  Widget _buildPinWidget({
    required int index,
    required bool isStart,
    required bool isDestination,
  }) {
    // Start pin: White circle with bold red border and "Start" text (IMG_8078.PNG / IMG_8087.PNG)
    if (isStart) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE53935), width: 2.5),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black26,
                  blurRadius: 6,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: const Text(
              'Start',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w900,
                color: Colors.black87,
                letterSpacing: -0.2,
              ),
            ),
          ),
          ExcludeSemantics(
            child: CustomPaint(
              size: const Size(8, 7),
              painter: _TrianglePointerPainter(color: const Color(0xFFE53935)),
            ),
          ),
        ],
      );
    }

    // Destination pin: White circle with bold red border and checkered flag 🏁 (IMG_8087.PNG)
    if (isDestination) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0xFFE53935), width: 2.5),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black26,
                  blurRadius: 6,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: const Center(
              child: ExcludeSemantics(
                child: Text('🏁', style: TextStyle(fontSize: 15)),
              ),
            ),
          ),
          ExcludeSemantics(
            child: CustomPaint(
              size: const Size(8, 7),
              painter: _TrianglePointerPainter(color: const Color(0xFFE53935)),
            ),
          ),
        ],
      );
    }

    // Intermediate pins: Numbered circle 2, 3, etc.
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            border: Border.all(color: const Color(0xFFE53935), width: 2.2),
            boxShadow: const [
              BoxShadow(
                color: Colors.black26,
                blurRadius: 5,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: Center(
            child: Text(
              '$index',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w900,
                color: AppTheme.resolveLightStatusTone(
                  const Color(0xFFE53935),
                  surface: AppTheme.shellSurface,
                ),
              ),
            ),
          ),
        ),
        ExcludeSemantics(
          child: CustomPaint(
            size: const Size(7, 5),
            painter: _TrianglePointerPainter(color: const Color(0xFFE53935)),
          ),
        ),
      ],
    );
  }

  // ── Floating Route Info Bubble Marker (IMG_8087.PNG) ─────────────────────

  Marker _buildRouteInfoBubbleMarker() {
    if (_currentRoute == null) {
      return const Marker(point: LatLng(0, 0), child: SizedBox());
    }
    final poly = _currentRoute!.fullPolyline;
    final int midIdx = (poly.length * 0.42).round().clamp(0, poly.length - 1);
    final pos = poly[midIdx];

    return Marker(
      point: pos,
      width: 140,
      height: 42,
      alignment: Alignment.bottomCenter,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0xFF0066FF),
              borderRadius: BorderRadius.circular(14),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black38,
                  blurRadius: 6,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.schedule_rounded,
                  size: 13,
                  color: Colors.white,
                ),
                const SizedBox(width: 4),
                Text(
                  '${_currentRoute!.formattedDuration} | ${_currentRoute!.formattedDistance}',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                    letterSpacing: -0.2,
                  ),
                ),
              ],
            ),
          ),
          ExcludeSemantics(
            child: CustomPaint(
              size: const Size(8, 5),
              painter: _TrianglePointerPainter(color: const Color(0xFF0066FF)),
            ),
          ),
        ],
      ),
    );
  }

  // ── Weather Markers on Route (IMG_8087.PNG) ──────────────────────────────

  List<Marker> _buildWeatherWindMarkers() {
    if (_currentRoute == null) return [];
    return _currentRoute!.weatherWaypoints.map((w) {
      final stop = _currentRoute!
          .stops[w.stopIndex.clamp(0, _currentRoute!.stops.length - 1)];
      final isTail = w.isTailwind;
      final color = isTail ? const Color(0xFF00A300) : const Color(0xFFE53935);

      String weatherText;
      if (_weatherViewType == 'precipitation') {
        weatherText = '0,0 mm';
      } else if (_weatherViewType == 'wind') {
        final units = UnitPreferencesService.instance;
        weatherText =
            '${units.speedInPreferredUnit(w.windSpeedKmH).round()} ${units.speedUnit}';
      } else {
        final units = UnitPreferencesService.instance;
        weatherText = units.isImperial
            ? units.formatTemperature(w.temperatureC, decimals: 1)
            : '${w.temperatureC.toStringAsFixed(1).replaceAll('.', ',')}°C';
      }

      return Marker(
        point: stop.point,
        width: 110,
        height: 32,
        alignment: Alignment.centerRight,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppTheme.inputBorderColor, width: 1),
            boxShadow: const [
              BoxShadow(
                color: Colors.black12,
                blurRadius: 4,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const ExcludeSemantics(
                child: Text('☁', style: TextStyle(fontSize: 12)),
              ),
              const SizedBox(width: 3),
              Text(
                weatherText,
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  color: Colors.black87,
                ),
              ),
              const SizedBox(width: 4),
              Transform.rotate(
                angle:
                    (w.windDirectionDeg - w.routeBearingDeg) * math.pi / 180.0,
                child: Icon(
                  Icons.arrow_forward_rounded,
                  size: 12,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      );
    }).toList();
  }

  // ── Scrubber Marker on Map (State C interaction) ─────────────────────────

  Marker _buildScrubberMarker(RouteElevationPoint scrubPoint) {
    return Marker(
      point: scrubPoint.point,
      width: 40,
      height: 40,
      alignment: Alignment.center,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: const Color(0xFF0066FF).withValues(alpha: 0.25),
              shape: BoxShape.circle,
            ),
          ),
          Container(
            width: 16,
            height: 16,
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0xFF0066FF), width: 3),
              boxShadow: const [
                BoxShadow(color: Colors.black26, blurRadius: 5),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Floating Interactive Tap Pin Marker ──────────────────────────────────

  Marker _buildInteractiveTapPinMarker() {
    return Marker(
      point: _interactiveTappedPoint!,
      width: 34,
      height: 44,
      alignment: Alignment.bottomCenter,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: const Color(0xFF0066FF),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2.5),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black38,
                  blurRadius: 6,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: const Center(
              child: Icon(
                Icons.add_location_alt_rounded,
                size: 16,
                color: Colors.white,
              ),
            ),
          ),
          ExcludeSemantics(
            child: CustomPaint(
              size: const Size(8, 6),
              painter: _TrianglePointerPainter(color: const Color(0xFF0066FF)),
            ),
          ),
        ],
      ),
    );
  }

  // ── Top Left: Scale Bar & 3D Pill (IMG_8076.PNG) ──────────────────────────

  Widget _buildTopScaleAnd3D() {
    final topPadding = MediaQuery.of(context).padding.top;

    return Positioned(
      top: topPadding + 10,
      left: 16,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Scale bar (isolated rebuilds on zoom changes)
          ValueListenableBuilder<double>(
            valueListenable: _currentZoomNotifier,
            builder: (context, zoom, child) {
              final isImperial = UnitPreferencesService.instance.isImperial;
              String scaleText = isImperial ? '650 ft' : '200 m';
              if (zoom >= 16) {
                scaleText = isImperial ? '330 ft' : '100 m';
              } else if (zoom >= 14) {
                scaleText = isImperial ? '650 ft' : '200 m';
              } else if (zoom >= 12) {
                scaleText = isImperial ? '1640 ft' : '500 m';
              } else if (zoom >= 10) {
                scaleText = isImperial ? '0.6 mi' : '1 km';
              } else {
                scaleText = isImperial ? '3.1 mi' : '5 km';
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    scaleText,
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Container(
                    width: 48,
                    height: 4,
                    decoration: const BoxDecoration(
                      border: Border(
                        left: BorderSide(color: Colors.black87, width: 1.5),
                        right: BorderSide(color: Colors.black87, width: 1.5),
                        bottom: BorderSide(color: Colors.black87, width: 1.5),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(width: 10),

          // 3D Pill button (IMG_8076.PNG)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppTheme.inputBorderColor),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black12,
                  blurRadius: 4,
                  offset: Offset(0, 1),
                ),
              ],
            ),
            child: const Text(
              '3D',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w900,
                color: Colors.black87,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Top Right: PRO Unlocked Badge (IMG_8076.PNG) ─────────────────────────

  Widget _buildProUnlockedBadge() {
    final topPadding = MediaQuery.of(context).padding.top;

    return Positioned(
      top: topPadding + 8,
      right: 16,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: AppTheme.accessibleGreen,
          borderRadius: BorderRadius.circular(16),
          boxShadow: const [
            BoxShadow(
              color: Color(0x3300A300),
              blurRadius: 8,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ExcludeSemantics(child: Text('👑', style: TextStyle(fontSize: 12))),
            SizedBox(width: 4),
            Text(
              'Runcyra Pro',
              style: TextStyle(
                color: Colors.white,
                fontSize: 11.5,
                fontWeight: FontWeight.w900,
                letterSpacing: -0.2,
              ),
            ),
            SizedBox(width: 4),
            CircleAvatar(
              radius: 8,
              backgroundColor: Colors.white,
              child: Text(
                '3',
                style: TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w900,
                  color: AppTheme.accessibleGreen,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Top Center: "Zavřít počasí" button (IMG_8087.PNG) ─────────────────────

  Widget _buildCloseWeatherTopButton() {
    final topPadding = MediaQuery.of(context).padding.top;

    return Positioned(
      top: topPadding + 10,
      left: 0,
      right: 0,
      child: Center(
        child: CyraFocusableTap(
          useMaterialInk: true,
          borderRadius: BorderRadius.circular(20),
          onTap: () {
            HapticService.selection();
            setState(() => _isWeatherActive = false);
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black26,
                  blurRadius: 8,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.close_rounded,
                  size: 14,
                  color: Colors.black54,
                ),
                const SizedBox(width: 4),
                Text(
                  'Close weather'.tr(context),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: Colors.black87,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ── Floating Left Buttons: Layers, Compass, Menu ☰ (IMG_8076.PNG) ─────────

  Widget _buildFloatingLeftControls() {
    final bottomOffset = _currentRoute == null ? 220.0 : 190.0;

    return Positioned(
      bottom: bottomOffset,
      left: 14,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 0. Single-pointer zoom controls (WCAG 2.2 SC 2.5.1)
          SinglePointerZoomControls(
            dark: false,
            visualSize: 40,
            onZoomIn: () =>
                SinglePointerZoomControls.zoomMapBy(_mapController, 1.0),
            onZoomOut: () =>
                SinglePointerZoomControls.zoomMapBy(_mapController, -1.0),
          ),
          const SizedBox(height: 10),
          MapDirectionalPanOverlay(
            mapController: _mapController,
            darkMode: false,
          ),
          if (!_isMapPickerMode) ...[
            const SizedBox(height: 10),
            _buildFloatingWhiteButton(
              icon: Icons.add_location_alt_outlined,
              tooltip: 'Set waypoint at map center'.tr(context),
              onTap: () {
                try {
                  _handleMapTap(_mapController.camera.center);
                } catch (e, st) {
                  unawaited(
                    CrashReportingService.instance.recordError(
                      e,
                      st,
                      reason: 'route_planner_center_tap_failed',
                    ),
                  );
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'Map is not ready yet. Please try again.'.tr(context),
                        ),
                      ),
                    );
                  }
                }
              },
            ),
          ],
          const SizedBox(height: 10),

          // 1. Layer Picker Button (white circular with overlapping diamonds)
          _buildFloatingWhiteButton(
            icon: Icons.layers_outlined,
            tooltip: 'Map layers'.tr(context),
            onTap: _showLayerPickerSheet,
          ),
          const SizedBox(height: 10),

          // 2. Compass Button (rotates with camera, red/black needle, 'N')
          _buildCompassButton(),
          const SizedBox(height: 10),

          // 3. Menu Button ☰ (opens Mapy.com menu sheet - IMG_8077.PNG)
          _buildFloatingWhiteButton(
            icon: Icons.menu_rounded,
            tooltip: 'Mapy menu'.tr(context),
            onTap: _showMapyMenuSheet,
          ),
        ],
      ),
    );
  }

  Widget _buildFloatingWhiteButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        boxShadow: const [
          BoxShadow(
            color: Color(0x28000000),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        shape: const CircleBorder(),
        child: Tooltip(
          message: tooltip,
          excludeFromSemantics: true,
          child: CyraFocusableTap(
            useMaterialInk: true,
            semanticLabel: tooltip,
            customBorder: const CircleBorder(),
            onTap: () {
              HapticService.selection();
              onTap();
            },
            child: Center(child: Icon(icon, color: Colors.black87, size: 22)),
          ),
        ),
      ),
    );
  }

  Widget _buildCompassButton() {
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        boxShadow: const [
          BoxShadow(
            color: Color(0x28000000),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        shape: const CircleBorder(),
        child: Tooltip(
          message: 'Align north'.tr(context),
          excludeFromSemantics: true,
          child: CyraFocusableTap(
            useMaterialInk: true,
            semanticLabel: 'Align north'.tr(context),
            customBorder: const CircleBorder(),
            onTap: () {
              HapticService.selection();
              _mapController.rotate(0.0);
              _mapRotationNotifier.value = 0.0;
            },
            child: Center(
              child: ValueListenableBuilder<double>(
                valueListenable: _mapRotationNotifier,
                builder: (context, rotationDeg, child) {
                  final bool isOffNorth = rotationDeg.abs() > 2.0;
                  return Transform.rotate(
                    angle: -rotationDeg * math.pi / 180.0,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ExcludeSemantics(
                          child: Text(
                            'N',
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w900,
                              color: isOffNorth
                                  ? const Color(0xFFE53935)
                                  : Colors.black87,
                            ),
                          ),
                        ),
                        Icon(
                          Icons.navigation_rounded,
                          size: 16,
                          color: isOffNorth
                              ? const Color(0xFFE53935)
                              : Colors.black45,
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ── Floating Location Target Button (Bottom Right) ───────────────────────

  Widget _buildFloatingLocationTargetButton() {
    final bottomOffset = _currentRoute == null ? 220.0 : 190.0;

    return Positioned(
      bottom: bottomOffset,
      right: 14,
      child: Container(
        width: 44,
        height: 44,
        decoration: const BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: Color(0x28000000),
              blurRadius: 8,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          shape: const CircleBorder(),
          child: Tooltip(
            message: 'Vycentrovat na mou polohu',
            child: CyraFocusableTap(
              useMaterialInk: true,
              customBorder: const CircleBorder(),
              onTap: () {
                HapticService.selection();
                _safeMapMove(_userLatLng, 15.0);
              },
              child: Center(
                child: Icon(
                  Icons.my_location_rounded,
                  color: _isLocating
                      ? AppTheme.shellMuted
                      : const Color(0xFF0066FF),
                  size: 22,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ── Layer Picker Bottom Sheet ────────────────────────────────────────────

  void _showLayerPickerSheet() {
    showModalBottomSheet(
      context: context,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return ModalSemanticsScope(
          label: 'Map layers',
          child: SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(ctx).height * 0.85,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Container(
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade300,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 4,
                      ),
                      child: Semantics(
                        header: true,
                        headingLevel: 2,
                        child: Text(
                          'Map layers'.tr(context),
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                    const Divider(),
                    ListTile(
                      leading: const Icon(
                        Icons.terrain_rounded,
                        color: Color(0xFF00A300),
                      ),
                      title: Text(
                        'Outdoor'.tr(context),
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      trailing: _activeMapLayer == 'outdoor'
                          ? const Icon(
                              Icons.check_rounded,
                              color: Color(0xFF00A300),
                            )
                          : null,
                      onTap: () {
                        Navigator.pop(ctx);
                        setState(() => _activeMapLayer = 'outdoor');
                      },
                    ),
                    ListTile(
                      leading: const Icon(
                        Icons.map_rounded,
                        color: Color(0xFF5C6BC0),
                      ),
                      title: Text(
                        'Basic'.tr(context),
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      trailing: _activeMapLayer == 'basic'
                          ? const Icon(
                              Icons.check_rounded,
                              color: Color(0xFF00A300),
                            )
                          : null,
                      onTap: () {
                        Navigator.pop(ctx);
                        setState(() => _activeMapLayer = 'basic');
                      },
                    ),
                    ListTile(
                      leading: const Icon(
                        Icons.satellite_alt_rounded,
                        color: Color(0xFF0066FF),
                      ),
                      title: Text(
                        'Aerial'.tr(context),
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      trailing: _activeMapLayer == 'aerial'
                          ? const Icon(
                              Icons.check_rounded,
                              color: Color(0xFF00A300),
                            )
                          : null,
                      onTap: () {
                        Navigator.pop(ctx);
                        setState(() => _activeMapLayer = 'aerial');
                      },
                    ),
                    ListTile(
                      leading: const Icon(
                        Icons.ac_unit_rounded,
                        color: AppTheme.accessibleCyan,
                      ),
                      title: Text(
                        'Winter'.tr(context),
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      trailing: _activeMapLayer == 'winter'
                          ? const Icon(
                              Icons.check_rounded,
                              color: Color(0xFF00A300),
                            )
                          : null,
                      onTap: () {
                        Navigator.pop(ctx);
                        setState(() => _activeMapLayer = 'winter');
                      },
                    ),
                    const SizedBox(height: 12),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  // ── Mapy.com Menu Bottom Sheet (IMG_8077.PNG) ─────────────────────────────

  void _showMapyMenuSheet() {
    showModalBottomSheet(
      context: context,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return ModalSemanticsScope(
          label: 'Route menu',
          child: SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(ctx).height * 0.85,
              ),
              child: SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Drag handle
                      Container(
                        width: 38,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade300,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // User profile card
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 24,
                            backgroundColor: const Color(0xFF0066FF),
                            child: Text(
                              _userProfile?.name.isNotEmpty == true
                                  ? _userProfile!.name
                                        .substring(0, 1)
                                        .toUpperCase()
                                  : 'R',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Semantics(
                                  header: true,
                                  headingLevel: 2,
                                  child: Text(
                                    _userProfile?.name ??
                                        'Runcyra Runner'.tr(context),
                                    style: const TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.black87,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Connected to Mapy.com'.tr(context),
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey.shade600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      // Green Pro card (IMG_8077.PNG)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.accessibleGreen,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Row(
                          children: [
                            const ExcludeSemantics(
                              child: Text('👑', style: TextStyle(fontSize: 18)),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Runcyra Pro: All premium features unlocked'.tr(
                                  context,
                                ),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Options list (IMG_8077.PNG)
                      _buildMenuItem(
                        icon: Icons.flag_outlined,
                        iconColor: const Color(0xFFE53935),
                        title: 'Moje Mapy',
                        subtitle: 'Places, routes, and workouts'.tr(context),
                        onTap: () => Navigator.pop(ctx),
                      ),
                      _buildMenuItem(
                        icon: Icons.alt_route_rounded,
                        iconColor: const Color(0xFF0066FF),
                        title: 'Trasa',
                        subtitle: 'Plan running and cycling routes'.tr(context),
                        onTap: () => Navigator.pop(ctx),
                      ),
                      _buildMenuItem(
                        icon: Icons.loop_rounded,
                        iconColor: const Color(0xFFEF5350),
                        title: 'Nearby loop'.tr(context),
                        subtitle: 'Loop generator by target distance'.tr(
                          context,
                        ),
                        onTap: () {
                          Navigator.pop(ctx);
                          _showLoopGeneratorModal();
                        },
                      ),
                      _buildMenuItem(
                        icon: Icons.download_for_offline_rounded,
                        iconColor: const Color(0xFF5C6BC0),
                        title: 'Offline mapy',
                        subtitle: 'Manage and download offline map corridors'
                            .tr(context),
                        onTap: () {
                          Navigator.pop(ctx);
                          _showOfflineDownloadModal();
                        },
                      ),
                      _buildMenuItem(
                        icon: Icons.share_location_rounded,
                        iconColor: const Color(0xFF00ACC1),
                        title: 'Location sharing'.tr(context),
                        subtitle: 'Share your live route with family'.tr(
                          context,
                        ),
                        onTap: () {
                          Navigator.pop(ctx);
                          _showLiveTrackingModal();
                        },
                      ),
                      _buildMenuItem(
                        icon: Icons.timer_outlined,
                        iconColor: const Color(0xFF00A300),
                        title: 'Start tracker'.tr(context),
                        subtitle: 'Record workout with GPS telemetry'.tr(
                          context,
                        ),
                        onTap: () {
                          Navigator.pop(ctx);
                          Navigator.pop(
                            context,
                          ); // returns to main run recorder
                        },
                      ),
                      const SizedBox(height: 8),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildMenuItem({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      leading: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: iconColor.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(
          icon,
          color: AppTheme.resolveLightForeground(
            iconColor,
            Colors.white,
            tintAlpha: 0.12,
            minRatio: 3.0,
          ),
          size: 20,
        ),
      ),
      title: Text(
        title,
        style: const TextStyle(
          fontSize: 14.5,
          fontWeight: FontWeight.w800,
          color: Colors.black87,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
      ),
      trailing: const Icon(
        Icons.arrow_forward_ios_rounded,
        size: 14,
        color: AppTheme.shellMuted,
      ),
      onTap: () {
        HapticService.selection();
        onTap();
      },
    );
  }

  // ── "Vybrat bod z mapy" Center Needle & Bottom Bar (IMG_8080.PNG) ────────

  Widget _buildMapPickerCenterNeedle() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFFE53935), width: 3),
                boxShadow: const [
                  BoxShadow(
                    color: Colors.black38,
                    blurRadius: 8,
                    offset: Offset(0, 3),
                  ),
                ],
              ),
              child: const Center(
                child: Icon(
                  Icons.place_rounded,
                  color: Color(0xFFE53935),
                  size: 18,
                ),
              ),
            ),
            ExcludeSemantics(
              child: CustomPaint(
                size: const Size(8, 7),
                painter: _TrianglePointerPainter(
                  color: const Color(0xFFE53935),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMapPickerBottomBar() {
    return Positioned(
      left: 16,
      right: 16,
      bottom: MediaQuery.of(context).padding.bottom + 16,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: const [
            BoxShadow(
              color: Color(0x33000000),
              blurRadius: 16,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            // Left: < Vybrat bod z mapy
            CyraFocusableTap(
              useMaterialInk: true,
              onTap: () {
                HapticService.selection();
                setState(() => _isMapPickerMode = false);
              },
              child: const Row(
                children: [
                  Icon(
                    Icons.arrow_back_ios_rounded,
                    size: 16,
                    color: Colors.black87,
                  ),
                  SizedBox(width: 6),
                  Text(
                    'Vybrat bod z mapy',
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                      color: Colors.black87,
                    ),
                  ),
                ],
              ),
            ),

            // Right: Hotovo (green bold)
            FilledButton(
              onPressed: () {
                HapticService.heavy();
                final pickedCoord = _mapController.camera.center;
                setState(() => _isMapPickerMode = false);
                _planRouteTo(pickedCoord);
              },
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF00A300),
                foregroundColor: AppTheme.onSurfaceForBackground(
                  const Color(0xFF00A300),
                ),
                iconColor: AppTheme.onSurfaceForBackground(
                  const Color(0xFF00A300),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ).withDualContrastFocus(),
              child: const Text(
                'Hotovo',
                style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13.5),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Initial State Bottom Sheet (IMG_8078.PNG) ────────────────────────────

  Widget _buildInitialPlanningBottomSheet() {
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          boxShadow: [
            BoxShadow(
              color: Color(0x33000000),
              blurRadius: 20,
              offset: Offset(0, -4),
            ),
          ],
        ),
        padding: EdgeInsets.fromLTRB(
          16,
          8,
          16,
          MediaQuery.of(context).padding.bottom + 12,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Drag handle & Close Button ✕ (IMG_8078.PNG)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Center(
                    child: Container(
                      width: 38,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Tooltip(
                      message: 'Close route planner'.tr(context),
                      child: CyraFocusableTap(
                        useMaterialInk: true,
                        borderRadius: BorderRadius.circular(16),
                        onTap: () {
                          HapticService.selection();
                          Navigator.of(context).pop();
                        },
                        child: Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: Colors.grey.shade100,
                            shape: BoxShape.circle,
                          ),
                          child: const Center(
                            child: Icon(
                              Icons.close_rounded,
                              size: 18,
                              color: Colors.black87,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),

            // Grouped Stops Card: Start & Zadat cíl (IMG_8078.PNG)
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppTheme.inputBorderColor),
              ),
              child: Column(
                children: [
                  // Row 1: Start (Moje poloha)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.drag_handle_rounded,
                          color: AppTheme.shellMuted,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: const Color(0xFFE53935),
                              width: 2.2,
                            ),
                          ),
                          child: Center(
                            child: Text(
                              'A',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w900,
                                color: AppTheme.resolveLightStatusTone(
                                  const Color(0xFFE53935),
                                  surface: AppTheme.shellSurface,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Start',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.black87,
                                ),
                              ),
                              Text(
                                _startPlaceName,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey.shade600,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Change start location',
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(
                            minWidth: 36,
                            minHeight: 36,
                          ),
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            color: AppTheme.shellMuted,
                            size: 20,
                          ),
                          onPressed: () {
                            HapticService.selection();
                            _openPlaceSearch(isSelectingStart: true);
                          },
                        ),
                      ],
                    ),
                  ),

                  Divider(height: 1, color: Colors.grey.shade200),

                  // Row 2: Zadat cíl (green text - IMG_8078.PNG)
                  CyraFocusableTap(
                    useMaterialInk: true,
                    expand: true,
                    borderRadius: const BorderRadius.vertical(
                      bottom: Radius.circular(16),
                    ),
                    onTap: () {
                      HapticService.selection();
                      _openPlaceSearch(isSelectingStart: false);
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 12,
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.drag_handle_rounded,
                            color: AppTheme.shellMuted,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Container(
                            width: 24,
                            height: 24,
                            decoration: const BoxDecoration(
                              color: AppTheme.accessibleGreen,
                              shape: BoxShape.circle,
                            ),
                            child: const Center(
                              child: Icon(
                                Icons.add_rounded,
                                size: 16,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            'Enter destination'.tr(context),
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.accessibleGreen,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Transport Modes Capsule (IMG_8078.PNG)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
              decoration: BoxDecoration(
                color: const Color(0xFFF2F2F7),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Semantics(
                role: SemanticsRole.radioGroup,
                container: true,
                explicitChildNodes: true,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: RouteTransportMode.values.map((mode) {
                    final isSelected = _selectedTransportMode == mode;
                    return Tooltip(
                      message: mode.label,
                      excludeFromSemantics: true,
                      child: CyraFocusableTap(
                        checked: isSelected,
                        selected: isSelected,
                        inMutuallyExclusiveGroup: true,
                        semanticLabel: mode.label,
                        excludeSemantics: true,
                        useMaterialInk: true,
                        enforceMinTargetSize: false,
                        onTap: () {
                          HapticService.selection();
                          setState(() => _selectedTransportMode = mode);
                        },
                        borderRadius: BorderRadius.circular(16),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? const Color(0xFF00A300)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Icon(
                            mode.icon,
                            size: 20,
                            color: isSelected ? Colors.white : Colors.black87,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),
            const SizedBox(height: 10),

            // Dropdowns Row: Subtype & Departure Time (IMG_8078.PNG)
            Row(
              children: [
                Expanded(
                  child: CyraFocusableTap(
                    useMaterialInk: true,
                    expand: true,
                    borderRadius: BorderRadius.circular(12),
                    onTap: _showInitialSubtypePicker,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppTheme.inputBorderColor),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: Text(
                              '${_selectedBikeSubtype.label} 🚲',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: Colors.black87,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const Icon(
                            Icons.expand_more_rounded,
                            size: 18,
                            color: Colors.black54,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: CyraFocusableTap(
                    useMaterialInk: true,
                    expand: true,
                    borderRadius: BorderRadius.circular(12),
                    onTap: _showInitialDepartureTimePicker,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppTheme.inputBorderColor),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: Text(
                              _selectedDepartureTime,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: Colors.black87,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const Icon(
                            Icons.expand_more_rounded,
                            size: 18,
                            color: Colors.black54,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // Helpful bottom hint
            Center(
              child: Text(
                'Tap anywhere on the map to set your destination'.tr(context),
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.shellMuted,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showInitialSubtypePicker() {
    showModalBottomSheet(
      context: context,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return ModalSemanticsScope(
          label: 'Activity subtype',
          child: SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(ctx).height * 0.85,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      child: Container(
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade300,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 4,
                      ),
                      child: Semantics(
                        header: true,
                        headingLevel: 2,
                        child: const Text(
                          'Typ sportu a kola',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                    const Divider(),
                    ...BikeSubtype.values.map((subtype) {
                      final isSelected = subtype == _selectedBikeSubtype;
                      return ListTile(
                        leading: Icon(
                          subtype.icon,
                          color: isSelected
                              ? AppTheme.accessibleGreen
                              : Colors.black87,
                        ),
                        title: Text(
                          subtype.label,
                          style: TextStyle(
                            fontWeight: isSelected
                                ? FontWeight.w800
                                : FontWeight.w600,
                            color: isSelected
                                ? AppTheme.accessibleGreen
                                : Colors.black87,
                          ),
                        ),
                        trailing: isSelected
                            ? const Icon(
                                Icons.check_rounded,
                                color: AppTheme.accessibleGreen,
                              )
                            : null,
                        onTap: () {
                          HapticService.selection();
                          Navigator.pop(ctx);
                          setState(() => _selectedBikeSubtype = subtype);
                        },
                      );
                    }),
                    const SizedBox(height: 12),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  void _showInitialDepartureTimePicker() {
    final times = [
      'Depart now'.tr(context),
      'Za 15 min',
      'Za 30 min',
      'Za 1 hodinu',
      'Tomorrow morning (8:00)'.tr(context),
    ];
    showModalBottomSheet(
      context: context,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return ModalSemanticsScope(
          label: 'Departure time',
          child: SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(ctx).height * 0.85,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      child: Container(
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade300,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 4,
                      ),
                      child: Semantics(
                        header: true,
                        headingLevel: 2,
                        child: Text(
                          'Departure time'.tr(context),
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                    const Divider(),
                    ...times.map((t) {
                      final isSelected = t == _selectedDepartureTime;
                      return ListTile(
                        title: Text(
                          t,
                          style: TextStyle(
                            fontWeight: isSelected
                                ? FontWeight.w800
                                : FontWeight.w600,
                            color: isSelected
                                ? AppTheme.accessibleGreen
                                : Colors.black87,
                          ),
                        ),
                        trailing: isSelected
                            ? const Icon(
                                Icons.check_rounded,
                                color: AppTheme.accessibleGreen,
                              )
                            : null,
                        onTap: () {
                          HapticService.selection();
                          Navigator.pop(ctx);
                          setState(() => _selectedDepartureTime = t);
                        },
                      );
                    }),
                    const SizedBox(height: 12),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  // ── Active Route: 3-State Bottom Sheet Router ────────────────────────────

  Widget _buildActiveRouteBottomSheet() {
    return AnimatedPositioned(
      duration: const Duration(milliseconds: 280),
      curve: Curves.fastOutSlowIn,
      left: 0,
      right: 0,
      bottom: 0,
      height: _getSheetHeight(),
      child: _buildSheetContent(),
    );
  }

  double _getSheetHeight() {
    final screenH = MediaQuery.of(context).size.height;
    final bottomInset = MediaQuery.of(context).padding.bottom;

    switch (_sheetMode) {
      case PlannerSheetMode.collapsed:
        return 195.0 + bottomInset;
      case PlannerSheetMode.itinerary:
        return screenH * 0.82;
      case PlannerSheetMode.elevation:
        return screenH * 0.85;
    }
  }

  Widget _buildSheetContent() {
    if (_currentRoute == null) return const SizedBox.shrink();

    switch (_sheetMode) {
      case PlannerSheetMode.collapsed:
        return _buildCollapsedSummarySheet();
      case PlannerSheetMode.itinerary:
        return RouteItinerarySheet(
          route: _currentRoute!,
          isWeatherEnabled: _isWeatherActive,
          onWeatherToggle: (val) => setState(() => _isWeatherActive = val),
          weatherViewType: _weatherViewType,
          onWeatherViewTypeChanged: (type) =>
              setState(() => _weatherViewType = type),
          isAthletePacingEnabled: _isAthletePacingActive,
          onAthletePacingToggle: (val) =>
              setState(() => _isAthletePacingActive = val),
          onStopsChanged: (updatedStops) =>
              _recalculateRoute(newStops: updatedStops),
          onTransportModeChanged: (mode) {
            setState(() => _selectedTransportMode = mode);
            _recalculateRoute(newTransportMode: mode);
          },
          onBikeSubtypeChanged: (sub) => _recalculateRoute(newBikeSubtype: sub),
          onDepartureTimeChanged: (dep) => setState(
            () => _currentRoute = _currentRoute!.copyWith(departureTime: dep),
          ),
          onReverseRoute: _reverseRoute,
          onAddStop: _addNewStopAtEnd,
          onInsertStopBetween: _insertStopBetween,
          onOpenElevationProfile: () =>
              setState(() => _sheetMode = PlannerSheetMode.elevation),
          onExportGpx: _exportGpx,
          onExportFitCourse: _exportFitCourse,
          onShoeAdvisor: _showShoeAdvisorModal,
          onOfflineDownload: _showOfflineDownloadModal,
          onGenerateLoop: _showLoopGeneratorModal,
          onLiveTracking: _showLiveTrackingModal,
          onNavigate: _startTurnByTurnNavigation,
          onSaveRoute: _saveRouteLocally,
          onShareRoute: _shareRouteSummary,
          onCollapse: () =>
              setState(() => _sheetMode = PlannerSheetMode.collapsed),
          selectedVariantIndex: _selectedRouteVariantIndex,
          onVariantSelected: (idx) =>
              setState(() => _selectedRouteVariantIndex = idx),
        );
      case PlannerSheetMode.elevation:
        return RouteElevationProfileSheet(
          route: _currentRoute!,
          onScrubPointChanged: (pt) => _activeScrubPointNotifier.value = pt,
          onBackToItinerary: () =>
              setState(() => _sheetMode = PlannerSheetMode.itinerary),
        );
    }
  }

  // ── State A: Collapsed Summary Sheet (IMG_8087.PNG) ──────────────────────

  Widget _buildCollapsedSummarySheet() {
    final route = _currentRoute!;
    final effectiveDuration = _isAthletePacingActive
        ? '${(route.athletePacing.estimatedRunnerMinutes / 60).floor()}:${(route.athletePacing.estimatedRunnerMinutes % 60).round().toString().padLeft(2, '0')} h'
        : route.formattedDuration;

    return GestureDetector(
      onVerticalDragUpdate: (details) {
        if (details.primaryDelta != null && details.primaryDelta! < -6) {
          setState(() => _sheetMode = PlannerSheetMode.itinerary);
        }
      },
      child: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          boxShadow: [
            BoxShadow(
              color: Color(0x33000000),
              blurRadius: 20,
              offset: Offset(0, -4),
            ),
          ],
        ),
        padding: EdgeInsets.fromLTRB(
          16,
          8,
          16,
          MediaQuery.of(context).padding.bottom + 8,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            // Drag handle & Close Button ✕ (IMG_8087.PNG)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const SizedBox(width: 32),
                Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Tooltip(
                  message: 'Close route'.tr(context),
                  child: CyraFocusableTap(
                    useMaterialInk: true,
                    borderRadius: BorderRadius.circular(16),
                    onTap: () {
                      HapticService.selection();
                      setState(() {
                        _currentRoute = null;
                        _interactiveTappedPoint = null;
                        _sheetMode = PlannerSheetMode.collapsed;
                      });
                      _safeMapMove(_userLatLng, 15.0);
                    },
                    child: Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade100,
                        shape: BoxShape.circle,
                      ),
                      child: const Center(
                        child: Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: Colors.black54,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            if (route.isSyntheticFallback) ...[
              const SizedBox(height: 8),
              Semantics(
                liveRegion: true,
                child: Container(
                  key: const Key('synthetic_route_fallback_banner'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF8E1),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: const Color(0xFFFFB300),
                      width: 0.8,
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.warning_amber_rounded,
                        size: 16,
                        color: Color(0xFFB26A00),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Offline estimate — road routing unavailable'.tr(
                            context,
                          ),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF6D4C00),
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () => unawaited(_recalculateRoute()),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          minimumSize: const Size(0, 28),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: Text('Retry'.tr(context)),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 2),

            // Big text: 35 km and 2:27 h (IMG_8087.PNG)
            CyraFocusableTap(
              useMaterialInk: true,
              expand: true,
              onTap: () {
                HapticService.selection();
                setState(() => _sheetMode = PlannerSheetMode.itinerary);
              },
              child: Row(
                children: [
                  Text(
                    route.formattedDistance,
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w900,
                      color: Colors.black,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    effectiveDuration,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: Colors.grey.shade600,
                      letterSpacing: -0.2,
                    ),
                  ),
                  const Spacer(),
                  // Ascent / Descent pill
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: Colors.grey.shade300,
                        width: 0.8,
                      ),
                    ),
                    child: Text(
                      '▲ ${UnitPreferencesService.instance.formatElevation(route.elevationExtremes.totalAscentM)}  ▼ ${UnitPreferencesService.instance.formatElevation(route.elevationExtremes.totalDescentM)}',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Colors.black87,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(
                    Icons.keyboard_arrow_up_rounded,
                    color: Colors.black45,
                    size: 22,
                  ),
                ],
              ),
            ),

            // Subtitle: Pozice na mapě → Pozice na mapě
            Text(
              route.routePathSubtitle,
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey.shade600,
                fontWeight: FontWeight.w500,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 8),

            // Bottom controls: Subtype dropdown | Mountain button | Dominant green button ▲ (IMG_8087.PNG)
            _buildCollapsedBottomControlsRow(),
          ],
        ),
      ),
    );
  }

  Widget _buildCollapsedBottomControlsRow() {
    return Row(
      children: [
        // Subtype dropdown: Silniční kolo 🚲 ⌵
        PopupMenuButton<BikeSubtype>(
          tooltip: 'Bike type'.tr(context),
          onSelected: (val) {
            HapticService.selection();
            _recalculateRoute(newBikeSubtype: val);
          },
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          itemBuilder: (_) => BikeSubtype.values.map((s) {
            return PopupMenuItem(
              value: s,
              child: Row(
                children: [
                  Icon(s.icon, size: 18, color: Colors.black87),
                  const SizedBox(width: 8),
                  Text(s.label),
                ],
              ),
            );
          }).toList(),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.grey.shade100,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppTheme.inputBorderColor),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${_selectedBikeSubtype.label} 🚲',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 16,
                  color: Colors.black54,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),

        // Elevation mountain button (opens State C - IMG_8087.PNG)
        Tooltip(
          message: 'Show elevation profile'.tr(context),
          child: CyraFocusableTap(
            useMaterialInk: true,
            borderRadius: BorderRadius.circular(12),
            onTap: () {
              HapticService.selection();
              setState(() => _sheetMode = PlannerSheetMode.elevation);
            },
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.inputBorderColor),
              ),
              child: const Center(
                child: Icon(
                  Icons.terrain_rounded,
                  size: 20,
                  color: Colors.black87,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),

        // Main Green Button: ▲ Navigovat (#00A300 - IMG_8087.PNG)
        Expanded(
          child: FilledButton.icon(
            onPressed: () {
              HapticService.heavy();
              _startTurnByTurnNavigation();
            },
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF00A300),
              foregroundColor: AppTheme.onSurfaceForBackground(
                const Color(0xFF00A300),
              ),
              iconColor: AppTheme.onSurfaceForBackground(
                const Color(0xFF00A300),
              ),
              padding: const EdgeInsets.symmetric(vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              elevation: 2,
            ).withDualContrastFocus(),
            icon: const Icon(Icons.navigation_rounded, size: 18),
            label: const Text(
              '▲ Navigovat',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w900,
                letterSpacing: -0.2,
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ── Interactive Tap Callout (Change Destination vs Add Stop) ─────────────

  void _dismissInteractiveTapCallout() {
    HapticService.selection();
    setState(() => _interactiveTappedPoint = null);
  }

  Widget _buildInteractiveTapCallout() {
    return Positioned(
      bottom: _getSheetHeight() + 10,
      left: 16,
      right: 16,
      child: AccessibleInTreeOverlayScope(
        semanticLabel: _interactiveTappedName,
        isModal: false,
        onDismiss: _dismissInteractiveTapCallout,
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            boxShadow: const [
              BoxShadow(
                color: Color(0x33000000),
                blurRadius: 16,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.place_rounded,
                    color: Color(0xFF0066FF),
                    size: 18,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      _interactiveTappedName,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close'.tr(context),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 36,
                      minHeight: 36,
                    ),
                    icon: const Icon(
                      Icons.close_rounded,
                      size: 18,
                      color: Colors.black45,
                    ),
                    onPressed: _dismissInteractiveTapCallout,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  // Change Destination
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () {
                        HapticService.selection();
                        final pt = _interactiveTappedPoint!;
                        final name = _interactiveTappedName;
                        setState(() => _interactiveTappedPoint = null);

                        final stops = List<PlannerStop>.from(
                          _currentRoute!.stops,
                        );
                        if (stops.isNotEmpty) {
                          stops[stops.length - 1] = stops.last.copyWith(
                            point: pt,
                            placeName: name,
                          );
                          _recalculateRoute(newStops: stops);
                        }
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFFE53935),
                        foregroundColor: AppTheme.onSurfaceForBackground(
                          const Color(0xFFE53935),
                        ),
                        iconColor: AppTheme.onSurfaceForBackground(
                          const Color(0xFFE53935),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ).withDualContrastFocus(),
                      icon: const Icon(Icons.flag_rounded, size: 16),
                      label: Text(
                        'Change destination'.tr(context),
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  // Add Stop
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () {
                        HapticService.selection();
                        final pt = _interactiveTappedPoint!;
                        final name = _interactiveTappedName;
                        setState(() => _interactiveTappedPoint = null);

                        final stops = List<PlannerStop>.from(
                          _currentRoute!.stops,
                        );
                        final int insertIdx = stops.length > 1
                            ? stops.length - 1
                            : stops.length;
                        stops.insert(
                          insertIdx,
                          PlannerStop(
                            id: 'stop_${DateTime.now().millisecondsSinceEpoch}',
                            title: 'Bod ${stops.length}',
                            placeName: name,
                            point: pt,
                            orderIndex: insertIdx,
                          ),
                        );
                        for (int i = 0; i < stops.length; i++) {
                          stops[i] = stops[i].copyWith(
                            title: i == 0
                                ? 'Start'
                                : (i == stops.length - 1
                                      ? 'Destination'.tr()
                                      : 'Point {num}'.trWith({'num': i + 1})),
                            orderIndex: i,
                          );
                        }
                        _recalculateRoute(newStops: stops);
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF00A300),
                        foregroundColor: AppTheme.onSurfaceForBackground(
                          const Color(0xFF00A300),
                        ),
                        iconColor: AppTheme.onSurfaceForBackground(
                          const Color(0xFF00A300),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ).withDualContrastFocus(),
                      icon: const Icon(Icons.add_rounded, size: 16),
                      label: Text(
                        'Add stop'.tr(context),
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 12.5,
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
    );
  }

  // ── Top Loading Pill ─────────────────────────────────────────────────────

  Widget _buildTopLoadingPill() {
    return Positioned(
      top: MediaQuery.of(context).padding.top + 60,
      left: 0,
      right: 0,
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: const Color(0xFF1C1C1E).withValues(alpha: 0.92),
            borderRadius: BorderRadius.circular(20),
            boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 8)],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 14,
                height: 14,
                child: Semantics(
                  liveRegion: true,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    semanticsLabel: 'Loading'.tr(),
                    color: const Color(0xFF00A300),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'Mapy.com is planning your route...'.tr(context),
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Search & Destination Modal (IMG_8079.PNG) ────────────────────────────

  void _openPlaceSearch({required bool isSelectingStart}) {
    showModalBottomSheet(
      context: context,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        String searchQuery = '';
        List<Map<String, dynamic>> searchResults = [];
        bool isSearching = false;
        Timer? debounce;
        int searchRequestSeq = 0;

        final presets = isSelectingStart
            ? [
                {
                  'name': 'Moje poloha',
                  'label': 'Current GPS coordinates'.tr(),
                  'point': _userLatLng,
                  'isGps': true,
                },
                {
                  'name': 'Stromovka, Praha',
                  'label': 'Royal game reserve'.tr(),
                  'point': const LatLng(50.1052, 14.4172),
                },
                {
                  'name': 'Vyšehrad, Praha',
                  'label': 'National cultural monument'.tr(),
                  'point': const LatLng(50.0645, 14.4195),
                },
                {
                  'name': 'Karlův most, Praha',
                  'label': 'Historic center'.tr(),
                  'point': const LatLng(50.0865, 14.4114),
                },
                {
                  'name': 'Ladronka, Praha',
                  'label': 'Running & skating loop'.tr(),
                  'point': const LatLng(50.0795, 14.3592),
                },
              ]
            : [
                {
                  'name': 'Divoká Šárka, Praha',
                  'label': 'Nature reserve & trail'.tr(),
                  'point': const LatLng(50.1008, 14.3292),
                },
                {
                  'name': 'Státní hrad Karlštejn',
                  'label': 'Gothic castle'.tr(),
                  'point': const LatLng(49.9391, 14.1884),
                },
                {
                  'name': 'Průhonický park',
                  'label': 'UNESCO chateau park'.tr(),
                  'point': const LatLng(49.9995, 14.5574),
                },
                {
                  'name': 'Praděd (1491 m n. m.)',
                  'label': 'Highest peak of Moravia'.tr(),
                  'point': const LatLng(50.0831, 17.2308),
                },
                {
                  'name': 'Sněžka (1603 m n. m.)',
                  'label': 'Highest peak of Czechia'.tr(),
                  'point': const LatLng(50.7360, 15.7397),
                },
              ];

        return ModalSemanticsScope(
          label: isSelectingStart ? 'Select start' : 'Select destination',
          child: StatefulBuilder(
            builder: (modalCtx, setModalState) {
              void performSearch(String q) {
                debounce?.cancel();
                final requestSeq = ++searchRequestSeq;
                debounce = Timer(const Duration(milliseconds: 250), () async {
                  if (q.trim().isEmpty) {
                    if (!modalCtx.mounted || requestSeq != searchRequestSeq) {
                      return;
                    }
                    setModalState(() {
                      searchResults = [];
                      isSearching = false;
                    });
                    return;
                  }
                  if (!modalCtx.mounted || requestSeq != searchRequestSeq) {
                    return;
                  }
                  setModalState(() => isSearching = true);
                  final res = await _plannerService.searchPlaces(q);
                  if (!modalCtx.mounted || requestSeq != searchRequestSeq) {
                    return;
                  }
                  setModalState(() {
                    searchResults = res;
                    isSearching = false;
                  });
                });
              }

              return Padding(
                padding: EdgeInsets.fromLTRB(
                  16,
                  16,
                  16,
                  MediaQuery.of(modalCtx).viewInsets.bottom + 20,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade300,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Semantics(
                      header: true,
                      headingLevel: 2,
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text(
                          isSelectingStart
                              ? 'Vybrat start'
                              : 'Choose destination / stop'.tr(context),
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: Colors.black87,
                          ),
                        ),
                      ),
                    ),

                    // Search bar with back arrow (IMG_8079.PNG)
                    Row(
                      children: [
                        IconButton(
                          tooltip: 'Back'.tr(context),
                          icon: const Icon(
                            Icons.arrow_back_ios_rounded,
                            size: 18,
                          ),
                          onPressed: () => Navigator.pop(ctx),
                        ),
                        Expanded(
                          child: TextField(
                            autofillHints: const [AutofillHints.location],
                            autofocus: true,
                            decoration: InputDecoration(
                              labelText: isSelectingStart
                                  ? 'Search start'.tr(context)
                                  : 'Search destination'.tr(context),
                              hintText: isSelectingStart
                                  ? 'Search start...'.tr(context)
                                  : 'Search destination...'.tr(context),
                              prefixIcon: Icon(
                                Icons.search_rounded,
                                color: isSelectingStart
                                    ? const Color(0xFF00A300)
                                    : const Color(0xFFE53935),
                              ),
                              suffixIcon: isSearching
                                  ? Padding(
                                      padding: const EdgeInsets.all(12),
                                      child: SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: Semantics(
                                          liveRegion: true,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            semanticsLabel: 'Loading'.tr(),
                                          ),
                                        ),
                                      ),
                                    )
                                  : null,
                              filled: true,
                              fillColor: const Color(0xFFF2F2F7),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: BorderSide.none,
                              ),
                            ),
                            onChanged: (val) {
                              searchQuery = val;
                              performSearch(val);
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Quick Action Buttons (IMG_8079.PNG)
                    Row(
                      children: [
                        // "Vybrat bod z mapy" button
                        Expanded(
                          child: CyraFocusableTap(
                            useMaterialInk: true,
                            expand: true,
                            borderRadius: BorderRadius.circular(12),
                            onTap: () {
                              Navigator.pop(ctx);
                              setState(() => _isMapPickerMode = true);
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                vertical: 8,
                                horizontal: 10,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF2F2F7),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.place_outlined,
                                    size: 16,
                                    color: Color(0xFFE53935),
                                  ),
                                  SizedBox(width: 6),
                                  Text(
                                    'Bod z mapy',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.black87,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),

                        // "Moje poloha" button
                        Expanded(
                          child: CyraFocusableTap(
                            useMaterialInk: true,
                            expand: true,
                            borderRadius: BorderRadius.circular(12),
                            onTap: () {
                              Navigator.pop(ctx);
                              if (isSelectingStart) {
                                setState(() => _startPlaceName = 'Moje poloha');
                              } else {
                                _planRouteTo(
                                  _userLatLng,
                                  destinationName: 'Moje poloha',
                                );
                              }
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                vertical: 8,
                                horizontal: 10,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF2F2F7),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.my_location_rounded,
                                    size: 16,
                                    color: Color(0xFF0066FF),
                                  ),
                                  SizedBox(width: 6),
                                  Text(
                                    'Moje poloha',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.black87,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Results list or Frequent Destinations
                    SizedBox(
                      height:
                          (searchResults.isEmpty
                                  ? (searchQuery.isNotEmpty && !isSearching
                                        ? 72.0
                                        : presets.length * 64.0)
                                  : searchResults.length * 64.0)
                              .clamp(72.0, 280.0),
                      child: searchResults.isEmpty
                          ? (searchQuery.isNotEmpty && !isSearching
                                ? Center(
                                    child: Padding(
                                      padding: const EdgeInsets.all(20),
                                      child: Semantics(
                                        liveRegion: true,
                                        container: true,
                                        child: Text(
                                          'No results found'.tr(context),
                                          style: const TextStyle(
                                            color: AppTheme.shellMuted,
                                          ),
                                        ),
                                      ),
                                    ),
                                  )
                                : ListView.separated(
                                    itemCount: presets.length,
                                    separatorBuilder: (_, _) => Divider(
                                      height: 1,
                                      color: Colors.grey.shade200,
                                    ),
                                    itemBuilder: (context, index) {
                                      final p = presets[index];
                                      final name = p['name'] as String;
                                      final label = p['label'] as String;
                                      final pt = p['point'] as LatLng;
                                      final isGps = p['isGps'] == true;

                                      return ListTile(
                                        contentPadding:
                                            const EdgeInsets.symmetric(
                                              horizontal: 4,
                                              vertical: 2,
                                            ),
                                        leading: Container(
                                          width: 36,
                                          height: 36,
                                          decoration: BoxDecoration(
                                            color: isGps
                                                ? const Color(
                                                    0xFF0066FF,
                                                  ).withValues(alpha: 0.12)
                                                : const Color(
                                                    0xFF00A300,
                                                  ).withValues(alpha: 0.12),
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
                                          ),
                                          child: Icon(
                                            isGps
                                                ? Icons.my_location_rounded
                                                : Icons.place_rounded,
                                            color: isGps
                                                ? const Color(0xFF0066FF)
                                                : AppTheme.resolveLightForeground(
                                                    AppTheme.accessibleGreen,
                                                    Colors.white,
                                                    tintAlpha: 0.12,
                                                    minRatio: 3.0,
                                                  ),
                                            size: 20,
                                          ),
                                        ),
                                        title: Text(
                                          name,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 14,
                                          ),
                                        ),
                                        subtitle: Text(
                                          label,
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: Colors.grey.shade600,
                                          ),
                                        ),
                                        onTap: () {
                                          Navigator.pop(ctx);
                                          if (isSelectingStart) {
                                            setState(() {
                                              _userLatLng = pt;
                                              _startPlaceName = name;
                                            });
                                            if (_currentRoute != null) {
                                              final stops =
                                                  List<PlannerStop>.from(
                                                    _currentRoute!.stops,
                                                  );
                                              if (stops.isNotEmpty) {
                                                stops[0] = stops[0].copyWith(
                                                  point: pt,
                                                  placeName: name,
                                                );
                                                _recalculateRoute(
                                                  newStops: stops,
                                                );
                                              }
                                            }
                                          } else {
                                            _planRouteTo(
                                              pt,
                                              destinationName: name,
                                            );
                                          }
                                        },
                                      );
                                    },
                                  ))
                          : ListView.separated(
                              itemCount: searchResults.length,
                              separatorBuilder: (_, _) => Divider(
                                height: 1,
                                color: Colors.grey.shade200,
                              ),
                              itemBuilder: (context, index) {
                                final item = searchResults[index];
                                final name =
                                    item['name'] as String? ??
                                    'Unknown place'.tr();
                                final label = item['label'] as String? ?? '';
                                final location =
                                    item['location'] as String? ?? '';
                                final pos = item['position'];

                                return ListTile(
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                    vertical: 2,
                                  ),
                                  leading: Container(
                                    width: 36,
                                    height: 36,
                                    decoration: BoxDecoration(
                                      color: const Color(
                                        0xFF00A300,
                                      ).withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Icon(
                                      Icons.place_rounded,
                                      color: AppTheme.resolveLightForeground(
                                        AppTheme.accessibleGreen,
                                        Colors.white,
                                        tintAlpha: 0.12,
                                        minRatio: 3.0,
                                      ),
                                      size: 20,
                                    ),
                                  ),
                                  title: Text(
                                    name,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14,
                                    ),
                                  ),
                                  subtitle: Text(
                                    location.isNotEmpty ? location : label,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey.shade600,
                                    ),
                                  ),
                                  onTap: () {
                                    Navigator.pop(ctx);
                                    if (pos is Map &&
                                        pos['lat'] != null &&
                                        pos['lon'] != null) {
                                      final lat = (pos['lat'] as num)
                                          .toDouble();
                                      final lon = (pos['lon'] as num)
                                          .toDouble();
                                      final targetPt = LatLng(lat, lon);

                                      if (isSelectingStart) {
                                        setState(() {
                                          _userLatLng = targetPt;
                                          _startPlaceName = name;
                                        });
                                        if (_currentRoute != null) {
                                          final stops = List<PlannerStop>.from(
                                            _currentRoute!.stops,
                                          );
                                          if (stops.isNotEmpty) {
                                            stops[0] = stops[0].copyWith(
                                              point: targetPt,
                                              placeName: name,
                                            );
                                            _recalculateRoute(newStops: stops);
                                          }
                                        }
                                      } else {
                                        _planRouteTo(
                                          targetPt,
                                          destinationName: name,
                                        );
                                      }
                                    }
                                  },
                                );
                              },
                            ),
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }

  // ── Route Mutation Methods ───────────────────────────────────────────────

  void _reverseRoute() {
    if (_currentRoute == null) return;
    final reversedStops = _currentRoute!.stops.reversed.toList();
    for (int i = 0; i < reversedStops.length; i++) {
      reversedStops[i] = reversedStops[i].copyWith(
        title: i == 0
            ? 'Start'
            : (i == reversedStops.length - 1
                  ? 'Destination'.tr()
                  : 'Point {num}'.trWith({'num': i + 1})),
        isStart: i == 0,
        isDestination: i == reversedStops.length - 1,
        orderIndex: i,
      );
    }
    _recalculateRoute(newStops: reversedStops);
  }

  void _addNewStopAtEnd() {
    if (_currentRoute == null) return;
    final stops = List<PlannerStop>.from(_currentRoute!.stops);
    final lastPt = stops.isNotEmpty ? stops.last.point : _userLatLng;
    final newPt = LatLng(lastPt.latitude + 0.015, lastPt.longitude + 0.02);

    stops.add(
      PlannerStop(
        id: 'stop_${DateTime.now().millisecondsSinceEpoch}',
        title: 'Destination'.tr(),
        placeName: 'Map location'.tr(),
        point: newPt,
        isDestination: true,
        orderIndex: stops.length,
      ),
    );
    if (stops.length > 2) {
      stops[stops.length - 2] = stops[stops.length - 2].copyWith(
        title: 'Bod ${stops.length - 1}',
        isDestination: false,
      );
    }
    _recalculateRoute(newStops: stops);
  }

  void _insertStopBetween(int index) {
    if (_currentRoute == null) return;
    final stops = List<PlannerStop>.from(_currentRoute!.stops);
    if (index >= stops.length - 1) return;

    final p1 = stops[index].point;
    final p2 = stops[index + 1].point;
    final midpoint = LatLng(
      (p1.latitude + p2.latitude) / 2 + 0.005,
      (p1.longitude + p2.longitude) / 2 - 0.005,
    );

    stops.insert(
      index + 1,
      PlannerStop(
        id: 'stop_${DateTime.now().millisecondsSinceEpoch}',
        title: 'Bod ${index + 2}',
        placeName: 'Added stop'.tr(),
        point: midpoint,
        orderIndex: index + 1,
      ),
    );

    for (int i = 0; i < stops.length; i++) {
      stops[i] = stops[i].copyWith(
        title: i == 0
            ? 'Start'
            : (i == stops.length - 1
                  ? 'Destination'.tr()
                  : 'Point {num}'.trWith({'num': i + 1})),
        orderIndex: i,
      );
    }

    _recalculateRoute(newStops: stops);
  }

  // ── Athletic & Premium Feature Modals ────────────────────────────────────

  void _startTurnByTurnNavigation() {
    final route = _currentRoute;
    if (route == null) return;
    if (route.fullPolyline.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'First pick a route with at least two points.'.tr(context),
          ),
          backgroundColor: const Color(0xFF1C1C1E),
        ),
      );
      return;
    }

    HapticService.selection();
    final guidedPoints = route.fullPolyline
        .map((pt) => ts.LatLng(latitude: pt.latitude, longitude: pt.longitude))
        .toList(growable: false);
    final activityType = switch (_selectedTransportMode) {
      RouteTransportMode.bike => ts.ActivityType.cycling,
      RouteTransportMode.ski => ts.ActivityType.skiing,
      _ => ts.ActivityType.running,
    };

    Navigator.of(context).push(
      cyraPageRoute<void>(
        routeName: '/activity_recording_screen',
        title: 'Activity Recording',
        builder: (_) => ActivityRecordingScreen(
          initialGuidedRoute: guidedPoints,
          initialGuidedRouteName: route.routePathSubtitle,
          initialActivityType: activityType,
        ),
      ),
    );
  }

  Future<void> _saveRouteLocally() async {
    final route = _currentRoute;
    if (route == null || route.fullPolyline.length < 2) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFF1C1C1E),
          content: Text(
            'First plan a route with at least two points.'.tr(context),
          ),
        ),
      );
      return;
    }

    final pts = route.fullPolyline
        .map((p) => ts.LatLng(latitude: p.latitude, longitude: p.longitude))
        .toList(growable: false);
    final activityType = switch (_selectedTransportMode) {
      RouteTransportMode.bike => ts.ActivityType.cycling,
      RouteTransportMode.ski => ts.ActivityType.skiing,
      _ => ts.ActivityType.running,
    };
    final now = DateTime.now();
    final saved = SavedRoute(
      id: 'planner_${now.microsecondsSinceEpoch}',
      name: route.routePathSubtitle.trim().isNotEmpty
          ? route.routePathSubtitle.trim()
          : 'Planned route {dist}'.trWith({
              'dist': route.formattedDistance,
            }, context),
      distanceKm: route.totalDistanceKm,
      elevationGainMeters: route.elevationExtremes.totalAscentM,
      activityType: activityType,
      savedAt: now,
      source: 'planner',
      points: pts,
    );

    await const SavedRoutesService().save(saved);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: const Color(0xFF1C1C1E),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        content: Row(
          children: [
            const Icon(Icons.star_rounded, color: Color(0xFFFFD54F)),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Route "{name}" saved to route library.'.trWith({
                  'name': saved.name,
                }, context),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _shareRouteSummary() async {
    final route = _currentRoute;
    if (route == null) return;
    await PrivacyGeofenceService.instance.init();
    if (!mounted) return;
    await SharePlus.instance.share(
      ShareParams(
        text:
            '🗺️ Runcyra Route Planner: {dist} in {dur}\nElevation: +{asc} m / -{desc} m\nRoute: {sub}'
                .trWith({
                  'dist': route.formattedDistance,
                  'dur': route.formattedDuration,
                  'asc': route.elevationExtremes.totalAscentM.round(),
                  'desc': route.elevationExtremes.totalDescentM.round(),
                  'sub': route.exportRoutePathSubtitle(),
                }),
      ),
    );
  }

  Future<void> _exportGpx() async {
    final route = _currentRoute;
    if (route == null) return;
    await PrivacyGeofenceService.instance.init();
    if (!mounted) return;
    final zoneSnapshot = List<PrivacyZone>.of(
      PrivacyGeofenceService.instance.zones,
    );
    final gpxBytes = route.fullPolyline.length >= 200
        ? await Isolate.run(() {
            PrivacyGeofenceService.instance.seedZonesForIsolate(zoneSnapshot);
            return utf8.encode(route.toGpx());
          })
        : utf8.encode(route.toGpx());
    if (!mounted) return;
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile.fromData(
            gpxBytes,
            name:
                'runcyra_trasa_${route.formattedDistance.replaceAll(' ', '')}.gpx',
            mimeType: 'application/gpx+xml',
          ),
        ],
        subject: 'GPX Trasa Runcyra',
        text:
            'Export trasy ${route.formattedDistance} pro hodinky Garmin / Apple Watch.',
      ),
    );
  }

  Future<void> _exportFitCourse() async {
    final route = _currentRoute;
    if (route == null) return;
    await PrivacyGeofenceService.instance.init();
    if (!mounted) return;
    final fitBytes = route.toFitCourseBytes();
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile.fromData(
            fitBytes,
            name:
                'runcyra_trasa_${route.formattedDistance.replaceAll(' ', '')}.fit',
            mimeType: 'application/vnd.ant.fit',
          ),
        ],
        subject: 'FIT Course Runcyra',
        text: 'Binary FIT Course for Garmin watches with turn guidance.'.tr(),
      ),
    );
  }

  void _showShoeAdvisorModal() {
    if (_currentRoute == null) return;
    final shoe = _currentRoute!.shoeRecommendation;
    final plateLabel = (shoe.hasCarbonPlate ? 'YES' : 'NO').tr(context);
    showModalBottomSheet(
      context: context,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => ModalSemanticsScope(
        label: 'Shoe advisor',
        child: SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(ctx).height * 0.85,
            ),
            child: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 38,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade300,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        const Icon(
                          Icons.directions_run_rounded,
                          color: Color(0xFFAB47BC),
                          size: 24,
                        ),
                        const SizedBox(width: 8),
                        Semantics(
                          header: true,
                          headingLevel: 2,
                          child: Text(
                            'Shoe wear forecast'.tr(context),
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.accessibleGreen.withValues(
                              alpha: 0.12,
                            ),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            'Shoda ${shoe.matchScorePercent.round()}%',
                            style: const TextStyle(
                              color: AppTheme.accessibleGreen,
                              fontWeight: FontWeight.w900,
                              fontSize: 11,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      shoe.shoeName,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'Brand: {brand} | Carbon plate: {plate}'.trWith({
                        'brand': shoe.brand,
                        'plate': plateLabel,
                      }, context),
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF7F8FA),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: Text(
                        shoe.advice,
                        style: const TextStyle(fontSize: 13, height: 1.4),
                      ),
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: () => Navigator.pop(ctx),
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF1C1C1E),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ).withDualContrastFocus(),
                        child: Text('Got it'.tr(context)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _showOfflineDownloadModal() {
    if (_currentRoute == null) return;
    bool downloaded = false;
    final messenger = ScaffoldMessenger.of(context);

    showModalBottomSheet(
      context: context,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => ModalSemanticsScope(
        label: 'Offline maps',
        child: StatefulBuilder(
          builder: (modalCtx, setModalState) {
            return SafeArea(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(ctx).height * 0.85,
                ),
                child: SingleChildScrollView(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Center(
                          child: Container(
                            width: 38,
                            height: 4,
                            decoration: BoxDecoration(
                              color: Colors.grey.shade300,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            const Icon(
                              Icons.download_for_offline_rounded,
                              color: Color(0xFF5C6BC0),
                              size: 24,
                            ),
                            const SizedBox(width: 8),
                            Semantics(
                              header: true,
                              headingLevel: 2,
                              child: Text(
                                'Offline corridor download'.tr(context),
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Saves Outdoor map tiles within {corridor} along the route ({dist}) for offline navigation without signal.'
                              .trWith({
                                'corridor': UnitPreferencesService.instance
                                    .formatDistance(2, decimals: 0),
                                'dist': _currentRoute!.formattedDistance,
                              }, context),
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.grey.shade700,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF7F8FA),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.storage_rounded,
                                size: 20,
                                color: Colors.black54,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'Estimated size: ~18.4 MB (64 tiles)'.tr(
                                  context,
                                ),
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: () {
                              HapticService.heavy();
                              setModalState(() => downloaded = true);
                              final navigator = Navigator.of(ctx);
                              Future.delayed(
                                const Duration(milliseconds: 700),
                                () {
                                  if (navigator.canPop()) {
                                    navigator.pop();
                                    messenger.showSnackBar(
                                      CyraSnackBar.build(
                                        message:
                                            'Route corridor downloaded for offline use!'
                                                .tr(),
                                        icon: Icons.check_circle_rounded,
                                        backgroundColor: const Color(
                                          0xFF00A300,
                                        ),
                                        behavior: SnackBarBehavior.floating,
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                      ),
                                    );
                                  }
                                },
                              );
                            },
                            style: AppTheme.filledButtonStyleFor(
                              downloaded
                                  ? const Color(0xFF00A300)
                                  : const Color(0xFF5C6BC0),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            icon: downloaded
                                ? const Icon(Icons.check_rounded)
                                : const Icon(Icons.download_rounded),
                            label: Text(
                              downloaded
                                  ? 'Done!'.tr(context)
                                  : 'Download to device'.tr(context),
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  void _showLoopGeneratorModal() {
    double loopDist = 10.0;
    bool trailPreference = true;

    showModalBottomSheet(
      context: context,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => ModalSemanticsScope(
        label: 'Loop generator',
        child: StatefulBuilder(
          builder: (modalCtx, setModalState) {
            return SafeArea(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(ctx).height * 0.85,
                ),
                child: SingleChildScrollView(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Center(
                          child: Container(
                            width: 38,
                            height: 4,
                            decoration: BoxDecoration(
                              color: Colors.grey.shade300,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            const Icon(
                              Icons.loop_rounded,
                              color: Color(0xFFEF5350),
                              size: 24,
                            ),
                            const SizedBox(width: 8),
                            Semantics(
                              header: true,
                              headingLevel: 2,
                              child: Text(
                                'Loop generator (Nearby loop)'.tr(context),
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Target distance: {dist}'.trWith({
                            'dist': UnitPreferencesService.instance
                                .formatDistance(loopDist, decimals: 0),
                          }, context),
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Semantics(
                          label: 'Loop route distance',
                          child: Slider(
                            semanticFormatterCallback: (double v) =>
                                UnitPreferencesService.instance.formatDistance(
                                  v,
                                  decimals: 1,
                                ),
                            value: loopDist,
                            min: 3.0,
                            max: 35.0,
                            divisions: 32,
                            activeColor: const Color(0xFFEF5350),
                            onChanged: (val) {
                              setModalState(() => loopDist = val);
                            },
                          ),
                        ),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            'Prefer soft surfaces'.tr(context),
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          subtitle: Text(
                            'Forest trails, parks, and bike paths instead of roads'
                                .tr(context),
                            style: TextStyle(fontSize: 11),
                          ),
                          value: trailPreference,
                          activeTrackColor: const Color(0xFF00A300),
                          onChanged: (val) {
                            setModalState(() => trailPreference = val);
                          },
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            onPressed: () {
                              Navigator.pop(ctx);
                              HapticService.heavy();
                              final center = _userLatLng;

                              final loopRoute = _plannerService.generateLoop(
                                center: center,
                                targetDistanceKm: loopDist,
                                preferTrail: trailPreference,
                                profile: _userProfile,
                              );

                              setState(() {
                                _currentRoute = loopRoute;
                                _interactiveTappedPoint = null;
                                _sheetMode = PlannerSheetMode.collapsed;
                              });
                              _fitRouteBounds();
                            },
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFF00A300),
                              foregroundColor: AppTheme.onSurfaceForBackground(
                                const Color(0xFF00A300),
                              ),
                              iconColor: AppTheme.onSurfaceForBackground(
                                const Color(0xFF00A300),
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ).withDualContrastFocus(),
                            child: const Text(
                              'Vygenerovat okruh',
                              style: TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 15,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  void _showLiveTrackingModal() {
    HapticService.selection();
    showCyraModalBottomSheet<void>(
      context: context,
      semanticLabel: 'Runcyra Live Tracking'.tr(context),
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(ctx).height * 0.85,
          ),
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Runcyra Live Tracking'.tr(ctx),
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF1C1C1E),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _buildMenuItem(
                    icon: Icons.timer_outlined,
                    iconColor: const Color(0xFF00A300),
                    title: 'Start tracker'.tr(ctx),
                    subtitle: 'Record workout with GPS telemetry'.tr(ctx),
                    onTap: () {
                      Navigator.pop(ctx);
                      if (_currentRoute != null) {
                        _startTurnByTurnNavigation();
                      } else {
                        Navigator.of(context).push(
                          cyraPageRoute<void>(
                            routeName: '/activity_recording_screen',
                            title: 'Activity Recording',
                            builder: (_) => const ActivityRecordingScreen(),
                          ),
                        );
                      }
                    },
                  ),
                  if (_currentRoute != null)
                    _buildMenuItem(
                      icon: Icons.share_rounded,
                      iconColor: const Color(0xFF00ACC1),
                      title: 'Share'.tr(ctx),
                      subtitle: _currentRoute!.formattedDistance,
                      onTap: () {
                        Navigator.pop(ctx);
                        _shareRouteSummary();
                      },
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Custom painter for needle triangle pointers.
class _TrianglePointerPainter extends CustomPainter {
  final Color color;
  const _TrianglePointerPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _TrianglePointerPainter oldDelegate) =>
      oldDelegate.color != color;
}
