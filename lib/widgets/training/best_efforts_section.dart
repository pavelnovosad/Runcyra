import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../models/best_estimated_effort.dart';
import '../../services/haptic_service.dart';
import '../../services/map/map_config.dart';
import 'best_efforts_medal_grid.dart';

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
  BestEstimatedEffort? _selectedEffort;
  late final MapController _mapController;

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
  }

  List<LatLng> get _highlightedSegment {
    final route = widget.fullRoute;
    if (route == null || route.isEmpty || _selectedEffort == null) {
      return const [];
    }

    final start = _selectedEffort!.startIndex.clamp(0, route.length - 1);
    final end = _selectedEffort!.endIndex.clamp(start, route.length - 1);

    if (start >= end) {
      return [route[start]];
    }
    return route.sublist(start, end + 1);
  }

  void _onSelectEffort(BestEstimatedEffort effort) {
    HapticService.selection();
    setState(() => _selectedEffort = effort);

    final seg = _highlightedSegment;
    if (seg.isNotEmpty &&
        widget.fullRoute != null &&
        widget.fullRoute!.isNotEmpty) {
      final midPoint = seg[seg.length ~/ 2];
      _mapController.move(midPoint, _mapController.camera.zoom);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.efforts.isEmpty) {
      return const SizedBox.shrink();
    }

    final hasRoute = widget.fullRoute != null && widget.fullRoute!.length >= 2;
    final highlighted = _highlightedSegment;

    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFF0C0D10).withValues(alpha: 0.90),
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
                      child: Text('🥇', style: TextStyle(fontSize: 18)),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Osobní rekordy z běhu',
                          style: TextStyle(
                            fontFamily: 'SF Pro Display',
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                            letterSpacing: -0.3,
                          ),
                        ),
                        Text(
                          'Plovoucí okno • Anti-Downhill Guard (-1.5%)',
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
                        FlutterMap(
                          mapController: _mapController,
                          options: MapOptions(
                            initialCenter: highlighted.isNotEmpty
                                ? highlighted[highlighted.length ~/ 2]
                                : widget.fullRoute!.first,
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
                            // Base full route (faded slate)
                            PolylineLayer(
                              polylines: [
                                Polyline(
                                  points: widget.fullRoute!,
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
                                    width: 14,
                                    height: 14,
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF30D158),
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: Colors.white,
                                          width: 2,
                                        ),
                                      ),
                                    ),
                                  ),
                                  Marker(
                                    point: highlighted.last,
                                    width: 14,
                                    height: 14,
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFFF453A),
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: Colors.white,
                                          width: 2,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                          ],
                        ),
                        // Label overlay on map
                        Positioned(
                          bottom: 8,
                          left: 8,
                          right: 8,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: BackdropFilter(
                              filter: ui.ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                color: const Color(
                                  0xFF0C0D10,
                                ).withValues(alpha: 0.75),
                                child: Text(
                                  _selectedEffort != null
                                      ? 'Úsek ${_selectedEffort!.distanceCategory.label}: ${_selectedEffort!.formattedTime} (${_selectedEffort!.formattedPace}) ${_selectedEffort!.formattedGrade}'
                                      : 'Vyberte úsek pro zvýraznění na mapě',
                                  style: const TextStyle(
                                    fontFamily: 'SF Pro Text',
                                    fontSize: 11.5,
                                    color: Colors.white,
                                    fontFeatures: [
                                      ui.FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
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
        ),
      ),
    );
  }
}
