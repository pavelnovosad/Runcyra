import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';

import '../../theme/app_motion.dart';
import 'cyra_focusable_tap.dart';

/// Native iOS tactile press feedback (`TactileScaleTap`) replacing harsh
/// Android circular ripples on obsidian cards and circular utility buttons.
class TactileScaleTap extends StatefulWidget {
  const TactileScaleTap({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.pressedScale = 0.975,
    this.enableHaptics = true,
    this.semanticLabel,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double pressedScale;
  final bool enableHaptics;
  final String? semanticLabel;

  @override
  State<TactileScaleTap> createState() => _TactileScaleTapState();
}

class _TactileScaleTapState extends State<TactileScaleTap> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value || widget.onTap == null) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final bool reduced = AppMotion.reduced(context);
    final double targetScale = (_pressed && !reduced && widget.onTap != null)
        ? widget.pressedScale
        : 1.0;

    return CyraFocusableTap(
      behavior: HitTestBehavior.opaque,
      semanticLabel: widget.semanticLabel,
      onTapDown: widget.onTap == null ? null : (_) => _setPressed(true),
      onTapUp: widget.onTap == null ? null : (_) => _setPressed(false),
      onTapCancel: widget.onTap == null ? null : () => _setPressed(false),
      onLongPress: widget.onLongPress,
      onTap: widget.onTap == null
          ? null
          : () {
              if (widget.enableHaptics) {
                HapticFeedback.selectionClick();
              }
              widget.onTap!();
            },
      child: AnimatedScale(
        scale: targetScale,
        duration: AppMotion.adapt(context, const Duration(milliseconds: 120)),
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}

/// Overhead-lit obsidian glass surface (`TopLitSurface`) inspired by Juice Lab.
///
/// Uses a `1px` vertical specular hairline (`14%` white top -> `4%` white
/// bottom) instead of flat harsh borders, keeping dark obsidian cards clean
/// without GPU-heavy backdrop blurs or neon glows.
class TopLitSurface extends StatelessWidget {
  const TopLitSurface({
    super.key,
    required this.child,
    this.borderRadius = 24,
    this.padding = const EdgeInsets.all(20),
    this.backgroundColor = const Color(0xFFFFFFFF),
    this.tintColor,
    this.ambientGlowColor,
    this.ambientGlowOpacity = 0.04,
    this.ambientGlowAlignment = const Alignment(0, -0.75),
    this.shadows,
    this.onTap,
    this.onLongPress,
    this.pressedScale = 0.975,
    this.enableHaptics = true,
  });

  final Widget child;
  final double borderRadius;
  final EdgeInsetsGeometry padding;
  final Color backgroundColor;
  final Color? tintColor;
  final Color? ambientGlowColor;
  final double ambientGlowOpacity;
  final Alignment ambientGlowAlignment;
  final List<BoxShadow>? shadows;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double pressedScale;
  final bool enableHaptics;

  @override
  Widget build(BuildContext context) {
    final borderColor = tintColor != null
        ? tintColor!.withValues(alpha: 0.25)
        : Colors.black.withValues(alpha: 0.06);
    final Widget surface = Container(
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: borderColor, width: 0.8),
        boxShadow:
            shadows ??
            <BoxShadow>[
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 14,
                offset: const Offset(0, 4),
              ),
            ],
      ),
      padding: padding,
      child: child,
    );

    if (onTap == null && onLongPress == null) {
      return surface;
    }

    return TactileScaleTap(
      onTap: onTap,
      onLongPress: onLongPress,
      pressedScale: pressedScale,
      enableHaptics: enableHaptics,
      child: surface,
    );
  }
}

/// Renders a numerical KPI with Juice Lab's dimmed decimal / unit signature:
/// high-contrast primary integer paired with muted `#9E9E9B` fraction/unit.
class DimmedFractionMetric extends StatelessWidget {
  const DimmedFractionMetric({
    super.key,
    required this.integerPart,
    this.fractionOrUnitPart = '',
    this.primaryColor = const Color(0xFF1C1C1E),
    this.dimmedColor = const Color(0xFF6C6C70),
    this.fontSize = 36,
    this.primaryWeight = FontWeight.w700,
    this.dimmedWeight = FontWeight.w500,
    this.dimmedScale,
  });

  factory DimmedFractionMetric.fromNumber(
    double value, {
    Key? key,
    int fractionDigits = 1,
    String unit = '',
    Color primaryColor = const Color(0xFF1C1C1E),
    Color dimmedColor = const Color(0xFF6C6C70),
    double fontSize = 36,
    FontWeight primaryWeight = FontWeight.w700,
    FontWeight dimmedWeight = FontWeight.w500,
    double? dimmedScale,
  }) {
    final formatted = value.toStringAsFixed(fractionDigits);
    final dotIndex = formatted.indexOf('.');
    if (dotIndex == -1) {
      return DimmedFractionMetric(
        key: key,
        integerPart: formatted,
        fractionOrUnitPart: unit,
        primaryColor: primaryColor,
        dimmedColor: dimmedColor,
        fontSize: fontSize,
        primaryWeight: primaryWeight,
        dimmedWeight: dimmedWeight,
        dimmedScale: dimmedScale,
      );
    }
    return DimmedFractionMetric(
      key: key,
      integerPart: formatted.substring(0, dotIndex),
      fractionOrUnitPart: '${formatted.substring(dotIndex)}$unit',
      primaryColor: primaryColor,
      dimmedColor: dimmedColor,
      fontSize: fontSize,
      primaryWeight: primaryWeight,
      dimmedWeight: dimmedWeight,
      dimmedScale: dimmedScale,
    );
  }

  final String integerPart;
  final String fractionOrUnitPart;
  final Color primaryColor;
  final Color dimmedColor;
  final double fontSize;
  final FontWeight primaryWeight;
  final FontWeight dimmedWeight;
  final double? dimmedScale;

  @override
  Widget build(BuildContext context) {
    const tabular = <ui.FontFeature>[ui.FontFeature.tabularFigures()];
    final scale = dimmedScale ?? 0.68;

    return Text.rich(
      TextSpan(
        children: <InlineSpan>[
          TextSpan(
            text: integerPart,
            style: TextStyle(
              color: primaryColor,
              fontSize: fontSize,
              fontWeight: primaryWeight,
              letterSpacing: -0.6,
              fontFeatures: tabular,
              height: 1.05,
            ),
          ),
          if (fractionOrUnitPart.isNotEmpty)
            TextSpan(
              text: fractionOrUnitPart,
              style: TextStyle(
                color: dimmedColor,
                fontSize: fontSize * scale,
                fontWeight: dimmedWeight,
                letterSpacing: -0.2,
                fontFeatures: tabular,
                height: 1.05,
              ),
            ),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }
}

/// *VitalSync*-inspired semi-circular radial tick-mark gauge over a soft
/// ambient glow. Replaces generic solid circle progress bars on Hero cards.
class RadialTickArcGauge extends StatelessWidget {
  const RadialTickArcGauge({
    super.key,
    required this.progress,
    required this.activeColor,
    required this.valueText,
    this.unitText = '%',
    this.statusLabel,
    this.width = 220,
    this.height = 136,
    this.tickCount = 45,
  });

  final double progress;
  final Color activeColor;
  final String valueText;
  final String unitText;
  final String? statusLabel;
  final double width;
  final double height;
  final int tickCount;

  @override
  Widget build(BuildContext context) {
    final target = progress.clamp(0.0, 1.0);
    final duration = AppMotion.adapt(
      context,
      const Duration(milliseconds: 700),
    );

    return SizedBox(
      width: width,
      height: height,
      child: Stack(
        alignment: Alignment.bottomCenter,
        children: <Widget>[
          Positioned.fill(
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0.0, end: target),
              duration: duration,
              curve: AppMotion.standard,
              builder: (context, animatedProgress, _) {
                return Semantics(
                  image: true,
                  label: '$valueText $unitText',
                  child: ExcludeSemantics(
                    child: CustomPaint(
                      size: Size(width, height),
                      painter: _RadialTickArcPainter(
                        progress: animatedProgress,
                        activeColor: activeColor,
                        tickCount: tickCount,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                DimmedFractionMetric(
                  integerPart: valueText,
                  fractionOrUnitPart: unitText,
                  fontSize: 44,
                  primaryWeight: FontWeight.w700,
                  dimmedScale: 0.52,
                ),
                if (statusLabel != null && statusLabel!.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 4),
                  Text(
                    statusLabel!,
                    style: TextStyle(
                      color: activeColor,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RadialTickArcPainter extends CustomPainter {
  const _RadialTickArcPainter({
    required this.progress,
    required this.activeColor,
    required this.tickCount,
  });

  final double progress;
  final Color activeColor;
  final int tickCount;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height * 0.84);
    final outerRadius = math.min(size.width / 2 - 8, size.height * 0.78);
    final innerRadius = outerRadius - 14;

    // Subtle soft radial luminescence behind the arc belly
    final glowRect = Rect.fromCircle(
      center: center,
      radius: outerRadius * 0.92,
    );
    final glowPaint = Paint()
      ..shader = RadialGradient(
        colors: <Color>[
          activeColor.withValues(alpha: 0.08),
          activeColor.withValues(alpha: 0.0),
        ],
      ).createShader(glowRect);
    canvas.drawCircle(center, outerRadius * 0.92, glowPaint);

    const startAngle = math.pi - 0.14;
    const sweepAngle = math.pi + 0.28;
    final activeTicks = (tickCount * progress.clamp(0.0, 1.0)).round();

    for (var i = 0; i < tickCount; i++) {
      final t = tickCount > 1 ? i / (tickCount - 1) : 0.0;
      final angle = startAngle + (t * sweepAngle);
      final isActive = i < activeTicks;

      final paint = Paint()
        ..color = isActive
            ? activeColor
            : const Color(0xFF1C1C1E).withValues(alpha: 0.10)
        ..strokeWidth = isActive ? 2.6 : 1.9
        ..strokeCap = StrokeCap.round;

      final p1 = Offset(
        center.dx + math.cos(angle) * innerRadius,
        center.dy + math.sin(angle) * innerRadius,
      );
      final p2 = Offset(
        center.dx + math.cos(angle) * outerRadius,
        center.dy + math.sin(angle) * outerRadius,
      );
      canvas.drawLine(p1, p2, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _RadialTickArcPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.activeColor != activeColor ||
      oldDelegate.tickCount != tickCount;
}

/// *ZIXO*-inspired segmented micro-slat vertical bar chart.
///
/// Renders columns as stacked horizontal micro-slats instead of solid blocks,
/// supporting interactive day selection and active-day highlighting.
class MicroSlatBarChart extends StatelessWidget {
  const MicroSlatBarChart({
    super.key,
    required this.values,
    required this.maxValue,
    required this.labels,
    required this.selectedIndex,
    this.highlightIndex,
    required this.onSelectIndex,
    this.highlightColor = const Color(0xFFFF5E3A),
    this.filledColor = const Color(0xFF34C759),
    this.selectedColor = const Color(0xFF1C1C1E),
    this.barHeight = 64,
    this.maxSlats = 12,
  });

  final List<double> values;
  final double maxValue;
  final List<String> labels;
  final int selectedIndex;
  final int? highlightIndex;
  final ValueChanged<int> onSelectIndex;
  final Color highlightColor;
  final Color filledColor;
  final Color selectedColor;
  final double barHeight;
  final int maxSlats;

  @override
  Widget build(BuildContext context) {
    final count = math.min(values.length, labels.length);
    if (count == 0) return const SizedBox.shrink();

    return Semantics(
      role: SemanticsRole.radioGroup,
      container: true,
      explicitChildNodes: true,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: List<Widget>.generate(count, (i) {
          final v = values[i];
          final isToday = highlightIndex == i;
          final isSelected = selectedIndex == i;
          final ratio = maxValue > 0 ? (v / maxValue).clamp(0.0, 1.0) : 0.0;
          final labelColor = isSelected
              ? selectedColor
              : (isToday ? highlightColor : const Color(0xFF8E8E93));

          return Expanded(
            child: CyraFocusableTap(
              selected: isSelected,
              inMutuallyExclusiveGroup: true,
              onTap: () {
                HapticFeedback.selectionClick();
                onSelectIndex(i);
              },
              behavior: HitTestBehavior.opaque,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  SizedBox(
                    height: barHeight,
                    width: 24,
                    child: Semantics(
                      image: true,
                      label: '${(ratio * 100).round()}% bar',
                      child: ExcludeSemantics(
                        child: CustomPaint(
                          painter: _MicroSlatColumnPainter(
                            ratio: ratio,
                            hasValue: v > 0,
                            maxSlats: maxSlats,
                            activeColor: isToday
                                ? highlightColor
                                : (v > 0
                                      ? filledColor
                                      : const Color(
                                          0xFF1C1C1E,
                                        ).withValues(alpha: 0.14)),
                            emptyTrackColor: isSelected
                                ? const Color(
                                    0xFF1C1C1E,
                                  ).withValues(alpha: 0.10)
                                : const Color(
                                    0xFF1C1C1E,
                                  ).withValues(alpha: 0.05),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    labels[i],
                    style: TextStyle(
                      color: labelColor,
                      fontSize: 11.5,
                      fontWeight: isSelected || isToday
                          ? FontWeight.w700
                          : FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Container(
                    width: 4,
                    height: 4,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isSelected
                          ? (isToday ? highlightColor : selectedColor)
                          : Colors.transparent,
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }
}

class _MicroSlatColumnPainter extends CustomPainter {
  const _MicroSlatColumnPainter({
    required this.ratio,
    required this.hasValue,
    required this.maxSlats,
    required this.activeColor,
    required this.emptyTrackColor,
  });

  final double ratio;
  final bool hasValue;
  final int maxSlats;
  final Color activeColor;
  final Color emptyTrackColor;

  @override
  void paint(Canvas canvas, Size size) {
    const gap = 2.4;
    final slatHeight = (size.height - (maxSlats - 1) * gap) / maxSlats;
    final filledCount = hasValue
        ? math.max(2, (ratio * maxSlats).round()).clamp(1, maxSlats)
        : 2;

    final barWidth = size.width * 0.78;
    final left = (size.width - barWidth) / 2;

    for (var row = 0; row < maxSlats; row++) {
      final y = size.height - ((row + 1) * slatHeight) - (row * gap);
      final isFilled = row < filledCount;
      final paint = Paint()
        ..color = isFilled
            ? (hasValue
                  ? activeColor
                  : const Color(0xFF1C1C1E).withValues(alpha: 0.10))
            : emptyTrackColor;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(left, y, barWidth, slatHeight),
          const Radius.circular(1.5),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _MicroSlatColumnPainter oldDelegate) =>
      oldDelegate.ratio != ratio ||
      oldDelegate.hasValue != hasValue ||
      oldDelegate.activeColor != activeColor ||
      oldDelegate.emptyTrackColor != emptyTrackColor;
}

/// Top-lit circular utility button with a minimum 44×44 accessible hit box.
class CircularUtilityButton extends StatefulWidget {
  const CircularUtilityButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.semanticLabel,
    this.visualSize = 38,
  });

  final Widget icon;
  final VoidCallback? onTap;
  final String? semanticLabel;
  final double visualSize;

  @override
  State<CircularUtilityButton> createState() => _CircularUtilityButtonState();
}

class _CircularUtilityButtonState extends State<CircularUtilityButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final visual = AnimatedScale(
      scale: _pressed ? 0.94 : 1.0,
      duration: AppMotion.adapt(context, AppMotion.micro),
      curve: AppMotion.applePress,
      child: Container(
        width: widget.visualSize,
        height: widget.visualSize,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white,
          border: Border.all(
            color: Colors.black.withValues(alpha: 0.07),
            width: 0.8,
          ),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Center(child: widget.icon),
      ),
    );

    final button = ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
      child: Center(child: visual),
    );

    return CyraFocusableTap(
      behavior: HitTestBehavior.opaque,
      semanticLabel: widget.semanticLabel,
      borderRadius: BorderRadius.circular(24),
      onTapDown: widget.onTap == null
          ? null
          : (_) {
              HapticFeedback.lightImpact();
              setState(() => _pressed = true);
            },
      onTapUp: widget.onTap == null
          ? null
          : (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: widget.onTap,
      child: button,
    );
  }
}
