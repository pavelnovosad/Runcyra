import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../theme/app_motion.dart';

/// An immersive 3D infinite hyperspace / sprint track tunnel portal.
/// Renders receding perspective rings, glowing track lane lines, and warp speed particles
/// that accelerate towards the viewer in true 3D perspective.
class Matrix3DPortal extends StatefulWidget {
  const Matrix3DPortal({
    super.key,
    this.speed = 1.0, // Speed multiplier (0.2 to 4.0)
    this.primaryColor = const Color(0xFF00D1FA),
    this.accentColor = const Color(0xFFFF5252),
    this.ringCount = 12,
    this.enableWarpLines = true,
    this.enableCenterGlow = true,
    this.child,
    this.height = 300.0,
  });

  final double speed;
  final Color primaryColor;
  final Color accentColor;
  final int ringCount;
  final bool enableWarpLines;
  final bool enableCenterGlow;
  final Widget? child;
  final double height;

  @override
  State<Matrix3DPortal> createState() => _Matrix3DPortalState();
}

class _Matrix3DPortalState extends State<Matrix3DPortal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  final math.Random _random = math.Random(777);
  final List<_TunnelParticle> _particles = [];

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    );

    for (int i = 0; i < 45; i++) {
      _particles.add(
        _TunnelParticle(
          angle: _random.nextDouble() * math.pi * 2,
          distanceFactor: 0.2 + _random.nextDouble() * 0.8,
          z: _random.nextDouble(),
          speed: 0.3 + _random.nextDouble() * 0.7,
          length: 8.0 + _random.nextDouble() * 24.0,
        ),
      );
    }
  }

  bool _playedOnce = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppMotion.shouldPauseContinuous(context)) {
      _controller.stop(canceled: false);
      _playedOnce = true;
    } else if (!_playedOnce && !_controller.isAnimating) {
      _playedOnce = true;
      _controller.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final double t = _controller.value;

        return Container(
          height: widget.height,
          decoration: const BoxDecoration(color: Color(0xFF0C0C0E)),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              // 3D Perspective Tunnel Rendering
              Positioned.fill(
                child: ExcludeSemantics(
                  child: RepaintBoundary(
                    child: CustomPaint(
                      isComplex: true,
                      willChange: true,
                      painter: _Tunnel3DPainter(
                        progress: t,
                        speed: widget.speed,
                        primaryColor: widget.primaryColor,
                        accentColor: widget.accentColor,
                        ringCount: widget.ringCount,
                        particles: _particles,
                        enableWarpLines: widget.enableWarpLines,
                        enableCenterGlow: widget.enableCenterGlow,
                      ),
                    ),
                  ),
                ),
              ),

              // Foreground Content
              if (widget.child != null) Positioned.fill(child: widget.child!),
            ],
          ),
        );
      },
    );
  }
}

class _TunnelParticle {
  double angle;
  double distanceFactor;
  double z;
  double speed;
  double length;

  _TunnelParticle({
    required this.angle,
    required this.distanceFactor,
    required this.z,
    required this.speed,
    required this.length,
  });
}

class _Tunnel3DPainter extends CustomPainter {
  final double progress;
  final double speed;
  final Color primaryColor;
  final Color accentColor;
  final int ringCount;
  final List<_TunnelParticle> particles;
  final bool enableWarpLines;
  final bool enableCenterGlow;

  static final Paint _glowPaint = Paint();
  static final Paint _rayPaint = Paint()
    ..strokeWidth = 1.0
    ..isAntiAlias = true;
  static final Paint _ringPaint = Paint()
    ..style = PaintingStyle.stroke
    ..isAntiAlias = true;
  static final Paint _streakPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..isAntiAlias = true;

  _Tunnel3DPainter({
    required this.progress,
    required this.speed,
    required this.primaryColor,
    required this.accentColor,
    required this.ringCount,
    required this.particles,
    required this.enableWarpLines,
    required this.enableCenterGlow,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = Offset(size.width / 2, size.height / 2);
    final double maxRadius = math.max(size.width, size.height) * 0.72;

    // 1. Central Singularity / Vanishing Point Glow
    if (enableCenterGlow) {
      _glowPaint.shader = RadialGradient(
        colors: [
          accentColor.withValues(alpha: 0.95),
          primaryColor.withValues(alpha: 0.4),
          Colors.transparent,
        ],
        stops: const [0.0, 0.35, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: 45.0));

      canvas.drawCircle(center, 45.0, _glowPaint);
    }

    // 2. Radial Track / Tunnel Lane Rays
    const int rayCount = 16;

    for (int i = 0; i < rayCount; i++) {
      final double angle = (i / rayCount) * math.pi * 2;
      final Color rayCol = (i % 4 == 0)
          ? accentColor.withValues(alpha: 0.45)
          : primaryColor.withValues(alpha: 0.18);
      _rayPaint.color = rayCol;

      final Offset outerPt = Offset(
        center.dx + math.cos(angle) * maxRadius,
        center.dy + math.sin(angle) * maxRadius,
      );

      canvas.drawLine(center, outerPt, _rayPaint);
    }

    // 3. Perspective 3D Concentric Tunnel Rings (approaching observer)
    for (int i = 0; i < ringCount; i++) {
      // Perspective distribution formula: z approaches 0 exponentially
      final double ringPhase = (i / ringCount + progress * speed * 2) % 1.0;

      // Perspective projection scale: radius increases as z decreases
      final double radius = maxRadius * math.pow(ringPhase, 2.2).toDouble();
      if (radius < 4.0) {
        continue;
      }

      final double stroke = 0.8 + ringPhase * 2.8;
      final double opacity = math.sin(ringPhase * math.pi) * 0.85;

      _ringPaint.strokeWidth = stroke;
      _ringPaint.color = (i % 3 == 0 ? accentColor : primaryColor).withValues(
        alpha: opacity.clamp(0.05, 1.0),
      );

      // Stadium track rounded oval shape
      final Rect ringRect = Rect.fromCenter(
        center: center,
        width: radius * 2.2,
        height: radius * 1.4,
      );
      final RRect ringRRect = RRect.fromRectAndRadius(
        ringRect,
        Radius.circular(radius * 0.7),
      );

      canvas.drawRRect(ringRRect, _ringPaint);
    }

    // 4. Warp Speed Star Lines
    if (enableWarpLines) {
      for (final p in particles) {
        final double curZ = (p.z - progress * speed * p.speed * 2.5) % 1.0;
        final double depthFactor = 1.0 - curZ; // 0 (far) to 1 (near)

        final double r =
            maxRadius *
            math.pow(depthFactor, 1.8).toDouble() *
            p.distanceFactor;
        if (r < 10.0) continue;

        final double pAngle = p.angle;
        final Offset head = Offset(
          center.dx + math.cos(pAngle) * r,
          center.dy + math.sin(pAngle) * r,
        );

        final double tailR = math.max(0.0, r - p.length * depthFactor * speed);
        final Offset tail = Offset(
          center.dx + math.cos(pAngle) * tailR,
          center.dy + math.sin(pAngle) * tailR,
        );

        _streakPaint.color = Colors.white.withValues(
          alpha: (depthFactor * 0.85).clamp(0.1, 1.0),
        );
        _streakPaint.strokeWidth = (1.0 + depthFactor * 2.0).clamp(0.8, 3.5);

        canvas.drawLine(tail, head, _streakPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _Tunnel3DPainter oldDelegate) => true;
}
