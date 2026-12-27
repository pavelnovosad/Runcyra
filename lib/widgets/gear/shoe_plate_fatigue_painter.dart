import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../services/preferences/unit_preferences_service.dart';
import '../common/accessible_visual_encoding.dart';
import '../../theme/app_motion.dart';

class ShoePlateFatigueVisualizer extends StatefulWidget {
  const ShoePlateFatigueVisualizer({
    super.key,
    required this.rigidity,
    this.mileageKm = 340.0,
    this.maxMileageKm = 600.0,
    this.accentColor = const Color(0xFF00D1FA),
  });

  final double rigidity; // 0.1 to 1.0
  final double mileageKm;
  final double maxMileageKm;
  final Color accentColor;

  @override
  State<ShoePlateFatigueVisualizer> createState() =>
      _ShoePlateFatigueVisualizerState();
}

class _ShoePlateFatigueVisualizerState extends State<ShoePlateFatigueVisualizer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _deflectController;

  @override
  void initState() {
    super.initState();
    _deflectController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 950),
    );
    AppMotion.pauseLiveUpdates.addListener(_syncDeflectMotion);
  }

  void _syncDeflectMotion() {
    if (!mounted) return;
    if (AppMotion.shouldPauseContinuous(context)) {
      _deflectController.stop(canceled: false);
    } else if (!_deflectController.isAnimating) {
      _deflectController.repeat(reverse: true);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncDeflectMotion();
  }

  @override
  void dispose() {
    AppMotion.pauseLiveUpdates.removeListener(_syncDeflectMotion);
    _deflectController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _deflectController,
      builder: (context, _) {
        return RepaintBoundary(
          child: Semantics(
            image: true,
            label:
                'Carbon plate stiffness chart, ${(widget.rigidity * 100).round()}% rigidity at ${UnitPreferencesService.instance.distanceInPreferredUnit(widget.mileageKm).round()} of ${UnitPreferencesService.instance.formatDistance(widget.maxMileageKm, decimals: 0)}',
            child: ExcludeSemantics(
              child: CustomPaint(
                size: const Size(double.infinity, 120),
                isComplex: true,
                willChange: true,
                painter: _ShoePlatePainter(
                  rigidity: widget.rigidity,
                  mileageRatio: (widget.mileageKm / widget.maxMileageKm).clamp(
                    0.0,
                    1.0,
                  ),
                  accentColor: widget.accentColor,
                  bouncePhase: _deflectController.value,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ShoePlatePainter extends CustomPainter {
  final double rigidity;
  final double mileageRatio;
  final Color accentColor;
  final double bouncePhase;

  _ShoePlatePainter({
    required this.rigidity,
    required this.mileageRatio,
    required this.accentColor,
    required this.bouncePhase,
  });

  static final Path _foamPath = Path();
  static final Paint _foamPaint = Paint()
    ..color = const Color(0xFF1F2633)
    ..style = PaintingStyle.fill;

  static final Path _platePath = Path();
  static final Paint _plateGlowPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;

  static final Paint _nodePaint = Paint()
    ..color = Colors.white
    ..style = PaintingStyle.fill;

  static final Paint _wearGlowPaint = Paint();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // 1. Foam Outsole Layer
    final deflectionY =
        (1.0 - rigidity) * 14.0 * math.sin(bouncePhase * math.pi);

    _foamPath.reset();
    _foamPath.moveTo(w * 0.08, h * 0.72);
    _foamPath.quadraticBezierTo(
      w * 0.35,
      h * 0.65 + deflectionY * 0.5,
      w * 0.60,
      h * 0.75 + deflectionY,
    );
    _foamPath.quadraticBezierTo(w * 0.85, h * 0.85, w * 0.95, h * 0.55);
    _foamPath.lineTo(w * 0.95, h * 0.88);
    _foamPath.quadraticBezierTo(w * 0.50, h * 0.92, w * 0.08, h * 0.88);
    _foamPath.close();
    canvas.drawPath(_foamPath, _foamPaint);

    // 2. Carbon Fiber Spoon Plate
    _platePath.reset();
    _platePath.moveTo(w * 0.12, h * 0.70);
    _platePath.cubicTo(
      w * 0.35,
      h * 0.60 + deflectionY * 0.4,
      w * 0.65,
      h * 0.72 + deflectionY * 1.2,
      w * 0.92,
      h * 0.48 - (rigidity * 8),
    );

    // Dynamic Carbon Weave Glow
    _plateGlowPaint.color = accentColor.withValues(alpha: 0.85);
    _plateGlowPaint.strokeWidth = 4.5 + (rigidity * 2.5);

    canvas.drawPath(_platePath, _plateGlowPaint);

    // 3. Carbon Plate Stress Nodes (Forefoot, Arch, Heel)
    // Forefoot Energy Pivot
    canvas.drawCircle(
      Offset(w * 0.88, h * 0.52 - (rigidity * 7)),
      4.0,
      _nodePaint,
    );
    // Midfoot Arch fulcrum
    canvas.drawCircle(
      Offset(w * 0.55, h * 0.68 + deflectionY * 0.9),
      3.5,
      _nodePaint,
    );
    // Heel Wedge
    canvas.drawCircle(Offset(w * 0.16, h * 0.70), 3.0, _nodePaint);

    // 4. Foam Fatigue Heatmap indicator (Green <= 40% Fresh, Yellow 40-75% Mid-Life, Red > 75% Replace)
    Color wearColor = const Color(0xFF22C55E);
    VisualGlyphShape wearShape = VisualGlyphShape.checkCircle;
    if (mileageRatio > 0.75) {
      wearColor = const Color(0xFFFF4466);
      wearShape = VisualGlyphShape.crossCircle;
    } else if (mileageRatio > 0.40) {
      wearColor = const Color(0xFFFFD122);
      wearShape = VisualGlyphShape.triangle;
    }

    final wearCenter = Offset(w * 0.85, h * 0.78);
    _wearGlowPaint.color = wearColor.withValues(alpha: 0.35);
    canvas.drawCircle(wearCenter, 16, _wearGlowPaint);
    drawVisualGlyph(
      canvas,
      wearCenter,
      9.0,
      wearShape,
      wearColor,
      foregroundColor: const Color(0xFF111111),
      strokeWidth: 1.8,
    );
  }

  @override
  bool shouldRepaint(covariant _ShoePlatePainter oldDelegate) {
    return oldDelegate.rigidity != rigidity ||
        oldDelegate.mileageRatio != mileageRatio ||
        oldDelegate.bouncePhase != bouncePhase;
  }
}
