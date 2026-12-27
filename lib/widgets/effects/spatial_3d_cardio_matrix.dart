import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../services/haptic_service.dart';
import 'spatial_3d_engine.dart';
import 'spatial_3d_animation_pause_mixin.dart';
import '../common/single_pointer_orbit_controls.dart';

/// 5 Cardiovascular Heart Rate Training Zones.
enum CardioTrainingZone {
  z1Recovery('Z1 RECOVERY', 110, 0.55, Color(0xFF00D1FA), 1.2),
  z2Aerobic('Z2 AEROBIC BASE', 135, 0.68, Color(0xFF10B981), 1.8),
  z3Tempo('Z3 TEMPO', 155, 0.78, Color(0xFFF59E0B), 2.8),
  z4Threshold('Z4 THRESHOLD', 172, 0.88, Color(0xFFFF7A00), 4.2),
  z5Anaerobic('Z5 VO2 MAX', 188, 0.96, Color(0xFFFF0055), 8.5);

  const CardioTrainingZone(
    this.label,
    this.defaultBpm,
    this.intensityPct,
    this.accentColor,
    this.bloodLactateMmol,
  );

  final String label;
  final int defaultBpm;
  final double intensityPct;
  final Color accentColor;
  final double bloodLactateMmol;
}

/// 3D Volumetric Beating Heart Chamber & Cardiac Matrix Visualizer.
///
/// Features:
/// - 3D dual-ventricle anatomical wireframe & chamber volume
/// - Systolic / Diastolic volumetric deformation pulsed to live BPM
/// - 5 Cardiovascular Training Zones with dynamic thermal shaders
/// - Live Stroke Volume (mL) & Cardiac Output (L/min) calculation ($Q = SV \times HR$)
/// - Orbiting ATP mitochondrial energy particles
/// - Interactive orbit gestures & BPM scrubber
class Spatial3DCardioMatrix extends StatefulWidget {
  const Spatial3DCardioMatrix({
    super.key,
    this.initialBpm = 148,
    this.height = 390.0,
    this.width = double.infinity,
    this.isInteractive = true,
    this.autoRotate = false,
    this.onBpmChanged,
  });

  final int initialBpm;
  final double height;
  final double width;
  final bool isInteractive;
  final bool autoRotate;
  final ValueChanged<int>? onBpmChanged;

  @override
  State<Spatial3DCardioMatrix> createState() => _Spatial3DCardioMatrixState();
}

class _Spatial3DCardioMatrixState extends State<Spatial3DCardioMatrix>
    with SingleTickerProviderStateMixin, Spatial3DAnimationPauseMixin {
  late AnimationController _pulseController;
  late int _currentBpm;

  // 3D Camera Angles
  double _pitch = 0.25;
  double _yaw = -0.4;
  double _zoom = 1.0;

  // Kinetic momentum
  double _velYaw = 0.0;
  double _velPitch = 0.0;

  // ATP mitochondrial particle field
  final List<Vector3D> _particles = [];
  final List<double> _particleSpeeds = [];

  @override
  void initState() {
    super.initState();
    _currentBpm = widget.initialBpm.clamp(50, 210);

    // Pulse animation cycle duration based on BPM (60 / BPM)
    final cycleMs = (60000.0 / _currentBpm).round();
    _pulseController = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: cycleMs),
    )..addListener(_applyPhysicsDecay);

    _initMitochondrialParticles();
  }

  @override
  void onSpatialPauseStateChanged() {
    syncSpatialAnimationController(_pulseController);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    syncSpatialAnimationController(_pulseController);
  }

  void _applyPhysicsDecay() {
    if (_velYaw.abs() > 0.0001 || _velPitch.abs() > 0.0001) {
      setState(() {
        _yaw += _velYaw;
        _pitch = (_pitch + _velPitch).clamp(-0.4, 0.6);
        _velYaw *= 0.945;
        _velPitch *= 0.945;
      });
    }
  }

  void _initMitochondrialParticles() {
    final rand = math.Random(42);
    for (int i = 0; i < 32; i++) {
      final theta = rand.nextDouble() * math.pi * 2;
      final phi = (rand.nextDouble() - 0.5) * math.pi;
      final rad = 75.0 + rand.nextDouble() * 35.0;

      final x = rad * math.cos(phi) * math.cos(theta);
      final y = rad * math.sin(phi);
      final z = rad * math.cos(phi) * math.sin(theta);

      _particles.add(Vector3D(x, y, z));
      _particleSpeeds.add(0.015 + rand.nextDouble() * 0.025);
    }
  }

  void _updateBpm(int newBpm) {
    if (_currentBpm == newBpm) return;
    setState(() {
      _currentBpm = newBpm.clamp(50, 210);
      final cycleMs = (60000.0 / _currentBpm).round();
      _pulseController.duration = Duration(milliseconds: cycleMs);
      syncSpatialAnimationController(_pulseController);
    });
    widget.onBpmChanged?.call(_currentBpm);
  }

  @override
  void dispose() {
    _pulseController.removeListener(_applyPhysicsDecay);
    _pulseController.dispose();
    super.dispose();
  }

  void _resetCamera() {
    HapticService.selection();
    setState(() {
      _pitch = 0.25;
      _yaw = -0.4;
      _zoom = 1.0;
      _velYaw = 0.0;
      _velPitch = 0.0;
    });
  }

  CardioTrainingZone get _activeZone {
    if (_currentBpm < 125) return CardioTrainingZone.z1Recovery;
    if (_currentBpm < 148) return CardioTrainingZone.z2Aerobic;
    if (_currentBpm < 168) return CardioTrainingZone.z3Tempo;
    if (_currentBpm < 184) return CardioTrainingZone.z4Threshold;
    return CardioTrainingZone.z5Anaerobic;
  }

  // Elite athletic stroke volume (mL)
  double get _strokeVolumeMl => 65.0 + (_currentBpm - 50) * 0.42;

  // Cardiac output Q = SV * HR in L/min
  double get _cardiacOutputLpm => (_strokeVolumeMl * _currentBpm) / 1000.0;

  @override
  Widget build(BuildContext context) {
    final zone = _activeZone;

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
            // 3D Interactive Cardio Chamber Canvas
            Positioned.fill(
              child: widget.isInteractive
                  ? GestureDetector(
                      onScaleUpdate: (details) {
                        setState(() {
                          _yaw += details.focalPointDelta.dx * 0.01;
                          _pitch = (_pitch - details.focalPointDelta.dy * 0.01)
                              .clamp(-0.4, 0.6);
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

            // Top Telemetry Badges (BPM, Cardiac Output, Lactate)
            Positioned(
              top: 12,
              left: 14,
              right: 14,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _buildHudBadge(
                    icon: Icons.favorite,
                    label: 'HEART RATE',
                    value: '$_currentBpm BPM',
                    color: zone.accentColor,
                  ),
                  _buildHudBadge(
                    icon: Icons.water_drop,
                    label: 'CARDIAC OUTPUT',
                    value: '${_cardiacOutputLpm.toStringAsFixed(1)} L/min',
                    color: const Color(0xFF00D1FA),
                  ),
                  _buildHudBadge(
                    icon: Icons.science_outlined,
                    label: 'EST. LACTATE',
                    value: '${zone.bloodLactateMmol.toStringAsFixed(1)} mmol/L',
                    color: zone.accentColor,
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

            // Bottom Training Zone & BPM Slider Controls
            Positioned(
              bottom: 10,
              left: 12,
              right: 12,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Zone Quick Switcher Chips
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: CardioTrainingZone.values.map((z) {
                        final isSel = z == zone;
                        return Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4.0),
                          child: ChoiceChip(
                            label: Text(
                              z.label,
                              style: TextStyle(
                                color: isSel ? Colors.white : Colors.white70,
                                fontSize: 9.5,
                                fontWeight: isSel
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                              ),
                            ),
                            selected: isSel,
                            selectedColor: z.accentColor.withValues(
                              alpha: 0.35,
                            ),
                            backgroundColor: const Color(0xFF1E293B),
                            side: BorderSide(
                              color: isSel
                                  ? z.accentColor
                                  : Colors.white.withValues(alpha: 0.1),
                            ),
                            onSelected: (val) {
                              if (val) {
                                HapticService.selection();
                                _updateBpm(z.defaultBpm);
                              }
                            },
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: 6),

                  // BPM Fine Scrubber Slider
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
                          '$_currentBpm BPM',
                          style: TextStyle(
                            color: zone.accentColor,
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        Expanded(
                          child: SliderTheme(
                            data: SliderTheme.of(context).copyWith(
                              trackHeight: 3.0,
                              activeTrackColor: zone.accentColor,
                              inactiveTrackColor: Colors.white24,
                              thumbColor: Colors.white,
                              thumbShape: const RoundSliderThumbShape(
                                enabledThumbRadius: 6.0,
                              ),
                            ),
                            child: Semantics(
                              label: 'Simulated heart rate BPM',
                              child: Slider(
                                semanticFormatterCallback: (double v) =>
                                    '${v.round()} BPM',
                                value: _currentBpm.toDouble(),
                                min: 50.0,
                                max: 210.0,
                                onChanged: (val) => _updateBpm(val.round()),
                              ),
                            ),
                          ),
                        ),
                        Text(
                          '${(_strokeVolumeMl).toStringAsFixed(0)} mL/beat',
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
                      _pitch = (_pitch - 0.20).clamp(-0.4, 0.6);
                    });
                  },
                  onTiltDown: () {
                    setState(() {
                      _velPitch = 0;
                      _pitch = (_pitch + 0.20).clamp(-0.4, 0.6);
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
                      _yaw = -0.4;
                      _pitch = 0.25;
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
      animation: _pulseController,
      builder: (context, _) {
        final double effectiveYaw = widget.autoRotate
            ? _yaw + _pulseController.value * math.pi * 2
            : _yaw;

        return Semantics(
          image: true,
          label: '3D cardio zone matrix at ${_currentBpm.round()} bpm',
          child: ExcludeSemantics(
            child: RepaintBoundary(
              child: CustomPaint(
                size: Size.infinite,
                isComplex: true,
                willChange: true,
                painter: _CardioMatrixPainter(
                  pitch: _pitch,
                  yaw: effectiveYaw,
                  zoom: _zoom,
                  pulseProgress: _pulseController.value,
                  activeZone: _activeZone,
                  particles: _particles,
                  particleSpeeds: _particleSpeeds,
                  bpm: _currentBpm,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// 3D Myocardial Chamber Mesh & Holographic Shader Painter.
class _CardioMatrixPainter extends CustomPainter {
  _CardioMatrixPainter({
    required this.pitch,
    required this.yaw,
    required this.zoom,
    required this.pulseProgress,
    required this.activeZone,
    required this.particles,
    required this.particleSpeeds,
    required this.bpm,
  });

  final double pitch;
  final double yaw;
  final double zoom;
  final double pulseProgress;
  final CardioTrainingZone activeZone;
  final List<Vector3D> particles;
  final List<double> particleSpeeds;
  final int bpm;

  // Zero-allocation static Paints & Paths
  static final Paint _wirePaint = Paint()
    ..strokeWidth = 1.2
    ..style = PaintingStyle.stroke;

  static final Paint _glowPaint = Paint()..style = PaintingStyle.fill;

  static final Paint _aortaPaint = Paint()
    ..color = const Color(0xFFFF2A85).withValues(alpha: 0.85)
    ..strokeWidth = 3.2
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;

  static final Paint _pulmPaint = Paint()
    ..color = const Color(0xFF00D1FA).withValues(alpha: 0.85)
    ..strokeWidth = 2.8
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;

  static final Paint _septumPaint = Paint()
    ..strokeWidth = 2.5
    ..style = PaintingStyle.stroke;

  static final Paint _apexPaint = Paint()
    ..color = Colors.white
    ..style = PaintingStyle.fill;

  static final Paint _particlePaint = Paint()..style = PaintingStyle.fill;

  static const int _latCount = 10;
  static const int _lonCount = 18;
  static final List<Vector3D> _grid = List.filled(
    (_latCount + 1) * _lonCount,
    const Vector3D(0, 0, 0),
  );

  static final Path _wirePath = Path();
  static final Path _aortaPath = Path();
  static final Path _pulmPath = Path();

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2.0;
    final cy = size.height / 2.0 - 15.0;
    const fov = 400.0;

    // Realistic biphasic ECG cardiac cycle deformation:
    // 0.00 - 0.12: P-wave atrial priming (gentle outward expansion)
    // 0.12 - 0.38: QRS complex & ventricular systole (sharp isometric contraction)
    // 0.38 - 0.60: T-wave ventricular repolarization & elastic recoil
    // 0.60 - 1.00: Diastolic relaxation & resting pause
    double contraction = 0.0;
    if (pulseProgress < 0.12) {
      contraction = -0.06 * math.sin((pulseProgress / 0.12) * math.pi);
    } else if (pulseProgress < 0.38) {
      final t = (pulseProgress - 0.12) / 0.26;
      contraction = math.sin(t * math.pi);
    } else if (pulseProgress < 0.60) {
      final t = (pulseProgress - 0.38) / 0.22;
      contraction = 0.18 * math.sin(t * math.pi);
    } else {
      contraction = 0.0;
    }
    final scaleFactor = 1.0 - contraction * 0.18;

    Vector3D project(double x, double y, double z) {
      final sx = x * scaleFactor;
      final sy = y * scaleFactor;
      final sz = z * scaleFactor;

      final cosY = math.cos(yaw);
      final sinY = math.sin(yaw);
      final x1 = sx * cosY + sz * sinY;
      final z1 = -sx * sinY + sz * cosY;

      final cosX = math.cos(pitch);
      final sinX = math.sin(pitch);
      final y2 = sy * cosX - z1 * sinX;
      final z2 = sy * sinX + z1 * cosX;

      final distance = 300.0;
      final pz = z2 + distance;
      final scale = (pz > 1.0 ? fov / pz : 1.0) * zoom;

      return Vector3D(cx + x1 * scale, cy + y2 * scale, z2);
    }

    // 1. Draw Myocardial Chamber Wireframe Lattice (Left + Right Ventricles)
    _drawVentriclesLattice(canvas, project, contraction);

    // 2. Draw Aortic Arch & Pulmonary Arteries Trunk
    _drawGreatVessels(canvas, project);

    // 3. Draw Interventricular Septum Core Beam
    _drawSeptumCore(canvas, project);

    // 4. Draw Orbiting ATP Mitochondrial Particles
    _drawMitochondrialParticles(canvas, cx, cy, fov);
  }

  void _drawVentriclesLattice(
    Canvas canvas,
    Vector3D Function(double, double, double) project,
    double contraction,
  ) {
    final baseColor = activeZone.accentColor;
    _wirePaint.color = baseColor.withValues(alpha: 0.55 + contraction * 0.3);
    _glowPaint.color = baseColor.withValues(alpha: 0.15 + contraction * 0.15);

    // Precalculate projected points into cached flat array
    for (int lat = 0; lat <= _latCount; lat++) {
      final v = lat / _latCount;
      final theta = v * math.pi;

      final y = -45.0 + v * 95.0;
      final rBase = math.sin(theta) * 48.0;

      final baseIdx = lat * _lonCount;
      for (int lon = 0; lon < _lonCount; lon++) {
        final u = lon / _lonCount;
        final phi = u * math.pi * 2.0;

        final heartShapeX = (1.0 + 0.15 * math.cos(phi)) * math.cos(phi);
        final heartShapeZ = math.sin(phi);

        final x = rBase * heartShapeX;
        final z = rBase * heartShapeZ * 0.85;

        _grid[baseIdx + lon] = project(x, y, z);
      }
    }

    // Draw longitude lines
    for (int lon = 0; lon < _lonCount; lon++) {
      _wirePath.reset();
      _wirePath.moveTo(_grid[lon].x, _grid[lon].y);
      for (int lat = 1; lat <= _latCount; lat++) {
        final p = _grid[lat * _lonCount + lon];
        _wirePath.lineTo(p.x, p.y);
      }
      canvas.drawPath(_wirePath, _wirePaint);
    }

    // Draw latitude rings
    for (int lat = 0; lat <= _latCount; lat++) {
      _wirePath.reset();
      final baseIdx = lat * _lonCount;
      _wirePath.moveTo(_grid[baseIdx].x, _grid[baseIdx].y);
      for (int lon = 1; lon < _lonCount; lon++) {
        final p = _grid[baseIdx + lon];
        _wirePath.lineTo(p.x, p.y);
      }
      _wirePath.close();
      canvas.drawPath(_wirePath, _wirePaint);
      if (lat == _latCount ~/ 2) {
        canvas.drawPath(_wirePath, _glowPaint);
      }
    }
  }

  void _drawGreatVessels(
    Canvas canvas,
    Vector3D Function(double, double, double) project,
  ) {
    _aortaPath.reset();
    const aortaSteps = 12;
    for (int i = 0; i <= aortaSteps; i++) {
      final t = i / aortaSteps;
      final x = -10.0 + t * 24.0;
      final y = -45.0 - math.sin(t * math.pi) * 25.0;
      final z = -15.0 - t * 18.0;
      final p = project(x, y, z);
      if (i == 0) {
        _aortaPath.moveTo(p.x, p.y);
      } else {
        _aortaPath.lineTo(p.x, p.y);
      }
    }
    canvas.drawPath(_aortaPath, _aortaPaint);

    _pulmPath.reset();
    for (int i = 0; i <= 8; i++) {
      final t = i / 8.0;
      final x = 5.0 - t * 26.0;
      final y = -42.0 - math.sin(t * math.pi) * 16.0;
      final z = 8.0 + t * 10.0;
      final p = project(x, y, z);
      if (i == 0) {
        _pulmPath.moveTo(p.x, p.y);
      } else {
        _pulmPath.lineTo(p.x, p.y);
      }
    }
    canvas.drawPath(_pulmPath, _pulmPaint);
  }

  void _drawSeptumCore(
    Canvas canvas,
    Vector3D Function(double, double, double) project,
  ) {
    final pTop = project(0, -42, 0);
    final pApex = project(0, 50, 0);

    _septumPaint
      ..color = activeZone.accentColor.withValues(alpha: 0.9)
      ..strokeWidth = 2.5;

    canvas.drawLine(
      Offset(pTop.x, pTop.y),
      Offset(pApex.x, pApex.y),
      _septumPaint,
    );
    canvas.drawCircle(Offset(pApex.x, pApex.y), 3.0 * zoom, _apexPaint);
  }

  void _drawMitochondrialParticles(
    Canvas canvas,
    double cx,
    double cy,
    double fov,
  ) {
    _particlePaint.color = activeZone.accentColor.withValues(alpha: 0.75);

    final time = pulseProgress * math.pi * 2.0;

    for (int i = 0; i < particles.length; i++) {
      final pt = particles[i];
      final speed = particleSpeeds[i] * (bpm / 120.0);

      final angle = time * speed * 2.0;
      final cosA = math.cos(angle);
      final sinA = math.sin(angle);

      final px = pt.x * cosA + pt.z * sinA;
      final pz = -pt.x * sinA + pt.z * cosA;
      final py = pt.y;

      final cosY = math.cos(yaw);
      final sinY = math.sin(yaw);
      final x1 = px * cosY + pz * sinY;
      final z1 = -px * sinY + pz * cosY;

      final cosX = math.cos(pitch);
      final sinX = math.sin(pitch);
      final y2 = py * cosX - z1 * sinX;
      final z2 = py * sinX + z1 * cosX;

      final distance = 300.0;
      final pzFinal = z2 + distance;
      final scale = (pzFinal > 1.0 ? fov / pzFinal : 1.0) * zoom;

      final screenX = cx + x1 * scale;
      final screenY = cy + y2 * scale;

      canvas.drawCircle(Offset(screenX, screenY), 1.8 * zoom, _particlePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _CardioMatrixPainter oldDelegate) {
    return oldDelegate.pitch != pitch ||
        oldDelegate.yaw != yaw ||
        oldDelegate.zoom != zoom ||
        oldDelegate.pulseProgress != pulseProgress ||
        oldDelegate.activeZone != activeZone ||
        oldDelegate.bpm != bpm;
  }
}
