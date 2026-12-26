import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Geometric glyph shapes used to encode data categories and states without
/// relying solely on hue (WCAG 2.2 SC 1.4.1 Use of Color, Level A).
enum VisualGlyphShape {
  circle,
  hollowSquare,
  diamond,
  triangle,
  checkCircle,
  crossCircle,
  ring,
  dashedRing,
}

/// Stroke dash styles used to distinguish plotted series and route buckets.
enum VisualStrokePattern { solid, dashed, dotted, dashDot }

/// Clipped area pattern styles used to distinguish intensity and activation tiers.
enum VisualHatchStyle { diagonal, crossHatch, stipple }

/// Draws a crisp [shape] centered at [center] with outer [radius].
void drawVisualGlyph(
  Canvas canvas,
  Offset center,
  double radius,
  VisualGlyphShape shape,
  Color color, {
  Color? foregroundColor,
  double strokeWidth = 1.6,
}) {
  final r = math.max(radius, 1.0);
  final fg = foregroundColor ?? Colors.white;

  switch (shape) {
    case VisualGlyphShape.circle:
      canvas.drawCircle(center, r, Paint()..color = color);
    case VisualGlyphShape.hollowSquare:
      final rect = Rect.fromCenter(
        center: center,
        width: r * 1.75,
        height: r * 1.75,
      );
      canvas.drawRect(
        rect,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth,
      );
    case VisualGlyphShape.diamond:
      final path = Path()
        ..moveTo(center.dx, center.dy - r)
        ..lineTo(center.dx + r, center.dy)
        ..lineTo(center.dx, center.dy + r)
        ..lineTo(center.dx - r, center.dy)
        ..close();
      canvas.drawPath(path, Paint()..color = color);
    case VisualGlyphShape.triangle:
      final path = Path()
        ..moveTo(center.dx, center.dy - r)
        ..lineTo(center.dx + r, center.dy + r * 0.85)
        ..lineTo(center.dx - r, center.dy + r * 0.85)
        ..close();
      canvas.drawPath(path, Paint()..color = color);
    case VisualGlyphShape.checkCircle:
      canvas.drawCircle(center, r, Paint()..color = color);
      final check = Path()
        ..moveTo(center.dx - r * 0.45, center.dy + r * 0.04)
        ..lineTo(center.dx - r * 0.12, center.dy + r * 0.36)
        ..lineTo(center.dx + r * 0.48, center.dy - r * 0.32);
      canvas.drawPath(
        check,
        Paint()
          ..color = fg
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(strokeWidth * 0.9, 1.1)
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    case VisualGlyphShape.crossCircle:
      canvas.drawCircle(center, r, Paint()..color = color);
      final d = r * 0.38;
      final paint = Paint()
        ..color = fg
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(strokeWidth * 0.9, 1.1)
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(
        Offset(center.dx - d, center.dy - d),
        Offset(center.dx + d, center.dy + d),
        paint,
      );
      canvas.drawLine(
        Offset(center.dx + d, center.dy - d),
        Offset(center.dx - d, center.dy + d),
        paint,
      );
    case VisualGlyphShape.ring:
      canvas.drawCircle(
        center,
        r,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth,
      );
      canvas.drawCircle(center, r * 0.42, Paint()..color = color);
    case VisualGlyphShape.dashedRing:
      final ringPath = Path()
        ..addOval(Rect.fromCircle(center: center, radius: r));
      drawPatternedPath(
        canvas,
        ringPath,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..strokeCap = StrokeCap.round,
        VisualStrokePattern.dashed,
        dashLength: math.max(r * 0.65, 2.5),
        gapLength: math.max(r * 0.5, 2.0),
      );
  }
}

/// Draws [path] using the requested [pattern] while preserving [paint] style.
void drawPatternedPath(
  Canvas canvas,
  Path path,
  Paint paint,
  VisualStrokePattern pattern, {
  double dashLength = 7.0,
  double gapLength = 4.5,
  double dotLength = 2.0,
}) {
  if (pattern == VisualStrokePattern.solid) {
    canvas.drawPath(path, paint);
    return;
  }

  final List<double> segments = switch (pattern) {
    VisualStrokePattern.solid => const <double>[],
    VisualStrokePattern.dashed => <double>[dashLength, gapLength],
    VisualStrokePattern.dotted => <double>[dotLength, gapLength],
    VisualStrokePattern.dashDot => <double>[
      dashLength,
      gapLength * 0.85,
      dotLength,
      gapLength * 0.85,
    ],
  };

  for (final metric in path.computeMetrics()) {
    double distance = 0.0;
    int segIndex = 0;
    bool draw = true;
    while (distance < metric.length) {
      final len = segments[segIndex % segments.length];
      final next = math.min(distance + len, metric.length);
      if (draw && next > distance) {
        canvas.drawPath(metric.extractPath(distance, next), paint);
      }
      distance = next;
      draw = !draw;
      segIndex++;
    }
  }
}

/// Draws a clipped diagonal, cross-hatch, or stipple texture over [bounds].
void drawHatchPattern(
  Canvas canvas,
  Rect bounds,
  Color color,
  VisualHatchStyle style, {
  double spacing = 6.0,
  double strokeWidth = 1.0,
  Path? clipPath,
}) {
  if (bounds.isEmpty) return;
  final step = math.max(spacing, 3.0);

  canvas.save();
  if (clipPath != null) {
    canvas.clipPath(clipPath);
  } else {
    canvas.clipRect(bounds);
  }

  if (style == VisualHatchStyle.stipple) {
    final dotPaint = Paint()..color = color;
    final r = math.max(strokeWidth * 0.85, 0.8);
    int row = 0;
    for (double y = bounds.top + step * 0.5; y <= bounds.bottom; y += step) {
      final xOffset = row.isOdd ? step * 0.5 : 0.0;
      for (double x = bounds.left + xOffset; x <= bounds.right; x += step) {
        canvas.drawCircle(Offset(x, y), r, dotPaint);
      }
      row++;
    }
  } else {
    final linePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    final span = bounds.height;
    for (double x = bounds.left - span; x <= bounds.right + span; x += step) {
      canvas.drawLine(
        Offset(x, bounds.bottom),
        Offset(x + span, bounds.top),
        linePaint,
      );
    }
    if (style == VisualHatchStyle.crossHatch) {
      for (double x = bounds.left - span; x <= bounds.right + span; x += step) {
        canvas.drawLine(
          Offset(x, bounds.top),
          Offset(x + span, bounds.bottom),
          linePaint,
        );
      }
    }
  }

  canvas.restore();
}

/// Draws [ringCount] concentric contour rings around [center].
void drawContourRings(
  Canvas canvas,
  Offset center,
  double baseRadius,
  int ringCount,
  Color color, {
  double strokeWidth = 1.2,
}) {
  final count = ringCount.clamp(1, 4);
  final paint = Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = strokeWidth;
  for (int i = 0; i < count; i++) {
    canvas.drawCircle(center, baseRadius + (i * (strokeWidth + 2.4)), paint);
  }
}

/// Paints a compact high-contrast label pill centered at [center].
void drawLabelPill(
  Canvas canvas,
  Offset center,
  String text, {
  Color backgroundColor = const Color(0xCC111111),
  Color textColor = Colors.white,
  double fontSize = 9.0,
}) {
  final tp = TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(
        color: textColor,
        fontSize: fontSize,
        fontWeight: FontWeight.w700,
        height: 1.0,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();

  final pillRect = Rect.fromCenter(
    center: center,
    width: tp.width + 6.0,
    height: tp.height + 4.0,
  );
  canvas.drawRRect(
    RRect.fromRectAndRadius(pillRect, const Radius.circular(4.0)),
    Paint()..color = backgroundColor,
  );
  tp.paint(canvas, Offset(center.dx - tp.width / 2, center.dy - tp.height / 2));
}

/// Renders a single [VisualGlyphShape] badge widget.
class VisualGlyphBadge extends StatelessWidget {
  const VisualGlyphBadge({
    super.key,
    required this.shape,
    required this.color,
    this.size = 10.0,
    this.foregroundColor,
    this.strokeWidth = 1.4,
  });

  final VisualGlyphShape shape;
  final Color color;
  final double size;
  final Color? foregroundColor;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _VisualGlyphPainter(
          shape: shape,
          color: color,
          foregroundColor: foregroundColor,
          strokeWidth: strokeWidth,
        ),
      ),
    );
  }
}

class _VisualGlyphPainter extends CustomPainter {
  const _VisualGlyphPainter({
    required this.shape,
    required this.color,
    this.foregroundColor,
    required this.strokeWidth,
  });

  final VisualGlyphShape shape;
  final Color color;
  final Color? foregroundColor;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) / 2) - 0.5;
    drawVisualGlyph(
      canvas,
      center,
      radius,
      shape,
      color,
      foregroundColor: foregroundColor,
      strokeWidth: strokeWidth,
    );
  }

  @override
  bool shouldRepaint(covariant _VisualGlyphPainter oldDelegate) =>
      oldDelegate.shape != shape ||
      oldDelegate.color != color ||
      oldDelegate.foregroundColor != foregroundColor ||
      oldDelegate.strokeWidth != strokeWidth;
}

/// Horizontal stroke-pattern swatch with an optional center [glyph].
class VisualStrokeSwatch extends StatelessWidget {
  const VisualStrokeSwatch({
    super.key,
    required this.color,
    required this.pattern,
    this.glyph,
    this.width = 24.0,
    this.height = 12.0,
    this.strokeWidth = 2.4,
  });

  final Color color;
  final VisualStrokePattern pattern;
  final VisualGlyphShape? glyph;
  final double width;
  final double height;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: CustomPaint(
        painter: _VisualStrokeSwatchPainter(
          color: color,
          pattern: pattern,
          glyph: glyph,
          strokeWidth: strokeWidth,
        ),
      ),
    );
  }
}

class _VisualStrokeSwatchPainter extends CustomPainter {
  const _VisualStrokeSwatchPainter({
    required this.color,
    required this.pattern,
    this.glyph,
    required this.strokeWidth,
  });

  final Color color;
  final VisualStrokePattern pattern;
  final VisualGlyphShape? glyph;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    final path = Path()
      ..moveTo(0, y)
      ..lineTo(size.width, y);
    drawPatternedPath(
      canvas,
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round,
      pattern,
      dashLength: 5.0,
      gapLength: 3.0,
      dotLength: 1.8,
    );
    if (glyph != null) {
      drawVisualGlyph(
        canvas,
        Offset(size.width / 2, y),
        math.min(size.height * 0.36, 4.0),
        glyph!,
        color,
        strokeWidth: 1.2,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _VisualStrokeSwatchPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.pattern != pattern ||
      oldDelegate.glyph != glyph ||
      oldDelegate.strokeWidth != strokeWidth;
}

/// Rounded swatch tile displaying a [VisualHatchStyle] fill pattern.
class VisualHatchSwatch extends StatelessWidget {
  const VisualHatchSwatch({
    super.key,
    required this.color,
    required this.style,
    this.size = 14.0,
    this.borderRadius = 4.0,
    this.backgroundColor,
    this.spacing = 4.5,
  });

  final Color color;
  final VisualHatchStyle style;
  final double size;
  final double borderRadius;
  final Color? backgroundColor;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _VisualHatchSwatchPainter(
          color: color,
          style: style,
          borderRadius: borderRadius,
          backgroundColor: backgroundColor ?? color.withValues(alpha: 0.22),
          spacing: spacing,
        ),
      ),
    );
  }
}

class _VisualHatchSwatchPainter extends CustomPainter {
  const _VisualHatchSwatchPainter({
    required this.color,
    required this.style,
    required this.borderRadius,
    required this.backgroundColor,
    required this.spacing,
  });

  final Color color;
  final VisualHatchStyle style;
  final double borderRadius;
  final Color backgroundColor;
  final double spacing;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(borderRadius));
    final clip = Path()..addRRect(rrect);
    canvas.drawRRect(rrect, Paint()..color = backgroundColor);
    drawHatchPattern(
      canvas,
      rect,
      color,
      style,
      spacing: spacing,
      strokeWidth: 1.0,
      clipPath: clip,
    );
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9,
    );
  }

  @override
  bool shouldRepaint(covariant _VisualHatchSwatchPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.style != style ||
      oldDelegate.borderRadius != borderRadius ||
      oldDelegate.backgroundColor != backgroundColor ||
      oldDelegate.spacing != spacing;
}

/// Compact legend item pairing a non-color visual [swatch] with [label].
class AccessibleLegendItem extends StatelessWidget {
  const AccessibleLegendItem({
    super.key,
    required this.swatch,
    required this.label,
    this.textStyle,
    this.spacing = 5.0,
  });

  final Widget swatch;
  final String label;
  final TextStyle? textStyle;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ExcludeSemantics(child: swatch),
        SizedBox(width: spacing),
        Text(
          label,
          style:
              textStyle ??
              const TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: Color(0xFF48484A),
              ),
        ),
      ],
    );
  }
}
