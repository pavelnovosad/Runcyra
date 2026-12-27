import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../cyra/cyra_focusable_tap.dart';
import '../../services/haptic_service.dart';
import 'spatial_3d_engine.dart';
import 'spatial_3d_animation_pause_mixin.dart';
import '../common/single_pointer_orbit_controls.dart';

/// Sprint or middle-distance event for stadium lane tactics.
enum TrackEventPreset {
  sprint100m('100m Sprint', 100, 10.4, false),
  sprint200m('200m Dash', 200, 10.1, true),
  sprint400m('400m Long Sprint', 400, 9.2, true),
  middle800m('800m Run', 800, 7.8, true);

  const TrackEventPreset(
    this.label,
    this.distanceMeters,
    this.avgSpeedMs,
    this.includesCurve,
  );

  final String label;
  final int distanceMeters;
  final double avgSpeedMs;
  final bool includesCurve;
}

/// 3D Olympic Tartan Stadium Track & Lane Biomechanics Radar.
///
/// Hardware-accelerated 3D perspective visualization of an Olympic 400m stadium track with:
/// - 8 concentric lanes with true geometric curves & straights
/// - Stagger marks & finish line with checkered gate
/// - Interactive lane selector (Lane 1-8) with centrifugal acceleration ($a_c = v^2 / R$)
/// - Live animated runner beacon with tangential velocity & centripetal vectors
/// - 4 volumetric 3D stadium floodlight pylons & tiered grandstand bleachers
/// - Orbit camera controls (yaw, pitch, zoom)
class Spatial3DStadiumTrack extends StatefulWidget {
  const Spatial3DStadiumTrack({
    super.key,
    this.initialLane = 4,
    this.eventPreset = TrackEventPreset.sprint200m,
    this.height = 390.0,
    this.width = double.infinity,
    this.isInteractive = true,
    this.autoRotate = false,
    this.onLaneChanged,
  });

  final int initialLane; // 1 to 8
  final TrackEventPreset eventPreset;
  final double height;
  final double width;
  final bool isInteractive;
  final bool autoRotate;
  final ValueChanged<int>? onLaneChanged;

  @override
  State<Spatial3DStadiumTrack> createState() => _Spatial3DStadiumTrackState();
}

class _Spatial3DStadiumTrackState extends State<Spatial3DStadiumTrack>
    with SingleTickerProviderStateMixin, Spatial3DAnimationPauseMixin {
  late AnimationController _animController;
  late int _selectedLane;
  late TrackEventPreset _selectedPreset;

  // 3D Camera Angles & Kinetic Momentum
  double _pitch = 0.55;
  double _yaw = -0.35;
  double _zoom = 1.0;
  double _velYaw = 0.0;
  double _velPitch = 0.0;

  @override
  void initState() {
    super.initState();
    _selectedLane = widget.initialLane.clamp(1, 8);
    _selectedPreset = widget.eventPreset;

    _animController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 10),
    )..addListener(_applyPhysicsDecay);
  }

  @override
  void onSpatialPauseStateChanged() {
    syncSpatialAnimationController(_animController);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    syncSpatialAnimationController(_animController);
  }

  void _applyPhysicsDecay() {
    if (_velYaw.abs() > 0.0001 || _velPitch.abs() > 0.0001) {
      if (mounted) {
        setState(() {
          _yaw += _velYaw;
          _pitch = (_pitch + _velPitch).clamp(0.1, 1.2);
          _velYaw *= 0.945;
          _velPitch *= 0.945;
        });
      }
    }
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  void _resetCamera() {
    HapticService.selection();
    setState(() {
      _pitch = 0.55;
      _yaw = -0.35;
      _zoom = 1.0;
    });
  }

  // Olympic lane radius (Lane 1 radius = 36.5m, lane width = 1.22m)
  double get _currentLaneRadiusMeters => 36.5 + (_selectedLane - 1) * 1.22;

  // Centrifugal acceleration in bend: a_c = v^2 / R
  double get _centrifugalAccelMss {
    final v = _selectedPreset.avgSpeedMs;
    return (v * v) / _currentLaneRadiusMeters;
  }

  // Centrifugal g-force: a_c / 9.81
  double get _centrifugalGForce => _centrifugalAccelMss / 9.80665;

  // Lane 1 vs selected lane stagger compensation: 2 * pi * (lane - 1) * 1.22
  double get _staggerDistanceMeters => 2 * math.pi * (_selectedLane - 1) * 1.22;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: widget.width,
      height: widget.height,
      decoration: BoxDecoration(
        color: const Color(0xFF070B18),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFF1E293B)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.55),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Stack(
          children: [
            // 3D Interactive Stadium Track Canvas
            Positioned.fill(
              child: widget.isInteractive
                  ? GestureDetector(
                      onScaleUpdate: (details) {
                        setState(() {
                          _yaw += details.focalPointDelta.dx * 0.01;
                          _pitch = (_pitch - details.focalPointDelta.dy * 0.01)
                              .clamp(0.1, 1.2);
                          _velYaw = details.focalPointDelta.dx * 0.003;
                          _velPitch = -details.focalPointDelta.dy * 0.003;
                          if (details.scale != 1.0) {
                            _zoom = (_zoom * details.scale).clamp(0.7, 1.9);
                          }
                        });
                      },
                      onScaleEnd: (details) {
                        final v = details.velocity.pixelsPerSecond;
                        if (v.dx.abs() > 40 || v.dy.abs() > 40) {
                          _velYaw = (v.dx * 0.00003).clamp(-0.05, 0.05);
                          _velPitch = (-v.dy * 0.00003).clamp(-0.035, 0.035);
                        }
                      },
                      child: _buildCanvas(),
                    )
                  : _buildCanvas(),
            ),

            // Top Telemetry Badges (Lane Physics & Curve G-Force)
            Positioned(
              top: 12,
              left: 14,
              right: 14,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _buildHudBadge(
                    icon: Icons.alt_route,
                    label: 'ACTIVE LANE',
                    value: 'LANE $_selectedLane / 8',
                    color: const Color(0xFF00D1FA),
                  ),
                  _buildHudBadge(
                    icon: Icons.rotate_90_degrees_ccw,
                    label: 'CURVE / STAGGER',
                    value:
                        '${_currentLaneRadiusMeters.toStringAsFixed(1)}m (+${_staggerDistanceMeters.toStringAsFixed(1)}m)',
                    color: const Color(0xFFFFB703),
                  ),
                  _buildHudBadge(
                    icon: Icons.compress,
                    label: 'LATERAL G-FORCE',
                    value: '${_centrifugalGForce.toStringAsFixed(2)} G',
                    color: _centrifugalGForce > 0.26
                        ? const Color(0xFFFF4C4C)
                        : const Color(0xFF10B981),
                  ),
                  // Reset Orbit Button
                  Tooltip(
                    message: 'Reset orbit',
                    child: Semantics(
                      button: true,
                      label: 'Reset orbit',
                      child: InkWell(
                        onTap: _resetCamera,
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          padding: const EdgeInsets.all(7),
                          decoration: BoxDecoration(
                            color: const Color(
                              0xFF161618,
                            ).withValues(alpha: 0.8),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: const Color(
                                0xFF00D1FA,
                              ).withValues(alpha: 0.35),
                            ),
                          ),
                          child: const Icon(
                            Icons.refresh,
                            size: 16,
                            color: Color(0xFF00D1FA),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Bottom Lane Selector & Event Controls
            Positioned(
              bottom: 10,
              left: 12,
              right: 12,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Event Preset Chips
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: TrackEventPreset.values.map((preset) {
                        final isSel = _selectedPreset == preset;
                        return Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4.0),
                          child: ChoiceChip(
                            label: Text(
                              preset.label,
                              style: TextStyle(
                                color: isSel
                                    ? const Color(0xFF00D1FA)
                                    : Colors.white70,
                                fontSize: 10,
                                fontWeight: isSel
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                              ),
                            ),
                            selected: isSel,
                            selectedColor: const Color(
                              0xFF00D1FA,
                            ).withValues(alpha: 0.25),
                            backgroundColor: const Color(0xFF1E293B),
                            side: BorderSide(
                              color: isSel
                                  ? const Color(0xFF00D1FA)
                                  : Colors.white.withValues(alpha: 0.1),
                            ),
                            onSelected: (val) {
                              if (val) {
                                HapticService.selection();
                                setState(() => _selectedPreset = preset);
                              }
                            },
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: 6),

                  // Lane Number Selector Buttons (1 to 8)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF161618).withValues(alpha: 0.9),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFF1E293B)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: List.generate(8, (idx) {
                        final lane = idx + 1;
                        final isSel = _selectedLane == lane;
                        return CyraFocusableTap(
                          useMaterialInk: true,
                          selected: isSel,
                          onTap: () {
                            HapticService.selection();
                            setState(() => _selectedLane = lane);
                            widget.onLaneChanged?.call(lane);
                          },
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            width: 34,
                            height: 30,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: isSel
                                  ? const Color(0xFF00D1FA)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: isSel
                                    ? const Color(0xFF00D1FA)
                                    : Colors.white.withValues(alpha: 0.15),
                              ),
                            ),
                            child: Text(
                              '$lane',
                              style: TextStyle(
                                color: isSel ? Colors.black : Colors.white,
                                fontWeight: FontWeight.w900,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        );
                      }),
                    ),
                  ),
                ],
              ),
            ),

            if (!widget.isInteractive)
              Positioned(
                top: 8,
                right: 8,
                child: Spatial3DPauseToggleButton(
                  isPaused: isSpatialAnimationPaused,
                  onToggle: toggleSpatialAnimationPause,
                ),
              ),
            if (widget.isInteractive)
              Positioned(
                top: 48,
                right: 6,
                child: SinglePointerOrbitControls(
                  isPaused: isSpatialAnimationPaused,
                  onTogglePause: toggleSpatialAnimationPause,
                  visualSize: 28,
                  minTargetSize: 44,
                  onRotateLeft: () {
                    setState(() => _yaw -= 0.28);
                  },
                  onRotateRight: () {
                    setState(() => _yaw += 0.28);
                  },
                  onTiltUp: () {
                    setState(() {
                      _velPitch = 0;
                      _pitch = (_pitch - 0.20).clamp(0.1, 1.2);
                    });
                  },
                  onTiltDown: () {
                    setState(() {
                      _velPitch = 0;
                      _pitch = (_pitch + 0.20).clamp(0.1, 1.2);
                    });
                  },
                  onZoomIn: () {
                    setState(() => _zoom = (_zoom + 0.2).clamp(0.7, 1.9));
                  },
                  onZoomOut: () {
                    setState(() => _zoom = (_zoom - 0.2).clamp(0.7, 1.9));
                  },
                  onReset: () {
                    setState(() {
                      _yaw = -0.35;
                      _pitch = 0.55;
                      _zoom = 1.0;
                    });
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildHudBadge({
    required IconData icon,
    required String label,
    required String value,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xFF0D1527).withValues(alpha: 0.88),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 5),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: const TextStyle(
                  color: Color(0xFF8A9BB5),
                  fontSize: 7.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                ),
              ),
              Text(
                value,
                style: TextStyle(
                  color: color,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCanvas() {
    return AnimatedBuilder(
      animation: _animController,
      builder: (context, _) {
        final double effectiveYaw = widget.autoRotate
            ? _yaw + _animController.value * math.pi * 2
            : _yaw;

        return Semantics(
          image: true,
          label: '3D stadium track model, selected lane $_selectedLane',
          child: ExcludeSemantics(
            child: RepaintBoundary(
              child: CustomPaint(
                size: Size.infinite,
                isComplex: true,
                willChange: true,
                painter: _StadiumTrackPainter(
                  pitch: _pitch,
                  yaw: effectiveYaw,
                  zoom: _zoom,
                  selectedLane: _selectedLane,
                  runnerProgress: _animController.value,
                  selectedPreset: _selectedPreset,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// 3D Geometry and Shader Painter for Olympic Stadium Track.
class _StadiumTrackPainter extends CustomPainter {
  _StadiumTrackPainter({
    required this.pitch,
    required this.yaw,
    required this.zoom,
    required this.selectedLane,
    required this.runnerProgress,
    required this.selectedPreset,
  });

  final double pitch;
  final double yaw;
  final double zoom;
  final int selectedLane;
  final double runnerProgress;
  final TrackEventPreset selectedPreset;

  // Track Dimensions (World units)
  static const double _straightLength = 150.0;
  static const double _baseRadius = 65.0;
  static const double _laneWidth = 6.2;
  static const int _laneCount = 8;

  // Zero-allocation cached static Paints & Paths
  static final Paint _grassPaint = Paint()
    ..shader = const LinearGradient(
      colors: [Color(0xFF0A3A24), Color(0xFF0F5132), Color(0xFF0A3A24)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ).createShader(Rect.fromLTWH(0, 0, 400, 300))
    ..style = PaintingStyle.fill;

  static final Paint _curbPaint = Paint()
    ..color = const Color(0xFF10B981).withValues(alpha: 0.6)
    ..strokeWidth = 1.8
    ..style = PaintingStyle.stroke;

  static final Paint _tartanPaint = Paint()
    ..shader = const RadialGradient(
      colors: [Color(0xFFB91C1C), Color(0xFF991B1B), Color(0xFF7F1D1D)],
    ).createShader(Rect.fromLTWH(0, 0, 400, 300))
    ..style = PaintingStyle.fill;

  static final Paint _lanePaint = Paint()..style = PaintingStyle.stroke;

  static final Paint _finishPaint = Paint()
    ..color = Colors.white
    ..strokeWidth = 3.5
    ..style = PaintingStyle.stroke;

  static final Paint _gantryPaint = Paint()
    ..color = const Color(0xFFFFB703)
    ..strokeWidth = 2.0
    ..style = PaintingStyle.stroke;

  static final Paint _towerPaint = Paint()
    ..color = const Color(0xFF64748B)
    ..strokeWidth = 1.8
    ..style = PaintingStyle.stroke;

  static final Paint _lightGlowPaint = Paint()
    ..color = const Color(0xFF5AC8FA).withValues(alpha: 0.8)
    ..style = PaintingStyle.fill;

  static final Paint _conePaint = Paint()..style = PaintingStyle.fill;

  static final Paint _beaconGlowPaint = Paint()
    ..color = const Color(0xFF00D1FA).withValues(alpha: 0.35)
    ..style = PaintingStyle.fill;

  static final Paint _beaconCorePaint = Paint()
    ..color = Colors.white
    ..style = PaintingStyle.fill;

  static final Paint _velPaint = Paint()
    ..color = const Color(0xFF5AC8FA)
    ..strokeWidth = 2.0
    ..style = PaintingStyle.stroke;

  static final Paint _accelPaint = Paint()
    ..color = const Color(0xFFFF4C4C)
    ..strokeWidth = 1.8
    ..style = PaintingStyle.stroke;

  static final Paint _bleacherPaint = Paint()
    ..color = const Color(0xFF1E293B).withValues(alpha: 0.45)
    ..strokeWidth = 2.0
    ..style = PaintingStyle.stroke;

  static final Path _infieldPath = Path();
  static final Path _outerPath = Path();
  static final Path _lanePath = Path();
  static final Path _bleacherPath1 = Path();
  static final Path _bleacherPath2 = Path();

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2.0;
    final cy = size.height / 2.0 - 10.0;
    const fov = 420.0;

    // Helper 3D transformation
    Vector3D project(double x, double y, double z) {
      // Rotation around Y (yaw)
      final cosY = math.cos(yaw);
      final sinY = math.sin(yaw);
      final x1 = x * cosY + z * sinY;
      final z1 = -x * sinY + z * cosY;

      // Rotation around X (pitch)
      final cosX = math.cos(pitch);
      final sinX = math.sin(pitch);
      final y2 = y * cosX - z1 * sinX;
      final z2 = y * sinX + z1 * cosX;

      // Perspective projection
      final distance = 360.0;
      final pz = z2 + distance;
      final scale = (pz > 1.0 ? fov / pz : 1.0) * zoom;

      return Vector3D(cx + x1 * scale, cy + y2 * scale, z2);
    }

    // 1. Draw Infield Grass Lawn
    _drawInfieldGrass(canvas, project);

    // 2. Draw 400m Tartan Track Oval (Outer & Inner boundaries)
    _drawTrackSurface(canvas, project);

    // 3. Draw 8 Concentric Lane Dividing Lines
    _drawLaneLines(canvas, project);

    // 4. Draw Finish Line Gantry & Checkered Markings
    _drawFinishLine(canvas, project);

    // 5. Draw 4 3D Stadium Floodlight Pylons
    _drawStadiumFloodlights(canvas, project);

    // 6. Draw Animated Pacer Beacon & Velocity Vectors
    _drawPacerRunner(canvas, project);

    // 7. Draw Stadium Grandstands (Bleacher tiers)
    _drawGrandstands(canvas, project);
  }

  void _drawInfieldGrass(
    Canvas canvas,
    Vector3D Function(double, double, double) project,
  ) {
    _infieldPath.reset();
    const steps = 32;

    // Inner edge polygon (inside lane 1)
    final rIn = _baseRadius - 1.0;
    final halfL = _straightLength / 2.0;

    // Right curve
    for (int i = 0; i <= steps; i++) {
      final theta = -math.pi / 2.0 + (math.pi * i / steps);
      final x = halfL + rIn * math.cos(theta);
      final z = rIn * math.sin(theta);
      final p = project(x, 0, z);
      if (i == 0) {
        _infieldPath.moveTo(p.x, p.y);
      } else {
        _infieldPath.lineTo(p.x, p.y);
      }
    }
    // Left curve
    for (int i = 0; i <= steps; i++) {
      final theta = math.pi / 2.0 + (math.pi * i / steps);
      final x = -halfL + rIn * math.cos(theta);
      final z = rIn * math.sin(theta);
      final p = project(x, 0, z);
      _infieldPath.lineTo(p.x, p.y);
    }
    _infieldPath.close();

    canvas.drawPath(_infieldPath, _grassPaint);
    canvas.drawPath(_infieldPath, _curbPaint);
  }

  void _drawTrackSurface(
    Canvas canvas,
    Vector3D Function(double, double, double) project,
  ) {
    // Fill the Tartan track band between rIn and rOut
    final rOut = _baseRadius + _laneCount * _laneWidth;
    final halfL = _straightLength / 2.0;
    const steps = 36;

    _outerPath.reset();
    for (int i = 0; i <= steps; i++) {
      final theta = -math.pi / 2.0 + (math.pi * i / steps);
      final x = halfL + rOut * math.cos(theta);
      final z = rOut * math.sin(theta);
      final p = project(x, 0, z);
      if (i == 0) {
        _outerPath.moveTo(p.x, p.y);
      } else {
        _outerPath.lineTo(p.x, p.y);
      }
    }
    for (int i = 0; i <= steps; i++) {
      final theta = math.pi / 2.0 + (math.pi * i / steps);
      final x = -halfL + rOut * math.cos(theta);
      final z = rOut * math.sin(theta);
      final p = project(x, 0, z);
      _outerPath.lineTo(p.x, p.y);
    }
    _outerPath.close();

    canvas.drawPath(_outerPath, _tartanPaint);
  }

  void _drawLaneLines(
    Canvas canvas,
    Vector3D Function(double, double, double) project,
  ) {
    final halfL = _straightLength / 2.0;
    const steps = 36;

    for (int lane = 0; lane <= _laneCount; lane++) {
      final r = _baseRadius + lane * _laneWidth;
      final isHighlight = lane == selectedLane || lane == selectedLane - 1;

      _lanePaint
        ..color = isHighlight
            ? const Color(0xFF00D1FA).withValues(alpha: 0.95)
            : Colors.white.withValues(alpha: 0.45)
        ..strokeWidth = isHighlight ? 1.6 : 1.0;

      _lanePath.reset();
      // Right curve
      for (int i = 0; i <= steps; i++) {
        final theta = -math.pi / 2.0 + (math.pi * i / steps);
        final x = halfL + r * math.cos(theta);
        final z = r * math.sin(theta);
        final p = project(x, 0, z);
        if (i == 0) {
          _lanePath.moveTo(p.x, p.y);
        } else {
          _lanePath.lineTo(p.x, p.y);
        }
      }
      // Top straight
      final pTopEnd = project(-halfL, 0, r);
      _lanePath.lineTo(pTopEnd.x, pTopEnd.y);

      // Left curve
      for (int i = 0; i <= steps; i++) {
        final theta = math.pi / 2.0 + (math.pi * i / steps);
        final x = -halfL + r * math.cos(theta);
        final z = r * math.sin(theta);
        final p = project(x, 0, z);
        _lanePath.lineTo(p.x, p.y);
      }
      // Bottom straight
      final pBottomEnd = project(halfL, 0, -r);
      _lanePath.lineTo(pBottomEnd.x, pBottomEnd.y);
      _lanePath.close();

      canvas.drawPath(_lanePath, _lanePaint);
    }
  }

  void _drawFinishLine(
    Canvas canvas,
    Vector3D Function(double, double, double) project,
  ) {
    final halfL = _straightLength / 2.0;
    final rIn = _baseRadius;
    final rOut = _baseRadius + _laneCount * _laneWidth;

    final pStart = project(halfL, 0, -rIn);
    final pEnd = project(halfL, 0, -rOut);

    canvas.drawLine(
      Offset(pStart.x, pStart.y),
      Offset(pEnd.x, pEnd.y),
      _finishPaint,
    );

    final pGantryTop1 = project(halfL, -35, -rIn);
    final pGantryTop2 = project(halfL, -35, -rOut);

    canvas.drawLine(
      Offset(pStart.x, pStart.y),
      Offset(pGantryTop1.x, pGantryTop1.y),
      _gantryPaint,
    );
    canvas.drawLine(
      Offset(pEnd.x, pEnd.y),
      Offset(pGantryTop2.x, pGantryTop2.y),
      _gantryPaint,
    );
    canvas.drawLine(
      Offset(pGantryTop1.x, pGantryTop1.y),
      Offset(pGantryTop2.x, pGantryTop2.y),
      _gantryPaint,
    );
  }

  void _drawStadiumFloodlights(
    Canvas canvas,
    Vector3D Function(double, double, double) project,
  ) {
    final corners = [
      (140.0, -90.0),
      (140.0, 90.0),
      (-140.0, -90.0),
      (-140.0, 90.0),
    ];

    for (final c in corners) {
      final base = project(c.$1, 0, c.$2);
      final top = project(c.$1, -55, c.$2);

      canvas.drawLine(
        Offset(base.x, base.y),
        Offset(top.x, top.y),
        _towerPaint,
      );
      canvas.drawCircle(Offset(top.x, top.y), 3.5 * zoom, _lightGlowPaint);

      _conePaint.shader =
          RadialGradient(
            colors: [
              const Color(0xFF5AC8FA).withValues(alpha: 0.12),
              Colors.transparent,
            ],
          ).createShader(
            Rect.fromCircle(center: Offset(top.x, top.y), radius: 60 * zoom),
          );
      canvas.drawCircle(Offset(top.x, top.y), 30 * zoom, _conePaint);
    }
  }

  void _drawPacerRunner(
    Canvas canvas,
    Vector3D Function(double, double, double) project,
  ) {
    final r = _baseRadius + (selectedLane - 0.5) * _laneWidth;
    final halfL = _straightLength / 2.0;
    final curveLength = math.pi * r;
    final totalPerimeter = 2 * _straightLength + 2 * curveLength;

    final currentDistance = (runnerProgress * totalPerimeter) % totalPerimeter;

    double x = 0;
    double z = 0;
    double tangentX = 1;
    double tangentZ = 0;
    bool inCurve = false;

    if (currentDistance < _straightLength) {
      final s = currentDistance;
      x = -halfL + s;
      z = -r;
      tangentX = 1;
      tangentZ = 0;
    } else if (currentDistance < _straightLength + curveLength) {
      final s = currentDistance - _straightLength;
      final theta = -math.pi / 2.0 + (s / r);
      x = halfL + r * math.cos(theta);
      z = r * math.sin(theta);
      tangentX = -math.sin(theta);
      tangentZ = math.cos(theta);
      inCurve = true;
    } else if (currentDistance < 2 * _straightLength + curveLength) {
      final s = currentDistance - (_straightLength + curveLength);
      x = halfL - s;
      z = r;
      tangentX = -1;
      tangentZ = 0;
    } else {
      final s = currentDistance - (2 * _straightLength + curveLength);
      final theta = math.pi / 2.0 + (s / r);
      x = -halfL + r * math.cos(theta);
      z = r * math.sin(theta);
      tangentX = -math.sin(theta);
      tangentZ = math.cos(theta);
      inCurve = true;
    }

    final pRunner = project(x, -6, z);

    canvas.drawCircle(
      Offset(pRunner.x, pRunner.y),
      10 * zoom,
      _beaconGlowPaint,
    );
    canvas.drawCircle(
      Offset(pRunner.x, pRunner.y),
      3.8 * zoom,
      _beaconCorePaint,
    );

    final pVelEnd = project(x + tangentX * 22, -6, z + tangentZ * 22);
    canvas.drawLine(
      Offset(pRunner.x, pRunner.y),
      Offset(pVelEnd.x, pVelEnd.y),
      _velPaint,
    );

    if (inCurve) {
      final centerX = x > 0 ? halfL : -halfL;
      final dx = centerX - x;
      final dz = -z;
      final dist = math.sqrt(dx * dx + dz * dz);
      final normDx = dx / dist;
      final normDz = dz / dist;

      final pAccelEnd = project(x + normDx * 18, -6, z + normDz * 18);
      canvas.drawLine(
        Offset(pRunner.x, pRunner.y),
        Offset(pAccelEnd.x, pAccelEnd.y),
        _accelPaint,
      );
    }
  }

  void _drawGrandstands(
    Canvas canvas,
    Vector3D Function(double, double, double) project,
  ) {
    final rBleacher1 = _baseRadius + (_laneCount + 2) * _laneWidth;
    final rBleacher2 = rBleacher1 + 14.0;
    final halfL = _straightLength / 2.0;
    const steps = 24;

    _bleacherPath1.reset();
    for (int i = 0; i <= steps; i++) {
      final theta = -math.pi / 2.0 + (math.pi * i / steps);
      final x = halfL + rBleacher1 * math.cos(theta);
      final z = rBleacher1 * math.sin(theta);
      final p = project(x, -8, z);
      if (i == 0) {
        _bleacherPath1.moveTo(p.x, p.y);
      } else {
        _bleacherPath1.lineTo(p.x, p.y);
      }
    }
    for (int i = 0; i <= steps; i++) {
      final theta = math.pi / 2.0 + (math.pi * i / steps);
      final x = -halfL + rBleacher1 * math.cos(theta);
      final z = rBleacher1 * math.sin(theta);
      final p = project(x, -8, z);
      _bleacherPath1.lineTo(p.x, p.y);
    }
    _bleacherPath1.close();
    canvas.drawPath(_bleacherPath1, _bleacherPaint);

    _bleacherPath2.reset();
    for (int i = 0; i <= steps; i++) {
      final theta = -math.pi / 2.0 + (math.pi * i / steps);
      final x = halfL + rBleacher2 * math.cos(theta);
      final z = rBleacher2 * math.sin(theta);
      final p = project(x, -16, z);
      if (i == 0) {
        _bleacherPath2.moveTo(p.x, p.y);
      } else {
        _bleacherPath2.lineTo(p.x, p.y);
      }
    }
    for (int i = 0; i <= steps; i++) {
      final theta = math.pi / 2.0 + (math.pi * i / steps);
      final x = -halfL + rBleacher2 * math.cos(theta);
      final z = rBleacher2 * math.sin(theta);
      final p = project(x, -16, z);
      _bleacherPath2.lineTo(p.x, p.y);
    }
    _bleacherPath2.close();
    canvas.drawPath(_bleacherPath2, _bleacherPaint);
  }

  @override
  bool shouldRepaint(covariant _StadiumTrackPainter oldDelegate) {
    return oldDelegate.pitch != pitch ||
        oldDelegate.yaw != yaw ||
        oldDelegate.zoom != zoom ||
        oldDelegate.selectedLane != selectedLane ||
        oldDelegate.runnerProgress != runnerProgress ||
        oldDelegate.selectedPreset != selectedPreset;
  }
}
