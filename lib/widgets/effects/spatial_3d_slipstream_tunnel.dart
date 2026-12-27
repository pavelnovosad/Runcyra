import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../services/haptic_service.dart';
import 'spatial_3d_engine.dart';
import 'spatial_3d_animation_pause_mixin.dart';
import '../common/single_pointer_orbit_controls.dart';

/// Wind direction relative to runner course.
enum SlipstreamWindType { headwind, tailwind, crosswind }

/// 3D Aerodynamic Wind Tunnel & Slipstream Drafting Visualizer.
///
/// Projects 3D aerodynamic streamlines, boundary layer deflection, turbulent
/// wake vortices, and drafting energy savings calculation ($P_{drag} = \frac{1}{2}\rho v^3 C_d A$).
class Spatial3DSlipstreamTunnel extends StatefulWidget {
  const Spatial3DSlipstreamTunnel({
    super.key,
    this.windSpeedMs = 5.0, // m/s
    this.windType = SlipstreamWindType.headwind,
    this.runnerSpeedMs = 6.2, // ~22.3 km/h
    this.height = 380.0,
    this.width = double.infinity,
    this.isInteractive = true,
  });

  final double windSpeedMs;
  final SlipstreamWindType windType;
  final double runnerSpeedMs;
  final double height;
  final double width;
  final bool isInteractive;

  @override
  State<Spatial3DSlipstreamTunnel> createState() =>
      _Spatial3DSlipstreamTunnelState();
}

class _Spatial3DSlipstreamTunnelState extends State<Spatial3DSlipstreamTunnel>
    with SingleTickerProviderStateMixin, Spatial3DAnimationPauseMixin {
  late AnimationController _flowController;

  // 3D Camera Angles & Kinetic Momentum Physics
  double _pitch = 0.28;
  double _yaw = -0.55;
  double _zoom = 1.0;
  double _baseZoom = 1.0;
  double _velYaw = 0.0;
  double _velPitch = 0.0;
  bool _isDragging = false;

  // Live state
  late double _currentWindSpeed;
  late SlipstreamWindType _currentWindType;

  @override
  void initState() {
    super.initState();
    _currentWindSpeed = widget.windSpeedMs;
    _currentWindType = widget.windType;

    _flowController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2500),
    )..addListener(_onTick);
  }

  @override
  void onSpatialPauseStateChanged() {
    syncSpatialAnimationController(_flowController);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    syncSpatialAnimationController(_flowController);
  }

  void _onTick() {
    if (!_isDragging && (_velYaw.abs() > 0.0001 || _velPitch.abs() > 0.0001)) {
      setState(() {
        _yaw += _velYaw;
        _pitch = (_pitch - _velPitch).clamp(-0.2, 0.7);
        _velYaw *= 0.945;
        _velPitch *= 0.945;
      });
    }
  }

  @override
  void didUpdateWidget(Spatial3DSlipstreamTunnel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.windSpeedMs != oldWidget.windSpeedMs) {
      _currentWindSpeed = widget.windSpeedMs;
    }
    if (widget.windType != oldWidget.windType) {
      _currentWindType = widget.windType;
    }
  }

  @override
  void dispose() {
    _flowController.removeListener(_onTick);
    _flowController.dispose();
    super.dispose();
  }

  // Aerodynamic drag physics:
  // F_drag = 0.5 * rho * v_rel^2 * CdA
  // P_drag = F_drag * v_runner
  // Air density rho ~ 1.225 kg/m^3, CdA runner ~ 0.45 m^2
  double get _effectiveRelativeAirSpeed {
    switch (_currentWindType) {
      case SlipstreamWindType.headwind:
        return widget.runnerSpeedMs + _currentWindSpeed;
      case SlipstreamWindType.tailwind:
        return (widget.runnerSpeedMs - _currentWindSpeed).abs();
      case SlipstreamWindType.crosswind:
        return math.sqrt(
          widget.runnerSpeedMs * widget.runnerSpeedMs +
              _currentWindSpeed * _currentWindSpeed,
        );
    }
  }

  double get _dragForceNewtons {
    const rho = 1.225;
    const cdA = 0.45;
    final vRel = _effectiveRelativeAirSpeed;
    return 0.5 * rho * vRel * vRel * cdA;
  }

  double get _aeroPowerWatts {
    return _dragForceNewtons * widget.runnerSpeedMs;
  }

  // Drafting behind pacer reduces effective drag by ~28%
  double get _draftingSavingsWatts {
    return _aeroPowerWatts * 0.28;
  }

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
                            _pitch = (_pitch - dpitch).clamp(-0.2, 0.7);
                            _velYaw = dyaw * 0.5;
                            _velPitch = dpitch * 0.5;
                          }
                        });
                      },
                      onScaleEnd: (details) {
                        _isDragging = false;
                        final v = details.velocity.pixelsPerSecond;
                        if (v.distanceSquared > 100) {
                          _velYaw = (v.dx * 0.000045).clamp(-0.05, 0.05);
                          _velPitch = (v.dy * 0.000045).clamp(-0.04, 0.04);
                        }
                      },
                      child: _buildCanvas(),
                    )
                  : _buildCanvas(),
            ),

            // Top Telemetry Badges (Drag & Wattage)
            Positioned(
              top: 12,
              left: 14,
              right: 14,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _buildHudBadge(
                    icon: Icons.air,
                    label: 'AIR VELOCITY',
                    value:
                        '${_effectiveRelativeAirSpeed.toStringAsFixed(1)} m/s',
                    color: const Color(0xFF00D1FA),
                  ),
                  _buildHudBadge(
                    icon: Icons.speed,
                    label: 'DRAG POWER',
                    value: '${_aeroPowerWatts.toStringAsFixed(0)} W',
                    color: const Color(0xFFF59E0B),
                  ),
                  _buildHudBadge(
                    icon: Icons.shield_outlined,
                    label: 'DRAFT SAVINGS',
                    value:
                        '-${_draftingSavingsWatts.toStringAsFixed(0)} W (-28%)',
                    color: const Color(0xFF10B981),
                  ),
                ],
              ),
            ),

            // Bottom Controls Bar (Wind Type & Velocity Slider)
            Positioned(
              bottom: 10,
              left: 14,
              right: 14,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Wind type selector chips
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _buildWindTypeChip(
                        'HEADWIND',
                        SlipstreamWindType.headwind,
                      ),
                      const SizedBox(width: 8),
                      _buildWindTypeChip(
                        'TAILWIND',
                        SlipstreamWindType.tailwind,
                      ),
                      const SizedBox(width: 8),
                      _buildWindTypeChip(
                        'CROSSWIND',
                        SlipstreamWindType.crosswind,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),

                  // Wind speed slider
                  Row(
                    children: [
                      const Text(
                        'WIND:',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Expanded(
                        child: SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            trackHeight: 3.0,
                            activeTrackColor: const Color(0xFF00D1FA),
                            inactiveTrackColor: Colors.white12,
                            thumbColor: const Color(0xFF00D1FA),
                            thumbShape: const RoundSliderThumbShape(
                              enabledThumbRadius: 5.5,
                            ),
                          ),
                          child: Semantics(
                            label: 'Wind speed',
                            child: Slider(
                              semanticFormatterCallback: (double v) =>
                                  v == v.roundToDouble()
                                  ? '${v.round()}'
                                  : v.toStringAsFixed(1),
                              value: _currentWindSpeed,
                              min: 0.0,
                              max: 12.0,
                              divisions: 24,
                              onChanged: (val) {
                                setState(() => _currentWindSpeed = val);
                              },
                            ),
                          ),
                        ),
                      ),
                      Text(
                        '${_currentWindSpeed.toStringAsFixed(1)} m/s',
                        style: const TextStyle(
                          color: Color(0xFF00D1FA),
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Reset Orbit Button
            Positioned(
              bottom: 50,
              right: 12,
              child: IconButton(
                tooltip: 'Reset View',
                icon: const Icon(
                  Icons.restart_alt_rounded,
                  color: Colors.white54,
                  size: 20,
                ),
                onPressed: () {
                  HapticService.light();
                  setState(() {
                    _pitch = 0.28;
                    _yaw = -0.55;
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
                      _pitch = (_pitch - 0.20).clamp(-0.2, 0.7);
                    });
                  },
                  onTiltDown: () {
                    setState(() {
                      _velPitch = 0;
                      _pitch = (_pitch + 0.20).clamp(-0.2, 0.7);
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
                      _yaw = -0.55;
                      _pitch = 0.28;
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
      animation: _flowController,
      builder: (context, _) {
        return Semantics(
          image: true,
          label: '3D slipstream wind tunnel model',
          child: ExcludeSemantics(
            child: RepaintBoundary(
              child: CustomPaint(
                isComplex: true,
                willChange: true,
                painter: _SlipstreamTunnel3DPainter(
                  pitch: _pitch,
                  yaw: _yaw,
                  zoom: _zoom,
                  flowProgress: _flowController.value,
                  windSpeed: _currentWindSpeed,
                  windType: _currentWindType,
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

  Widget _buildWindTypeChip(String title, SlipstreamWindType type) {
    final isSelected = _currentWindType == type;
    return Semantics(
      button: false,
      selected: isSelected,
      checked: isSelected,
      inMutuallyExclusiveGroup: true,
      child: InkWell(
        onTap: () {
          HapticService.selection();
          setState(() => _currentWindType = type);
        },
        borderRadius: BorderRadius.circular(8),
        child: Container(
          constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: isSelected
                ? const Color(0xFF00D1FA).withValues(alpha: 0.22)
                : const Color(0xFF1E293B).withValues(alpha: 0.6),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isSelected
                  ? const Color(0xFF00D1FA)
                  : Colors.white.withValues(alpha: 0.1),
              width: isSelected ? 1.2 : 0.8,
            ),
          ),
          child: Center(
            widthFactor: 1.0,
            heightFactor: 1.0,
            child: Text(
              title,
              style: TextStyle(
                color: isSelected ? const Color(0xFF00D1FA) : Colors.white60,
                fontSize: 9.5,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SlipstreamTunnel3DPainter extends CustomPainter {
  _SlipstreamTunnel3DPainter({
    required this.pitch,
    required this.yaw,
    required this.zoom,
    required this.flowProgress,
    required this.windSpeed,
    required this.windType,
  });

  final double pitch;
  final double yaw;
  final double zoom;
  final double flowProgress;
  final double windSpeed;
  final SlipstreamWindType windType;

  static final Paint _gridPaint = Paint()
    ..color = const Color(0xFF1E293B).withValues(alpha: 0.3)
    ..strokeWidth = 0.8;

  static final Path _draftPath = Path();
  static final Paint _draftPaint = Paint();
  static final Paint _draftBorder = Paint()
    ..color = const Color(0xFF10B981).withValues(alpha: 0.5)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.0;

  static final TextPainter _draftTextPainter = TextPainter(
    text: const TextSpan(
      text: 'DRAFT POCKET (-28% DRAG)',
      style: TextStyle(
        color: Color(0xFF10B981),
        fontSize: 8.5,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.5,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();

  static final Paint _runnerPaint = Paint()
    ..color = const Color(0xFF00D1FA).withValues(alpha: 0.85)
    ..strokeWidth = 2.4
    ..strokeCap = StrokeCap.round;

  static final Path _streamlinePath = Path();
  static final Paint _streamPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.1;

  static final Paint _dotPaint = Paint()
    ..color = Colors.white.withValues(alpha: 0.8);

  static final Paint _eddyPaint = Paint()
    ..color = const Color(0xFFF59E0B).withValues(alpha: 0.4)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.0;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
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

    // 1. Draw Tartan Sprint Track Floor & Shadow
    _drawTrackFloor(canvas, cx, cy, project);

    // 2. Draw Aerodynamic Drafting Low-Pressure Pocket Behind Runner
    _drawDraftingPocket(canvas, project);

    // 3. Draw Runner Aerodynamic Silhouette
    _drawRunnerSilhouette(canvas, project);

    // 4. Draw Flowing 3D Streamlines with boundary deflection
    _drawStreamlines(canvas, project);

    // 5. Draw Turbulent Wake Vortex Eddies Behind Runner
    _drawWakeVortices(canvas, project);
  }

  void _drawTrackFloor(
    Canvas canvas,
    double cx,
    double cy,
    Offset Function(Vector3D) project,
  ) {
    for (double x = -140; x <= 140; x += 40) {
      final p1 = project(Vector3D(x, -60, -60));
      final p2 = project(Vector3D(x, 60, -60));
      canvas.drawLine(p1, p2, _gridPaint);
    }

    for (double y = -60; y <= 60; y += 30) {
      final p1 = project(Vector3D(-140, y, -60));
      final p2 = project(Vector3D(140, y, -60));
      canvas.drawLine(p1, p2, _gridPaint);
    }
  }

  void _drawDraftingPocket(Canvas canvas, Offset Function(Vector3D) project) {
    // Low pressure pocket located behind runner (X from -30 to -110)
    final p1 = project(const Vector3D(-25, -20, -50));
    final p2 = project(const Vector3D(-110, -28, -50));
    final p3 = project(const Vector3D(-110, 28, -50));
    final p4 = project(const Vector3D(-25, 20, -50));

    _draftPath
      ..reset()
      ..moveTo(p1.dx, p1.dy)
      ..lineTo(p2.dx, p2.dy)
      ..lineTo(p3.dx, p3.dy)
      ..lineTo(p4.dx, p4.dy)
      ..close();

    _draftPaint.shader = LinearGradient(
      colors: [
        const Color(0xFF10B981).withValues(alpha: 0.28),
        Colors.transparent,
      ],
    ).createShader(Rect.fromPoints(p1, p3));

    canvas.drawPath(_draftPath, _draftPaint);
    canvas.drawPath(_draftPath, _draftBorder);

    // Label on draft pocket
    final pDraftLabel = project(const Vector3D(-65, 0, -45));
    _draftTextPainter.paint(
      canvas,
      Offset(
        pDraftLabel.dx - _draftTextPainter.width / 2,
        pDraftLabel.dy - _draftTextPainter.height / 2,
      ),
    );
  }

  void _drawRunnerSilhouette(Canvas canvas, Offset Function(Vector3D) project) {
    // Head
    final pHead = project(const Vector3D(18, 0, 42));
    canvas.drawCircle(pHead, 8 * zoom, _runnerPaint);

    // Torso (leaning forward into wind)
    final pNeck = project(const Vector3D(14, 0, 32));
    final pPelvis = project(const Vector3D(-8, 0, -5));
    canvas.drawLine(pNeck, pPelvis, _runnerPaint);

    // Front arm drive
    final pFrontElbow = project(const Vector3D(28, 12, 18));
    final pFrontHand = project(const Vector3D(38, 16, 28));
    canvas.drawLine(pNeck, pFrontElbow, _runnerPaint);
    canvas.drawLine(pFrontElbow, pFrontHand, _runnerPaint);

    // Back arm drive
    final pBackElbow = project(const Vector3D(-24, -14, 14));
    final pBackHand = project(const Vector3D(-34, -18, -2));
    canvas.drawLine(pNeck, pBackElbow, _runnerPaint);
    canvas.drawLine(pBackElbow, pBackHand, _runnerPaint);

    // Lead leg (driving forward)
    final pLeadKnee = project(const Vector3D(16, 8, -25));
    final pLeadFoot = project(const Vector3D(12, 10, -55));
    canvas.drawLine(pPelvis, pLeadKnee, _runnerPaint);
    canvas.drawLine(pLeadKnee, pLeadFoot, _runnerPaint);

    // Trail leg (extended back)
    final pTrailKnee = project(const Vector3D(-28, -8, -20));
    final pTrailFoot = project(const Vector3D(-42, -10, -55));
    canvas.drawLine(pPelvis, pTrailKnee, _runnerPaint);
    canvas.drawLine(pTrailKnee, pTrailFoot, _runnerPaint);
  }

  void _drawStreamlines(Canvas canvas, Offset Function(Vector3D) project) {
    // 16 Flowing 3D streamline ribbons
    const numLines = 14;
    for (int i = 0; i < numLines; i++) {
      final zLevel = -50.0 + (i * 7.5);
      final yOffset = -22.0 + (i % 3) * 22.0;

      _streamlinePath.reset();
      const samples = 20;

      for (int s = 0; s < samples; s++) {
        // Streamline flows from +X (front) to -X (back)
        final rawX = 130.0 - (s * 13.0);

        // Boundary layer deflection around runner (runner is around X ~ 0)
        double deflZ = zLevel;
        double deflY = yOffset;

        final distToRunner = math.sqrt(rawX * rawX + yOffset * yOffset);
        if (distToRunner < 38.0) {
          // Bends upwards and laterally
          final pushFactor = (38.0 - distToRunner) / 38.0;
          deflZ += (zLevel >= 0 ? 18.0 : -14.0) * pushFactor;
          deflY += (yOffset >= 0 ? 16.0 : -16.0) * pushFactor;
        }

        final p = project(Vector3D(rawX, deflY, deflZ));
        if (s == 0) {
          _streamlinePath.moveTo(p.dx, p.dy);
        } else {
          _streamlinePath.lineTo(p.dx, p.dy);
        }
      }

      // Streamline color based on speed and turbulence
      _streamPaint.color = Color.lerp(
        const Color(0xFF00D1FA),
        const Color(0xFF8B5CF6),
        (i / numLines),
      )!.withValues(alpha: 0.35);

      canvas.drawPath(_streamlinePath, _streamPaint);

      // Traveling speed pulses along each line
      final pulseT = (flowProgress + (i * 0.08)) % 1.0;
      final pulseX = 130.0 - (pulseT * 260.0);
      final pulseZ = zLevel;
      final pPulse = project(Vector3D(pulseX, yOffset, pulseZ));

      canvas.drawCircle(pPulse, 2.5 * zoom, _dotPaint);
    }
  }

  void _drawWakeVortices(Canvas canvas, Offset Function(Vector3D) project) {
    // 3 Swirling low-pressure turbulence eddies behind runner
    for (int e = 0; e < 3; e++) {
      final eddyX = -35.0 - (e * 28.0);
      final eddyPhase = (flowProgress * 3 * math.pi + e * 1.5);
      final eddyR = 10.0 + (e * 4.0);

      final pEddy = project(
        Vector3D(
          eddyX + 5.0 * math.cos(eddyPhase),
          12.0 * math.sin(eddyPhase),
          10.0 + 8.0 * math.cos(eddyPhase),
        ),
      );

      canvas.drawCircle(pEddy, eddyR * zoom, _eddyPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _SlipstreamTunnel3DPainter oldDelegate) {
    return oldDelegate.pitch != pitch ||
        oldDelegate.yaw != yaw ||
        oldDelegate.zoom != zoom ||
        oldDelegate.flowProgress != flowProgress ||
        oldDelegate.windSpeed != windSpeed ||
        oldDelegate.windType != windType;
  }
}
