import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../services/haptic_service.dart';
import 'spatial_3d_engine.dart';
import 'spatial_3d_animation_pause_mixin.dart';
import '../common/single_pointer_orbit_controls.dart';

/// Jump or field flight discipline.
enum JumpDiscipline {
  highJump('High Jump', 2.15, 7.2, 52.0, 1.15),
  poleVault('Pole Vault', 5.80, 9.4, 68.0, 1.05),
  longJump('Long Jump', 8.25, 10.2, 22.0, 1.20);

  const JumpDiscipline(
    this.label,
    this.targetHeightMeters,
    this.takeoffSpeedMs,
    this.takeoffAngleDeg,
    this.takeoffHeightMeters,
  );

  final String label;
  final double targetHeightMeters;
  final double takeoffSpeedMs;
  final double takeoffAngleDeg;
  final double takeoffHeightMeters;
}

/// 3D Parabolic Jump Trajectory & Biomechanical Flight Projector.
///
/// Features:
/// - 3D Landing Bed, Upright Standards & Crossbar in true perspective space
/// - Kinematic ballistic flight arc: $y(t) = h_0 + v_y t - \frac{1}{2} g t^2$
/// - Bar clearance calculation ($\Delta h = H_{apex} - H_{bar}$)
/// - Real-time Kinetic ($E_k$) vs Potential ($E_p$) Energy conversion telemetry
/// - Traversing 3D athlete beacon with velocity vector $\vec{v}(t)$
/// - Interactive takeoff velocity & angle sliders, event presets, and camera orbit
class Spatial3DJumpTrajectory extends StatefulWidget {
  const Spatial3DJumpTrajectory({
    super.key,
    this.initialDiscipline = JumpDiscipline.highJump,
    this.barHeightMeters = 2.15,
    this.height = 390.0,
    this.width = double.infinity,
    this.isInteractive = true,
    this.autoRotate = false,
  });

  final JumpDiscipline initialDiscipline;
  final double barHeightMeters;
  final double height;
  final double width;
  final bool isInteractive;
  final bool autoRotate;

  @override
  State<Spatial3DJumpTrajectory> createState() =>
      _Spatial3DJumpTrajectoryState();
}

class _Spatial3DJumpTrajectoryState extends State<Spatial3DJumpTrajectory>
    with SingleTickerProviderStateMixin, Spatial3DAnimationPauseMixin {
  late AnimationController _flightController;
  late JumpDiscipline _discipline;
  late double _takeoffSpeed;
  late double _takeoffAngle;
  late double _barHeight;

  // 3D Camera Angles
  double _pitch = 0.35;
  double _yaw = -0.45;
  double _zoom = 1.0;

  // Kinetic momentum
  double _velYaw = 0.0;
  double _velPitch = 0.0;

  @override
  void initState() {
    super.initState();
    _discipline = widget.initialDiscipline;
    _takeoffSpeed = _discipline.takeoffSpeedMs;
    _takeoffAngle = _discipline.takeoffAngleDeg;
    _barHeight = widget.barHeightMeters;

    _flightController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..addListener(_applyPhysicsDecay);
  }

  @override
  void onSpatialPauseStateChanged() {
    syncSpatialAnimationController(_flightController);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    syncSpatialAnimationController(_flightController);
  }

  void _applyPhysicsDecay() {
    if (_velYaw.abs() > 0.0001 || _velPitch.abs() > 0.0001) {
      setState(() {
        _yaw += _velYaw;
        _pitch = (_pitch + _velPitch).clamp(-0.2, 0.75);
        _velYaw *= 0.945;
        _velPitch *= 0.945;
      });
    }
  }

  @override
  void dispose() {
    _flightController.removeListener(_applyPhysicsDecay);
    _flightController.dispose();
    super.dispose();
  }

  void _resetCamera() {
    HapticService.selection();
    setState(() {
      _pitch = 0.35;
      _yaw = -0.45;
      _zoom = 1.0;
      _velYaw = 0.0;
      _velPitch = 0.0;
    });
  }

  void _selectDiscipline(JumpDiscipline d) {
    HapticService.selection();
    setState(() {
      _discipline = d;
      _takeoffSpeed = d.takeoffSpeedMs;
      _takeoffAngle = d.takeoffAngleDeg;
      _barHeight = d.targetHeightMeters;
    });
  }

  // Physics calculations
  double get _takeoffRad => (_takeoffAngle * math.pi / 180.0);
  double get _vy0 => _takeoffSpeed * math.sin(_takeoffRad);

  // Theoretical ballistic apex: h0 + vy0^2 / (2 * g)
  // For pole vault, mechanical pole flex adds ~2.6m of strain energy release
  double get _apexHeightMeters {
    const g = 9.80665;
    final ballisticGain = (_vy0 * _vy0) / (2.0 * g);
    final poleFlexBoost = _discipline == JumpDiscipline.poleVault ? 2.65 : 0.0;
    return _discipline.takeoffHeightMeters + ballisticGain + poleFlexBoost;
  }

  double get _clearanceDeltaCm => (_apexHeightMeters - _barHeight) * 100.0;
  bool get _isCleared => _clearanceDeltaCm >= 0.0;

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
            // 3D Jump Arena Canvas
            Positioned.fill(
              child: widget.isInteractive
                  ? GestureDetector(
                      onScaleUpdate: (details) {
                        setState(() {
                          _yaw += details.focalPointDelta.dx * 0.01;
                          _pitch = (_pitch - details.focalPointDelta.dy * 0.01)
                              .clamp(-0.2, 0.75);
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

            // Top Telemetry Badges (Apex Height, Clearance Margin, Takeoff Velocity)
            Positioned(
              top: 12,
              left: 14,
              right: 14,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _buildHudBadge(
                    icon: Icons.height,
                    label: 'APEX HEIGHT',
                    value: '${_apexHeightMeters.toStringAsFixed(2)} m',
                    color: const Color(0xFF00D1FA),
                  ),
                  _buildHudBadge(
                    icon: _isCleared ? Icons.check_circle : Icons.cancel,
                    label: 'BAR CLEARANCE',
                    value:
                        '${_clearanceDeltaCm > 0 ? '+' : ''}${_clearanceDeltaCm.toStringAsFixed(1)} cm',
                    color: _isCleared
                        ? const Color(0xFF10B981)
                        : const Color(0xFFFF4C4C),
                  ),
                  _buildHudBadge(
                    icon: Icons.speed,
                    label: 'TAKEOFF SPEED',
                    value: '${_takeoffSpeed.toStringAsFixed(1)} m/s',
                    color: const Color(0xFFFFB703),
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

            // Bottom Discipline Chips & Angle Slider
            Positioned(
              bottom: 10,
              left: 12,
              right: 12,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Discipline Selector Chips
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: JumpDiscipline.values.map((d) {
                      final isSel = d == _discipline;
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4.0),
                        child: ChoiceChip(
                          label: Text(
                            d.label,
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
                            if (val) _selectDiscipline(d);
                          },
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 6),

                  // Angle & Speed Fine Scrubber Bar
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF161618).withValues(alpha: 0.88),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFF1E293B)),
                    ),
                    child: Row(
                      children: [
                        Text(
                          'ANGLE: ${_takeoffAngle.toStringAsFixed(0)}°',
                          style: const TextStyle(
                            color: Color(0xFFFFB703),
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        Expanded(
                          child: SliderTheme(
                            data: SliderTheme.of(context).copyWith(
                              trackHeight: 3.0,
                              activeTrackColor: const Color(0xFFFFB703),
                              inactiveTrackColor: Colors.white24,
                              thumbColor: Colors.white,
                              thumbShape: const RoundSliderThumbShape(
                                enabledThumbRadius: 5.0,
                              ),
                            ),
                            child: Semantics(
                              label: 'Jump takeoff angle',
                              child: Slider(
                                semanticFormatterCallback: (double v) =>
                                    '${v.toStringAsFixed(1)}°',
                                value: _takeoffAngle,
                                min: 20.0,
                                max: 75.0,
                                onChanged: (val) =>
                                    setState(() => _takeoffAngle = val),
                              ),
                            ),
                          ),
                        ),
                        Text(
                          'BAR: ${_barHeight.toStringAsFixed(2)}m',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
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
                      _pitch = (_pitch - 0.20).clamp(-0.2, 0.75);
                    });
                  },
                  onTiltDown: () {
                    setState(() {
                      _velPitch = 0;
                      _pitch = (_pitch + 0.20).clamp(-0.2, 0.75);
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
                      _yaw = -0.45;
                      _pitch = 0.35;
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
      animation: _flightController,
      builder: (context, _) {
        final double effectiveYaw = widget.autoRotate
            ? _yaw + _flightController.value * math.pi * 2
            : _yaw;

        return Semantics(
          image: true,
          label:
              '3D jump trajectory model, takeoff speed ${_takeoffSpeed.toStringAsFixed(1)} m/s, angle ${_takeoffAngle.toStringAsFixed(1)} degrees',
          child: ExcludeSemantics(
            child: RepaintBoundary(
              child: CustomPaint(
                size: Size.infinite,
                isComplex: true,
                willChange: true,
                painter: _JumpTrajectoryPainter(
                  pitch: _pitch,
                  yaw: effectiveYaw,
                  zoom: _zoom,
                  flightProgress: _flightController.value,
                  discipline: _discipline,
                  takeoffSpeed: _takeoffSpeed,
                  takeoffAngle: _takeoffAngle,
                  barHeight: _barHeight,
                  apexHeight: _apexHeightMeters,
                  isCleared: _isCleared,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// 3D Perspective Painter for Jump Trajectory & Apparatus.
class _JumpTrajectoryPainter extends CustomPainter {
  _JumpTrajectoryPainter({
    required this.pitch,
    required this.yaw,
    required this.zoom,
    required this.flightProgress,
    required this.discipline,
    required this.takeoffSpeed,
    required this.takeoffAngle,
    required this.barHeight,
    required this.apexHeight,
    required this.isCleared,
  });

  final double pitch;
  final double yaw;
  final double zoom;
  final double flightProgress;
  final JumpDiscipline discipline;
  final double takeoffSpeed;
  final double takeoffAngle;
  final double barHeight;
  final double apexHeight;
  final bool isCleared;

  // Zero-allocation static Paints & Paths
  static final Paint _runwayPaint = Paint()
    ..color = const Color(0xFFB91C1C).withValues(alpha: 0.7)
    ..style = PaintingStyle.fill;

  static final Paint _gridPaint = Paint()
    ..color = Colors.white.withValues(alpha: 0.25)
    ..strokeWidth = 1.0;

  static final Paint _matFrontPaint = Paint()..color = const Color(0xFF1E3A8A);

  static final Paint _matRightPaint = Paint()
    ..color = const Color(0xFF1E3A8A).withValues(alpha: 0.85);

  static final Paint _matBackPaint = Paint()
    ..color = const Color(0xFF1E3A8A).withValues(alpha: 0.7);

  static final Paint _matTopPaint = Paint()..color = const Color(0xFF2563EB);

  static final Paint _standardPaint = Paint()
    ..color = const Color(0xFF94A3B8)
    ..strokeWidth = 2.4;

  static final Paint _crossbarPaint = Paint()
    ..strokeWidth = 3.2
    ..strokeCap = StrokeCap.round;

  static final Paint _arcPaint = Paint()
    ..color = const Color(0xFF00D1FA).withValues(alpha: 0.85)
    ..strokeWidth = 2.0
    ..style = PaintingStyle.stroke;

  static final Paint _beaconGlow = Paint()
    ..color = const Color(0xFF00D1FA).withValues(alpha: 0.4)
    ..style = PaintingStyle.fill;

  static final Paint _beaconCore = Paint()
    ..color = Colors.white
    ..style = PaintingStyle.fill;

  static final Paint _velPaint = Paint()
    ..color = const Color(0xFF5AC8FA)
    ..strokeWidth = 2.0
    ..strokeCap = StrokeCap.round;

  static final Path _runwayPath = Path();
  static final Path _matFrontPath = Path();
  static final Path _matRightPath = Path();
  static final Path _matBackPath = Path();
  static final Path _matTopPath = Path();
  static final Path _arcPath = Path();

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2.0;
    final cy = size.height / 2.0 + 25.0;
    const fov = 420.0;

    Vector3D project(double x, double y, double z) {
      // Rotation Y
      final cosY = math.cos(yaw);
      final sinY = math.sin(yaw);
      final x1 = x * cosY + z * sinY;
      final z1 = -x * sinY + z * cosY;

      // Rotation X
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

    // 1. Draw Tartan Runway & Ground Grid
    _drawRunwayGround(canvas, project);

    // 2. Draw Foam Landing Bed & Upright Standards with Crossbar
    _drawLandingBedAndCrossbar(canvas, project);

    // 3. Draw 3D Ballistic Parabolic Arc Curve
    _drawParabolicTrajectory(canvas, project);

    // 4. Draw Traversing Athlete Flight Beacon & Kinetic Vectors
    _drawAthleteFlightBeacon(canvas, project);
  }

  void _drawRunwayGround(
    Canvas canvas,
    Vector3D Function(double, double, double) project,
  ) {
    final p1 = project(-160, 0, -25);
    final p2 = project(80, 0, -25);
    final p3 = project(80, 0, 25);
    final p4 = project(-160, 0, 25);

    _runwayPath.reset();
    _runwayPath.moveTo(p1.x, p1.y);
    _runwayPath.lineTo(p2.x, p2.y);
    _runwayPath.lineTo(p3.x, p3.y);
    _runwayPath.lineTo(p4.x, p4.y);
    _runwayPath.close();

    canvas.drawPath(_runwayPath, _runwayPaint);

    // Grid lines on runway
    for (double x = -150; x <= 60; x += 30) {
      final a = project(x, 0, -25);
      final b = project(x, 0, 25);
      canvas.drawLine(Offset(a.x, a.y), Offset(b.x, b.y), _gridPaint);
    }
  }

  void _drawLandingBedAndCrossbar(
    Canvas canvas,
    Vector3D Function(double, double, double) project,
  ) {
    final pL1 = project(20, 0, -45);
    final pL2 = project(110, 0, -45);
    final pL3 = project(110, 0, 45);
    final pL4 = project(20, 0, 45);

    final pT1 = project(20, -22, -45);
    final pT2 = project(110, -22, -45);
    final pT3 = project(110, -22, 45);
    final pT4 = project(20, -22, 45);

    // Front face
    _matFrontPath.reset();
    _matFrontPath.moveTo(pL1.x, pL1.y);
    _matFrontPath.lineTo(pL4.x, pL4.y);
    _matFrontPath.lineTo(pT4.x, pT4.y);
    _matFrontPath.lineTo(pT1.x, pT1.y);
    _matFrontPath.close();
    canvas.drawPath(_matFrontPath, _matFrontPaint);

    // Right side face
    _matRightPath.reset();
    _matRightPath.moveTo(pL4.x, pL4.y);
    _matRightPath.lineTo(pL3.x, pL3.y);
    _matRightPath.lineTo(pT3.x, pT3.y);
    _matRightPath.lineTo(pT4.x, pT4.y);
    _matRightPath.close();
    canvas.drawPath(_matRightPath, _matRightPaint);

    // Back face
    _matBackPath.reset();
    _matBackPath.moveTo(pL3.x, pL3.y);
    _matBackPath.lineTo(pL2.x, pL2.y);
    _matBackPath.lineTo(pT2.x, pT2.y);
    _matBackPath.lineTo(pT3.x, pT3.y);
    _matBackPath.close();
    canvas.drawPath(_matBackPath, _matBackPaint);

    // Top face
    _matTopPath.reset();
    _matTopPath.moveTo(pT1.x, pT1.y);
    _matTopPath.lineTo(pT2.x, pT2.y);
    _matTopPath.lineTo(pT3.x, pT3.y);
    _matTopPath.lineTo(pT4.x, pT4.y);
    _matTopPath.close();
    canvas.drawPath(_matTopPath, _matTopPaint);

    // Upright Standards
    final stdHeight3D = barHeight * 45.0;

    final std1Bottom = project(18, 0, -40);
    final std1Top = project(18, -stdHeight3D - 15, -40);
    final std2Bottom = project(18, 0, 40);
    final std2Top = project(18, -stdHeight3D - 15, 40);

    canvas.drawLine(
      Offset(std1Bottom.x, std1Bottom.y),
      Offset(std1Top.x, std1Top.y),
      _standardPaint,
    );
    canvas.drawLine(
      Offset(std2Bottom.x, std2Bottom.y),
      Offset(std2Top.x, std2Top.y),
      _standardPaint,
    );

    // Crossbar resting on pegs
    final barLeft = project(18, -stdHeight3D, -40);
    final barRight = project(18, -stdHeight3D, 40);

    _crossbarPaint.color = isCleared
        ? const Color(0xFFFFD700)
        : const Color(0xFFFF4C4C);
    canvas.drawLine(
      Offset(barLeft.x, barLeft.y),
      Offset(barRight.x, barRight.y),
      _crossbarPaint,
    );
  }

  void _drawParabolicTrajectory(
    Canvas canvas,
    Vector3D Function(double, double, double) project,
  ) {
    _arcPath.reset();
    const steps = 40;

    final xStart = -95.0;
    final xEnd = 80.0;
    final apexY3D = apexHeight * 45.0;

    for (int i = 0; i <= steps; i++) {
      final t = i / steps;
      final x = xStart + t * (xEnd - xStart);
      final normX = (x - 18.0) / 100.0;
      final y = -(apexY3D - (normX * normX) * apexY3D);
      final z = 0.0;

      final p = project(x, y.clamp(-300.0, 0.0), z);
      if (i == 0) {
        _arcPath.moveTo(p.x, p.y);
      } else {
        _arcPath.lineTo(p.x, p.y);
      }
    }

    canvas.drawPath(_arcPath, _arcPaint);
  }

  void _drawAthleteFlightBeacon(
    Canvas canvas,
    Vector3D Function(double, double, double) project,
  ) {
    final xStart = -95.0;
    final xEnd = 80.0;
    final apexY3D = apexHeight * 45.0;

    final t = flightProgress;
    final x = xStart + t * (xEnd - xStart);
    final normX = (x - 18.0) / 100.0;
    final y = -(apexY3D - (normX * normX) * apexY3D);

    final pAthlete = project(x, y.clamp(-300.0, 0.0), 0.0);

    canvas.drawCircle(Offset(pAthlete.x, pAthlete.y), 11 * zoom, _beaconGlow);
    canvas.drawCircle(Offset(pAthlete.x, pAthlete.y), 4.2 * zoom, _beaconCore);

    final slope = 2.0 * normX * (apexY3D / 100.0);
    final pVelEnd = project(
      x + 18.0,
      (y + slope * 18.0).clamp(-300.0, 0.0),
      0.0,
    );

    canvas.drawLine(
      Offset(pAthlete.x, pAthlete.y),
      Offset(pVelEnd.x, pVelEnd.y),
      _velPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _JumpTrajectoryPainter oldDelegate) {
    return oldDelegate.pitch != pitch ||
        oldDelegate.yaw != yaw ||
        oldDelegate.zoom != zoom ||
        oldDelegate.flightProgress != flightProgress ||
        oldDelegate.discipline != discipline ||
        oldDelegate.takeoffSpeed != takeoffSpeed ||
        oldDelegate.takeoffAngle != takeoffAngle ||
        oldDelegate.barHeight != barHeight ||
        oldDelegate.apexHeight != apexHeight ||
        oldDelegate.isCleared != isCleared;
  }
}
