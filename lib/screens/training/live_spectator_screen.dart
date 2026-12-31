import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../models/live/live_runner_state.dart';
import '../../services/haptic_service.dart';
import '../../services/live/live_spectator_service.dart';
import '../../services/map/map_config.dart';
import '../../widgets/live/live_telemetry_hud.dart';
import '../../widgets/cyra/cyra_focusable_tap.dart';
import '../../localization/app_strings.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common/accessible_map_scope.dart';
import '../../widgets/common/map_directional_pan_overlay.dart';

/// Fullscreen Apple Minimalist live spectator screen for tracking friends in real time.
///
/// Exclusively uses Mapy.com Outdoor map tiles (`MapConfig.mapyTileUrl('outdoor')`).
/// Features:
/// - Fast vs recovery colored polylines
/// - Smooth animated runner marker with pulsing ring and bearing arrow
/// - Floating telemetric HUD with structured workout progress and live cheer buttons
class LiveSpectatorScreen extends StatefulWidget {
  final LiveRunnerSummary runner;

  const LiveSpectatorScreen({super.key, required this.runner});

  @override
  State<LiveSpectatorScreen> createState() => _LiveSpectatorScreenState();
}

class _LiveSpectatorScreenState extends State<LiveSpectatorScreen>
    with TickerProviderStateMixin {
  late final MapController _mapController;
  StreamSubscription<LiveRunnerState>? _subscription;

  static const int _maxRouteBreadcrumbs = 600;

  LiveRunnerState? _currentState;
  final List<LiveRoutePoint> _routeBreadcrumbs = [];
  List<Polyline> _cachedRoutePolylines = const <Polyline>[];

  // Marker linear interpolation animation
  late final AnimationController _interpolationController;
  late final AnimationController _pulseController;
  LatLng? _previousPosition;
  LatLng? _targetPosition;
  double _previousBearing = 0.0;
  double _targetBearing = 0.0;

  bool _followRunner = true;
  bool _isMapReady = false;

  @override
  void initState() {
    super.initState();
    _mapController = MapController();

    _interpolationController =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 1400),
        )..addListener(() {
          if (!mounted) return;
          if (_followRunner &&
              _isMapReady &&
              _currentInterpolatedPosition != null) {
            _mapController.move(
              _currentInterpolatedPosition!,
              _mapController.camera.zoom,
            );
          }
        });

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    );

    _subscribeToLiveFeed();
    AppMotion.pauseLiveUpdates.addListener(_syncContinuousMotion);
  }

  void _syncContinuousMotion() {
    if (!mounted) return;
    if (AppMotion.shouldPauseContinuous(context)) {
      _pulseController.stop(canceled: false);
      _pulseController.value = 0.0;
    } else if (!_pulseController.isAnimating) {
      _pulseController.repeat();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncContinuousMotion();
  }

  void _subscribeToLiveFeed() {
    _subscription = LiveSpectatorService.instance
        .subscribeToRunner(widget.runner.userId)
        .listen((state) {
          if (!mounted) return;

          final newPos = LatLng(state.latitude, state.longitude);
          _previousPosition = _currentInterpolatedPosition ?? newPos;
          _targetPosition = newPos;

          _previousBearing = _currentInterpolatedBearing;
          _targetBearing = state.bearing;

          _interpolationController.forward(from: 0.0);

          setState(() {
            _currentState = state;
            _routeBreadcrumbs.clear();
            final incoming = state.recentBreadcrumbs;
            if (incoming.length > _maxRouteBreadcrumbs) {
              _routeBreadcrumbs.addAll(
                incoming.sublist(incoming.length - _maxRouteBreadcrumbs),
              );
            } else {
              _routeBreadcrumbs.addAll(incoming);
            }
            _cachedRoutePolylines = _buildRoutePolylines();
          });
        });
  }

  LatLng? get _currentInterpolatedPosition {
    if (_targetPosition == null) return null;
    if (_previousPosition == null) return _targetPosition;

    final t = Curves.easeInOutCubic.transform(_interpolationController.value);
    final lat =
        _previousPosition!.latitude +
        (_targetPosition!.latitude - _previousPosition!.latitude) * t;
    final lng =
        _previousPosition!.longitude +
        (_targetPosition!.longitude - _previousPosition!.longitude) * t;
    return LatLng(lat, lng);
  }

  double get _currentInterpolatedBearing {
    final t = Curves.easeInOut.transform(_interpolationController.value);
    // Shortest angular distance
    double diff = (_targetBearing - _previousBearing) % 360.0;
    if (diff > 180.0) diff -= 360.0;
    if (diff < -180.0) diff += 360.0;
    return (_previousBearing + diff * t) % 360.0;
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _interpolationController.dispose();
    AppMotion.pauseLiveUpdates.removeListener(_syncContinuousMotion);
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final effectivePosition =
        _currentInterpolatedPosition ?? widget.runner.location;

    return Scaffold(
      backgroundColor: const Color(0xFFF2F2F7),
      body: Stack(
        children: [
          // 1. FULLSCREEN MAP CANVAS (Mapy.com Outdoor exclusively)
          AccessibleMapScope(
            label: 'Live spectator tracking map'.tr(context),
            mapController: _mapController,
            child: FlutterMap(
              mapController: _mapController,
              options: MapOptions(
                initialCenter: effectivePosition,
                initialZoom: 16.5,
                interactionOptions: const InteractionOptions(
                  flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                ),
                onMapReady: () {
                  _isMapReady = true;
                },
                onPositionChanged: (pos, hasGesture) {
                  if (hasGesture && _followRunner) {
                    setState(() => _followRunner = false);
                  }
                },
              ),
              children: [
                // Clean outdoor tiles from Mapy.com
                TileLayer(
                  urlTemplate: MapConfig.mapyTileUrl('outdoor'),
                  userAgentPackageName: MapConfig.userAgentPackageName,
                  maxZoom: 19,
                  tileDisplay: const TileDisplay.fadeIn(),
                ),

                // Dynamic Route Polyline Layer (memoized per telemetry packet)
                PolylineLayer(polylines: _cachedRoutePolylines),

                // Animated Runner Marker Layer isolated from root rebuilds
                if (_currentState?.isInPrivacyZone != true)
                  RepaintBoundary(
                    child: AnimatedBuilder(
                      animation: _interpolationController,
                      builder: (context, child) {
                        final pos =
                            _currentInterpolatedPosition ??
                            widget.runner.location;
                        return MarkerLayer(
                          markers: [
                            Marker(
                              point: pos,
                              width: 72,
                              height: 72,
                              alignment: Alignment.center,
                              child: _buildRunnerMarker(),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),

          // 1.5. PRIVACY GEOFENCE BANNER (When runner is inside 100m home zone)
          if (_currentState?.isInPrivacyZone == true)
            Positioned(
              top: MediaQuery.of(context).padding.top + 76,
              left: 16,
              right: 16,
              child: _buildPrivacyZoneIndicator(),
            ),

          // 2. FLOATING TOP NAVIGATION BAR (Apple Frosted Glass)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: _buildFloatingTopBar(context),
          ),

          // 3. MAP CONTROLS (Center Runner & Zoom)
          Positioned(right: 16, bottom: 270, child: _buildMapControls()),
          Positioned(
            left: 16,
            bottom: 270,
            child: MapDirectionalPanOverlay(
              mapController: _mapController,
              darkMode: false,
              onBeforePan: () {
                if (_followRunner) setState(() => _followRunner = false);
              },
            ),
          ),

          // 4. FLOATING TELEMETRIC HUD (Bottom card with structured plan & cheers)
          Positioned(
            left: 16,
            right: 16,
            bottom: MediaQuery.of(context).padding.bottom + 12,
            child: _currentState != null
                ? Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 560),
                      child: LiveTelemetryHud(
                        state: _currentState!,
                        onCheerSent: (cheer) {
                          _showCheerConfirmationToast(cheer);
                        },
                      ),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }

  Widget _buildPrivacyZoneIndicator() {
    final msg =
        _currentState?.privacyZoneMessage ??
        'Runner started workout (waiting to exit privacy zone)...'.tr(context);

    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.97),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFE5E5EA), width: 1),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.10),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: const Color(0xFFFF3B30).withValues(alpha: 0.12),
                shape: BoxShape.circle,
                border: Border.all(
                  color: const Color(0xFFFF3B30).withValues(alpha: 0.30),
                ),
              ),
              child: const Center(
                child: Icon(
                  Icons.shield_rounded,
                  color: Color(0xFFFF3B30),
                  size: 18,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Privacy protection active'.tr(context),
                    style: const TextStyle(
                      fontFamily: 'SF Pro Display',
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFFD70015),
                      letterSpacing: 0.2,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    msg,
                    style: const TextStyle(
                      fontFamily: 'SF Pro Text',
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFF1C1C1E),
                      height: 1.25,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Builds visually segmented polylines:
  /// - Fast intervals: intense coral orange (Color(0xFFFF5A36)) with glowing outline
  /// - Warmup/cooldown/recovery: subtle slate neutral line (Color(0xFF64748B))
  List<Polyline> _buildRoutePolylines() {
    if (_routeBreadcrumbs.length < 2) return [];

    final polylines = <Polyline>[];
    var currentSegment = <LatLng>[_routeBreadcrumbs.first.toLatLng];
    var currentIsFast = _routeBreadcrumbs.first.isFastInterval;

    for (int i = 1; i < _routeBreadcrumbs.length; i++) {
      final point = _routeBreadcrumbs[i];
      if (point.isFastInterval == currentIsFast) {
        currentSegment.add(point.toLatLng);
      } else {
        // Complete current segment and add boundary point for continuity
        currentSegment.add(point.toLatLng);
        polylines.add(_createPolyline(currentSegment, currentIsFast));

        // Start new segment
        currentSegment = [point.toLatLng];
        currentIsFast = point.isFastInterval;
      }
    }

    if (currentSegment.length >= 2) {
      polylines.add(_createPolyline(currentSegment, currentIsFast));
    }

    return polylines;
  }

  Polyline _createPolyline(List<LatLng> points, bool isFast) {
    if (isFast) {
      return Polyline(
        points: points,
        color: const Color(0xFFFF5A36), // Vibrant coral orange
        strokeWidth: 5.5,
        borderColor: const Color(0x44FF5A36),
        borderStrokeWidth: 2.5,
      );
    }
    return Polyline(
      points: points,
      color: const Color(0xFF64748B).withValues(alpha: 0.85), // Subtle slate
      strokeWidth: 3.5,
    );
  }

  /// Minimalist Apple runner marker with pulsing ring and bearing arrow
  Widget _buildRunnerMarker() {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _pulseController,
        builder: (context, child) {
          final pulseProgress = _pulseController.value;
          final isFast =
              _currentState?.isFastInterval ?? widget.runner.isFastInterval;
          final accentColor = isFast
              ? const Color(0xFFFF5A36)
              : const Color(0xFF0A84FF);

          return Stack(
            alignment: Alignment.center,
            children: [
              // 1. Radar Pulse Ring
              Transform.scale(
                scale: 1.0 + (pulseProgress * 0.8),
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: accentColor.withValues(
                      alpha: (0.35 * (1.0 - pulseProgress)).clamp(0.0, 1.0),
                    ),
                    border: Border.all(
                      color: accentColor.withValues(
                        alpha: (0.7 * (1.0 - pulseProgress)).clamp(0.0, 1.0),
                      ),
                      width: 1.2,
                    ),
                  ),
                ),
              ),

              // 2. Directional Heading Arrow
              Transform.rotate(
                angle: _currentInterpolatedBearing * (math.pi / 180.0),
                child: Container(
                  width: 52,
                  height: 52,
                  alignment: Alignment.topCenter,
                  child: Container(
                    width: 0,
                    height: 0,
                    decoration: const BoxDecoration(shape: BoxShape.circle),
                    child: ExcludeSemantics(
                      child: CustomPaint(
                        size: const Size(12, 10),
                        painter: _BearingArrowPainter(color: accentColor),
                      ),
                    ),
                  ),
                ),
              ),

              // 3. Central Avatar Disc
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF1C1C1E),
                  border: Border.all(color: Colors.white, width: 2.0),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.4),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                alignment: Alignment.center,
                child: Text(
                  _getInitials(widget.runner.userName),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  /// Minimalist floating top navigation bar
  Widget _buildFloatingTopBar(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Container(
              constraints: const BoxConstraints(minHeight: 54),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.96),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: const Color(0xFFE5E5EA), width: 1),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.08),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Row(
                children: [
                  // Back Button
                  Tooltip(
                    message: 'Back'.tr(context),
                    excludeFromSemantics: true,
                    child: CyraFocusableTap(
                      semanticLabel: 'Back'.tr(context),
                      onTap: () {
                        HapticService.selection();
                        Navigator.of(context).pop();
                      },
                      child: Container(
                        width: 36,
                        height: 36,
                        decoration: const BoxDecoration(
                          color: Color(0xFFF2F2F7),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.arrow_back_ios_new_rounded,
                          size: 16,
                          color: Color(0xFF1C1C1E),
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(width: 10),

                  // Runner Name & Workout Phase
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Semantics(
                          header: true,
                          headingLevel: 1,
                          child: Text(
                            widget.runner.userName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Color(0xFF1C1C1E),
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.2,
                            ),
                          ),
                        ),
                        Text(
                          _currentState?.workoutName ?? widget.runner.planPhase,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFF6E6E73),
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Pulsing Live Indicator
                  _buildPulsingLiveBadge(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPulsingLiveBadge() {
    if (widget.runner.isDemo) {
      const demoTint = Color(0xFFFF9F0A);
      final demoFg = AppTheme.ensureContrastOnTint(
        demoTint,
        demoTint,
        Colors.white,
        alpha: 0.15,
        minRatio: 4.5,
      );
      final demoBorder = AppTheme.ensureContrast(
        demoTint,
        Colors.white,
        minRatio: 3.0,
      );
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: demoTint.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: demoBorder, width: 0.8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(shape: BoxShape.circle, color: demoFg),
            ),
            const SizedBox(width: 5),
            Semantics(
              header: true,
              headingLevel: 2,
              child: Text(
                'DEMO SIMULACE',
                style: TextStyle(
                  color: demoFg,
                  fontSize: 10.0,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.5,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return AnimatedBuilder(
      animation: _pulseController,
      builder: (context, _) {
        final opacity = 0.5 + (_pulseController.value * 0.5);
        const liveTint = Color(0xFFFF3E55);
        final liveFg = AppTheme.ensureContrastOnTint(
          const Color(0xFFFF4D6A),
          liveTint,
          Colors.white,
          alpha: 0.15,
          minRatio: 4.5,
        );
        final liveBorder = AppTheme.ensureContrast(
          liveTint,
          Colors.white,
          minRatio: 3.0,
        );
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: liveTint.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: liveBorder, width: 0.8),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: liveTint.withValues(alpha: opacity),
                  boxShadow: [
                    BoxShadow(
                      color: liveTint.withValues(alpha: 0.8),
                      blurRadius: 6,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 5),
              Text(
                'LIVE',
                style: TextStyle(
                  color: liveFg,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.6,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildMapControls() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Re-center / Follow Runner Toggle
        _GlassCircleButton(
          label: (_followRunner ? 'Stop following runner' : 'Follow runner').tr(
            context,
          ),
          toggled: _followRunner,
          icon: _followRunner
              ? Icons.navigation_rounded
              : Icons.near_me_outlined,
          iconColor: _followRunner
              ? const Color(0xFF007AFF)
              : const Color(0xFF1C1C1E),
          onTap: () {
            HapticService.selection();
            setState(() => _followRunner = !_followRunner);
            if (_followRunner && _currentInterpolatedPosition != null) {
              _mapController.move(_currentInterpolatedPosition!, 16.5);
            }
          },
        ),
        const SizedBox(height: 8),

        // Zoom In
        _GlassCircleButton(
          label: 'Zoom in'.tr(context),
          icon: Icons.add_rounded,
          onTap: () {
            HapticService.selection();
            _mapController.move(
              _mapController.camera.center,
              _mapController.camera.zoom + 1,
            );
          },
        ),
        const SizedBox(height: 8),

        // Zoom Out
        _GlassCircleButton(
          label: 'Zoom out'.tr(context),
          icon: Icons.remove_rounded,
          onTap: () {
            HapticService.selection();
            _mapController.move(
              _mapController.camera.center,
              _mapController.camera.zoom - 1,
            );
          },
        ),
      ],
    );
  }

  void _showCheerConfirmationToast(LiveCheerType cheer) {
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: Colors.transparent,
        closeIconColor: AppTheme.shellText,
        elevation: 0,
        margin: const EdgeInsets.only(bottom: 240, left: 40, right: 40),
        duration: const Duration(seconds: 5),
        showCloseIcon: true,
        content: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.98),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFE5E5EA), width: 1),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.10),
                  blurRadius: 14,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(cheer.emoji, style: const TextStyle(fontSize: 18)),
                const SizedBox(width: 8),
                Text(
                  '{label} sent!'.trWith({'label': cheer.buttonLabel}, context),
                  style: const TextStyle(
                    color: Color(0xFF1C1C1E),
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static String _getInitials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty) return 'R';
    if (parts.length == 1) {
      return parts.first
          .substring(0, math.min(2, parts.first.length))
          .toUpperCase();
    }
    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
  }
}

class _GlassCircleButton extends StatelessWidget {
  final String label;
  final bool? toggled;
  final IconData icon;
  final Color iconColor;
  final VoidCallback onTap;

  const _GlassCircleButton({
    required this.label,
    this.toggled,
    required this.icon,
    this.iconColor = const Color(0xFF1C1C1E),
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: label,
      excludeFromSemantics: true,
      child: CyraFocusableTap(
        semanticLabel: label,
        toggled: toggled,
        excludeSemantics: true,
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.96),
            shape: BoxShape.circle,
            border: Border.all(color: const Color(0xFFE5E5EA), width: 1),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.08),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Icon(icon, size: 20, color: iconColor),
        ),
      ),
    );
  }
}

class _BearingArrowPainter extends CustomPainter {
  final Color color;
  const _BearingArrowPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    final path = ui.Path()
      ..moveTo(size.width / 2, 0)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _BearingArrowPainter oldDelegate) =>
      oldDelegate.color != color;
}
