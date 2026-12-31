import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../localization/app_strings.dart';
import '../../models/matched_route_cluster.dart';
import '../../services/haptic_service.dart';
import '../../services/map/map_config.dart';
import '../../services/preferences/unit_preferences_service.dart';
import '../../services/training/route_fingerprint_matcher.dart';
import '../common/single_pointer_zoom_controls.dart';
import '../../widgets/common/accessible_map_scope.dart';
import '../../widgets/common/map_directional_pan_overlay.dart';
import '../../theme/app_theme.dart';

/// Interactive Ghost Duel Map & Scrubber Slider comparing Today's Run with Athlete's Best Historical Run.
///
/// Features:
/// - Twin interactive runner dots moving simultaneously on the map:
///   🔵 Dnešní běh (Today) vs 🟣 Duch: Nejlepší běh (Ghost PR)
/// - Real-time split delta display with tabular figures
/// - Tactical narrative commentary explaining gains/losses
/// - Weather context pill: "Dnes 14 °C (ideální) vs. Minule 29 °C (horko)"
class MatchedRunGhostSlider extends StatefulWidget {
  final MatchedRouteCluster cluster;
  final MatchedRunEffort todayEffort;
  final MatchedRunEffort ghostEffort;

  const MatchedRunGhostSlider({
    super.key,
    required this.cluster,
    required this.todayEffort,
    required this.ghostEffort,
  });

  @override
  State<MatchedRunGhostSlider> createState() => _MatchedRunGhostSliderState();
}

class _MatchedRunGhostSliderState extends State<MatchedRunGhostSlider> {
  late final MapController _mapController;
  late final List<GhostDuelCheckpoint> _checkpoints;
  late final String _narrativeSummary;

  late final ValueNotifier<int> _checkpointIndexNotifier;
  bool _isMapReady = false;
  int _lastHapticIdx = -1;

  @override
  void initState() {
    super.initState();
    _mapController = MapController();
    final duelData = RouteFingerprintMatcher.generateGhostDuelData(
      todayEffort: widget.todayEffort,
      ghostEffort: widget.ghostEffort,
      checkpointSteps: 50,
    );
    _checkpoints = duelData.checkpoints;
    _narrativeSummary = duelData.narrativeSummary;
    final initialIdx = _checkpoints.isEmpty
        ? 0
        : ((_checkpoints.length - 1) * 0.5).round().clamp(
            0,
            _checkpoints.length - 1,
          );
    _checkpointIndexNotifier = ValueNotifier<int>(initialIdx);
    _lastHapticIdx = initialIdx;
  }

  @override
  void dispose() {
    _checkpointIndexNotifier.dispose();
    _mapController.dispose();
    super.dispose();
  }

  GhostDuelCheckpoint _checkpointAt(int idx) {
    if (_checkpoints.isEmpty) {
      return GhostDuelCheckpoint(
        distanceMeters: 0,
        todayTimeSeconds: 0,
        ghostTimeSeconds: 0,
        deltaSeconds: 0,
        todayPosition: widget.cluster.basePolyline.isNotEmpty
            ? widget.cluster.basePolyline.first
            : const LatLng(50.0755, 14.4378),
        ghostPosition: widget.cluster.basePolyline.isNotEmpty
            ? widget.cluster.basePolyline.first
            : const LatLng(50.0755, 14.4378),
      );
    }
    return _checkpoints[idx.clamp(0, _checkpoints.length - 1)];
  }

  void _onSliderChanged(double value) {
    if (_checkpoints.isEmpty) return;
    final nextIdx = value.round().clamp(0, _checkpoints.length - 1);
    if (nextIdx == _checkpointIndexNotifier.value) return;

    if ((nextIdx - _lastHapticIdx).abs() >= 2) {
      _lastHapticIdx = nextIdx;
      HapticService.light();
    }
    _checkpointIndexNotifier.value = nextIdx;

    if (_isMapReady) {
      final cp = _checkpointAt(nextIdx);
      _mapController.move(cp.todayPosition, _mapController.camera.zoom);
    }
  }

  String _formatSeconds(double secs) {
    final int s = secs.round();
    final int m = s ~/ 60;
    final int rem = s % 60;
    return '$m:${rem.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final initialCp = _checkpointAt(_checkpointIndexNotifier.value);

    // Weather pill strings
    final todayWeather = widget.todayEffort.weatherSummary;
    final ghostWeather = widget.ghostEffort.weatherSummary;

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF0C0D10).withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
          width: 1,
        ),
      ),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Row: Route Name & Badge
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.cluster.routeName,
                      style: const TextStyle(
                        fontFamily: 'SF Pro Display',
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Interactive ghost duel on route'.tr(context),
                      style: TextStyle(
                        fontFamily: 'SF Pro Text',
                        fontSize: 12,
                        color: Colors.white.withValues(alpha: 0.5),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF007AFF).withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: const Color(0xFF007AFF).withValues(alpha: 0.35),
                  ),
                ),
                child: Text(
                  widget.cluster.runCountBadge,
                  style: const TextStyle(
                    fontFamily: 'SF Pro Text',
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF007AFF),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Weather Context Pill
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.04),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.thermostat_rounded,
                  color: Color(0xFFFF9F0A),
                  size: 16,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Dnes $todayWeather vs. Minule $ghostWeather',
                    style: TextStyle(
                      fontFamily: 'SF Pro Text',
                      fontSize: 12,
                      color: Colors.white.withValues(alpha: 0.8),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Interactive Twin-Dot Map
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Container(
              height: 190,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
              ),
              child: Stack(
                children: [
                  RepaintBoundary(
                    child: AccessibleMapScope(
                      label: 'Ghost duel comparison map'.tr(context),
                      mapController: _mapController,
                      child: FlutterMap(
                        mapController: _mapController,
                        options: MapOptions(
                          initialCenter: initialCp.todayPosition,
                          initialZoom: 15.0,
                          onMapReady: () => _isMapReady = true,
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
                          // Route path
                          PolylineLayer(
                            polylines: [
                              Polyline(
                                points: widget.cluster.basePolyline,
                                color: const Color(
                                  0xFF007AFF,
                                ).withValues(alpha: 0.65),
                                strokeWidth: 4.5,
                              ),
                            ],
                          ),
                          // Marker Layer: Today (Blue) & Ghost (Purple)
                          ValueListenableBuilder<int>(
                            valueListenable: _checkpointIndexNotifier,
                            builder: (context, idx, _) {
                              final cp = _checkpointAt(idx);
                              return MarkerLayer(
                                markers: [
                                  // Ghost PR Marker
                                  Marker(
                                    point: cp.ghostPosition,
                                    width: 28,
                                    height: 28,
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFAF52DE),
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: Colors.white,
                                          width: 2,
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: const Color(
                                              0xFFAF52DE,
                                            ).withValues(alpha: 0.5),
                                            blurRadius: 8,
                                          ),
                                        ],
                                      ),
                                      child: const Center(
                                        child: ExcludeSemantics(
                                          child: Text(
                                            '👻',
                                            style: TextStyle(fontSize: 13),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  // Today Runner Marker
                                  Marker(
                                    point: cp.todayPosition,
                                    width: 30,
                                    height: 30,
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF007AFF),
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: Colors.white,
                                          width: 2.5,
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: const Color(
                                              0xFF007AFF,
                                            ).withValues(alpha: 0.6),
                                            blurRadius: 10,
                                          ),
                                        ],
                                      ),
                                      child: const Icon(
                                        Icons.directions_run_rounded,
                                        color: Colors.white,
                                        size: 16,
                                      ),
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                  // Single-pointer pan controls (WCAG 2.2 SC 2.5.7)
                  Positioned(
                    bottom: 6,
                    left: 6,
                    child: MapDirectionalPanOverlay(
                      mapController: _mapController,
                      darkMode: true,
                    ),
                  ),
                  // Single-pointer zoom controls (WCAG 2.2 SC 2.5.1)
                  Positioned(
                    bottom: 6,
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
                  // Map Overlay HUD: Live Split Comparison
                  Positioned(
                    top: 10,
                    left: 10,
                    right: 10,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        color: const Color(0xFF0C0D10).withValues(alpha: 0.88),
                        child: ValueListenableBuilder<int>(
                          valueListenable: _checkpointIndexNotifier,
                          builder: (context, idx, _) {
                            final cp = _checkpointAt(idx);
                            final isLeading = cp.isLeading;
                            return Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      width: 10,
                                      height: 10,
                                      decoration: const BoxDecoration(
                                        color: Color(0xFF007AFF),
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      'Dnes: ${_formatSeconds(cp.todayTimeSeconds)}',
                                      style: const TextStyle(
                                        fontFamily: 'SF Pro Text',
                                        fontSize: 11.5,
                                        color: Colors.white,
                                        fontWeight: FontWeight.w600,
                                        fontFeatures: [
                                          ui.FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Container(
                                      width: 10,
                                      height: 10,
                                      decoration: const BoxDecoration(
                                        color: Color(0xFFAF52DE),
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      'Duch: ${_formatSeconds(cp.ghostTimeSeconds)}',
                                      style: TextStyle(
                                        fontFamily: 'SF Pro Text',
                                        fontSize: 11.5,
                                        color: Colors.white.withValues(
                                          alpha: 0.7,
                                        ),
                                        fontFeatures: const [
                                          ui.FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                // Lead/Lag Badge
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isLeading
                                        ? const Color(
                                            0xFF30D158,
                                          ).withValues(alpha: 0.20)
                                        : const Color(
                                            0xFFFF453A,
                                          ).withValues(alpha: 0.20),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    isLeading
                                        ? '{delta} (Ahead)'
                                              .tr(context)
                                              .replaceAll(
                                                '{delta}',
                                                cp.formattedDelta,
                                              )
                                        : '{delta} (Behind)'
                                              .tr(context)
                                              .replaceAll(
                                                '{delta}',
                                                cp.formattedDelta,
                                              ),
                                    style: TextStyle(
                                      fontFamily: 'SF Pro Text',
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: isLeading
                                          ? const Color(0xFF30D158)
                                          : const Color(0xFFFF453A),
                                      fontFeatures: const [
                                        ui.FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Distance Progress & Scrubber Slider
          ValueListenableBuilder<int>(
            valueListenable: _checkpointIndexNotifier,
            builder: (context, idx, _) {
              final cp = _checkpointAt(idx);
              final units = UnitPreferencesService.instance;
              final distanceText = units.formatDistance(
                cp.distanceMeters / 1000.0,
                decimals: 1,
              );
              final totalText = units.formatDistance(
                widget.cluster.targetDistanceMeters / 1000.0,
                decimals: 1,
              );
              final maxIdx = _checkpoints.length > 1
                  ? (_checkpoints.length - 1).toDouble()
                  : 1.0;
              return Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '$distanceText / $totalText',
                        style: const TextStyle(
                          fontFamily: 'SF Pro Display',
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                          fontFeatures: [ui.FontFeature.tabularFigures()],
                        ),
                      ),
                      Text(
                        'Slide to simulate run'.tr(context),
                        style: TextStyle(
                          fontFamily: 'SF Pro Text',
                          fontSize: 11,
                          color: AppTheme.textMuted,
                        ),
                      ),
                    ],
                  ),
                  SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      activeTrackColor: const Color(0xFF007AFF),
                      inactiveTrackColor: Colors.white.withValues(alpha: 0.12),
                      thumbColor: Colors.white,
                      trackHeight: 4,
                      thumbShape: const RoundSliderThumbShape(
                        enabledThumbRadius: 8,
                      ),
                      overlayColor: const Color(
                        0xFF007AFF,
                      ).withValues(alpha: 0.2),
                    ),
                    child: Semantics(
                      label: 'Ghost comparison point',
                      child: Slider(
                        semanticFormatterCallback: (double v) =>
                            v == v.roundToDouble()
                            ? '${v.round()}'
                            : v.toStringAsFixed(1),
                        value: idx.toDouble().clamp(0.0, maxIdx),
                        min: 0.0,
                        max: maxIdx,
                        divisions: maxIdx.round().clamp(1, 100),
                        onChanged: _checkpoints.length > 1
                            ? _onSliderChanged
                            : null,
                      ),
                    ),
                  ),
                ],
              );
            },
          ),

          // Narrative Insight Box
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.04),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const ExcludeSemantics(
                  child: Text('💡', style: TextStyle(fontSize: 16)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _narrativeSummary,
                    style: TextStyle(
                      fontFamily: 'SF Pro Text',
                      fontSize: 12.5,
                      height: 1.35,
                      color: Colors.white.withValues(alpha: 0.85),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
