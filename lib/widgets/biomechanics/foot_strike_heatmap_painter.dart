import 'package:flutter/material.dart';
import '../common/accessible_visual_encoding.dart';

import '../../models/running_biomechanics_models.dart';

/// Interactive plantar pressure sole heatmap painter
class FootStrikeHeatmapPainter extends CustomPainter {
  final PlantarPressureMap leftPressure;
  final PlantarPressureMap rightPressure;
  final bool isLeftFootOnly;
  final bool isRightFootOnly;
  final String? selectedZoneKey; // e.g. 'hallux', 'ball', 'heel'

  FootStrikeHeatmapPainter({
    required this.leftPressure,
    required this.rightPressure,
    this.isLeftFootOnly = false,
    this.isRightFootOnly = false,
    this.selectedZoneKey,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (isLeftFootOnly) {
      _drawSingleSole(
        canvas: canvas,
        bounds: Rect.fromLTWH(0, 0, size.width, size.height),
        pressure: leftPressure,
        isLeft: true,
      );
    } else if (isRightFootOnly) {
      _drawSingleSole(
        canvas: canvas,
        bounds: Rect.fromLTWH(0, 0, size.width, size.height),
        pressure: rightPressure,
        isLeft: false,
      );
    } else {
      // Draw both feet side by side
      final footWidth = size.width * 0.46;
      final gap = size.width * 0.08;

      final leftRect = Rect.fromLTWH(0, 0, footWidth, size.height);
      final rightRect = Rect.fromLTWH(
        footWidth + gap,
        0,
        footWidth,
        size.height,
      );

      _drawSingleSole(
        canvas: canvas,
        bounds: leftRect,
        pressure: leftPressure,
        isLeft: true,
      );
      _drawSingleSole(
        canvas: canvas,
        bounds: rightRect,
        pressure: rightPressure,
        isLeft: false,
      );
    }
  }

  void _drawSingleSole({
    required Canvas canvas,
    required Rect bounds,
    required PlantarPressureMap pressure,
    required bool isLeft,
  }) {
    final cx = bounds.center.dx;
    final top = bounds.top + 8;
    final bottom = bounds.bottom - 8;
    final h = bottom - top;
    final w = bounds.width;

    // 1. Build Anatomical Sole Path
    final solePath = _createSolePath(
      cx: cx,
      top: top,
      bottom: bottom,
      width: w,
      height: h,
      isLeft: isLeft,
    );

    // 2. Base Dark Sole Outsole Fill
    final basePaint = Paint()
      ..color = const Color(0xFF161618)
      ..style = PaintingStyle.fill;
    canvas.drawPath(solePath, basePaint);

    // 3. Subtle Cyber Outsole Grid lines
    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.06)
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;

    for (double y = top + 20; y < bottom; y += 18) {
      canvas.drawLine(
        Offset(bounds.left + 8, y),
        Offset(bounds.right - 8, y),
        gridPaint,
      );
    }

    // 4. Draw Pressure Heat Spots (Radial Gradients)
    canvas.save();
    canvas.clipPath(solePath);

    // Define sensor node coordinates relative to bounds
    final sensorNodes = _getSensorNodes(bounds, isLeft);

    for (final entry in sensorNodes.entries) {
      final key = entry.key;
      final center = entry.value;
      final pressureValue = _getPressureForZone(pressure, key);

      _drawHeatGradient(
        canvas: canvas,
        center: center,
        radius: bounds.width * 0.32,
        intensity: pressureValue,
        isSelected: selectedZoneKey == key,
      );
    }

    canvas.restore();

    // 5. High-Tech Sole Outline Stroke
    final strokePaint = Paint()
      ..color = Colors.white24
      ..strokeWidth = 1.8
      ..style = PaintingStyle.stroke;
    canvas.drawPath(solePath, strokePaint);

    // 6. Draw Sensor Point Indicators with contour rings and numeric % readouts (SC 1.4.1)
    final nodePaint = Paint()..style = PaintingStyle.fill;
    for (final entry in sensorNodes.entries) {
      final key = entry.key;
      final center = entry.value;
      final val = _getPressureForZone(pressure, key);
      final int tierRings = val >= 0.65 ? 3 : (val >= 0.35 ? 2 : 1);
      final color = _getHeatColor(val);

      nodePaint.color = color.withValues(alpha: 0.9);
      canvas.drawCircle(center, 4.0, nodePaint);

      final ringPaint = Paint()
        ..color = Colors.black.withValues(alpha: 0.8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5;
      canvas.drawCircle(center, 4.0, ringPaint);

      drawContourRings(
        canvas,
        center,
        6.5,
        tierRings,
        Colors.white.withValues(alpha: 0.78),
        strokeWidth: 1.0,
      );
      drawLabelPill(
        canvas,
        Offset(center.dx, center.dy + 13.0 + (tierRings * 1.4)),
        '${(val * 100).round()}%',
        backgroundColor: Colors.black.withValues(alpha: 0.72),
        textColor: Colors.white,
        fontSize: 7.5,
      );
    }
  }

  Path _createSolePath({
    required double cx,
    required double top,
    required double bottom,
    required double width,
    required double height,
    required bool isLeft,
  }) {
    final path = Path();
    final halfW = width * 0.44;
    final flip = isLeft ? 1.0 : -1.0;

    // Sole contour: Heel -> Lateral arch -> Metatarsal -> Toe box -> Medial arch
    final heelRadius = halfW * 0.65;

    // Start at bottom heel
    path.moveTo(cx, bottom);

    // Heel curve
    path.cubicTo(
      cx - (heelRadius * flip),
      bottom,
      cx - (halfW * 0.7 * flip),
      bottom - height * 0.18,
      cx - (halfW * 0.6 * flip),
      bottom - height * 0.30,
    );

    // Lateral midfoot waist (narrower)
    path.cubicTo(
      cx - (halfW * 0.55 * flip),
      bottom - height * 0.42,
      cx - (halfW * 0.85 * flip),
      bottom - height * 0.60,
      cx - (halfW * 0.95 * flip),
      bottom - height * 0.72,
    );

    // Forefoot metatarsal flare
    path.cubicTo(
      cx - (halfW * flip),
      bottom - height * 0.82,
      cx - (halfW * 0.6 * flip),
      top,
      cx + (halfW * 0.15 * flip),
      top,
    );

    // Big toe box curve
    path.cubicTo(
      cx + (halfW * 0.7 * flip),
      top,
      cx + (halfW * 0.88 * flip),
      top + height * 0.12,
      cx + (halfW * 0.8 * flip),
      top + height * 0.28,
    );

    // Medial arch (curved inwards for human foot arch)
    path.cubicTo(
      cx + (halfW * 0.45 * flip),
      bottom - height * 0.55,
      cx + (halfW * 0.38 * flip),
      bottom - height * 0.38,
      cx + (halfW * 0.6 * flip),
      bottom - height * 0.20,
    );

    // Back to heel
    path.cubicTo(cx + (heelRadius * flip), bottom, cx, bottom, cx, bottom);

    path.close();
    return path;
  }

  Map<String, Offset> _getSensorNodes(Rect bounds, bool isLeft) {
    final cx = bounds.center.dx;
    final top = bounds.top;
    final h = bounds.height;
    final w = bounds.width;
    final flip = isLeft ? 1.0 : -1.0;

    return {
      'hallux': Offset(cx + (w * 0.16 * flip), top + h * 0.14),
      'medialBall': Offset(cx + (w * 0.22 * flip), top + h * 0.28),
      'lateralForefoot': Offset(cx - (w * 0.24 * flip), top + h * 0.32),
      'midfootArch': Offset(cx + (w * 0.08 * flip), top + h * 0.52),
      'heelLateral': Offset(cx - (w * 0.14 * flip), top + h * 0.84),
      'heelMedial': Offset(cx + (w * 0.12 * flip), top + h * 0.84),
    };
  }

  double _getPressureForZone(PlantarPressureMap p, String zoneKey) {
    switch (zoneKey) {
      case 'hallux':
        return p.halluxToe;
      case 'medialBall':
        return p.medialBall;
      case 'lateralForefoot':
        return p.lateralForefoot;
      case 'midfootArch':
        return p.midfootArch;
      case 'heelLateral':
        return p.heelLateral;
      case 'heelMedial':
        return p.heelMedial;
      default:
        return 0.5;
    }
  }

  void _drawHeatGradient({
    required Canvas canvas,
    required Offset center,
    required double radius,
    required double intensity,
    required bool isSelected,
  }) {
    if (intensity <= 0.05) return;

    final color = _getHeatColor(intensity);
    final effectiveRadius = radius * (0.6 + intensity * 0.6);

    final gradient = RadialGradient(
      center: Alignment.center,
      radius: 1.0,
      colors: [
        color.withValues(alpha: 0.85 * intensity),
        color.withValues(alpha: 0.45 * intensity),
        color.withValues(alpha: 0.12 * intensity),
        Colors.transparent,
      ],
      stops: const [0.0, 0.4, 0.75, 1.0],
    );

    final paint = Paint()
      ..shader = gradient.createShader(
        Rect.fromCircle(center: center, radius: effectiveRadius),
      )
      ..blendMode = BlendMode.screen;

    canvas.drawCircle(center, effectiveRadius, paint);

    if (isSelected) {
      final pulsePaint = Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0;
      canvas.drawCircle(center, effectiveRadius * 0.7, pulsePaint);
    }
  }

  Color _getHeatColor(double t) {
    if (t < 0.25) {
      return Color.lerp(
        const Color(0xFF0284C7),
        const Color(0xFF5AC8FA),
        t / 0.25,
      )!;
    } else if (t < 0.55) {
      return Color.lerp(
        const Color(0xFF5AC8FA),
        const Color(0xFFFBBF24),
        (t - 0.25) / 0.30,
      )!;
    } else if (t < 0.80) {
      return Color.lerp(
        const Color(0xFFFBBF24),
        const Color(0xFFEF4444),
        (t - 0.55) / 0.25,
      )!;
    } else {
      return Color.lerp(
        const Color(0xFFEF4444),
        const Color(0xFFFF007A),
        (t - 0.80) / 0.20,
      )!;
    }
  }

  @override
  bool shouldRepaint(covariant FootStrikeHeatmapPainter oldDelegate) {
    return oldDelegate.leftPressure != leftPressure ||
        oldDelegate.rightPressure != rightPressure ||
        oldDelegate.isLeftFootOnly != isLeftFootOnly ||
        oldDelegate.isRightFootOnly != isRightFootOnly ||
        oldDelegate.selectedZoneKey != selectedZoneKey;
  }
}
