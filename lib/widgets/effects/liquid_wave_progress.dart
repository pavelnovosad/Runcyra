import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../theme/app_motion.dart';

class LiquidWaveProgressIndicator extends StatefulWidget {
  const LiquidWaveProgressIndicator({
    super.key,
    required this.value,
    this.height = 16.0,
    this.borderRadius = 8.0,
    this.glowColor = const Color(0xFF39E9FF),
    this.waveColor = const Color(0xFF3778FF),
    this.backgroundColor,
  });

  final double value; // Progress value between 0.0 and 1.0
  final double height;
  final double borderRadius;
  final Color glowColor;
  final Color waveColor;
  final Color? backgroundColor;

  @override
  State<LiquidWaveProgressIndicator> createState() =>
      _LiquidWaveProgressIndicatorState();
}

class _LiquidWaveProgressIndicatorState
    extends State<LiquidWaveProgressIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );
    AppMotion.pauseLiveUpdates.addListener(_syncWaveMotion);
  }

  void _syncWaveMotion() {
    if (!mounted) return;
    if (AppMotion.shouldPauseContinuous(context)) {
      _controller.stop(canceled: false);
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncWaveMotion();
  }

  @override
  void dispose() {
    AppMotion.pauseLiveUpdates.removeListener(_syncWaveMotion);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final effectiveRadius = BorderRadius.circular(widget.borderRadius);
    final bg = widget.backgroundColor ?? Colors.white.withValues(alpha: 0.06);

    return Container(
      width: double.infinity,
      height: widget.height,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: effectiveRadius,
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.06),
          width: 0.8,
        ),
        boxShadow: [
          BoxShadow(
            color: widget.glowColor.withValues(alpha: 0.12 * widget.value),
            blurRadius: 12,
            spreadRadius: -1,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: effectiveRadius - BorderRadius.circular(0.8),
        child: RepaintBoundary(
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              return Semantics(
                image: true,
                label:
                    'Progress ${(widget.value.clamp(0.0, 1.0) * 100).round()}%',
                child: ExcludeSemantics(
                  child: CustomPaint(
                    isComplex: true,
                    willChange: true,
                    size: Size(double.infinity, widget.height),
                    painter: _LiquidWavePainter(
                      value: widget.value.clamp(0.0, 1.0),
                      animationValue: _controller.value,
                      glowColor: widget.glowColor,
                      waveColor: widget.waveColor,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _LiquidWavePainter extends CustomPainter {
  _LiquidWavePainter({
    required this.value,
    required this.animationValue,
    required this.glowColor,
    required this.waveColor,
  });

  final double value;
  final double animationValue;
  final Color glowColor;
  final Color waveColor;

  static final Path _backPath = Path();
  static final Path _frontPath = Path();
  static final Path _crestPath = Path();

  static final Paint _backPaint = Paint();
  static final Paint _frontPaint = Paint();
  static final Paint _crestPaint = Paint()
    ..color = Colors.white.withValues(alpha: 0.32)
    ..strokeWidth = 1.2
    ..style = PaintingStyle.stroke;

  @override
  void paint(Canvas canvas, Size size) {
    if (value <= 0.0) return;

    final fillWidth = size.width * value;
    final waveHeight = size.height * 0.22;
    final yCenter = size.height * 0.45;

    final double phase1 = animationValue * 2 * math.pi;
    final double phase2 = (animationValue + 0.35) * 2 * math.pi;

    // Draw back translucent wave
    _backPath.reset();
    _backPath.moveTo(0, size.height);

    for (double x = 0; x <= fillWidth; x += 4.0) {
      final double y =
          yCenter +
          math.sin(x * 0.038 + phase1) *
              waveHeight *
              (1.0 - (x / fillWidth) * 0.4);
      _backPath.lineTo(x, y);
    }
    _backPath.lineTo(fillWidth, size.height);
    _backPath.close();

    _backPaint.shader = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        glowColor.withValues(alpha: 0.35),
        waveColor.withValues(alpha: 0.18),
      ],
    ).createShader(Rect.fromLTWH(0, 0, fillWidth, size.height));
    canvas.drawPath(_backPath, _backPaint);

    // Draw front wave
    _frontPath.reset();
    _frontPath.moveTo(0, size.height);

    for (double x = 0; x <= fillWidth; x += 4.0) {
      final double y =
          yCenter +
          math.sin(x * 0.032 - phase2) *
              waveHeight *
              (0.8 + math.sin(phase1) * 0.2);
      _frontPath.lineTo(x, y);
    }
    _frontPath.lineTo(fillWidth, size.height);
    _frontPath.close();

    _frontPaint.shader = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [glowColor, waveColor.withValues(alpha: 0.62)],
    ).createShader(Rect.fromLTWH(0, 0, fillWidth, size.height));
    canvas.drawPath(_frontPath, _frontPaint);

    // Add crest shining highlight
    _crestPath.reset();
    _crestPath.moveTo(0, yCenter + math.sin(-phase2) * waveHeight);
    for (double x = 0; x <= fillWidth; x += 4) {
      final double y =
          yCenter +
          math.sin(x * 0.032 - phase2) *
              waveHeight *
              (0.8 + math.sin(phase1) * 0.2);
      _crestPath.lineTo(x, y);
    }
    canvas.drawPath(_crestPath, _crestPaint);
  }

  @override
  bool shouldRepaint(covariant _LiquidWavePainter oldDelegate) {
    return oldDelegate.value != value ||
        oldDelegate.animationValue != animationValue ||
        oldDelegate.glowColor != glowColor ||
        oldDelegate.waveColor != waveColor;
  }
}
