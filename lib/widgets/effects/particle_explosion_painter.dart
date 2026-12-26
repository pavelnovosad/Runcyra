import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../services/haptic_service.dart';
import '../../theme/app_motion.dart';
import '../../services/effects/celebration_service.dart';

/// A particle configuration for the explosion effect.
class ExplosionParticle {
  ExplosionParticle({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.radius,
    required this.color,
    required this.shape,
    required this.rotation,
    required this.rotationSpeed,
    required this.opacity,
    this.swaySpeed = 0.0,
    this.swayAmplitude = 0.0,
    this.swayOffset = 0.0,
  });

  double x;
  double y;
  double vx;
  double vy;
  double radius;
  Color color;
  final ParticleShape shape;
  double rotation;
  final double rotationSpeed;
  double opacity;

  // Custom properties for confetti flutter/sway
  final double swaySpeed;
  final double swayAmplitude;
  final double swayOffset;
}

enum ParticleShape {
  circle,
  star,
  goldCoin,
  confettiSquare,
  confettiRibbon,
  sparkle,
}

/// A premium visual effect overlay that plays gorgeous particle explosions.
/// Supports different visual styles (Gold, Confetti, Sparks) tailored to specific accomplishments.
class ParticleExplosionOverlay extends StatefulWidget {
  const ParticleExplosionOverlay({
    super.key,
    required this.onFinished,
    this.type = CelebrationType.personalRecord,
    this.customOrigin,
  });

  final VoidCallback onFinished;
  final CelebrationType type;

  /// Optional custom origin (defaults to center of screen)
  final Offset? customOrigin;

  @override
  State<ParticleExplosionOverlay> createState() =>
      _ParticleExplosionOverlayState();
}

class _ParticleExplosionOverlayState extends State<ParticleExplosionOverlay>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  final List<ExplosionParticle> _particles = <ExplosionParticle>[];
  final math.Random _random = math.Random();

  @override
  void initState() {
    super.initState();

    // Choose duration based on celebration type for maximum visual impact
    final duration = switch (widget.type) {
      CelebrationType.challengeClaim => const Duration(milliseconds: 1800),
      CelebrationType.streakMilestone => const Duration(milliseconds: 1200),
      CelebrationType.personalRecord => const Duration(milliseconds: 1500),
    };

    _controller = AnimationController(vsync: this, duration: duration);

    _controller.addListener(_updateParticles);

    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        widget.onFinished();
      }
    });

    // Generate particles and start animation (skip burst if reduced motion)
  }

  bool _didStartBurst = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_didStartBurst) return;
    _didStartBurst = true;
    if (AppMotion.reduced(context)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onFinished();
      });
    } else {
      _initializeParticles();
      _controller.forward();
    }

    // Premium dual-haptic feedback trigger
    _triggerBurstHaptics();
  }

  void _triggerBurstHaptics() async {
    switch (widget.type) {
      case CelebrationType.personalRecord:
        await HapticService.heavy();
        await Future<void>.delayed(const Duration(milliseconds: 120));
        await HapticService.medium();
        break;
      case CelebrationType.challengeClaim:
        await HapticService.medium();
        await Future<void>.delayed(const Duration(milliseconds: 80));
        await HapticService.light();
        break;
      case CelebrationType.streakMilestone:
        await HapticService.light();
        await Future<void>.delayed(const Duration(milliseconds: 60));
        await HapticService.light();
        break;
    }
  }

  void _initializeParticles() {
    final colors = _getColorsForType(widget.type);
    final count = switch (widget.type) {
      CelebrationType.challengeClaim => 65, // Lots of confetti
      CelebrationType.streakMilestone => 40, // Electric sparkler sparks
      CelebrationType.personalRecord => 50, // Golden fireworks
    };

    for (int i = 0; i < count; i++) {
      final angle = _random.nextDouble() * 2 * math.pi;

      // Speed adjustments per celebration type
      double velocity = switch (widget.type) {
        CelebrationType.streakMilestone =>
          5.0 + _random.nextDouble() * 14.0, // High velocity
        CelebrationType.challengeClaim =>
          2.0 + _random.nextDouble() * 7.0, // Slower, floaty confetti
        CelebrationType.personalRecord =>
          3.0 + _random.nextDouble() * 11.0, // Balanced fireworks
      };

      final shape = _getShapeForType(widget.type);

      // Sway variables for fluttery confetti
      final isConfetti =
          shape == ParticleShape.confettiSquare ||
          shape == ParticleShape.confettiRibbon;
      final swaySpeed = isConfetti ? 4.0 + _random.nextDouble() * 8.0 : 0.0;
      final swayAmp = isConfetti ? 2.0 + _random.nextDouble() * 5.0 : 0.0;
      final swayOffset = _random.nextDouble() * 2 * math.pi;

      _particles.add(
        ExplosionParticle(
          x: 0.0,
          y: 0.0,
          vx: math.cos(angle) * velocity,
          vy:
              math.sin(angle) * velocity -
              (isConfetti ? 4.0 : 2.0), // Extra upward boost for confetti/flair
          radius: switch (widget.type) {
            CelebrationType.challengeClaim => 5.0 + _random.nextDouble() * 9.0,
            CelebrationType.streakMilestone => 4.0 + _random.nextDouble() * 6.0,
            CelebrationType.personalRecord => 6.0 + _random.nextDouble() * 10.0,
          },
          color: colors[_random.nextInt(colors.length)],
          shape: shape,
          rotation: _random.nextDouble() * 2 * math.pi,
          rotationSpeed:
              (_random.nextDouble() - 0.5) * (isConfetti ? 0.5 : 0.25),
          opacity: 1.0,
          swaySpeed: swaySpeed,
          swayAmplitude: swayAmp,
          swayOffset: swayOffset,
        ),
      );
    }
  }

  List<Color> _getColorsForType(CelebrationType type) {
    return switch (type) {
      CelebrationType.personalRecord => const <Color>[
        Color(0xFFFFD700), // Bright Gold
        Color(0xFFFFDF00), // Amber Gold
        Color(0xFFFFC837), // Sunlit Gold
        Color(0xFFFFEE73), // Pale Gold / Sparkle
      ],
      CelebrationType.challengeClaim => const <Color>[
        Color(0xFFFF2A6D), // Vibrant Neon Pink
        Color(0xFF05D9E8), // Electric Cyan
        Color(0xFF01012B), // Deep Blue
        Color(0xFFF5A623), // Bright Orange
        Color(0xFF7ED321), // Fresh Green
        Color(0xFFBD10E0), // Hot Purple
      ],
      CelebrationType.streakMilestone => const <Color>[
        Color(0xFF5AC8FA), // Electric Cyan
        Color(0xFF2979FF), // Bright Blue
        Color(0xFFD500F9), // Intense Neon Magenta
        Color(0xFFECEFF1), // Silver Sparkle
      ],
    };
  }

  ParticleShape _getShapeForType(CelebrationType type) {
    final val = _random.nextDouble();
    return switch (type) {
      CelebrationType.personalRecord =>
        val < 0.4
            ? ParticleShape.goldCoin
            : (val < 0.8 ? ParticleShape.star : ParticleShape.circle),
      CelebrationType.challengeClaim =>
        val < 0.45
            ? ParticleShape.confettiSquare
            : (val < 0.85
                  ? ParticleShape.confettiRibbon
                  : ParticleShape.circle),
      CelebrationType.streakMilestone =>
        val < 0.5
            ? ParticleShape.sparkle
            : (val < 0.85 ? ParticleShape.star : ParticleShape.circle),
    };
  }

  void _updateParticles() {
    final t = _controller.value;

    for (final p in _particles) {
      // Apply gravity
      final gravity = switch (widget.type) {
        CelebrationType.challengeClaim => 0.12, // Floaty gravity
        CelebrationType.streakMilestone => 0.45, // Fast spark drop
        CelebrationType.personalRecord => 0.35, // Firework arc
      };
      p.vy += gravity;

      // Apply air friction / drag
      final drag = switch (widget.type) {
        CelebrationType.challengeClaim => 0.97,
        CelebrationType.streakMilestone => 0.94,
        CelebrationType.personalRecord => 0.95,
      };
      p.vx *= drag;
      p.vy *= drag;

      // Update positions
      p.x += p.vx;
      p.y += p.vy;

      // Apply fluttery horizontal sway for confetti
      if (p.shape == ParticleShape.confettiSquare ||
          p.shape == ParticleShape.confettiRibbon) {
        final sway =
            math.sin(_controller.value * p.swaySpeed + p.swayOffset) *
            p.swayAmplitude *
            0.25;
        p.x += sway;
      }

      // Rotate particle
      p.rotation += p.rotationSpeed;

      // Smooth fade out towards the end of the life cycle
      if (t > 0.4) {
        p.opacity = (1.0 - t) / 0.6;
        if (p.opacity < 0.0) p.opacity = 0.0;
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: ExcludeSemantics(
        child: RepaintBoundary(
          child: CustomPaint(
            isComplex: true,
            willChange: true,
            size: Size.infinite,
            painter: ParticleExplosionPainter(
              particles: _particles,
              progressListenable: _controller,
              customOrigin: widget.customOrigin,
            ),
          ),
        ),
      ),
    );
  }
}

class ParticleExplosionPainter extends CustomPainter {
  ParticleExplosionPainter({
    required this.particles,
    this.progress = 0.0,
    this.progressListenable,
    this.customOrigin,
  }) : super(repaint: progressListenable);

  final List<ExplosionParticle> particles;
  final double progress;
  final Animation<double>? progressListenable;
  final Offset? customOrigin;

  static final Paint _paintObj = Paint()..style = PaintingStyle.fill;
  static final Paint _strokePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.0;
  static final Paint _innerPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.0;
  static final Paint _ribbonPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;
  static final Paint _sparkleGlowPaint = Paint();
  static final Paint _circleGlowPaint = Paint();

  static final Path _starPath = Path();
  static final Path _sparklePath = Path();
  static final Path _ribbonPath = Path();

  @override
  void paint(Canvas canvas, Size size) {
    // If custom origin is not provided, use the center of the viewport
    final origin = customOrigin ?? Offset(size.width / 2, size.height / 2);
    canvas.save();
    canvas.translate(origin.dx, origin.dy);

    for (final p in particles) {
      if (p.opacity <= 0.0) continue;

      _paintObj.color = p.color.withValues(alpha: p.opacity);
      canvas.save();
      canvas.translate(p.x, p.y);
      canvas.rotate(p.rotation);

      switch (p.shape) {
        case ParticleShape.goldCoin:
          // Draw 3D gold coin
          _strokePaint
            ..color = const Color(0xFFB8860B).withValues(alpha: p.opacity * 0.8)
            ..strokeWidth = 1.5;
          canvas.drawCircle(Offset.zero, p.radius, _paintObj);
          canvas.drawCircle(Offset.zero, p.radius, _strokePaint);

          _innerPaint.color = Colors.white.withValues(alpha: p.opacity * 0.5);
          canvas.drawCircle(Offset.zero, p.radius * 0.6, _innerPaint);
          break;

        case ParticleShape.star:
          // Draw star
          _buildStarPath(p.radius);
          _strokePaint
            ..color = const Color(0xFFC5A029).withValues(alpha: p.opacity * 0.7)
            ..strokeWidth = 1.0;
          canvas.drawPath(_starPath, _paintObj);
          canvas.drawPath(_starPath, _strokePaint);
          break;

        case ParticleShape.confettiSquare:
          // Draw rectangular confetti piece
          final rect = Rect.fromCenter(
            center: Offset.zero,
            width: p.radius * 1.6,
            height: p.radius * 0.9,
          );
          canvas.drawRect(rect, _paintObj);
          break;

        case ParticleShape.confettiRibbon:
          // Draw twisted ribbon/curled line
          _ribbonPath.reset();
          _ribbonPath.moveTo(-p.radius, -p.radius * 0.5);
          _ribbonPath.quadraticBezierTo(0, p.radius, p.radius, -p.radius * 0.5);
          _ribbonPaint
            ..color = p.color.withValues(alpha: p.opacity)
            ..strokeWidth = p.radius * 0.4;
          canvas.drawPath(_ribbonPath, _ribbonPaint);
          break;

        case ParticleShape.sparkle:
          // Draw premium 4-point star/sparkle
          _buildSparklePath(p.radius);
          canvas.drawPath(_sparklePath, _paintObj);

          _sparkleGlowPaint.color = p.color.withValues(alpha: p.opacity * 0.25);
          canvas.drawCircle(Offset.zero, p.radius * 1.8, _sparkleGlowPaint);
          break;

        case ParticleShape.circle:
          canvas.drawCircle(Offset.zero, p.radius * 0.7, _paintObj);

          // Glow effect
          _circleGlowPaint.color = p.color.withValues(alpha: p.opacity * 0.15);
          canvas.drawCircle(Offset.zero, p.radius * 1.5, _circleGlowPaint);
          break;
      }

      canvas.restore();
    }

    canvas.restore();
  }

  void _buildStarPath(double radius) {
    _starPath.reset();
    const numberOfPoints = 5;
    final double halfPi = math.pi / 2;
    final double angle = (2 * math.pi) / numberOfPoints;
    final double innerRadius = radius * 0.4;

    for (int i = 0; i < numberOfPoints; i++) {
      final double outerX = math.cos(i * angle - halfPi) * radius;
      final double outerY = math.sin(i * angle - halfPi) * radius;
      final double innerX =
          math.cos(i * angle + angle / 2 - halfPi) * innerRadius;
      final double innerY =
          math.sin(i * angle + angle / 2 - halfPi) * innerRadius;

      if (i == 0) {
        _starPath.moveTo(outerX, outerY);
      } else {
        _starPath.lineTo(outerX, outerY);
      }
      _starPath.lineTo(innerX, innerY);
    }
    _starPath.close();
  }

  void _buildSparklePath(double radius) {
    _sparklePath.reset();
    // 4-point star shape
    _sparklePath.moveTo(0, -radius);
    _sparklePath.quadraticBezierTo(0, 0, radius, 0);
    _sparklePath.quadraticBezierTo(0, 0, 0, radius);
    _sparklePath.quadraticBezierTo(0, 0, -radius, 0);
    _sparklePath.quadraticBezierTo(0, 0, 0, -radius);
    _sparklePath.close();
  }

  @override
  bool shouldRepaint(covariant ParticleExplosionPainter oldDelegate) => true;
}
