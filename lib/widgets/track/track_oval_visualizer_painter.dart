import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../models/track_oval_tactics_models.dart';

/// Tartan surface style presets for 400m track visualizer
enum TrackSurfaceTheme { olympicRed, berlinBlue }

extension TrackSurfaceThemeX on TrackSurfaceTheme {
  Color get trackColor {
    switch (this) {
      case TrackSurfaceTheme.olympicRed:
        return const Color(0xFFB91C1C);
      case TrackSurfaceTheme.berlinBlue:
        return const Color(0xFF1D4ED8);
    }
  }

  Color get trackDarkShade {
    switch (this) {
      case TrackSurfaceTheme.olympicRed:
        return const Color(0xFF7F1D1D);
      case TrackSurfaceTheme.berlinBlue:
        return const Color(0xFF1E3A8A);
    }
  }

  String get label {
    switch (this) {
      case TrackSurfaceTheme.olympicRed:
        return 'Olympijská Červená';
      case TrackSurfaceTheme.berlinBlue:
        return 'Berlínská Modř';
    }
  }
}

/// Canvas painter rendering an official World Athletics standard 400m track oval
class TrackOvalVisualizerPainter extends CustomPainter {
  final int selectedLane; // 1 to 8
  final int?
  selectedSectorIndex; // 1 (Curve 1), 2 (Back), 3 (Curve 2), 4 (Home)
  final TrackSurfaceTheme surfaceTheme;
  final double runnerProgress; // 0.0 to 1.0 around the track
  final bool showStaggers;
  final bool showSectorCues;
  final bool drawRunner;

  const TrackOvalVisualizerPainter({
    required this.selectedLane,
    this.selectedSectorIndex,
    this.surfaceTheme = TrackSurfaceTheme.olympicRed,
    this.runnerProgress = 0.0,
    this.showStaggers = true,
    this.showSectorCues = true,
    this.drawRunner = true,
  });

  static const double trackStraightMeters = 84.39;
  static const double lane1InnerRadiusMeters = 36.50;
  static const double standardLaneWidthMeters = 1.22;
  static const int totalLanes = 8;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    // Outer radius for Lane 8
    const outerRadiusMeters =
        lane1InnerRadiusMeters +
        (totalLanes * standardLaneWidthMeters); // 46.26m
    const totalLengthMeters =
        trackStraightMeters + (2 * outerRadiusMeters); // 176.91m
    const totalWidthMeters = 2 * outerRadiusMeters; // 92.52m

    // Compute scale and centering with padding
    const padding = 20.0;
    final availW = math.max(10.0, size.width - (padding * 2));
    final availH = math.max(10.0, size.height - (padding * 2));

    final scale = math.min(
      availW / totalLengthMeters,
      availH / totalWidthMeters,
    );
    final center = Offset(size.width / 2, size.height / 2);
    final halfL = (trackStraightMeters / 2.0) * scale;

    // 1. Infield Grass Turf
    _drawInfieldTurf(canvas, center, halfL, scale);

    // 2. Tartan Surface (Lanes 1-8 Base Fill)
    _drawTartanBase(canvas, center, halfL, scale, outerRadiusMeters);

    // 3. Lane Dividing Lines & Kerb
    _drawLaneLines(canvas, center, halfL, scale);

    // 4. Highlight Selected Lane
    _drawSelectedLane(canvas, center, halfL, scale);

    // 5. Highlight Selected Sector
    if (selectedSectorIndex != null) {
      _drawSectorHighlight(canvas, center, halfL, scale, selectedSectorIndex!);
    }

    // 6. Stagger Marks for 400m
    if (showStaggers) {
      _drawStaggerMarks(canvas, center, halfL, scale);
    }

    // 7. Finish Line
    _drawFinishLine(canvas, center, halfL, scale);

    // 8. Sector Direction Markers & Labels
    if (showSectorCues) {
      _drawSectorLabels(canvas, center, halfL, scale);
    }

    // 9. Animated Runner Avatar Marker
    if (drawRunner) {
      _drawRunnerMarker(canvas, center, halfL, scale);
    }
  }

  void _drawInfieldTurf(
    Canvas canvas,
    Offset center,
    double halfL,
    double scale,
  ) {
    final infieldR = lane1InnerRadiusMeters * scale;
    final infieldPath = _createOvalPath(center, halfL, infieldR);

    // Deep stadium lawn base
    final lawnPaint = Paint()
      ..color = const Color(0xFF0F3B20)
      ..style = PaintingStyle.fill;
    canvas.drawPath(infieldPath, lawnPaint);

    // Subtle mower stripe pattern clipped to infield
    canvas.save();
    canvas.clipPath(infieldPath);

    final stripePaint = Paint()
      ..color = const Color(0xFF134E2A).withValues(alpha: 0.55)
      ..style = PaintingStyle.fill;

    const stripeWidth = 14.0;
    final leftX = center.dx - halfL - infieldR;
    final rightX = center.dx + halfL + infieldR;

    for (double x = leftX; x < rightX; x += stripeWidth * 2) {
      canvas.drawRect(
        Rect.fromLTWH(
          x,
          center.dy - infieldR - 10,
          stripeWidth,
          (infieldR * 2) + 20,
        ),
        stripePaint,
      );
    }

    // Infield White Line (Football / Field Events mark)
    final fieldLinePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.15)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    canvas.drawRect(
      Rect.fromCenter(
        center: center,
        width: halfL * 1.5,
        height: infieldR * 1.1,
      ),
      fieldLinePaint,
    );

    canvas.restore();

    // Inner kerb (White curb rail)
    final kerbPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;
    canvas.drawPath(infieldPath, kerbPaint);
  }

  void _drawTartanBase(
    Canvas canvas,
    Offset center,
    double halfL,
    double scale,
    double outerRadiusMeters,
  ) {
    final outerR = outerRadiusMeters * scale;
    final innerR = lane1InnerRadiusMeters * scale;

    final outerPath = _createOvalPath(center, halfL, outerR);
    final innerPath = _createOvalPath(center, halfL, innerR);

    final trackDonutPath = Path.combine(
      PathOperation.difference,
      outerPath,
      innerPath,
    );

    // Gradient on Tartan to give curve depth
    final tartanPaint = Paint()
      ..shader = RadialGradient(
        center: Alignment.center,
        radius: 0.9,
        colors: [surfaceTheme.trackColor, surfaceTheme.trackDarkShade],
      ).createShader(Rect.fromCircle(center: center, radius: outerR))
      ..style = PaintingStyle.fill;

    canvas.drawPath(trackDonutPath, tartanPaint);
  }

  void _drawLaneLines(
    Canvas canvas,
    Offset center,
    double halfL,
    double scale,
  ) {
    final linePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.75)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    for (int i = 1; i <= totalLanes; i++) {
      final r =
          (lane1InnerRadiusMeters + (i * standardLaneWidthMeters)) * scale;
      final lanePath = _createOvalPath(center, halfL, r);
      canvas.drawPath(lanePath, linePaint);
    }
  }

  void _drawSelectedLane(
    Canvas canvas,
    Offset center,
    double halfL,
    double scale,
  ) {
    final laneGeom = TrackLaneGeometry.forLane(selectedLane);
    final innerR = laneGeom.radiusMeters * scale;
    final outerR = (laneGeom.radiusMeters + standardLaneWidthMeters) * scale;

    final innerPath = _createOvalPath(center, halfL, innerR);
    final outerPath = _createOvalPath(center, halfL, outerR);

    final selectedLanePath = Path.combine(
      PathOperation.difference,
      outerPath,
      innerPath,
    );

    // Glowing Lane Highlight (Luminous Amber / Gold)
    final highlightFill = Paint()
      ..color = const Color(0xFFF59E0B).withValues(alpha: 0.35)
      ..style = PaintingStyle.fill;
    canvas.drawPath(selectedLanePath, highlightFill);

    final highlightBorders = Paint()
      ..color = const Color(0xFFFBBF24)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;
    canvas.drawPath(innerPath, highlightBorders);
    canvas.drawPath(outerPath, highlightBorders);
  }

  void _drawSectorHighlight(
    Canvas canvas,
    Offset center,
    double halfL,
    double scale,
    int sectorIndex,
  ) {
    final laneGeom = TrackLaneGeometry.forLane(selectedLane);
    final midR =
        (laneGeom.radiusMeters + (standardLaneWidthMeters / 2.0)) * scale;

    final glowPaint = Paint()
      ..color = const Color(0xFF30D158)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = standardLaneWidthMeters * scale * 0.75;

    final sectorPath = Path();

    switch (sectorIndex) {
      case 1: // First bend: right side (from bottom straight to back straight)
        sectorPath.arcTo(
          Rect.fromCircle(
            center: Offset(center.dx + halfL, center.dy),
            radius: midR,
          ),
          math.pi / 2,
          -math.pi,
          false,
        );
        break;
      case 2: // Back straight: top straight (right to left)
        sectorPath.moveTo(center.dx + halfL, center.dy - midR);
        sectorPath.lineTo(center.dx - halfL, center.dy - midR);
        break;
      case 3: // Second bend: left side (from back straight to home straight)
        sectorPath.arcTo(
          Rect.fromCircle(
            center: Offset(center.dx - halfL, center.dy),
            radius: midR,
          ),
          -math.pi / 2,
          -math.pi,
          false,
        );
        break;
      case 4: // Home straight: bottom straight (left to right)
        sectorPath.moveTo(center.dx - halfL, center.dy + midR);
        sectorPath.lineTo(center.dx + halfL, center.dy + midR);
        break;
    }

    canvas.drawPath(sectorPath, glowPaint);
  }

  void _drawStaggerMarks(
    Canvas canvas,
    Offset center,
    double halfL,
    double scale,
  ) {
    final tickPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8;

    for (int lane = 2; lane <= totalLanes; lane++) {
      final geom = TrackLaneGeometry.forLane(lane);
      final staggerDist = geom.staggerOffsetMeters;

      // Position of stagger along this lane (starts at finish line x = cx + halfL, y = cy + R)
      final p1 = _getPositionOnLane(
        center,
        halfL,
        scale,
        lane,
        staggerDist,
        innerOffset: 0.0,
      );
      final p2 = _getPositionOnLane(
        center,
        halfL,
        scale,
        lane,
        staggerDist,
        innerOffset: standardLaneWidthMeters,
      );

      canvas.drawLine(p1, p2, tickPaint);
    }
  }

  void _drawFinishLine(
    Canvas canvas,
    Offset center,
    double halfL,
    double scale,
  ) {
    final innerR = lane1InnerRadiusMeters * scale;
    final outerR =
        (lane1InnerRadiusMeters + (totalLanes * standardLaneWidthMeters)) *
        scale;

    final finishLinePaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0;

    // Finish line is at bottom straight right boundary: x = cx + halfL
    canvas.drawLine(
      Offset(center.dx + halfL, center.dy + innerR),
      Offset(center.dx + halfL, center.dy + outerR),
      finishLinePaint,
    );

    // Draw "FINISH" text badge
    final textSpan = TextSpan(
      text: 'FINISH',
      style: TextStyle(
        color: Colors.white,
        fontSize: math.max(8.0, 9.0 * (scale / 1.5)),
        fontWeight: FontWeight.w900,
        letterSpacing: 0.8,
        shadows: const [
          Shadow(blurRadius: 3, color: Colors.black87, offset: Offset(0, 1)),
        ],
      ),
    );
    final textPainter = TextPainter(
      text: textSpan,
      textDirection: TextDirection.ltr,
    )..layout();

    textPainter.paint(
      canvas,
      Offset(
        center.dx + halfL - (textPainter.width / 2),
        center.dy + outerR + 4,
      ),
    );
  }

  void _drawSectorLabels(
    Canvas canvas,
    Offset center,
    double halfL,
    double scale,
  ) {
    final outerR =
        (lane1InnerRadiusMeters + (totalLanes * standardLaneWidthMeters)) *
        scale;

    void drawBadge(String text, Offset pos) {
      final tp = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.85),
            fontSize: math.max(7.5, 8.5 * (scale / 1.5)),
            fontWeight: FontWeight.w700,
            letterSpacing: 0.5,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      final bgRect = Rect.fromCenter(
        center: pos,
        width: tp.width + 10,
        height: tp.height + 4,
      );

      final bgPaint = Paint()
        ..color = const Color(0xFF161618).withValues(alpha: 0.8)
        ..style = PaintingStyle.fill;
      canvas.drawRRect(
        RRect.fromRectAndRadius(bgRect, const Radius.circular(4)),
        bgPaint,
      );

      tp.paint(canvas, Offset(pos.dx - tp.width / 2, pos.dy - tp.height / 2));
    }

    // 1. Zatáčka (Right bend)
    drawBadge('1. ZATÁČKA', Offset(center.dx + halfL + outerR + 14, center.dy));

    // Zadní rovinka (Top straight)
    drawBadge('ZADNÍ ROVINKA', Offset(center.dx, center.dy - outerR - 10));

    // 2. Zatáčka (Left bend)
    drawBadge('2. ZATÁČKA', Offset(center.dx - halfL - outerR - 14, center.dy));

    // Cílová rovinka (Bottom straight)
    drawBadge('CÍLOVÁ ROVINKA', Offset(center.dx, center.dy + outerR + 10));
  }

  void _drawRunnerMarker(
    Canvas canvas,
    Offset center,
    double halfL,
    double scale,
  ) {
    final progress = runnerProgress.clamp(0.0, 1.0);
    final geom = TrackLaneGeometry.forLane(selectedLane);
    final lapLength =
        (2 * trackStraightMeters) + (2 * math.pi * geom.effectiveRadiusMeters);
    final dist = progress * lapLength;

    final pos = _getPositionOnLane(
      center,
      halfL,
      scale,
      selectedLane,
      dist,
      innerOffset: standardLaneWidthMeters / 2.0,
    );

    // Glowing Runner Pulse
    final pulsePaint = Paint()
      ..color = const Color(0xFF30D158).withValues(alpha: 0.4)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(pos, 8.0, pulsePaint);

    // Runner Center Core
    final corePaint = Paint()
      ..color = const Color(0xFF30D158)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(pos, 4.5, corePaint);

    final borderPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawCircle(pos, 4.5, borderPaint);
  }

  Path _createOvalPath(Offset center, double halfL, double r) {
    final path = Path();
    path.moveTo(center.dx + halfL, center.dy + r);
    // Right semicircle
    path.arcTo(
      Rect.fromCircle(center: Offset(center.dx + halfL, center.dy), radius: r),
      math.pi / 2,
      -math.pi,
      false,
    );
    // Top straight
    path.lineTo(center.dx - halfL, center.dy - r);
    // Left semicircle
    path.arcTo(
      Rect.fromCircle(center: Offset(center.dx - halfL, center.dy), radius: r),
      -math.pi / 2,
      -math.pi,
      false,
    );
    // Bottom straight
    path.lineTo(center.dx + halfL, center.dy + r);
    path.close();
    return path;
  }

  Offset _getPositionOnLane(
    Offset center,
    double halfL,
    double scale,
    int laneNumber,
    double distanceMeters, {
    required double innerOffset,
  }) {
    final rMeters =
        lane1InnerRadiusMeters +
        ((laneNumber - 1) * standardLaneWidthMeters) +
        innerOffset;
    final r = rMeters * scale;
    final curveLength = math.pi * rMeters;
    final straightL = trackStraightMeters;
    final lapTotal = (2 * curveLength) + (2 * straightL);

    final d = distanceMeters % lapTotal;

    // Sector 1: Right bend (0 to curveLength)
    if (d < curveLength) {
      final frac = d / curveLength;
      final angle = (math.pi / 2) - (frac * math.pi);
      return Offset(
        (center.dx + halfL) + (r * math.cos(angle)),
        center.dy + (r * math.sin(angle)),
      );
    }

    // Sector 2: Top Straight (curveLength to curveLength + straightL)
    final d2 = d - curveLength;
    if (d2 < straightL) {
      final frac = d2 / straightL;
      return Offset((center.dx + halfL) - (frac * (2 * halfL)), center.dy - r);
    }

    // Sector 3: Left bend
    final d3 = d2 - straightL;
    if (d3 < curveLength) {
      final frac = d3 / curveLength;
      final angle = (-math.pi / 2) - (frac * math.pi);
      return Offset(
        (center.dx - halfL) + (r * math.cos(angle)),
        center.dy + (r * math.sin(angle)),
      );
    }

    // Sector 4: Bottom Straight
    final d4 = d3 - curveLength;
    final frac = d4 / straightL;
    return Offset((center.dx - halfL) + (frac * (2 * halfL)), center.dy + r);
  }

  @override
  bool shouldRepaint(covariant TrackOvalVisualizerPainter oldDelegate) {
    return oldDelegate.selectedLane != selectedLane ||
        oldDelegate.selectedSectorIndex != selectedSectorIndex ||
        oldDelegate.surfaceTheme != surfaceTheme ||
        oldDelegate.showStaggers != showStaggers ||
        oldDelegate.showSectorCues != showSectorCues ||
        oldDelegate.drawRunner != drawRunner ||
        (drawRunner && oldDelegate.runnerProgress != runnerProgress);
  }
}

/// Lightweight overlay painter that animates only the runner marker without
/// repainting the static Olympic 400m track geometry underneath.
class TrackOvalRunnerOverlayPainter extends CustomPainter {
  final int selectedLane;
  final double runnerProgress;

  const TrackOvalRunnerOverlayPainter({
    required this.selectedLane,
    required this.runnerProgress,
  });

  static final Paint _pulsePaint = Paint()
    ..color = const Color(0xFF30D158).withValues(alpha: 0.4)
    ..style = PaintingStyle.fill;
  static final Paint _corePaint = Paint()
    ..color = const Color(0xFF30D158)
    ..style = PaintingStyle.fill;
  static final Paint _borderPaint = Paint()
    ..color = Colors.white
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.5;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    const outerRadiusMeters =
        TrackOvalVisualizerPainter.lane1InnerRadiusMeters +
        (TrackOvalVisualizerPainter.totalLanes *
            TrackOvalVisualizerPainter.standardLaneWidthMeters);
    const totalLengthMeters =
        TrackOvalVisualizerPainter.trackStraightMeters +
        (2 * outerRadiusMeters);
    const totalWidthMeters = 2 * outerRadiusMeters;
    const padding = 20.0;
    final availW = math.max(10.0, size.width - (padding * 2));
    final availH = math.max(10.0, size.height - (padding * 2));
    final scale = math.min(
      availW / totalLengthMeters,
      availH / totalWidthMeters,
    );
    final center = Offset(size.width / 2, size.height / 2);
    final halfL =
        (TrackOvalVisualizerPainter.trackStraightMeters / 2.0) * scale;

    final progress = runnerProgress.clamp(0.0, 1.0);
    final geom = TrackLaneGeometry.forLane(selectedLane);
    final lapLength =
        (2 * TrackOvalVisualizerPainter.trackStraightMeters) +
        (2 * math.pi * geom.effectiveRadiusMeters);
    final dist = progress * lapLength;

    final rMeters =
        TrackOvalVisualizerPainter.lane1InnerRadiusMeters +
        ((selectedLane - 1) *
            TrackOvalVisualizerPainter.standardLaneWidthMeters) +
        (TrackOvalVisualizerPainter.standardLaneWidthMeters / 2.0);
    final r = rMeters * scale;
    final curveLength = math.pi * rMeters;
    const straightL = TrackOvalVisualizerPainter.trackStraightMeters;
    final lapTotal = (2 * curveLength) + (2 * straightL);
    final d = dist % lapTotal;

    final Offset pos;
    if (d < curveLength) {
      final angle = (math.pi / 2) - ((d / curveLength) * math.pi);
      pos = Offset(
        (center.dx + halfL) + (r * math.cos(angle)),
        center.dy + (r * math.sin(angle)),
      );
    } else if (d - curveLength < straightL) {
      final frac = (d - curveLength) / straightL;
      pos = Offset((center.dx + halfL) - (frac * (2 * halfL)), center.dy - r);
    } else if (d - curveLength - straightL < curveLength) {
      final angle =
          (-math.pi / 2) -
          (((d - curveLength - straightL) / curveLength) * math.pi);
      pos = Offset(
        (center.dx - halfL) + (r * math.cos(angle)),
        center.dy + (r * math.sin(angle)),
      );
    } else {
      final frac = (d - (2 * curveLength) - straightL) / straightL;
      pos = Offset((center.dx - halfL) + (frac * (2 * halfL)), center.dy + r);
    }

    canvas.drawCircle(pos, 8.0, _pulsePaint);
    canvas.drawCircle(pos, 4.5, _corePaint);
    canvas.drawCircle(pos, 4.5, _borderPaint);
  }

  @override
  bool shouldRepaint(covariant TrackOvalRunnerOverlayPainter oldDelegate) {
    return oldDelegate.selectedLane != selectedLane ||
        oldDelegate.runnerProgress != runnerProgress;
  }
}
