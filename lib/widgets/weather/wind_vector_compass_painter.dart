import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../models/aero_wind_radar_models.dart';

/// 360-degree aerodynamic wind vector radar compass painter
/// Ultra-modern, minimalist aeronautical styling with optional radar sweep animation
class WindVectorCompassPainter extends CustomPainter {
  final WindWeatherConditions conditions;
  final double courseHeadingDegrees;
  final SegmentAeroVector? activeSegment;
  final double? sweepAngle; // 0.0 to 2*pi for live radar beam sweep
  final bool showStreamlines;
  final bool isGusting;

  const WindVectorCompassPainter({
    required this.conditions,
    required this.courseHeadingDegrees,
    this.activeSegment,
    this.sweepAngle,
    this.showStreamlines = true,
    this.isGusting = false,
  });

  static Size? _cachedBgSize;
  static Shader? _cachedBgShader;
  static double? _cachedSweepRadius;
  static Shader? _cachedSweepShader;
  static final Map<String, TextPainter> _textPainterCache =
      <String, TextPainter>{};

  static TextPainter _cachedTextPainter(
    String text,
    TextStyle style, {
    TextAlign textAlign = TextAlign.start,
  }) {
    final key =
        '$text|${style.color?.toARGB32()}|${style.fontSize}|${style.fontWeight?.value}|${style.letterSpacing}|${style.height}|${textAlign.index}';
    final existing = _textPainterCache[key];
    if (existing != null) return existing;
    if (_textPainterCache.length > 96) {
      _textPainterCache.clear();
    }
    final tp = TextPainter(
      text: TextSpan(text: text, style: style),
      textAlign: textAlign,
      textDirection: TextDirection.ltr,
    )..layout();
    _textPainterCache[key] = tp;
    return tp;
  }

  static Shader _bgShaderFor(Size size, Offset center, double radius) {
    if (_cachedBgShader == null || _cachedBgSize != size) {
      _cachedBgSize = size;
      _cachedBgShader = const RadialGradient(
        center: Alignment.center,
        radius: 0.95,
        colors: [Color(0xFF161618), Color(0xFF0A0F1D), Color(0xFF060913)],
        stops: [0.0, 0.7, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: radius));
    }
    return _cachedBgShader!;
  }

  static Shader _sweepShaderFor(double radius) {
    if (_cachedSweepShader == null || _cachedSweepRadius != radius) {
      _cachedSweepRadius = radius;
      _cachedSweepShader = SweepGradient(
        center: Alignment.center,
        startAngle: -math.pi / 3,
        endAngle: 0.0,
        colors: [
          Colors.transparent,
          const Color(0xFF38BDF8).withValues(alpha: 0.02),
          const Color(0xFF38BDF8).withValues(alpha: 0.12),
        ],
        stops: const [0.0, 0.6, 1.0],
      ).createShader(Rect.fromCircle(center: Offset.zero, radius: radius));
    }
    return _cachedSweepShader!;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 12;

    // 1. Dark Radar Background Disk with cached Radial Gradient
    final bgPaint = Paint()
      ..shader = _bgShaderFor(size, center, radius)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, radius, bgPaint);

    // Subtle outer rim
    final rimPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.08)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    canvas.drawCircle(center, radius, rimPaint);

    // 2. Concentric Range Circles (2, 4, 6, 8, 10 m/s scale)
    final ringPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.05)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    canvas.drawCircle(center, radius * 0.33, ringPaint);
    canvas.drawCircle(center, radius * 0.66, ringPaint);
    canvas.drawCircle(center, radius, ringPaint);

    // Fine Crosshairs
    final crosshairPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.04)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    canvas.drawLine(
      Offset(center.dx - radius, center.dy),
      Offset(center.dx + radius, center.dy),
      crosshairPaint,
    );
    canvas.drawLine(
      Offset(center.dx, center.dy - radius),
      Offset(center.dx, center.dy + radius),
      crosshairPaint,
    );

    // 3. Precision Degree Ticks (360° dial)
    _drawPrecisionTicks(canvas, center, radius);

    // 4. Cardinal Direction Labels (N, E, S, W)
    _drawCardinalLabels(canvas, center, radius);

    // 5. Aerodynamic Resistance & Tailwind Assist Sectors
    _drawAeroSectors(canvas, center, radius);

    // 6. Live Radar Sweep Beam (if animated)
    if (sweepAngle != null) {
      _drawRadarSweepBeam(canvas, center, radius, sweepAngle!);
    }

    // 7. Wind Flow Streamlines
    if (showStreamlines) {
      _drawWindStreamlines(canvas, center, radius);
    }

    // 8. Draw Athlete Course Heading Vector (Sky Cyan)
    _drawCourseVector(canvas, center, radius);

    // 9. Draw Wind Direction Vector Arrow (Warm Amber / Coral)
    _drawWindVector(canvas, center, radius);

    // 10. Center Hub Badge (Glassmorphic Telemetry Core)
    _drawCenterHub(canvas, center, radius);
  }

  void _drawPrecisionTicks(Canvas canvas, Offset center, double radius) {
    final majorTickPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.25)
      ..strokeWidth = 1.2;

    final minorTickPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.08)
      ..strokeWidth = 0.8;

    for (int deg = 0; deg < 360; deg += 10) {
      final isMajor = deg % 30 == 0;
      final rad = (deg - 90) * (math.pi / 180.0);
      final tickLen = isMajor ? 5.5 : 3.0;

      final p1 = Offset(
        center.dx + radius * math.cos(rad),
        center.dy + radius * math.sin(rad),
      );
      final p2 = Offset(
        center.dx + (radius - tickLen) * math.cos(rad),
        center.dy + (radius - tickLen) * math.sin(rad),
      );

      canvas.drawLine(p1, p2, isMajor ? majorTickPaint : minorTickPaint);
    }
  }

  void _drawCardinalLabels(Canvas canvas, Offset center, double radius) {
    const cardinals = [
      MapEntry('N', 0.0),
      MapEntry('E', 90.0),
      MapEntry('S', 180.0),
      MapEntry('W', 270.0),
    ];

    for (final entry in cardinals) {
      final rad = (entry.value - 90) * (math.pi / 180.0);
      final labelPos = Offset(
        center.dx + (radius - 14) * math.cos(rad),
        center.dy + (radius - 14) * math.sin(rad),
      );

      final isNorth = entry.key == 'N';
      final tp = _cachedTextPainter(
        entry.key,
        TextStyle(
          color: isNorth
              ? const Color(0xFFF43F5E)
              : Colors.white.withValues(alpha: 0.45),
          fontSize: 10,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.5,
        ),
      );

      tp.paint(
        canvas,
        Offset(labelPos.dx - tp.width / 2, labelPos.dy - tp.height / 2),
      );
    }
  }

  void _drawAeroSectors(Canvas canvas, Offset center, double radius) {
    final courseRad = (courseHeadingDegrees - 90) * (math.pi / 180.0);

    // Headwind opposing sector arc (+/- 45° from opposite of course heading)
    final headwindCenterRad = courseRad + math.pi;
    final arcPaint = Paint()
      ..color = const Color(0xFFF43F5E).withValues(alpha: 0.12)
      ..style = PaintingStyle.fill;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius * 0.96),
      headwindCenterRad - math.pi / 4,
      math.pi / 2,
      true,
      arcPaint,
    );

    // Tailwind push sector arc (+/- 45° in direction of course heading)
    final tailwindPaint = Paint()
      ..color = const Color(0xFF10B981).withValues(alpha: 0.10)
      ..style = PaintingStyle.fill;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius * 0.96),
      courseRad - math.pi / 4,
      math.pi / 2,
      true,
      tailwindPaint,
    );
  }

  void _drawRadarSweepBeam(
    Canvas canvas,
    Offset center,
    double radius,
    double currentSweepAngle,
  ) {
    final localRect = Rect.fromCircle(center: Offset.zero, radius: radius);
    final sweepPaint = Paint()
      ..shader = _sweepShaderFor(radius)
      ..style = PaintingStyle.fill;

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(currentSweepAngle);
    canvas.drawArc(localRect, -math.pi / 3, math.pi / 3, true, sweepPaint);
    canvas.restore();

    // Leading edge beam line
    final beamTarget = Offset(
      center.dx + radius * math.cos(currentSweepAngle),
      center.dy + radius * math.sin(currentSweepAngle),
    );

    final beamLinePaint = Paint()
      ..color = const Color(0xFF38BDF8).withValues(alpha: 0.45)
      ..strokeWidth = 1.2;

    canvas.drawLine(center, beamTarget, beamLinePaint);
  }

  void _drawWindStreamlines(Canvas canvas, Offset center, double radius) {
    // Flow direction is where wind blows towards (windDirection + 180 - 90 to match 12h N)
    final flowAngle =
        (conditions.windDirectionDegrees + 90) * (math.pi / 180.0);
    final normalAngle = flowAngle + math.pi / 2;

    final streamPaint = Paint()
      ..color = const Color(0xFFFBBF24).withValues(alpha: 0.08)
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;

    final offsets = [
      -radius * 0.45,
      -radius * 0.20,
      radius * 0.20,
      radius * 0.45,
    ];

    for (final offset in offsets) {
      final lineCenter = Offset(
        center.dx + offset * math.cos(normalAngle),
        center.dy + offset * math.sin(normalAngle),
      );

      final lineHalfLength = radius * 0.55;
      final start = Offset(
        lineCenter.dx - lineHalfLength * math.cos(flowAngle),
        lineCenter.dy - lineHalfLength * math.sin(flowAngle),
      );
      final end = Offset(
        lineCenter.dx + lineHalfLength * math.cos(flowAngle),
        lineCenter.dy + lineHalfLength * math.sin(flowAngle),
      );

      canvas.drawLine(start, end, streamPaint);
    }
  }

  void _drawWindVector(Canvas canvas, Offset center, double radius) {
    // Wind vector points in the direction wind blows (windDirection + 180 - 90 to match 12 o'clock N)
    final windAngleRad =
        (conditions.windDirectionDegrees + 90) * (math.pi / 180.0);

    // Scale length according to wind speed (bounded between 0.45 and 0.85 of radius)
    final speedRatio = (conditions.windSpeedMps / 12.0).clamp(0.40, 0.85);
    final arrowLen = radius * speedRatio;

    final target = Offset(
      center.dx + arrowLen * math.cos(windAngleRad),
      center.dy + arrowLen * math.sin(windAngleRad),
    );

    const windColor = Color(
      0xFFFFD700,
    ); // Retain amber/gold for exact test matching

    final linePaint = Paint()
      ..color = windColor
      ..strokeWidth = 2.8
      ..strokeCap = StrokeCap.round;

    canvas.drawLine(center, target, linePaint);

    // Arrowhead
    _drawArrowHead(canvas, center, target, windColor, 12.0);
  }

  void _drawCourseVector(Canvas canvas, Offset center, double radius) {
    final headingRad = (courseHeadingDegrees - 90) * (math.pi / 180.0);
    final arrowLen = radius * 0.88;
    final target = Offset(
      center.dx + arrowLen * math.cos(headingRad),
      center.dy + arrowLen * math.sin(headingRad),
    );

    const courseColor = Color(0xFF5AC8FA); // Retain cyan accent

    // Course line
    final linePaint = Paint()
      ..color = courseColor
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round;

    canvas.drawLine(center, target, linePaint);

    // Arrowhead
    _drawArrowHead(canvas, center, target, courseColor, 14.0);
  }

  void _drawArrowHead(
    Canvas canvas,
    Offset from,
    Offset to,
    Color color,
    double arrowSize,
  ) {
    final angle = math.atan2(to.dy - from.dy, to.dx - from.dx);
    final path = Path();

    path.moveTo(to.dx, to.dy);
    path.lineTo(
      to.dx - arrowSize * math.cos(angle - math.pi / 6),
      to.dy - arrowSize * math.sin(angle - math.pi / 6),
    );
    path.lineTo(
      to.dx - arrowSize * 0.45 * math.cos(angle),
      to.dy - arrowSize * 0.45 * math.sin(angle),
    );
    path.lineTo(
      to.dx - arrowSize * math.cos(angle + math.pi / 6),
      to.dy - arrowSize * math.sin(angle + math.pi / 6),
    );
    path.close();

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    canvas.drawPath(path, paint);
  }

  void _drawCenterHub(Canvas canvas, Offset center, double radius) {
    final hubRadius = radius * 0.24;

    // Outer glow ring
    final glowPaint = Paint()
      ..color = const Color(0xFF38BDF8).withValues(alpha: 0.12)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, hubRadius + 3.0, glowPaint);

    // Hub fill
    final hubPaint = Paint()
      ..color = const Color(0xFF0B132B)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, hubRadius, hubPaint);

    // Hub border
    final hubBorderPaint = Paint()
      ..color = const Color(0xFF38BDF8).withValues(alpha: 0.4)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    canvas.drawCircle(center, hubRadius, hubBorderPaint);

    // Digital readout inside center hub
    final textPainter = _cachedTextPainter(
      '${conditions.windSpeedMps.toStringAsFixed(1)}\nm/s',
      const TextStyle(
        color: Colors.white,
        fontSize: 10,
        fontWeight: FontWeight.w900,
        height: 1.1,
      ),
      textAlign: TextAlign.center,
    );

    textPainter.paint(
      canvas,
      Offset(
        center.dx - textPainter.width / 2,
        center.dy - textPainter.height / 2,
      ),
    );
  }

  @override
  bool shouldRepaint(covariant WindVectorCompassPainter oldDelegate) {
    return oldDelegate.conditions != conditions ||
        oldDelegate.courseHeadingDegrees != courseHeadingDegrees ||
        oldDelegate.activeSegment != activeSegment ||
        oldDelegate.sweepAngle != sweepAngle ||
        oldDelegate.showStreamlines != showStreamlines ||
        oldDelegate.isGusting != isGusting;
  }
}
