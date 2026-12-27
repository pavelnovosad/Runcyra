import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'dart:math' as math;
import 'dart:ui' as ui;
import '../theme/app_motion.dart';

class ThreeDProgressRing extends StatefulWidget {
  final double progress; // 0.0 to 1.0
  final double size;
  final double strokeWidth;
  final Color accentColor;
  final List<Color>? gradientColors;
  final Widget? child;
  final bool showTicks;
  final bool showLiquid; // Optional wave-based fluid filling

  const ThreeDProgressRing({
    super.key,
    required this.progress,
    required this.size,
    required this.accentColor,
    this.strokeWidth = 10.0,
    this.gradientColors,
    this.child,
    this.showTicks = false,
    this.showLiquid = false,
  });

  @override
  State<ThreeDProgressRing> createState() => _ThreeDProgressRingState();
}

class _ThreeDProgressRingState extends State<ThreeDProgressRing>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );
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
    // Generate harmonious WHOOP-style gradient colors if none are provided
    final colors =
        widget.gradientColors ?? _defaultGradientColors(widget.accentColor);

    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedBuilder(
        animation: _controller,
        child: widget.child != null
            ? RepaintBoundary(child: widget.child!)
            : null,
        builder: (context, child) {
          // Calculate coordinated animation values
          // 1. Breathing pulse (oscillates between 0.65 and 1.0)
          final double pulse =
              0.65 +
              0.35 * ((math.sin(_controller.value * math.pi * 2) + 1.0) / 2.0);

          // 2. Shimmer progress: sweeps from 0.0 to 1.0 between 0.0 and 0.3 (then remains idle)
          final double shimmerProgress;
          if (_controller.value < 0.3) {
            shimmerProgress = _controller.value / 0.3;
          } else {
            shimmerProgress = -1.0;
          }

          // 3. Liquid wave phase shift
          final double wavePhase = _controller.value * math.pi * 2;

          return Stack(
            alignment: Alignment.center,
            children: [
              RepaintBoundary(
                child: Semantics(
                  image: true,
                  label:
                      'Progress ring: ${(widget.progress.clamp(0.0, 1.0) * 100).round()}%',
                  child: CustomPaint(
                    size: Size(widget.size, widget.size),
                    isComplex: true,
                    willChange: true,
                    painter: _ThreeDProgressRingPainter(
                      progress: widget.progress.clamp(0.0, 1.0),
                      accentColor: widget.accentColor,
                      gradientColors: colors,
                      strokeWidth: widget.strokeWidth,
                      showTicks: widget.showTicks,
                      showLiquid: widget.showLiquid,
                      pulse: pulse,
                      shimmerProgress: shimmerProgress,
                      wavePhase: wavePhase,
                    ),
                  ),
                ),
              ),
              child ?? const SizedBox.shrink(),
            ],
          );
        },
      ),
    );
  }

  List<Color> _defaultGradientColors(Color color) {
    final r = (color.r * 255).round();
    final g = (color.g * 255).round();
    final b = (color.b * 255).round();

    // Green (Recovery/Success)
    if (r < 80 && g > 180 && b < 120) {
      return [
        const Color(0xFF0284C7), // Deep cyan-blue
        const Color(0xFF22C55E), // Vibrant green
        const Color(0xFF4ADE80), // Neon light green
      ];
    }
    // Orange/Yellow (Strain/Warning)
    if (r > 200 && b < 100) {
      return [
        const Color(0xFFEA580C), // Saturated deep orange
        const Color(0xFFF59E0B), // Golden orange
        const Color(0xFFFCD34D), // Soft gold yellow
      ];
    }
    // Purple/Indigo (Sleep/Wellness)
    if (r > 100 && b > 180) {
      return [
        const Color(0xFF4F46E5), // Indigo
        const Color(0xFF8B5CF6), // Purple
        const Color(0xFFEC4899), // Pink
      ];
    }

    // Fallback: build a glossy gradient based on the accent color using HSL
    final hsl = HSLColor.fromColor(color);
    final shadowHsl = hsl.withLightness((hsl.lightness - 0.15).clamp(0.0, 1.0));
    final highlightHsl = hsl.withLightness(
      (hsl.lightness + 0.15).clamp(0.0, 1.0),
    );

    return [shadowHsl.toColor(), color, highlightHsl.toColor()];
  }
}

class _ThreeDProgressRingPainter extends CustomPainter {
  final double progress;
  final Color accentColor;
  final List<Color> gradientColors;
  final double strokeWidth;
  final bool showTicks;
  final bool showLiquid;
  final double pulse;
  final double shimmerProgress;
  final double wavePhase;

  static final List<double> _tickCos = List<double>.generate(
    60,
    (i) => math.cos(-math.pi / 2 + (i / 60) * math.pi * 2),
  );
  static final List<double> _tickSin = List<double>.generate(
    60,
    (i) => math.sin(-math.pi / 2 + (i / 60) * math.pi * 2),
  );

  _ThreeDProgressRingPainter({
    required this.progress,
    required this.accentColor,
    required this.gradientColors,
    required this.strokeWidth,
    required this.showTicks,
    required this.showLiquid,
    required this.pulse,
    required this.shimmerProgress,
    required this.wavePhase,
  });

  static final Paint _paintTrack = Paint()
    ..color = const Color(0xFF070B12).withValues(alpha: 0.75)
    ..style = PaintingStyle.stroke;
  static final Paint _paintTrackOuterRim = Paint()
    ..color = Colors.white.withValues(alpha: 0.08)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.0;
  static final Paint _paintTrackInnerRim = Paint()
    ..color = Colors.black.withValues(alpha: 0.50)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.0;
  static final Path _clipPath = Path();
  static final Paint _wavePaint1 = Paint()..style = PaintingStyle.fill;
  static final Paint _wavePaint2 = Paint()..style = PaintingStyle.fill;
  static final Path _pathWave1 = Path();
  static final Path _pathWave2 = Path();
  static final Paint _tickPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.3
    ..strokeCap = StrokeCap.round;
  static final Paint _paintGlow = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;
  static final Paint _paintDropShadow = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..color = Colors.black.withValues(alpha: 0.35);
  static final Paint _paintProgress = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;
  static final Paint _paintHighlight = Paint()
    ..color = Colors.white.withValues(alpha: 0.38)
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;
  static final Paint _shinePaint = Paint()..style = PaintingStyle.fill;
  static final Path _outerClipPath = Path();

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - strokeWidth - 6) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    // 1. 3D Inset Track (WHOOP groove effect)
    // Draw a dark sunken groove channel
    _paintTrack.strokeWidth = strokeWidth + 4;
    canvas.drawCircle(center, radius, _paintTrack);

    // Subtle inner & outer rim highlights for the groove depth
    canvas.drawCircle(
      center,
      radius + (strokeWidth / 2) + 2,
      _paintTrackOuterRim,
    );

    canvas.drawCircle(
      center,
      radius - (strokeWidth / 2) - 2,
      _paintTrackInnerRim,
    );

    // 2. Sinusoidal waving liquid fill (optional)
    if (showLiquid && progress > 0.01) {
      final innerRadius = radius - (strokeWidth / 2) - 2;
      _clipPath
        ..reset()
        ..addOval(Rect.fromCircle(center: center, radius: innerRadius));
      canvas.save();
      canvas.clipPath(_clipPath);

      _wavePaint1.color = accentColor.withValues(alpha: 0.16);
      _wavePaint2.color = accentColor.withValues(alpha: 0.08);

      // Adjust height based on progress (from bottom to top)
      final fillHeight = size.height - (size.height * progress);

      // Draw back wave (offset phase and amplitude)
      _pathWave2.reset();
      _pathWave2.moveTo(0, fillHeight);
      for (double x = 0; x <= size.width; x += 4.0) {
        final y = fillHeight + math.sin(x * 0.06 - wavePhase + math.pi) * 3.5;
        _pathWave2.lineTo(x, y);
      }
      _pathWave2.lineTo(size.width, size.height);
      _pathWave2.lineTo(0, size.height);
      _pathWave2.close();
      canvas.drawPath(_pathWave2, _wavePaint2);

      // Draw front wave
      _pathWave1.reset();
      _pathWave1.moveTo(0, fillHeight);
      for (double x = 0; x <= size.width; x += 4.0) {
        final y = fillHeight + math.sin(x * 0.05 + wavePhase) * 4.0;
        _pathWave1.lineTo(x, y);
      }
      _pathWave1.lineTo(size.width, size.height);
      _pathWave1.lineTo(0, size.height);
      _pathWave1.close();
      canvas.drawPath(_pathWave1, _wavePaint1);

      canvas.restore();
    }

    // 3. Dial ticks (WHOOP strain ticks / markers)
    if (showTicks) {
      const tickCount = 60;
      for (var i = 0; i < tickCount; i++) {
        // Inner and outer boundaries of the ticks
        final innerTickRadius = radius - (strokeWidth / 2) - 7;
        final outerTickRadius = radius - (strokeWidth / 2) - 2;

        final cosVal = _tickCos[i];
        final sinVal = _tickSin[i];
        final p1 = center + Offset(cosVal, sinVal) * innerTickRadius;
        final p2 = center + Offset(cosVal, sinVal) * outerTickRadius;

        final isCompleted = (i / tickCount) <= progress;
        _tickPaint.color = isCompleted
            ? accentColor.withValues(alpha: 0.55)
            : Colors.white.withValues(alpha: 0.09);

        canvas.drawLine(p1, p2, _tickPaint);
      }
    }

    final startAngle = -math.pi / 2;
    final sweepAngle = 2 * math.pi * progress;

    if (sweepAngle > 0.001) {
      // 4. Neon Glow Underlay (Self-illuminated breathing halo)
      _paintGlow.strokeWidth = strokeWidth + 6;
      _paintGlow.color = accentColor.withValues(alpha: 0.28 * pulse);
      canvas.drawArc(rect, startAngle, sweepAngle, false, _paintGlow);

      // Deep Shadow to lift the active progress above the track
      _paintDropShadow.strokeWidth = strokeWidth;
      canvas.drawArc(rect, startAngle, sweepAngle, false, _paintDropShadow);

      // 5. Main 3D Progress Arc (With Glossy Sweep Gradient)
      _paintProgress.strokeWidth = strokeWidth;
      _paintProgress.shader = SweepGradient(
        colors: gradientColors,
        startAngle: 0.0,
        endAngle: math.pi * 2,
        transform: const GradientRotation(-math.pi / 2),
      ).createShader(rect);

      canvas.drawArc(rect, startAngle, sweepAngle, false, _paintProgress);

      // 6. 3D Specular Highlight (The glossy light reflection along the tube)
      _paintHighlight.strokeWidth = strokeWidth * 0.18;
      final highlightRect = Rect.fromCircle(
        center: center,
        radius: radius - 1.2,
      );
      // Shorten slightly on both ends to avoid overflowing the rounded cap edge
      final highlightStartAngle = startAngle + 0.04;
      final highlightSweepAngle = sweepAngle - 0.08;

      if (highlightSweepAngle > 0) {
        canvas.drawArc(
          highlightRect,
          highlightStartAngle,
          highlightSweepAngle,
          false,
          _paintHighlight,
        );
      }
    }

    // 7. Specular Glass Shimmer (reflection sweep over the entire ring)
    if (shimmerProgress >= 0.0 && shimmerProgress <= 1.0) {
      final double offset =
          shimmerProgress * size.width * 2.2 - size.width * 0.6;
      _shinePaint.shader = ui.Gradient.linear(
        Offset(offset, 0),
        Offset(offset + size.width * 0.4, size.height),
        [
          Colors.transparent,
          Colors.white.withValues(alpha: 0.12),
          Colors.white.withValues(alpha: 0.22),
          Colors.white.withValues(alpha: 0.12),
          Colors.transparent,
        ],
        [0.0, 0.45, 0.5, 0.55, 1.0],
      );

      // Clip to the outer boundary of the track (excluding overflow)
      _outerClipPath
        ..reset()
        ..addOval(
          Rect.fromCircle(
            center: center,
            radius: radius + (strokeWidth / 2) + 2,
          ),
        );
      canvas.save();
      canvas.clipPath(_outerClipPath);
      canvas.drawRect(
        Rect.fromLTWH(0, 0, size.width, size.height),
        _shinePaint,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ThreeDProgressRingPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.accentColor != accentColor ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.showTicks != showTicks ||
        !listEquals(oldDelegate.gradientColors, gradientColors) ||
        oldDelegate.showLiquid != showLiquid ||
        oldDelegate.pulse != pulse ||
        oldDelegate.shimmerProgress != shimmerProgress ||
        oldDelegate.wavePhase != wavePhase;
  }
}
