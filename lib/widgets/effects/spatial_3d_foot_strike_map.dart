import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import '../../services/haptic_service.dart';
import 'spatial_3d_engine.dart';
import 'spatial_3d_animation_pause_mixin.dart';
import '../common/single_pointer_orbit_controls.dart';

/// Foot strike biomechanical classification.
enum FootStrikeType { heelStrike, midfootStrike, forefootStrike }

/// Pronation category based on biomechanical angle.
enum PronationCategory {
  severeSupination,
  mildSupination,
  neutral,
  mildOverpronation,
  severeOverpronation,
}

/// Dynamic 3D Shoe Sole & Foot Strike Biomechanics Heatmap.
///
/// Projects an interactive 3D shoe outsole with pressure sensor heatmaps,
/// pronation/supination angular roll, stance phase animation, Center of Pressure (COP)
/// trajectory, and Ground Reaction Force (GRF) 3D vectors.
class Spatial3DFootStrikeMap extends StatefulWidget {
  const Spatial3DFootStrikeMap({
    super.key,
    this.strikeType = FootStrikeType.midfootStrike,
    this.pronationAngleDeg = 0.0,
    this.contactTimeMs = 210,
    this.cadenceBpm = 180,
    this.isAnimated = true,
    this.isInteractive = true,
    this.width = double.infinity,
    this.height = 360,
    this.onStrikeTypeChanged,
    this.onPronationChanged,
  });

  final FootStrikeType strikeType;
  final double
  pronationAngleDeg; // Negative = Supination, Positive = Overpronation
  final int contactTimeMs;
  final int cadenceBpm;
  final bool isAnimated;
  final bool isInteractive;
  final double width;
  final double height;
  final ValueChanged<FootStrikeType>? onStrikeTypeChanged;
  final ValueChanged<double>? onPronationChanged;

  @override
  State<Spatial3DFootStrikeMap> createState() => _Spatial3DFootStrikeMapState();
}

class _Spatial3DFootStrikeMapState extends State<Spatial3DFootStrikeMap>
    with SingleTickerProviderStateMixin, Spatial3DAnimationPauseMixin {
  late AnimationController _animController;

  // 3D Camera Angles
  double _pitch = 0.55; // Angle looking down
  double _yaw = -0.35; // Slight isometric angle
  double _zoom = 1.0;

  // Kinetic momentum
  double _velYaw = 0.0;
  double _velPitch = 0.0;

  // Live state
  late FootStrikeType _currentStrike;
  late double _currentPronation;

  @override
  void initState() {
    super.initState();
    _currentStrike = widget.strikeType;
    _currentPronation = widget.pronationAngleDeg;

    final periodMs = (60000 / widget.cadenceBpm).round();
    _animController = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: periodMs),
    )..addListener(_applyPhysicsDecay);
  }

  @override
  void onSpatialPauseStateChanged() {
    syncSpatialAnimationController(_animController, enabled: widget.isAnimated);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    syncSpatialAnimationController(_animController, enabled: widget.isAnimated);
  }

  void _applyPhysicsDecay() {
    if (_velYaw.abs() > 0.0001 || _velPitch.abs() > 0.0001) {
      setState(() {
        _yaw += _velYaw;
        _pitch = (_pitch + _velPitch).clamp(-0.4, 1.3);
        _velYaw *= 0.945;
        _velPitch *= 0.945;
      });
    }
  }

  @override
  void didUpdateWidget(Spatial3DFootStrikeMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.strikeType != oldWidget.strikeType) {
      _currentStrike = widget.strikeType;
    }
    if (widget.pronationAngleDeg != oldWidget.pronationAngleDeg) {
      _currentPronation = widget.pronationAngleDeg;
    }
    if (widget.isAnimated != oldWidget.isAnimated) {
      syncSpatialAnimationController(
        _animController,
        enabled: widget.isAnimated,
      );
    }
  }

  @override
  void dispose() {
    _animController.removeListener(_applyPhysicsDecay);
    _animController.dispose();
    super.dispose();
  }

  PronationCategory get _pronationCategory {
    if (_currentPronation < -8.0) return PronationCategory.severeSupination;
    if (_currentPronation < -3.0) return PronationCategory.mildSupination;
    if (_currentPronation <= 3.0) return PronationCategory.neutral;
    if (_currentPronation <= 8.0) return PronationCategory.mildOverpronation;
    return PronationCategory.severeOverpronation;
  }

  String get _pronationLabel {
    switch (_pronationCategory) {
      case PronationCategory.severeSupination:
        return 'High Supination (${_currentPronation.toStringAsFixed(1)}°)';
      case PronationCategory.mildSupination:
        return 'Mild Supination (${_currentPronation.toStringAsFixed(1)}°)';
      case PronationCategory.neutral:
        return 'Neutral Gait (${_currentPronation.toStringAsFixed(1)}°)';
      case PronationCategory.mildOverpronation:
        return 'Mild Overpronation (+${_currentPronation.toStringAsFixed(1)}°)';
      case PronationCategory.severeOverpronation:
        return 'High Overpronation (+${_currentPronation.toStringAsFixed(1)}°)';
    }
  }

  Color get _pronationColor {
    switch (_pronationCategory) {
      case PronationCategory.neutral:
        return const Color(0xFF10B981);
      case PronationCategory.mildSupination:
      case PronationCategory.mildOverpronation:
        return const Color(0xFFF59E0B);
      case PronationCategory.severeSupination:
      case PronationCategory.severeOverpronation:
        return const Color(0xFFEF4444);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: widget.width,
      height: widget.height,
      decoration: BoxDecoration(
        color: const Color(0xFF070B18),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFF1E293B)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.4),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Stack(
          children: [
            // 3D Interactive Canvas
            Positioned.fill(
              child: widget.isInteractive
                  ? GestureDetector(
                      onScaleUpdate: (details) {
                        setState(() {
                          _yaw += details.focalPointDelta.dx * 0.01;
                          _pitch = (_pitch - details.focalPointDelta.dy * 0.01)
                              .clamp(-0.4, 1.3);
                          _velYaw = details.focalPointDelta.dx * 0.003;
                          _velPitch = -details.focalPointDelta.dy * 0.003;
                          if (details.scale != 1.0) {
                            _zoom = (_zoom * details.scale).clamp(0.6, 2.0);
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

            // Telemetry & Diagnostic HUD Overlay (Top)
            Positioned(
              top: 12,
              left: 14,
              right: 14,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _buildHudBadge(
                    icon: Icons.speed,
                    label: 'CADENCE',
                    value: '${widget.cadenceBpm} spm',
                    color: const Color(0xFF00D1FA),
                  ),
                  _buildHudBadge(
                    icon: Icons.timer_outlined,
                    label: 'CONTACT TIME',
                    value: '${widget.contactTimeMs} ms',
                    color: const Color(0xFF8B5CF6),
                  ),
                  _buildHudBadge(
                    icon: Icons.airline_stops,
                    label: 'PRONATION',
                    value: _pronationLabel,
                    color: _pronationColor,
                  ),
                ],
              ),
            ),

            // Controls & Presets HUD (Bottom)
            Positioned(
              bottom: 10,
              left: 12,
              right: 12,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Strike selection chips
                  Semantics(
                    role: SemanticsRole.radioGroup,
                    container: true,
                    explicitChildNodes: true,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _buildStrikeChip(
                          'HEEL STRIKE',
                          FootStrikeType.heelStrike,
                        ),
                        const SizedBox(width: 8),
                        _buildStrikeChip(
                          'MIDFOOT',
                          FootStrikeType.midfootStrike,
                        ),
                        const SizedBox(width: 8),
                        _buildStrikeChip(
                          'FOREFOOT',
                          FootStrikeType.forefootStrike,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Reset Camera Button
            Positioned(
              bottom: 12,
              right: 12,
              child: IconButton(
                tooltip: 'Reset 3D View',
                icon: const Icon(
                  Icons.restart_alt_rounded,
                  color: Colors.white54,
                  size: 20,
                ),
                onPressed: () {
                  HapticService.light();
                  setState(() {
                    _pitch = 0.55;
                    _yaw = -0.35;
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
                      _pitch = (_pitch - 0.20).clamp(-0.4, 1.3);
                    });
                  },
                  onTiltDown: () {
                    setState(() {
                      _velPitch = 0;
                      _pitch = (_pitch + 0.20).clamp(-0.4, 1.3);
                    });
                  },
                  onZoomIn: () {
                    setState(() => _zoom = (_zoom + 0.2).clamp(0.6, 2.0));
                  },
                  onZoomOut: () {
                    setState(() => _zoom = (_zoom - 0.2).clamp(0.6, 2.0));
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

  Widget _buildCanvas() {
    return AnimatedBuilder(
      animation: _animController,
      builder: (context, _) {
        final phaseProgress = _animController.value;
        return Semantics(
          image: true,
          label:
              '3D foot strike pressure map, pronation ${_currentPronation.toStringAsFixed(1)} degrees',
          child: ExcludeSemantics(
            child: RepaintBoundary(
              child: CustomPaint(
                isComplex: true,
                willChange: true,
                painter: _FootStrikeMap3DPainter(
                  pitch: _pitch,
                  yaw: _yaw,
                  zoom: _zoom,
                  strikeType: _currentStrike,
                  pronationDeg: _currentPronation,
                  phaseProgress: phaseProgress,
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
        color: const Color(0xFF0D1527).withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.3)),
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
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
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

  Widget _buildStrikeChip(String title, FootStrikeType type) {
    final isSelected = _currentStrike == type;
    return Semantics(
      button: false,
      selected: isSelected,
      checked: isSelected,
      inMutuallyExclusiveGroup: true,
      child: InkWell(
        onTap: () {
          HapticService.selection();
          setState(() => _currentStrike = type);
          widget.onStrikeTypeChanged?.call(type);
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
                fontSize: 10,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                letterSpacing: 0.5,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Custom painter implementing 3D shoe outsole geometry, pronation roll,
/// thermal heatmap interpolation, and GRF vector rendering.
class _FootStrikeMap3DPainter extends CustomPainter {
  _FootStrikeMap3DPainter({
    required this.pitch,
    required this.yaw,
    required this.zoom,
    required this.strikeType,
    required this.pronationDeg,
    required this.phaseProgress,
  });

  final double pitch;
  final double yaw;
  final double zoom;
  final FootStrikeType strikeType;
  final double pronationDeg;
  final double phaseProgress;

  // Zero-allocation static models, paints, and paths
  static const List<Vector3D> _solePoints = [
    Vector3D(0, -110, 0),
    Vector3D(-32, -95, 0),
    Vector3D(30, -95, 0),
    Vector3D(-36, -65, 0),
    Vector3D(32, -65, 0),
    Vector3D(-35, -20, 2),
    Vector3D(18, -20, 8),
    Vector3D(-38, 15, 2),
    Vector3D(25, 15, 5),
    Vector3D(-44, 45, 1),
    Vector3D(42, 45, 1),
    Vector3D(-38, 75, 3),
    Vector3D(34, 75, 3),
    Vector3D(-22, 100, 6),
    Vector3D(18, 105, 8),
    Vector3D(0, 110, 10),
  ];

  static const List<_OutsolePod> _outsolePods = [
    _OutsolePod(
      center: Vector3D(-8, -85, 0),
      rx: 22,
      ry: 20,
      pressureKey: 'heel',
    ),
    _OutsolePod(
      center: Vector3D(-24, -20, 2),
      rx: 12,
      ry: 25,
      pressureKey: 'mid_lat',
    ),
    _OutsolePod(
      center: Vector3D(16, -15, 6),
      rx: 10,
      ry: 20,
      pressureKey: 'mid_med',
    ),
    _OutsolePod(
      center: Vector3D(-20, 50, 1),
      rx: 16,
      ry: 22,
      pressureKey: 'fore_lat',
    ),
    _OutsolePod(
      center: Vector3D(18, 50, 1),
      rx: 18,
      ry: 24,
      pressureKey: 'fore_med',
    ),
    _OutsolePod(
      center: Vector3D(12, 92, 7),
      rx: 14,
      ry: 16,
      pressureKey: 'hallux',
    ),
  ];

  static final Paint _baseFillPaint = Paint();
  static final Paint _rimPaint = Paint()
    ..color = const Color(0xFF38BDF8).withValues(alpha: 0.6)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.8;

  static final Paint _podGlowPaint = Paint();

  static final Paint _podPaint = Paint();
  static final Paint _podBorder = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.0;

  static final Paint _gridPaint = Paint()
    ..color = const Color(0xFF1E293B).withValues(alpha: 0.3)
    ..strokeWidth = 0.8;

  static final Paint _shadowPaint = Paint();

  static final Paint _copLinePaint = Paint()
    ..color = Colors.white.withValues(alpha: 0.2)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.4;

  static final Paint _copDotPaint = Paint()
    ..color = const Color(0xFFFF0055).withValues(alpha: 0.72);

  static final Paint _copCorePaint = Paint()..color = Colors.white;

  static final Paint _vectorPaint = Paint()
    ..color = const Color(0xFFFFB703)
    ..strokeWidth = 2.5
    ..strokeCap = StrokeCap.round;

  static final Paint _arrowPaint = Paint()
    ..color = const Color(0xFFFFB703)
    ..style = PaintingStyle.fill;

  static final Path _perimeterPath = Path();
  static final Path _copPath = Path();

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2 + 10;
    const fov = 460.0;
    const cameraDist = 480.0;

    final isStance = phaseProgress < 0.45;
    final stanceProgress = isStance ? (phaseProgress / 0.45) : 0.0;

    final pressures = _calculatePressures(stanceProgress, isStance);

    final verticalBounce = isStance
        ? -math.sin(stanceProgress * math.pi) * 12.0
        : (1.0 - math.sin((phaseProgress - 0.45) / 0.55 * math.pi)) * 24.0;

    final pronationRad = (pronationDeg * math.pi / 180.0);

    Offset project(Vector3D v) {
      final cosPro = math.cos(pronationRad);
      final sinPro = math.sin(pronationRad);
      final rolledX = v.x * cosPro - v.z * sinPro;
      final rolledZ = v.x * sinPro + v.z * cosPro;

      final modV = Vector3D(rolledX, v.y, rolledZ + verticalBounce);

      final cosY = math.cos(yaw);
      final sinY = math.sin(yaw);
      final cosP = math.cos(pitch);
      final sinP = math.sin(pitch);

      final rx = modV.x * cosY - modV.y * sinY;
      final ry = modV.x * sinY + modV.y * cosY;

      final rz = ry * sinP + modV.z * cosP;
      final camY = ry * cosP - modV.z * sinP;

      final zTotal = cameraDist - camY;
      final factor = (fov / (zTotal <= 10 ? 10 : zTotal)) * zoom;

      return Offset(cx + rx * factor, cy - rz * factor);
    }

    // Draw 3D Ground Shadow & Tartan Track Plane
    _drawTrackFloor(canvas, cx, cy, project, isStance);

    // Draw 3D Outsole perimeter wireframe & fill
    _perimeterPath.reset();
    for (int i = 0; i < _solePoints.length; i++) {
      final p = project(_solePoints[i]);
      if (i == 0) {
        _perimeterPath.moveTo(p.dx, p.dy);
      } else {
        _perimeterPath.lineTo(p.dx, p.dy);
      }
    }
    _perimeterPath.close();

    _baseFillPaint.shader = const RadialGradient(
      colors: [Color(0xFF1E293B), Color(0xFF161618)],
    ).createShader(Rect.fromCircle(center: Offset(cx, cy), radius: 110 * zoom));
    canvas.drawPath(_perimeterPath, _baseFillPaint);
    canvas.drawPath(_perimeterPath, _rimPaint);

    // Draw Pressure Pods with dynamic thermal gradients
    for (final pod in _outsolePods) {
      final pVal = pressures[pod.pressureKey] ?? 0.0;
      final podCenter = project(pod.center);
      final thermalColor = _getThermalColor(pVal);

      _podGlowPaint.color = thermalColor.withValues(alpha: 0.45 * pVal);
      canvas.drawCircle(podCenter, (pod.rx + 6) * zoom, _podGlowPaint);

      _podPaint.shader = RadialGradient(
        colors: [
          Colors.white.withValues(alpha: pVal > 0.75 ? 0.9 : 0.4),
          thermalColor,
          thermalColor.withValues(alpha: 0.15),
        ],
        stops: const [0.0, 0.55, 1.0],
      ).createShader(Rect.fromCircle(center: podCenter, radius: pod.rx * zoom));
      canvas.drawOval(
        Rect.fromCenter(
          center: podCenter,
          width: pod.rx * 2 * zoom,
          height: pod.ry * 2 * zoom,
        ),
        _podPaint,
      );

      _podBorder.color = thermalColor.withValues(alpha: 0.8);
      canvas.drawOval(
        Rect.fromCenter(
          center: podCenter,
          width: pod.rx * 2 * zoom,
          height: pod.ry * 2 * zoom,
        ),
        _podBorder,
      );
    }

    // Draw Center of Pressure (COP) Gait Line Trajectory
    _drawCopTrajectory(canvas, project, stanceProgress, isStance);

    // Draw 3D Ground Reaction Force (GRF) Vector Arrow
    if (isStance) {
      _drawGrfVector(canvas, project, pressures, stanceProgress);
    }
  }

  void _drawTrackFloor(
    Canvas canvas,
    double cx,
    double cy,
    Offset Function(Vector3D) project,
    bool isStance,
  ) {
    for (double x = -100; x <= 100; x += 40) {
      final p1 = project(Vector3D(x, -160, -10));
      final p2 = project(Vector3D(x, 160, -10));
      canvas.drawLine(p1, p2, _gridPaint);
    }

    for (double y = -160; y <= 160; y += 40) {
      final p1 = project(Vector3D(-100, y, -10));
      final p2 = project(Vector3D(100, y, -10));
      canvas.drawLine(p1, p2, _gridPaint);
    }

    // Ground contact shadow under foot
    _shadowPaint.color = Colors.black.withValues(alpha: isStance ? 0.42 : 0.16);

    final pShadowCenter = project(const Vector3D(0, 0, -10));
    canvas.drawOval(
      Rect.fromCenter(
        center: pShadowCenter,
        width: 100 * zoom,
        height: 220 * zoom,
      ),
      _shadowPaint,
    );
  }

  static const List<Vector3D> _copPoints = [
    Vector3D(-4, -90, 1),
    Vector3D(-14, -40, 2),
    Vector3D(-8, 10, 2),
    Vector3D(10, 50, 2),
    Vector3D(12, 92, 7),
  ];

  void _drawCopTrajectory(
    Canvas canvas,
    Offset Function(Vector3D) project,
    double stanceProgress,
    bool isStance,
  ) {
    _copPath.reset();
    for (int i = 0; i < _copPoints.length; i++) {
      final offset = project(_copPoints[i]);
      if (i == 0) {
        _copPath.moveTo(offset.dx, offset.dy);
      } else {
        _copPath.lineTo(offset.dx, offset.dy);
      }
    }

    canvas.drawPath(_copPath, _copLinePaint);

    // Active COP dot along curve during stance
    if (isStance) {
      final indexFloat = stanceProgress * (_copPoints.length - 1);
      final idx = indexFloat.floor().clamp(0, _copPoints.length - 2);
      final frac = indexFloat - idx;
      final cur3D = Vector3D(
        _copPoints[idx].x + (_copPoints[idx + 1].x - _copPoints[idx].x) * frac,
        _copPoints[idx].y + (_copPoints[idx + 1].y - _copPoints[idx].y) * frac,
        _copPoints[idx].z + (_copPoints[idx + 1].z - _copPoints[idx].z) * frac,
      );
      final activeCop = project(cur3D);

      canvas.drawCircle(activeCop, 6.0, _copDotPaint);
      canvas.drawCircle(activeCop, 3.0, _copCorePaint);
    }
  }

  void _drawGrfVector(
    Canvas canvas,
    Offset Function(Vector3D) project,
    Map<String, double> pressures,
    double stanceProgress,
  ) {
    // Magnitude scales with vertical ground force
    final forceMagnitude = math.sin(stanceProgress * math.pi) * 85.0;
    if (forceMagnitude < 6.0) return;

    // Vector originating from current active COP
    final origin3D = const Vector3D(0, 0, 0);
    final target3D = Vector3D(
      pronationDeg * 1.5, // Medial/lateral shear force
      -10.0, // Braking / propulsive force
      forceMagnitude, // Vertical ground reaction
    );

    final pOrigin = project(origin3D);
    final pTarget = project(target3D);

    canvas.drawLine(pOrigin, pTarget, _vectorPaint);

    // Arrowhead
    canvas.drawCircle(pTarget, 4.0, _arrowPaint);
  }

  Map<String, double> _calculatePressures(double stance, bool isStance) {
    if (!isStance) {
      return {
        'heel': 0.05,
        'mid_lat': 0.05,
        'mid_med': 0.05,
        'fore_lat': 0.05,
        'fore_med': 0.05,
        'hallux': 0.05,
      };
    }

    // Weighting based on strike type and stance progress
    double heel = 0.0;
    double midLat = 0.0;
    double midMed = 0.0;
    double foreLat = 0.0;
    double foreMed = 0.0;
    double hallux = 0.0;

    // Pronation factor modifies medial vs lateral distribution
    // pronationDeg > 0 = overpronation (more medial load)
    // pronationDeg < 0 = supination (more lateral load)
    final medialFactor = (1.0 + pronationDeg * 0.05).clamp(0.4, 1.8);
    final lateralFactor = (1.0 - pronationDeg * 0.05).clamp(0.4, 1.8);

    switch (strikeType) {
      case FootStrikeType.heelStrike:
        // Initial impact at heel (0.0 to 0.35)
        heel = (1.0 - (stance * 2.5 - 0.4).abs()).clamp(0.0, 1.0);
        midLat =
            (1.0 - (stance * 2.0 - 0.7).abs()).clamp(0.0, 0.8) * lateralFactor;
        midMed =
            (1.0 - (stance * 2.0 - 0.7).abs()).clamp(0.0, 0.8) * medialFactor;
        foreLat =
            (1.0 - (stance * 2.0 - 1.2).abs()).clamp(0.0, 0.95) * lateralFactor;
        foreMed =
            (1.0 - (stance * 2.0 - 1.3).abs()).clamp(0.0, 1.0) * medialFactor;
        hallux =
            (1.0 - (stance * 2.0 - 1.7).abs()).clamp(0.0, 1.0) * medialFactor;
        break;

      case FootStrikeType.midfootStrike:
        // Balanced initial contact across midfoot & forefoot
        heel = (1.0 - (stance * 2.5 - 0.5).abs()).clamp(0.0, 0.45);
        midLat =
            (1.0 - (stance * 2.2 - 0.5).abs()).clamp(0.0, 0.85) * lateralFactor;
        midMed =
            (1.0 - (stance * 2.2 - 0.5).abs()).clamp(0.0, 0.65) * medialFactor;
        foreLat =
            (1.0 - (stance * 2.0 - 1.0).abs()).clamp(0.0, 0.95) * lateralFactor;
        foreMed =
            (1.0 - (stance * 2.0 - 1.1).abs()).clamp(0.0, 1.0) * medialFactor;
        hallux =
            (1.0 - (stance * 2.0 - 1.6).abs()).clamp(0.0, 1.0) * medialFactor;
        break;

      case FootStrikeType.forefootStrike:
        // High forefoot load, heel barely touches
        heel = 0.08;
        midLat =
            (1.0 - (stance * 2.0 - 0.6).abs()).clamp(0.0, 0.4) * lateralFactor;
        midMed = 0.1;
        foreLat =
            (1.0 - (stance * 2.0 - 0.7).abs()).clamp(0.0, 0.98) * lateralFactor;
        foreMed =
            (1.0 - (stance * 2.0 - 0.8).abs()).clamp(0.0, 1.0) * medialFactor;
        hallux =
            (1.0 - (stance * 2.0 - 1.4).abs()).clamp(0.0, 1.0) * medialFactor;
        break;
    }

    return {
      'heel': heel.clamp(0.0, 1.0),
      'mid_lat': midLat.clamp(0.0, 1.0),
      'mid_med': midMed.clamp(0.0, 1.0),
      'fore_lat': foreLat.clamp(0.0, 1.0),
      'fore_med': foreMed.clamp(0.0, 1.0),
      'hallux': hallux.clamp(0.0, 1.0),
    };
  }

  Color _getThermalColor(double value) {
    final v = value.clamp(0.0, 1.0);
    if (v < 0.2) {
      // Dark navy -> Cyan
      return Color.lerp(
        const Color(0xFF0284C7),
        const Color(0xFF06B6D4),
        v / 0.2,
      )!;
    } else if (v < 0.45) {
      // Cyan -> Emerald green
      return Color.lerp(
        const Color(0xFF06B6D4),
        const Color(0xFF10B981),
        (v - 0.2) / 0.25,
      )!;
    } else if (v < 0.7) {
      // Green -> Amber yellow
      return Color.lerp(
        const Color(0xFF10B981),
        const Color(0xFFF59E0B),
        (v - 0.45) / 0.25,
      )!;
    } else if (v < 0.88) {
      // Amber -> Crimson
      return Color.lerp(
        const Color(0xFFF59E0B),
        const Color(0xFFEF4444),
        (v - 0.7) / 0.18,
      )!;
    } else {
      // Crimson -> Blazing core magenta
      return Color.lerp(
        const Color(0xFFEF4444),
        const Color(0xFFFF007A),
        (v - 0.88) / 0.12,
      )!;
    }
  }

  @override
  bool shouldRepaint(covariant _FootStrikeMap3DPainter oldDelegate) {
    return oldDelegate.pitch != pitch ||
        oldDelegate.yaw != yaw ||
        oldDelegate.zoom != zoom ||
        oldDelegate.strikeType != strikeType ||
        oldDelegate.pronationDeg != pronationDeg ||
        oldDelegate.phaseProgress != phaseProgress;
  }
}

class _OutsolePod {
  const _OutsolePod({
    required this.center,
    required this.rx,
    required this.ry,
    required this.pressureKey,
  });

  final Vector3D center;
  final double rx;
  final double ry;
  final String pressureKey;
}
