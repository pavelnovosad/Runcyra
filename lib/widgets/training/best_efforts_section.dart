import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../localization/app_strings.dart';
import '../../models/best_estimated_effort.dart';
import '../../services/haptic_service.dart';
import '../../services/map/map_config.dart';
import '../common/single_pointer_zoom_controls.dart';
import 'best_efforts_medal_grid.dart';
import '../../widgets/common/accessible_map_scope.dart';
import '../../widgets/common/map_directional_pan_overlay.dart';

/// Full interactive section for completed workout summaries showcasing
/// athlete's Best Estimated Efforts and highlighted route on map.
class BestEffortsSection extends StatefulWidget {
  final List<BestEstimatedEffort> efforts;
  final List<LatLng>? fullRoute;

  const BestEffortsSection({super.key, required this.efforts, this.fullRoute});

  @override
  State<BestEffortsSection> createState() => _BestEffortsSectionState();
}

class _BestEffortsSectionState extends State<BestEffortsSection> {
  static const int _maxMapPoints = 300;
  BestEstimatedEffort? _selectedEffort;
  late final MapController _mapController;
  List<LatLng> _cachedFullRoute = const [];
  List<LatLng> _cachedHighlightedSegment = const [];

  @override
  void initState() {
    super.initState();
    _mapController = MapController();
    if (widget.efforts.isNotEmpty) {
      // Default to best PR or first effort
      _selectedEffort = widget.efforts.firstWhere(
        (e) => e.isPr || e.prRank == 1,
        orElse: () => widget.efforts.first,
      );
    }
    _recomputeFullRouteCache();
    _recomputeHighlightedCache();
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant BestEffortsSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.fullRoute, widget.fullRoute)) {
      _recomputeFullRouteCache();
      _recomputeHighlightedCache();
    } else if (!identical(oldWidget.efforts, widget.efforts)) {
      _recomputeHighlightedCache();
    }
  }

  List<LatLng> _downsample(List<LatLng> points) {
    if (points.length <= _maxMapPoints) return points;
    final step = (points.length - 1) / (_maxMapPoints - 1);
    return List<LatLng>.generate(
      _maxMapPoints,
      (i) => points[(i * step).round().clamp(0, points.length - 1)],
      growable: false,
    );
  }

  void _recomputeFullRouteCache() {
    final route = widget.fullRoute;
    if (route == null || route.isEmpty) {
      _cachedFullRoute = const [];
      return;
    }
    _cachedFullRoute = _downsample(route);
  }

  void _recomputeHighlightedCache() {
    final route = widget.fullRoute;
    final effort = _selectedEffort;
    if (route == null || route.isEmpty || effort == null) {
      _cachedHighlightedSegment = const [];
      return;
    }
    final start = effort.startIndex.clamp(0, route.length - 1);
    final end = effort.endIndex.clamp(start, route.length - 1);
    if (start >= end) {
      _cachedHighlightedSegment = [route[start]];
      return;
    }
    _cachedHighlightedSegment = _downsample(route.sublist(start, end + 1));
  }

  void _onSelectEffort(BestEstimatedEffort effort) {
    HapticService.selection();
    setState(() {
      _selectedEffort = effort;
      _recomputeHighlightedCache();
    });

    if (_cachedHighlightedSegment.isNotEmpty && _cachedFullRoute.isNotEmpty) {
      final midPoint =
          _cachedHighlightedSegment[_cachedHighlightedSegment.length ~/ 2];
      _mapController.move(midPoint, _mapController.camera.zoom);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.efforts.isEmpty) {
      return const SizedBox.shrink();
    }

    final hasRoute = _cachedFullRoute.length >= 2;
    final highlighted = _cachedHighlightedSegment;

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF0C0D10).withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: const Color(0xFFFFD60A).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: const Color(0xFFFFD60A).withValues(alpha: 0.35),
                  ),
                ),
                child: const Center(
                  child: ExcludeSemantics(
                    child: Text('🥇', style: TextStyle(fontSize: 18)),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Best efforts from this run'.tr(context),
                      style: const TextStyle(
                        fontFamily: 'SF Pro Display',
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                        letterSpacing: -0.3,
                      ),
                    ),
                    Text(
                      'Sliding window • Anti-Downhill Guard (-1.5%)'.tr(
                        context,
                      ),
                      style: TextStyle(
                        fontFamily: 'SF Pro Text',
                        fontSize: 12,
                        color: Colors.white.withValues(alpha: 0.5),
                      ),
                    ),
                  ],
                ),
              ),
              if (_selectedEffort != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    _selectedEffort!.distanceCategory.label,
                    style: const TextStyle(
                      fontFamily: 'SF Pro Text',
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFFFFD60A),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),

          // Interactive map preview highlighting the chosen effort
          if (hasRoute) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Container(
                height: 160,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.08),
                  ),
                ),
                child: Stack(
                  children: [
                    RepaintBoundary(
                      child: AccessibleMapScope(
                        label: 'Best effort segment map'.tr(context),
                        mapController: _mapController,
                        child: FlutterMap(
                          mapController: _mapController,
                          options: MapOptions(
                            initialCenter: highlighted.isNotEmpty
                                ? highlighted[highlighted.length ~/ 2]
                                : _cachedFullRoute.first,
                            initialZoom: 14.5,
                            interactionOptions: const InteractionOptions(
                              flags:
                                  InteractiveFlag.pinchZoom |
                                  InteractiveFlag.drag,
                            ),
                          ),
                          children: [
                            TileLayer(
                              urlTemplate: MapConfig.mapyTileUrl('outdoor'),
                              userAgentPackageName:
                                  MapConfig.userAgentPackageName,
                            ),
                            // Base full route (faded slate, downsampled)
                            PolylineLayer(
                              polylines: [
                                Polyline(
                                  points: _cachedFullRoute,
                                  color: Colors.white.withValues(alpha: 0.35),
                                  strokeWidth: 3.5,
                                ),
                              ],
                            ),
                            // Highlighted effort segment (glowing gold)
                            if (highlighted.isNotEmpty)
                              PolylineLayer(
                                polylines: [
                                  Polyline(
                                    points: highlighted,
                                    color: const Color(0xFFFFD60A),
                                    strokeWidth: 6.0,
                                    borderColor: const Color(0x66FFD60A),
                                    borderStrokeWidth: 3.0,
                                  ),
                                ],
                              ),
                            if (highlighted.isNotEmpty)
                              MarkerLayer(
                                markers: [
                                  Marker(
                                    point: highlighted.first,
                                    width: 22,
                                    height: 22,
                                    child: Semantics(
                                      excludeSemantics: true,
                                      label: 'Start',
                                      child: Container(
                                        alignment: Alignment.center,
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF30D158),
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: Colors.white,
                                            width: 2,
                                          ),
                                        ),
                                        child: const Text(
                                          'S',
                                          style: TextStyle(
                                            color: Colors.black,
                                            fontSize: 10,
                                            fontWeight: FontWeight.w900,
                                            height: 1.0,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  Marker(
                                    point: highlighted.last,
                                    width: 22,
                                    height: 22,
                                    child: Semantics(
                                      excludeSemantics: true,
                                      label: 'Finish',
                                      child: Container(
                                        alignment: Alignment.center,
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFFF453A),
                                          borderRadius: BorderRadius.circular(
                                            5,
                                          ),
                                          border: Border.all(
                                            color: Colors.white,
                                            width: 2,
                                          ),
                                        ),
                                        child: const Text(
                                          'F',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 10,
                                            fontWeight: FontWeight.w900,
                                            height: 1.0,
                                          ),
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
                    // Single-pointer pan controls (WCAG 2.2 SC 2.5.7)
                    Positioned(
                      top: 6,
                      left: 6,
                      child: MapDirectionalPanOverlay(
                        mapController: _mapController,
                        darkMode: true,
                      ),
                    ),
                    // Single-pointer zoom controls (WCAG 2.2 SC 2.5.1)
                    Positioned(
                      top: 6,
                      right: 6,
                      child: SinglePointerZoomControls(
                        axis: Axis.horizontal,
                        visualSize: 32,
                        onZoomIn: () => SinglePointerZoomControls.zoomMapBy(
                          _mapController,
                          1.0,
                        ),
                        onZoomOut: () => SinglePointerZoomControls.zoomMapBy(
                          _mapController,
                          -1.0,
                        ),
                      ),
                    ),
                    // Label overlay on map
                    Positioned(
                      bottom: 8,
                      left: 8,
                      right: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(
                            0xFF0C0D10,
                          ).withValues(alpha: 0.88),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          _selectedEffort != null
                              ? 'Segment {label}: {time} ({pace}) {grade}'
                                    .tr(context)
                                    .replaceAll(
                                      '{label}',
                                      _selectedEffort!.distanceCategory.label,
                                    )
                                    .replaceAll(
                                      '{time}',
                                      _selectedEffort!.formattedTime,
                                    )
                                    .replaceAll(
                                      '{pace}',
                                      _selectedEffort!.formattedPace,
                                    )
                                    .replaceAll(
                                      '{grade}',
                                      _selectedEffort!.formattedGrade,
                                    )
                              : 'Select a segment to highlight on the map'.tr(
                                  context,
                                ),
                          style: const TextStyle(
                            fontFamily: 'SF Pro Text',
                            fontSize: 11.5,
                            color: Colors.white,
                            fontFeatures: [ui.FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],

          // Medal Grid
          BestEffortsMedalGrid(
            efforts: widget.efforts,
            selectedEffort: _selectedEffort,
            onEffortSelected: _onSelectEffort,
          ),
        ],
      ),
    );
  }
}
