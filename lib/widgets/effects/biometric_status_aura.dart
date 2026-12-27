import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../theme/app_motion.dart';

enum BiometricAuraState {
  peakReadiness, // 85-100% - Emerald Green
  trainingOptimal, // 65-84% - Electric Cyan
  recoveryNeeded, // 40-64% - Amber Orange
  exhausted, // < 40% - Deep Coral / Red
  raceDayPeak, // Cosmic Gold & Electric Violet
}

class BiometricStatusAura extends StatefulWidget {
  const BiometricStatusAura({
    super.key,
    required this.child,
    this.readinessScore = 92,
    this.isRaceDay = false,
    this.size = 84.0,
    this.strokeWidth = 3.5,
  });

  final Widget child;
  final int readinessScore;
  final bool isRaceDay;
  final double size;
  final double strokeWidth;

  @override
  State<BiometricStatusAura> createState() => _BiometricStatusAuraState();
}

class _BiometricStatusAuraState extends State<BiometricStatusAura>
    with SingleTickerProviderStateMixin {
  late final AnimationController _auraController;

  @override
  void initState() {
    super.initState();
    _auraController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    );
  }

  bool _playedOnce = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppMotion.shouldPauseContinuous(context)) {
      _auraController.stop(canceled: false);
      _playedOnce = true;
    } else if (!_playedOnce && !_auraController.isAnimating) {
      _playedOnce = true;
      _auraController.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _auraController.dispose();
    super.dispose();
  }

  BiometricAuraState get _currentState {
    if (widget.isRaceDay) {
      return BiometricAuraState.raceDayPeak;
    }
    if (widget.readinessScore >= 85) {
      return BiometricAuraState.peakReadiness;
    }
    if (widget.readinessScore >= 65) {
      return BiometricAuraState.trainingOptimal;
    }
    if (widget.readinessScore >= 40) {
      return BiometricAuraState.recoveryNeeded;
    }
    return BiometricAuraState.exhausted;
  }

  List<Color> _auraColors(BiometricAuraState state) {
    switch (state) {
      case BiometricAuraState.peakReadiness:
        return const [
          Color(0xFF22C55E),
          Color(0xFF10B981),
          Color(0xFF5AC8FA),
          Color(0xFF22C55E),
        ];
      case BiometricAuraState.trainingOptimal:
        return const [
          Color(0xFF00D1FA),
          Color(0xFF38BDF8),
          Color(0xFF6366F1),
          Color(0xFF00D1FA),
        ];
      case BiometricAuraState.recoveryNeeded:
        return const [
          Color(0xFFF59E0B),
          Color(0xFFF97316),
          Color(0xFFFFD122),
          Color(0xFFF59E0B),
        ];
      case BiometricAuraState.exhausted:
        return const [
          Color(0xFFFF4466),
          Color(0xFFE11D48),
          Color(0xFFFF2A85),
          Color(0xFFFF4466),
        ];
      case BiometricAuraState.raceDayPeak:
        return const [
          Color(0xFFFFD700),
          Color(0xFFA855F7),
          Color(0xFFEC4899),
          Color(0xFFFFD700),
        ];
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = _auraColors(_currentState);

    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Animated Glowing Halo
          AnimatedBuilder(
            animation: _auraController,
            builder: (context, _) {
              return ExcludeSemantics(
                child: RepaintBoundary(
                  child: CustomPaint(
                    isComplex: true,
                    willChange: true,
                    size: Size(widget.size, widget.size),
                    painter: _AuraRingPainter(
                      rotation: _auraController.value * 2 * math.pi,
                      colors: colors,
                      strokeWidth: widget.strokeWidth,
                    ),
                  ),
                ),
              );
            },
          ),
          // Embedded Child Avatar / Icon
          ClipOval(
            child: SizedBox(
              width: widget.size - (widget.strokeWidth * 4),
              height: widget.size - (widget.strokeWidth * 4),
              child: widget.child,
            ),
          ),
        ],
      ),
    );
  }
}

class _AuraRingPainter extends CustomPainter {
  final double rotation;
  final List<Color> colors;
  final double strokeWidth;

  static final Paint _glowPaint = Paint()..style = PaintingStyle.stroke;
  static final Paint _corePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;
  static final Paint _nodePaint = Paint()
    ..color = Colors.white
    ..style = PaintingStyle.fill;

  _AuraRingPainter({
    required this.rotation,
    required this.colors,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - strokeWidth * 2) / 2;

    // 1. Ambient Glow Pass
    _glowPaint
      ..shader = SweepGradient(
        colors: colors,
        transform: GradientRotation(rotation),
      ).createShader(Rect.fromCircle(center: center, radius: radius))
      ..strokeWidth = strokeWidth * 2.2;

    canvas.drawCircle(center, radius, _glowPaint);

    // 2. Crisp Neon Core Ring
    _corePaint
      ..shader = SweepGradient(
        colors: colors,
        transform: GradientRotation(rotation),
      ).createShader(Rect.fromCircle(center: center, radius: radius))
      ..strokeWidth = strokeWidth;

    canvas.drawCircle(center, radius, _corePaint);

    // 3. Orbiting Energy Node
    final nodeAngle = rotation;
    final nodeOffset = Offset(
      center.dx + radius * math.cos(nodeAngle),
      center.dy + radius * math.sin(nodeAngle),
    );

    canvas.drawCircle(nodeOffset, strokeWidth * 0.9, _nodePaint);
  }

  @override
  bool shouldRepaint(covariant _AuraRingPainter oldDelegate) {
    return oldDelegate.rotation != rotation ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}
