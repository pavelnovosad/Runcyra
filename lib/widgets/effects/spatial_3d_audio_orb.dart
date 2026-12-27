import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'spatial_3d_engine.dart';
import 'spatial_3d_animation_pause_mixin.dart';

/// A 3D pulsating audio-reactive & bio-harmonic holographic orb.
/// Visualizes rhythm, heart rate, or coach audio cues through 3D spherical
/// surface displacement, rotating orbital rings, and sound frequency nodes.
class Spatial3DAudioOrb extends StatefulWidget {
  const Spatial3DAudioOrb({
    super.key,
    this.bpm = 165.0, // Running cadence or heart rate
    this.audioAmplitude = 0.65, // 0.0 to 1.0 (audio volume / voice energy)
    this.primaryColor = const Color(0xFF00D1FA),
    this.accentColor = const Color(0xFFFF2E93),
    this.radius = 65.0,
    this.height = 240.0,
    this.enableRings = true,
  });

  final double bpm;
  final double audioAmplitude;
  final Color primaryColor;
  final Color accentColor;
  final double radius;
  final double height;
  final bool enableRings;

  @override
  State<Spatial3DAudioOrb> createState() => _Spatial3DAudioOrbState();
}

class _Spatial3DAudioOrbState extends State<Spatial3DAudioOrb>
    with SingleTickerProviderStateMixin, Spatial3DAnimationPauseMixin {
  late final AnimationController _pulseController;
  final List<Vector3D> _spherePoints = [];
  final List<double> _basePhases = [];

  @override
  void initState() {
    super.initState();
    final double cycleMs = (60.0 / widget.bpm) * 1000.0;
    _pulseController = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: cycleMs.toInt()),
    );

    // Generate 3D Fibonacci sphere distribution points
    const int count = 120;
    final double phi = (1.0 + math.sqrt(5.0)) / 2.0;

    for (int i = 0; i < count; i++) {
      final double y = 1.0 - (i / (count - 1.0)) * 2.0;
      final double r = math.sqrt(1.0 - y * y);
      final double theta = 2.0 * math.pi * i / phi;

      final double x = math.cos(theta) * r;
      final double z = math.sin(theta) * r;

      _spherePoints.add(Vector3D(x, y, z));
      _basePhases.add(i * 0.15);
    }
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

  @override
  void didUpdateWidget(covariant Spatial3DAudioOrb oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.bpm != widget.bpm) {
      final double cycleMs = (60.0 / widget.bpm) * 1000.0;
      _pulseController.duration = Duration(milliseconds: cycleMs.toInt());
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _pulseController,
      builder: (context, _) {
        final double t = _pulseController.value * math.pi * 2;

        return SizedBox(
          height: widget.height,
          child: Stack(
            children: [
              Positioned.fill(
                child: Semantics(
                  image: true,
                  label: '3D audio amplitude visualization orb',
                  child: ExcludeSemantics(
                    child: RepaintBoundary(
                      child: CustomPaint(
                        isComplex: true,
                        willChange: true,
                        painter: _AudioOrb3DPainter(
                          spherePoints: _spherePoints,
                          basePhases: _basePhases,
                          t: t,
                          radius: widget.radius,
                          audioAmp: widget.audioAmplitude,
                          primaryColor: widget.primaryColor,
                          accentColor: widget.accentColor,
                          enableRings: widget.enableRings,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 4,
                right: 4,
                child: Spatial3DPauseToggleButton(
                  isPaused: isSpatialAnimationPaused,
                  onToggle: toggleSpatialAnimationPause,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _AudioOrb3DPainter extends CustomPainter {
  final List<Vector3D> spherePoints;
  final List<double> basePhases;
  final double t;
  final double radius;
  final double audioAmp;
  final Color primaryColor;
  final Color accentColor;
  final bool enableRings;

  _AudioOrb3DPainter({
    required this.spherePoints,
    required this.basePhases,
    required this.t,
    required this.radius,
    required this.audioAmp,
    required this.primaryColor,
    required this.accentColor,
    required this.enableRings,
  });

  static final Paint _corePaint = Paint();
  static final Paint _nodePaint = Paint()..isAntiAlias = true;
  static final Paint _haloPaint = Paint()..isAntiAlias = true;
  static final Paint _ringPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.5
    ..isAntiAlias = true;
  static final Path _ring1Path = Path();
  static final Path _ring2Path = Path();

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = Offset(size.width / 2, size.height / 2);
    const double cameraDistance = 380.0;
    const double focalLength = 340.0;

    // Slow 3D rotation of the orb
    final double rotY = t * 0.25;
    final double rotX = math.sin(t * 0.18) * 0.35;
    final double cosY = math.cos(rotY);
    final double sinY = math.sin(rotY);
    final double cosX = math.cos(rotX);
    final double sinX = math.sin(rotX);

    // 1. Draw Inner Pulsating Energy Core
    final double coreScale = 1.0 + math.sin(t) * 0.12 * audioAmp;
    _corePaint.shader =
        RadialGradient(
          colors: [
            Colors.white,
            primaryColor.withValues(alpha: 0.8),
            accentColor.withValues(alpha: 0.3),
            Colors.transparent,
          ],
          stops: const [0.0, 0.45, 0.75, 1.0],
        ).createShader(
          Rect.fromCircle(center: center, radius: radius * 0.75 * coreScale),
        );

    canvas.drawCircle(center, radius * 0.75 * coreScale, _corePaint);

    // 2. Draw 3D Audio Surface Nodes (zero GC allocations per frame)
    for (int i = 0; i < spherePoints.length; i++) {
      final Vector3D unitPt = spherePoints[i];
      final double phase = basePhases[i];

      // Displace radius based on harmonic wave and audio amplitude
      final double wave = math.sin(t * 2.0 + phase) * 14.0 * audioAmp;
      final double rCurrent = radius + wave;

      final double vx = unitPt.x * rCurrent;
      final double vy = unitPt.y * rCurrent;
      final double vz = unitPt.z * rCurrent;

      // Rotate around Y
      final double rx = vx * cosY + vz * sinY;
      final double rz = -vx * sinY + vz * cosY;

      // Rotate around X
      final double rotatedX = rx;
      final double rotatedY = vy * cosX - rz * sinX;
      final double rotatedZ = vy * sinX + rz * cosX;

      final double zDistance = cameraDistance + rotatedZ;
      if (zDistance <= 10.0) continue;

      final double factor = focalLength / zDistance;
      final Offset pt = Offset(
        center.dx + rotatedX * factor,
        center.dy + rotatedY * factor,
      );

      final double nodeSize = (2.4 * factor).clamp(0.8, 6.0);
      final Color col = i % 2 == 0 ? primaryColor : accentColor;

      _haloPaint.color = col.withValues(alpha: (0.4 * factor).clamp(0.1, 0.8));
      canvas.drawCircle(pt, nodeSize * 1.8, _haloPaint);

      _nodePaint.color = col;
      canvas.drawCircle(pt, nodeSize, _nodePaint);
    }

    // 3. Draw Rotating 3D Audio Frequency Rings (zero GC allocations per frame)
    if (enableRings) {
      const int segments = 36;
      final double ringR = radius * 1.35 + math.sin(t) * 8.0 * audioAmp;

      // Ring 1 (tilted around X by 0.75 rad, then Y by rotY * 1.5)
      final double r1AngleY = rotY * 1.5;
      final double cosR1Y = math.cos(r1AngleY);
      final double sinR1Y = math.sin(r1AngleY);
      const double cosR1X = 0.7316888688737208; // math.cos(0.75)
      const double sinR1X = 0.6816387600233341; // math.sin(0.75)

      _ring1Path.reset();
      for (int i = 0; i <= segments; i++) {
        final double theta = (i / segments) * 2 * math.pi;
        final double px0 = ringR * math.cos(theta);
        final double pz0 = ringR * math.sin(theta);

        // rotateX(0.75) where py0 = 0
        final double py1 = -pz0 * sinR1X;
        final double pz1 = pz0 * cosR1X;

        // rotateY(r1AngleY)
        final double px2 = px0 * cosR1Y + pz1 * sinR1Y;
        final double pz2 = -px0 * sinR1Y + pz1 * cosR1Y;

        final double z = cameraDistance + pz2;
        final double f = focalLength / z;
        final double screenX = center.dx + px2 * f;
        final double screenY = center.dy + py1 * f;
        if (i == 0) {
          _ring1Path.moveTo(screenX, screenY);
        } else {
          _ring1Path.lineTo(screenX, screenY);
        }
      }
      _ringPaint.color = primaryColor.withValues(alpha: 0.45);
      canvas.drawPath(_ring1Path, _ringPaint);

      // Ring 2 (tilted around Z by 0.85 rad, then Y by rotY * -1.2)
      final double r2AngleY = rotY * -1.2;
      final double cosR2Y = math.cos(r2AngleY);
      final double sinR2Y = math.sin(r2AngleY);
      const double cosR2Z = 0.6599831457837996; // math.cos(0.85)
      const double sinR2Z = 0.7512804050994751; // math.sin(0.85)
      final double r2R = ringR * 1.15;

      _ring2Path.reset();
      for (int i = 0; i <= segments; i++) {
        final double theta = (i / segments) * 2 * math.pi;
        final double px0 = r2R * math.cos(theta);
        final double py0 = r2R * math.sin(theta);

        // rotateZ(0.85) where pz0 = 0
        final double px1 = px0 * cosR2Z - py0 * sinR2Z;
        final double py1 = px0 * sinR2Z + py0 * cosR2Z;

        // rotateY(r2AngleY) where pz1 = 0
        final double px2 = px1 * cosR2Y;
        final double pz2 = -px1 * sinR2Y;

        final double z = cameraDistance + pz2;
        final double f = focalLength / z;
        final double screenX = center.dx + px2 * f;
        final double screenY = center.dy + py1 * f;
        if (i == 0) {
          _ring2Path.moveTo(screenX, screenY);
        } else {
          _ring2Path.lineTo(screenX, screenY);
        }
      }
      _ringPaint.color = accentColor.withValues(alpha: 0.45);
      canvas.drawPath(_ring2Path, _ringPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _AudioOrb3DPainter oldDelegate) => true;
}
