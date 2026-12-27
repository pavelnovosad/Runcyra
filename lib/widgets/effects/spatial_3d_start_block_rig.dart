import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../services/haptic_service.dart';
import 'spatial_3d_engine.dart';
import 'spatial_3d_animation_pause_mixin.dart';
import '../common/single_pointer_orbit_controls.dart';

/// Sprint block launch state simulation.
enum BlockLaunchState { ready, set, launched }

/// 3D Olympic Sprint Starting Blocks & Reaction Launch Rig.
///
/// Features adjustable pedal angles, load cell force vector visualization,
/// exit impulse trajectory, and interactive "TEST LAUNCH" reaction test.
class Spatial3DStartBlockRig extends StatefulWidget {
  const Spatial3DStartBlockRig({
    super.key,
    this.frontAngleDeg = 48.0,
    this.rearAngleDeg = 65.0,
    this.height = 380.0,
    this.width = double.infinity,
    this.isInteractive = true,
    this.onLaunchCompleted,
  });

  final double frontAngleDeg;
  final double rearAngleDeg;
  final double height;
  final double width;
  final bool isInteractive;
  final ValueChanged<double>? onLaunchCompleted;

  @override
  State<Spatial3DStartBlockRig> createState() => _Spatial3DStartBlockRigState();
}

class _Spatial3DStartBlockRigState extends State<Spatial3DStartBlockRig>
    with TickerProviderStateMixin, Spatial3DAnimationPauseMixin {
  late AnimationController _launchController;
  late AnimationController _momentumTicker;

  // 3D Camera Angles & Kinetic Momentum Physics
  double _pitch = 0.42;
  double _yaw = -0.45;
  double _zoom = 1.0;
  double _baseZoom = 1.0;
  double _velYaw = 0.0;
  double _velPitch = 0.0;
  bool _isDragging = false;

  // Live state
  late double _frontAngle;
  late double _rearAngle;
  BlockLaunchState _launchState = BlockLaunchState.ready;
  double _reactionTimeSeconds = 0.128; // Default elite Olympic reaction time

  @override
  void initState() {
    super.initState();
    _frontAngle = widget.frontAngleDeg;
    _rearAngle = widget.rearAngleDeg;

    _launchController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );

    _momentumTicker = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    )..addListener(_onMomentumTick);
  }

  @override
  void onSpatialPauseStateChanged() {
    syncSpatialAnimationController(_momentumTicker);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    syncSpatialAnimationController(_momentumTicker);
  }

  void _onMomentumTick() {
    if (!_isDragging && (_velYaw.abs() > 0.0001 || _velPitch.abs() > 0.0001)) {
      setState(() {
        _yaw += _velYaw;
        _pitch = (_pitch - _velPitch).clamp(-0.1, 0.8);
        _velYaw *= 0.945;
        _velPitch *= 0.945;
      });
    }
  }

  Timer? _setTimer;
  Timer? _resetTimer;

  @override
  void dispose() {
    _setTimer?.cancel();
    _resetTimer?.cancel();
    _launchController.dispose();
    _momentumTicker.dispose();
    super.dispose();
  }

  void _triggerLaunchSimulation() {
    if (_launchState != BlockLaunchState.ready) return;

    HapticService.medium();
    setState(() => _launchState = BlockLaunchState.set);

    _setTimer?.cancel();
    _setTimer = Timer(const Duration(milliseconds: 900), () {
      if (!mounted) return;

      // Gun fire
      HapticService.heavy();
      // Simulate slight natural variance around 0.120 - 0.145s
      final randomRxn = 0.118 + (math.Random().nextDouble() * 0.035);

      setState(() {
        _launchState = BlockLaunchState.launched;
        _reactionTimeSeconds = randomRxn;
      });

      _launchController.forward(from: 0.0).then((_) {
        if (!mounted) return;
        widget.onLaunchCompleted?.call(_reactionTimeSeconds);
        _resetTimer?.cancel();
        _resetTimer = Timer(const Duration(milliseconds: 1800), () {
          if (mounted) {
            setState(() => _launchState = BlockLaunchState.ready);
          }
        });
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    // Biomechanical force calculations based on pedal angles
    final frontForce = (980 + (_frontAngle - 40) * 12).round();
    final rearForce = (620 + (_rearAngle - 55) * 8).round();
    final exitAngle = ((_frontAngle + _rearAngle) / 2.5).round();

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
            // 3D Canvas
            Positioned.fill(
              child: widget.isInteractive
                  ? GestureDetector(
                      onScaleStart: (details) {
                        _baseZoom = _zoom;
                        _isDragging = true;
                        _velYaw = 0.0;
                        _velPitch = 0.0;
                      },
                      onScaleUpdate: (details) {
                        setState(() {
                          if (details.pointerCount > 1) {
                            _zoom = (_baseZoom * details.scale).clamp(0.7, 1.8);
                          } else {
                            final double dyaw =
                                details.focalPointDelta.dx * 0.01;
                            final double dpitch =
                                details.focalPointDelta.dy * 0.01;
                            _yaw += dyaw;
                            _pitch = (_pitch - dpitch).clamp(-0.1, 0.8);
                            _velYaw = dyaw * 0.5;
                            _velPitch = dpitch * 0.5;
                          }
                        });
                      },
                      onScaleEnd: (details) {
                        _isDragging = false;
                        final v = details.velocity.pixelsPerSecond;
                        if (v.distanceSquared > 100) {
                          _velYaw = (v.dx * 0.00003).clamp(-0.04, 0.04);
                          _velPitch = (v.dy * 0.00003).clamp(-0.03, 0.03);
                        }
                      },
                      child: _buildCanvas(),
                    )
                  : _buildCanvas(),
            ),

            // Top Telemetry Badges
            Positioned(
              top: 12,
              left: 14,
              right: 14,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _buildHudBadge(
                    icon: Icons.timer,
                    label: 'REACTION TIME',
                    value: '${_reactionTimeSeconds.toStringAsFixed(3)} s',
                    color: _reactionTimeSeconds < 0.135
                        ? const Color(0xFF10B981)
                        : const Color(0xFFF59E0B),
                  ),
                  _buildHudBadge(
                    icon: Icons.compress,
                    label: 'LOAD CELLS (F / R)',
                    value: '$frontForce / $rearForce N',
                    color: const Color(0xFF00D1FA),
                  ),
                  _buildHudBadge(
                    icon: Icons.arrow_outward,
                    label: 'EXIT ANGLE',
                    value: '$exitAngle°',
                    color: const Color(0xFFFFB703),
                  ),
                ],
              ),
            ),

            // Gun Flash Overlay (On launch)
            if (_launchState == BlockLaunchState.launched &&
                _launchController.value < 0.15)
              Positioned.fill(
                child: IgnorePointer(
                  child: Container(
                    color: Colors.white.withValues(
                      alpha: 0.45 * (1.0 - _launchController.value / 0.15),
                    ),
                  ),
                ),
              ),

            // Bottom Launch & Angle Control Bar
            Positioned(
              bottom: 10,
              left: 14,
              right: 14,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Launch Trigger Button
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _launchState == BlockLaunchState.ready
                          ? _triggerLaunchSimulation
                          : null,
                      icon: Icon(
                        _launchState == BlockLaunchState.ready
                            ? Icons.flash_on
                            : _launchState == BlockLaunchState.set
                            ? Icons.hourglass_top
                            : Icons.check_circle_outline,
                        size: 16,
                      ),
                      label: Text(
                        _launchState == BlockLaunchState.ready
                            ? 'TEST SPRINT LAUNCH (SIMULATION)'
                            : _launchState == BlockLaunchState.set
                            ? 'SET... (READY TO FIRE)'
                            : 'LAUNCHED: ${_reactionTimeSeconds.toStringAsFixed(3)}s',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.6,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _launchState == BlockLaunchState.ready
                            ? const Color(0xFF00D1FA)
                            : const Color(0xFFF59E0B),
                        foregroundColor: const Color(0xFF070B18),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),

                  // Front & Rear Pedal Angle Sliders
                  Row(
                    children: [
                      Text(
                        'Front: ${_frontAngle.toStringAsFixed(0)}°',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Expanded(
                        child: SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            trackHeight: 2.5,
                            activeTrackColor: const Color(0xFF00D1FA),
                            thumbShape: const RoundSliderThumbShape(
                              enabledThumbRadius: 4.5,
                            ),
                          ),
                          child: Semantics(
                            label: 'Front block angle',
                            child: Slider(
                              semanticFormatterCallback: (double v) =>
                                  '${v.toStringAsFixed(1)}°',
                              value: _frontAngle,
                              min: 40.0,
                              max: 60.0,
                              onChanged: _launchState == BlockLaunchState.ready
                                  ? (v) => setState(() => _frontAngle = v)
                                  : null,
                            ),
                          ),
                        ),
                      ),
                      Text(
                        'Rear: ${_rearAngle.toStringAsFixed(0)}°',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Expanded(
                        child: SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            trackHeight: 2.5,
                            activeTrackColor: const Color(0xFFFFB703),
                            thumbShape: const RoundSliderThumbShape(
                              enabledThumbRadius: 4.5,
                            ),
                          ),
                          child: Semantics(
                            label: 'Rear block angle',
                            child: Slider(
                              semanticFormatterCallback: (double v) =>
                                  '${v.toStringAsFixed(1)}°',
                              value: _rearAngle,
                              min: 55.0,
                              max: 75.0,
                              onChanged: _launchState == BlockLaunchState.ready
                                  ? (v) => setState(() => _rearAngle = v)
                                  : null,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Reset Camera
            Positioned(
              bottom: 60,
              right: 12,
              child: IconButton(
                tooltip: 'Reset View',
                icon: const Icon(
                  Icons.refresh_rounded,
                  color: Colors.white54,
                  size: 20,
                ),
                onPressed: () {
                  HapticService.light();
                  setState(() {
                    _pitch = 0.42;
                    _yaw = -0.45;
                    _zoom = 1.0;
                  });
                },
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
                      _pitch = (_pitch - 0.20).clamp(-0.1, 0.8);
                    });
                  },
                  onTiltDown: () {
                    setState(() {
                      _velPitch = 0;
                      _pitch = (_pitch + 0.20).clamp(-0.1, 0.8);
                    });
                  },
                  onZoomIn: () {
                    setState(() => _zoom = (_zoom + 0.2).clamp(0.7, 1.8));
                  },
                  onZoomOut: () {
                    setState(() => _zoom = (_zoom - 0.2).clamp(0.7, 1.8));
                  },
                  onReset: () {
                    setState(() {
                      _yaw = -0.45;
                      _pitch = 0.42;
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

  Widget _buildCanvas() {
    return AnimatedBuilder(
      animation: Listenable.merge([_launchController, _momentumTicker]),
      builder: (context, _) {
        return Semantics(
          image: true,
          label:
              '3D starting block rig model, front angle ${_frontAngle.round()} degrees, rear angle ${_rearAngle.round()} degrees',
          child: ExcludeSemantics(
            child: RepaintBoundary(
              child: CustomPaint(
                isComplex: true,
                willChange: true,
                painter: _StartBlockRig3DPainter(
                  pitch: _pitch,
                  yaw: _yaw,
                  zoom: _zoom,
                  frontAngle: _frontAngle,
                  rearAngle: _rearAngle,
                  launchState: _launchState,
                  launchProgress: _launchController.value,
                ),
                child: const SizedBox.expand(),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildHudBadge({
    required IconData icon,
    required String label,
    required String value,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF0D1527).withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 12, color: color),
              const SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(
                  color: color,
                  fontSize: 8.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.4,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

/// 3D custom painter for starting blocks, track lines, and launch impulse arrow.
class _StartBlockRig3DPainter extends CustomPainter {
  _StartBlockRig3DPainter({
    required this.pitch,
    required this.yaw,
    required this.zoom,
    required this.frontAngle,
    required this.rearAngle,
    required this.launchState,
    required this.launchProgress,
  });

  final double pitch;
  final double yaw;
  final double zoom;
  final double frontAngle;
  final double rearAngle;
  final BlockLaunchState launchState;
  final double launchProgress;

  static final Path _floorPath = Path();
  static final Paint _floorPaint = Paint()
    ..color = const Color(0xFF1E293B).withValues(alpha: 0.65);

  static final Paint _lanePaint = Paint()
    ..color = Colors.white.withValues(alpha: 0.4)
    ..strokeWidth = 1.2;

  static final Paint _startLinePaint = Paint()
    ..color = Colors.white
    ..strokeWidth = 3.5;

  static final Path _railPath = Path();
  static final Paint _railPaint = Paint()
    ..color = const Color(0xFF64748B)
    ..style = PaintingStyle.fill;
  static final Paint _railEdge = Paint()
    ..color = const Color(0xFF94A3B8)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.0;

  static final Path _pedalPath = Path();
  static final Paint _pedalPaint = Paint()..style = PaintingStyle.fill;
  static final Paint _borderPaint = Paint()
    ..color = Colors.white.withValues(alpha: 0.8)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.2;
  static final Paint _sensorPaint = Paint()..color = Colors.white;

  static final Paint _impulsePaint = Paint()
    ..color = const Color(0xFF00D1FA)
    ..strokeWidth = 3.5
    ..strokeCap = StrokeCap.round;

  static final Paint _glowPaint = Paint()
    ..color = const Color(0xFF00D1FA).withValues(alpha: 0.6);

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2 + 15;
    const fov = 460.0;
    const cameraDist = 500.0;

    // 3D Projection
    Offset project(Vector3D v) {
      final cosY = math.cos(yaw);
      final sinY = math.sin(yaw);
      final cosP = math.cos(pitch);
      final sinP = math.sin(pitch);

      final rx = v.x * cosY - v.y * sinY;
      final ry = v.x * sinY + v.y * cosY;

      final rz = ry * sinP + v.z * cosP;
      final camY = ry * cosP - v.z * sinP;

      final zTotal = cameraDist - camY;
      final factor = (fov / (zTotal <= 10 ? 10 : zTotal)) * zoom;

      return Offset(cx + rx * factor, cy - rz * factor);
    }

    // 1. Draw Tartan Track Floor & Start Line
    _drawTrackSurface(canvas, project);

    // 2. Draw Center Spine Rail
    _drawCenterRail(canvas, project);

    // 3. Draw Front Pedal
    _drawPedal(
      canvas: canvas,
      project: project,
      posX: 25, // Distance behind start line
      lateralOffset: 16,
      angleDeg: frontAngle,
      color: const Color(0xFF00D1FA),
      isFront: true,
    );

    // 4. Draw Rear Pedal
    _drawPedal(
      canvas: canvas,
      project: project,
      posX: -55,
      lateralOffset: -16,
      angleDeg: rearAngle,
      color: const Color(0xFFFFB703),
      isFront: false,
    );

    // 5. Draw Animated Launch Vector Arrow (When fired)
    if (launchState == BlockLaunchState.launched) {
      _drawLaunchImpulse(canvas, project);
    }
  }

  void _drawTrackSurface(Canvas canvas, Offset Function(Vector3D) project) {
    // Tartan red surface
    final p1 = project(const Vector3D(120, -70, 0));
    final p2 = project(const Vector3D(-120, -70, 0));
    final p3 = project(const Vector3D(-120, 70, 0));
    final p4 = project(const Vector3D(120, 70, 0));

    _floorPath
      ..reset()
      ..moveTo(p1.dx, p1.dy)
      ..lineTo(p2.dx, p2.dy)
      ..lineTo(p3.dx, p3.dy)
      ..lineTo(p4.dx, p4.dy)
      ..close();

    canvas.drawPath(_floorPath, _floorPaint);

    // Lane boundaries
    canvas.drawLine(
      project(const Vector3D(120, -60, 0)),
      project(const Vector3D(-120, -60, 0)),
      _lanePaint,
    );
    canvas.drawLine(
      project(const Vector3D(120, 60, 0)),
      project(const Vector3D(-120, 60, 0)),
      _lanePaint,
    );

    // White Start Line (at X = 80)
    canvas.drawLine(
      project(const Vector3D(80, -60, 0)),
      project(const Vector3D(80, 60, 0)),
      _startLinePaint,
    );
  }

  void _drawCenterRail(Canvas canvas, Offset Function(Vector3D) project) {
    // Extruded aluminum spine rail along X [-80, 60]
    final pL1 = project(const Vector3D(60, -7, 4));
    final pR1 = project(const Vector3D(60, 7, 4));
    final pR2 = project(const Vector3D(-80, 7, 4));
    final pL2 = project(const Vector3D(-80, -7, 4));

    _railPath
      ..reset()
      ..moveTo(pL1.dx, pL1.dy)
      ..lineTo(pR1.dx, pR1.dy)
      ..lineTo(pR2.dx, pR2.dy)
      ..lineTo(pL2.dx, pL2.dy)
      ..close();

    canvas.drawPath(_railPath, _railPaint);
    canvas.drawPath(_railPath, _railEdge);
  }

  void _drawPedal({
    required Canvas canvas,
    required Offset Function(Vector3D) project,
    required double posX,
    required double lateralOffset,
    required double angleDeg,
    required Color color,
    required bool isFront,
  }) {
    final angleRad = angleDeg * math.pi / 180.0;
    const pedalLen = 32.0;
    const pedalWidth = 14.0;

    final dx = math.cos(angleRad) * pedalLen;
    final dz = math.sin(angleRad) * pedalLen;

    final pBaseL = project(Vector3D(posX, lateralOffset - pedalWidth / 2, 4));
    final pBaseR = project(Vector3D(posX, lateralOffset + pedalWidth / 2, 4));
    final pTopR = project(
      Vector3D(posX + dx, lateralOffset + pedalWidth / 2, 4 + dz),
    );
    final pTopL = project(
      Vector3D(posX + dx, lateralOffset - pedalWidth / 2, 4 + dz),
    );

    _pedalPath
      ..reset()
      ..moveTo(pBaseL.dx, pBaseL.dy)
      ..lineTo(pBaseR.dx, pBaseR.dy)
      ..lineTo(pTopR.dx, pTopR.dy)
      ..lineTo(pTopL.dx, pTopL.dy)
      ..close();

    _pedalPaint.color = color.withValues(alpha: 0.75);
    canvas.drawPath(_pedalPath, _pedalPaint);
    canvas.drawPath(_pedalPath, _borderPaint);

    // Load cell circular sensor on pedal face
    final pCenter = project(
      Vector3D(posX + dx * 0.5, lateralOffset, 4 + dz * 0.5),
    );
    canvas.drawCircle(pCenter, 4.0 * zoom, _sensorPaint);
  }

  void _drawLaunchImpulse(Canvas canvas, Offset Function(Vector3D) project) {
    final t = launchProgress.clamp(0.0, 1.0);
    // Forward trajectory vector expanding from blocks through start line
    final startX = 25.0;
    final endX = startX + (t * 120.0);
    final zHeight = 20.0 + (t * 40.0);

    final pOrigin = project(Vector3D(startX, 0, 15));
    final pCurrent = project(Vector3D(endX, 0, zHeight));

    // Impulse line
    canvas.drawLine(pOrigin, pCurrent, _impulsePaint);

    // Glowing energy head
    canvas.drawCircle(pCurrent, 10.0 * zoom, _glowPaint);
    canvas.drawCircle(pCurrent, 4.0 * zoom, _sensorPaint);
  }

  @override
  bool shouldRepaint(covariant _StartBlockRig3DPainter oldDelegate) {
    return oldDelegate.pitch != pitch ||
        oldDelegate.yaw != yaw ||
        oldDelegate.zoom != zoom ||
        oldDelegate.frontAngle != frontAngle ||
        oldDelegate.rearAngle != rearAngle ||
        oldDelegate.launchState != launchState ||
        oldDelegate.launchProgress != launchProgress;
  }
}
