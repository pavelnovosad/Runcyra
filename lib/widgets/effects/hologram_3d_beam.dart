import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../theme/app_motion.dart';

/// A futuristic 3D holographic projection beam widget.
/// Features a glowing projector base, volumetric light cone, animated scanlines,
/// rising energy particles, and a levitating 3D holographic child.
class Hologram3DBeam extends StatefulWidget {
  const Hologram3DBeam({
    super.key,
    required this.child,
    this.beamColor = const Color(0xFF00D1FA),
    this.width = 240.0,
    this.height = 320.0,
    this.emitterHeight = 44.0,
    this.enableParticles = true,
    this.enableScanlines = true,
    this.enableFloatingBob = true,
    this.enableGlitch = false,
  });

  final Widget child;
  final Color beamColor;
  final double width;
  final double height;
  final double emitterHeight;
  final bool enableParticles;
  final bool enableScanlines;
  final bool enableFloatingBob;
  final bool enableGlitch;

  @override
  State<Hologram3DBeam> createState() => _Hologram3DBeamState();
}

class _Hologram3DBeamState extends State<Hologram3DBeam>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  final List<_MoteParticle> _particles = [];
  final math.Random _random = math.Random(1337);

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );

    if (widget.enableParticles) {
      for (int i = 0; i < 28; i++) {
        _particles.add(
          _MoteParticle(
            x: _random.nextDouble(),
            y: _random.nextDouble(),
            speed: 0.15 + _random.nextDouble() * 0.45,
            size: 1.2 + _random.nextDouble() * 2.4,
            opacity: 0.2 + _random.nextDouble() * 0.6,
          ),
        );
      }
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
        final double bob = widget.enableFloatingBob
            ? math.sin(t * math.pi * 2) * 8.0
            : 0.0;
        final double tilt = math.sin(t * math.pi * 2) * 0.08;

        // Occasional micro glitch
        final bool isGlitch =
            widget.enableGlitch && (_random.nextDouble() < 0.04);
        final double glitchOffset = isGlitch
            ? (_random.nextDouble() - 0.5) * 8.0
            : 0.0;

        return SizedBox(
          width: widget.width,
          height: widget.height,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // 1. Volumetric Light Cone and Scanlines
              Positioned.fill(
                child: ExcludeSemantics(
                  child: RepaintBoundary(
                    child: CustomPaint(
                      isComplex: true,
                      willChange: true,
                      painter: _HologramBeamPainter(
                        beamColor: widget.beamColor,
                        emitterHeight: widget.emitterHeight,
                        progress: t,
                        enableScanlines: widget.enableScanlines,
                      ),
                    ),
                  ),
                ),
              ),

              // 2. Rising Energy Motes / Dust Particles
              if (widget.enableParticles)
                Positioned.fill(
                  child: ExcludeSemantics(
                    child: RepaintBoundary(
                      child: CustomPaint(
                        isComplex: true,
                        willChange: true,
                        painter: _HologramMotesPainter(
                          particles: _particles,
                          beamColor: widget.beamColor,
                          progress: t,
                          emitterHeight: widget.emitterHeight,
                        ),
                      ),
                    ),
                  ),
                ),

              // 3. Levitating Holographic Child
              Positioned(
                top: widget.height * 0.18 + bob,
                left: glitchOffset,
                child: Transform.scale(
                  scale: 1.0 + math.sin(t * math.pi * 2) * 0.02,
                  child: Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.identity()
                      ..setEntry(3, 2, 0.0015)
                      ..rotateY(tilt),
                    child: ShaderMask(
                      shaderCallback: (Rect bounds) {
                        return LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            widget.beamColor.withValues(alpha: 0.95),
                            Colors.white.withValues(alpha: 0.85),
                            widget.beamColor.withValues(alpha: 0.70),
                          ],
                        ).createShader(bounds);
                      },
                      blendMode: BlendMode.srcATop,
                      child: Container(
                        decoration: BoxDecoration(
                          boxShadow: [
                            BoxShadow(
                              color: widget.beamColor.withValues(alpha: 0.45),
                              blurRadius: 28.0,
                              spreadRadius: 2.0,
                            ),
                          ],
                        ),
                        child: RepaintBoundary(child: widget.child),
                      ),
                    ),
                  ),
                ),
              ),

              // 4. Emitter Projector Base (at bottom)
              Positioned(
                bottom: 0,
                child: RepaintBoundary(
                  child: _HologramEmitterPedestal(
                    width: widget.width * 0.8,
                    height: widget.emitterHeight,
                    color: widget.beamColor,
                    progress: t,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _MoteParticle {
  double x;
  double y;
  double speed;
  double size;
  double opacity;

  _MoteParticle({
    required this.x,
    required this.y,
    required this.speed,
    required this.size,
    required this.opacity,
  });
}

class _HologramBeamPainter extends CustomPainter {
  final Color beamColor;
  final double emitterHeight;
  final double progress;
  final bool enableScanlines;

  _HologramBeamPainter({
    required this.beamColor,
    required this.emitterHeight,
    required this.progress,
    required this.enableScanlines,
  });

  static final Path _conePath = Path();
  static final Paint _beamPaint = Paint();
  static final Paint _edgePaint = Paint()
    ..strokeWidth = 1.2
    ..style = PaintingStyle.stroke;
  static final Paint _scanlinePaint = Paint()..strokeWidth = 0.8;

  @override
  void paint(Canvas canvas, Size size) {
    final double baseY = size.height - emitterHeight * 0.5;
    final double topY = size.height * 0.05;

    final double baseWidth = size.width * 0.42;
    final double topWidth = size.width * 0.92;

    _conePath
      ..reset()
      ..moveTo(size.width / 2 - baseWidth / 2, baseY)
      ..lineTo(size.width / 2 - topWidth / 2, topY)
      ..lineTo(size.width / 2 + topWidth / 2, topY)
      ..lineTo(size.width / 2 + baseWidth / 2, baseY)
      ..close();

    // Volumetric gradient
    _beamPaint.shader = LinearGradient(
      begin: Alignment.bottomCenter,
      end: Alignment.topCenter,
      colors: [
        beamColor.withValues(alpha: 0.45),
        beamColor.withValues(alpha: 0.16),
        beamColor.withValues(alpha: 0.02),
      ],
      stops: const [0.0, 0.55, 1.0],
    ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));

    canvas.drawPath(_conePath, _beamPaint);

    // Lateral boundary glow lines
    _edgePaint.color = beamColor.withValues(alpha: 0.4);

    canvas.drawLine(
      Offset(size.width / 2 - baseWidth / 2, baseY),
      Offset(size.width / 2 - topWidth / 2, topY),
      _edgePaint,
    );
    canvas.drawLine(
      Offset(size.width / 2 + baseWidth / 2, baseY),
      Offset(size.width / 2 + topWidth / 2, topY),
      _edgePaint,
    );

    // Subtle horizontal scanlines
    if (enableScanlines) {
      _scanlinePaint.color = beamColor.withValues(alpha: 0.09);

      const double lineSpacing = 6.0;
      final double offset = (progress * lineSpacing * 4) % lineSpacing;

      for (double y = topY; y < baseY; y += lineSpacing) {
        final double currentY = y + offset;
        if (currentY >= baseY) continue;

        final double ratio = (currentY - topY) / (baseY - topY);
        final double curWidth = topWidth + (baseWidth - topWidth) * ratio;
        final double xStart = size.width / 2 - curWidth / 2;
        final double xEnd = size.width / 2 + curWidth / 2;

        canvas.drawLine(
          Offset(xStart, currentY),
          Offset(xEnd, currentY),
          _scanlinePaint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _HologramBeamPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.beamColor != beamColor;
  }
}

class _HologramMotesPainter extends CustomPainter {
  final List<_MoteParticle> particles;
  final Color beamColor;
  final double progress;
  final double emitterHeight;

  _HologramMotesPainter({
    required this.particles,
    required this.beamColor,
    required this.progress,
    required this.emitterHeight,
  });

  static final Paint _pPaint = Paint()..isAntiAlias = true;

  @override
  void paint(Canvas canvas, Size size) {
    final double baseY = size.height - emitterHeight * 0.5;
    final double topY = size.height * 0.05;
    final double baseWidth = size.width * 0.38;
    final double topWidth = size.width * 0.88;

    for (final p in particles) {
      final double curY = (p.y - progress * p.speed) % 1.0;
      final double pixelY = topY + curY * (baseY - topY);

      final double widthAtY = topWidth + (baseWidth - topWidth) * curY;
      final double pixelX = size.width / 2 + (p.x - 0.5) * widthAtY * 0.85;

      _pPaint.color = beamColor.withValues(
        alpha: p.opacity * (1.0 - curY * 0.5),
      );
      canvas.drawCircle(Offset(pixelX, pixelY), p.size, _pPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _HologramMotesPainter oldDelegate) => true;
}

class _HologramEmitterPedestal extends StatelessWidget {
  final double width;
  final double height;
  final Color color;
  final double progress;

  const _HologramEmitterPedestal({
    required this.width,
    required this.height,
    required this.color,
    required this.progress,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Outer metallic platform ring
          Container(
            width: width,
            height: height * 0.55,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(height * 0.28),
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF334155), Color(0xFF161618)],
              ),
              border: Border.all(
                color: color.withValues(alpha: 0.6),
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: color.withValues(alpha: 0.45),
                  blurRadius: 18.0,
                  spreadRadius: 1.0,
                ),
              ],
            ),
          ),

          // Inner glowing emitter core
          Container(
            width: width * 0.55,
            height: height * 0.35,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(height * 0.18),
              gradient: RadialGradient(
                colors: [Colors.white, color, color.withValues(alpha: 0.2)],
                stops: const [0.0, 0.55, 1.0],
              ),
              boxShadow: [
                BoxShadow(
                  color: color.withValues(alpha: 0.8),
                  blurRadius: 16.0,
                  spreadRadius: 2.0,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
