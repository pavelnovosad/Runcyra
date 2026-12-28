import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';

/// Universal, reusable WHOOP 4.0 & Apple Minimalist biometric dial ring.
///
/// Features:
/// - Ultra-subtle background track (5.5-7.0 dp)
/// - Precision-swept gradient arc with [StrokeCap.round]
/// - Subtle neon ambient glow
/// - Hardware-accelerated 900ms easeOutCubic curve
/// - Centered tabular-figured typographic core with uppercase letter-spaced metadata
/// - Optional target indicator bracket (e.g. recommended strain range)
/// - Optional status indicator dot
class WhoopRadialRing extends StatelessWidget {
  const WhoopRadialRing({
    super.key,
    required this.value,
    this.maxValue = 100.0,
    this.size = 120.0,
    this.strokeWidth,
    this.trackStrokeWidth,
    this.gradientColors,
    this.glowColor,
    this.label,
    this.valueFormatter,
    this.statusDotColor,
    this.targetRange,
    this.centerChild,
    this.animationDuration = const Duration(milliseconds: 900),
    this.enableGlow = true,
    this.unitText,
  });

  /// Current metric value (e.g. 84.0 for recovery %, or 14.2 for strain 0..21).
  final double value;

  /// Maximum possible scale for value (e.g. 100.0 for %, 21.0 for strain).
  final double maxValue;

  /// Outer dimension (width = height = size).
  final double size;

  /// Active progress stroke width. Default is 6.0 for size >= 100, 4.5 for smaller.
  final double? strokeWidth;

  /// Background track stroke width. Default is 6.5 for size >= 100, 5.0 for smaller.
  final double? trackStrokeWidth;

  /// Colors along the active arc. Defaults to [SovereignColors.recoveryEmerald, SovereignColors.strainCyan].
  final List<Color>? gradientColors;

  /// Subtle luminous blur glow color. If null, uses the first gradient color.
  final Color? glowColor;

  /// Subtle uppercase label below the numeric value (e.g. 'RECOVERY', 'DAY STRAIN').
  final String? label;

  /// Formatter for the center number. If null, formats as integer percentage or 1-decimal strain.
  final String Function(double value)? valueFormatter;

  /// Optional small status indicator dot (e.g. green, yellow, or red dot).
  final Color? statusDotColor;

  /// Optional target range marked along the perimeter (e.g. RangeValues(14.0, 16.5) for strain).
  final RangeValues? targetRange;

  /// Optional custom widget to place in the center instead of default typography.
  final Widget? centerChild;

  /// Animation duration. Defaults to 900 milliseconds.
  final Duration animationDuration;

  /// Enables or disables the neon luminescence blur under the arc.
  final bool enableGlow;

  /// Optional small unit text placed next to the number (e.g. '%', 'km', 'h').
  final String? unitText;

  @override
  Widget build(BuildContext context) {
    final effectiveProgress = maxValue > 0
        ? (value / maxValue).clamp(0.0, 1.0)
        : 0.0;

    final resolvedStroke = strokeWidth ?? (size >= 100 ? 6.0 : 4.5);
    final resolvedTrackStroke = trackStrokeWidth ?? (size >= 100 ? 6.5 : 5.0);

    final resolvedGradient =
        gradientColors ??
        (maxValue == 21.0
            ? const [SovereignColors.strainCyan, SovereignColors.strainCyan]
            : [SovereignColors.recoveryEmerald, SovereignColors.strainCyan]);

    final resolvedGlow = glowColor ?? resolvedGradient.first;

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.0, end: effectiveProgress),
      duration: animationDuration,
      curve: Curves.easeOutCubic,
      builder: (context, animatedProgress, _) {
        final animatedCurrentValue = animatedProgress * maxValue;

        return SizedBox(
          width: size,
          height: size,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Radial Ring Painter
              Semantics(
                image: true,
                label:
                    '${label ?? 'Metric'}: ${valueFormatter != null ? valueFormatter!(value) : value.toStringAsFixed(maxValue == 21.0 ? 1 : 0)}${unitText != null ? ' $unitText' : ''} of ${maxValue.toStringAsFixed(maxValue % 1 == 0 ? 0 : 1)}',
                child: CustomPaint(
                  size: Size(size, size),
                  painter: _WhoopDialPainter(
                    progress: animatedProgress,
                    strokeWidth: resolvedStroke,
                    trackStrokeWidth: resolvedTrackStroke,
                    gradientColors: resolvedGradient,
                    glowColor: resolvedGlow,
                    enableGlow: enableGlow,
                    targetRange: targetRange != null
                        ? RangeValues(
                            (targetRange!.start / maxValue).clamp(0.0, 1.0),
                            (targetRange!.end / maxValue).clamp(0.0, 1.0),
                          )
                        : null,
                  ),
                ),
              ),

              // Center Content
              if (centerChild != null)
                centerChild!
              else
                _buildDefaultCenterContent(animatedCurrentValue),
            ],
          ),
        );
      },
    );
  }

  Widget _buildDefaultCenterContent(double displayValue) {
    // Dynamic typographic scale based on ring diameter
    final valueFontSize = (size * 0.22).clamp(15.0, 32.0);
    final labelFontSize = (size * 0.082).clamp(8.5, 11.0);
    final unitFontSize = (valueFontSize * 0.52).clamp(9.5, 15.0);

    final String textValue;
    if (valueFormatter != null) {
      textValue = valueFormatter!(displayValue);
    } else if (maxValue == 21.0) {
      // Day strain style (e.g. 14.2)
      textValue = displayValue.toStringAsFixed(1);
    } else {
      // Percentage style (e.g. 84)
      textValue = displayValue.round().toString();
    }

    final effectiveUnit =
        unitText ?? (maxValue == 100.0 && valueFormatter == null ? '%' : '');

    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: size * 0.06,
        vertical: size * 0.04,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Main Numeric Figure with Tabular Figures
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  textValue,
                  style: TextStyle(
                    color: const Color(0xFF1C1C1E),
                    fontSize: valueFontSize,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.8,
                    height: 1.0,
                    fontFeatures: const [ui.FontFeature.tabularFigures()],
                  ),
                ),
                if (effectiveUnit.isNotEmpty) ...[
                  const SizedBox(width: 1.5),
                  Text(
                    effectiveUnit,
                    style: TextStyle(
                      color: const Color(0xFF6C6C70),
                      fontSize: unitFontSize,
                      fontWeight: FontWeight.w700,
                      height: 1.0,
                      fontFeatures: const [ui.FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ],
            ),
          ),

          // Metadata Tag & Status Dot
          if (label != null && label!.isNotEmpty) ...[
            SizedBox(height: (size * 0.035).clamp(2.0, 5.0)),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (statusDotColor != null) ...[
                    Container(
                      width: (size * 0.045).clamp(4.0, 6.0),
                      height: (size * 0.045).clamp(4.0, 6.0),
                      margin: const EdgeInsets.only(right: 4),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: statusDotColor,
                        boxShadow: [
                          BoxShadow(
                            color: statusDotColor!.withValues(alpha: 0.6),
                            blurRadius: 4,
                            spreadRadius: 0.5,
                          ),
                        ],
                      ),
                    ),
                  ],
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: size * 0.76),
                    child: Text(
                      label!.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: const Color(0xFF6C6C70),
                        fontSize: labelFontSize,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.4,
                        height: 1.1,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Canvas painter rendering track, neon glow, target bracket and gradient arc.
class _WhoopDialPainter extends CustomPainter {
  const _WhoopDialPainter({
    required this.progress,
    required this.strokeWidth,
    required this.trackStrokeWidth,
    required this.gradientColors,
    required this.glowColor,
    required this.enableGlow,
    this.targetRange,
  });

  final double progress;
  final double strokeWidth;
  final double trackStrokeWidth;
  final List<Color> gradientColors;
  final Color glowColor;
  final bool enableGlow;
  final RangeValues? targetRange;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxStroke = math.max(strokeWidth, trackStrokeWidth);
    final radius = (size.width - maxStroke) / 2;
    final arcRect = Rect.fromCircle(center: center, radius: radius);

    // 1. Subtle Daylight Background Track
    final trackPaint = Paint()
      ..color = const Color(0xFF1C1C1E).withValues(alpha: 0.08)
      ..style = PaintingStyle.stroke
      ..strokeWidth = trackStrokeWidth;
    canvas.drawCircle(center, radius, trackPaint);

    // 2. Target Range Indicator Bracket (e.g. Optimal Strain Range)
    if (targetRange != null && targetRange!.end > targetRange!.start) {
      final startAngle = -math.pi / 2 + (2 * math.pi * targetRange!.start);
      final sweepAngle = 2 * math.pi * (targetRange!.end - targetRange!.start);

      // Subtle target zone arc
      final targetZonePaint = Paint()
        ..color = const Color(0xFF1C1C1E).withValues(alpha: 0.14)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = trackStrokeWidth + 1.2;

      canvas.drawArc(arcRect, startAngle, sweepAngle, false, targetZonePaint);

      // Accent tick markers at target boundaries
      final tickPaint = Paint()
        ..color = const Color(0xFF1C1C1E).withValues(alpha: 0.35)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 2.0;

      _drawTickAtAngle(canvas, center, radius, startAngle, tickPaint);
      _drawTickAtAngle(
        canvas,
        center,
        radius,
        startAngle + sweepAngle,
        tickPaint,
      );
    }

    if (progress <= 0.001) {
      return;
    }

    final sweepAngle = 2 * math.pi * progress.clamp(0.0, 1.0);
    const startAngle = -math.pi / 2;

    // 3. Soft Luminous Glow (layered translucent arcs, GPU-friendly)
    if (enableGlow) {
      final glowPaint = Paint()
        ..color = glowColor.withValues(alpha: 0.12)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = strokeWidth + 6.0;
      canvas.drawArc(arcRect, startAngle, sweepAngle, false, glowPaint);

      glowPaint
        ..color = glowColor.withValues(alpha: 0.22)
        ..strokeWidth = strokeWidth + 2.5;
      canvas.drawArc(arcRect, startAngle, sweepAngle, false, glowPaint);
    }

    // 4. Active Progress Sweep Arc with Smooth Gradient
    final arcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = strokeWidth;

    if (gradientColors.length >= 2) {
      // Create SweepGradient aligned with start angle
      final sweepShader = SweepGradient(
        startAngle: startAngle,
        endAngle: startAngle + sweepAngle.clamp(0.1, 2 * math.pi),
        colors: gradientColors,
        stops: List.generate(
          gradientColors.length,
          (index) => index / (gradientColors.length - 1),
        ),
        tileMode: TileMode.clamp,
      ).createShader(arcRect);

      arcPaint.shader = sweepShader;
    } else {
      arcPaint.color = gradientColors.isNotEmpty
          ? gradientColors.first
          : glowColor;
    }

    canvas.drawArc(arcRect, startAngle, sweepAngle, false, arcPaint);
  }

  void _drawTickAtAngle(
    Canvas canvas,
    Offset center,
    double radius,
    double angle,
    Paint paint,
  ) {
    const tickLength = 4.0;
    final innerR = radius - tickLength;
    final outerR = radius + tickLength;

    final p1 = Offset(
      center.dx + innerR * math.cos(angle),
      center.dy + innerR * math.sin(angle),
    );
    final p2 = Offset(
      center.dx + outerR * math.cos(angle),
      center.dy + outerR * math.sin(angle),
    );

    canvas.drawLine(p1, p2, paint);
  }

  @override
  bool shouldRepaint(covariant _WhoopDialPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.trackStrokeWidth != trackStrokeWidth ||
        oldDelegate.glowColor != glowColor ||
        oldDelegate.enableGlow != enableGlow ||
        oldDelegate.targetRange != targetRange ||
        !listEquals(oldDelegate.gradientColors, gradientColors);
  }
}
