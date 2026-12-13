import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../theme/app_elevation.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_theme.dart';
import '../../theme/app_typography.dart';

/// An athletic linear progress bar with a glowing active head, gradient fill,
/// and smooth animated tweening.
class CyraProgressBar extends StatelessWidget {
  const CyraProgressBar({
    super.key,
    required this.progress,
    this.accent,
    this.height = 8.0,
    this.backgroundColor,
    this.borderRadius,
    this.showGlow = true,
    this.label,
    this.trailingLabel,
    this.animate = true,
  });

  /// Value between 0.0 and 1.0.
  final double progress;
  final Color? accent;
  final double height;
  final Color? backgroundColor;
  final BorderRadius? borderRadius;
  final bool showGlow;
  final String? label;
  final String? trailingLabel;
  final bool animate;

  @override
  Widget build(BuildContext context) {
    final effectiveAccent = accent ?? AppElevation.defaultGlow;
    final clampedProgress = progress.clamp(0.0, 1.0);
    final radius = borderRadius ?? BorderRadius.circular(height / 2);
    final bool reduced = AppMotion.reduced(context);

    Widget bar = TweenAnimationBuilder<double>(
      tween: Tween<double>(
        begin: reduced || !animate ? clampedProgress : 0.0,
        end: clampedProgress,
      ),
      duration: reduced || !animate ? Duration.zero : AppMotion.count,
      curve: AppMotion.emphasized,
      builder: (context, value, _) {
        return Container(
          height: height,
          decoration: BoxDecoration(
            color: backgroundColor ?? const Color(0xFFE5E5EA),
            borderRadius: radius,
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final double fillWidth = constraints.maxWidth * value;

              return Stack(
                clipBehavior: Clip.none,
                children: [
                  // Gradient fill bar
                  Container(
                    width: fillWidth,
                    height: height,
                    decoration: BoxDecoration(
                      borderRadius: radius,
                      gradient: LinearGradient(
                        colors: <Color>[
                          effectiveAccent.withValues(alpha: 0.65),
                          effectiveAccent,
                        ],
                      ),
                    ),
                  ),
                  // Glowing leading head
                  if (showGlow && value > 0.02)
                    Positioned(
                      left: math.max(0, fillWidth - 6),
                      top: -(height * 0.4),
                      bottom: -(height * 0.4),
                      width: height * 1.8,
                      child: Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white,
                          boxShadow: [
                            BoxShadow(
                              color: effectiveAccent,
                              blurRadius: 10,
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        );
      },
    );

    final String semanticValue = '${(clampedProgress * 100).round()}%';

    if (label == null && trailingLabel == null) {
      return Semantics(label: 'Progress', value: semanticValue, child: bar);
    }

    return Semantics(
      label: label ?? 'Progress',
      value: trailingLabel ?? semanticValue,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              if (label != null)
                Text(
                  label!.toUpperCase(),
                  style: AppType.eyebrow(color: AppTheme.shellMuted),
                ),
              if (trailingLabel != null)
                Text(
                  trailingLabel!,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: effectiveAccent,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          bar,
        ],
      ),
    );
  }
}

/// A circular glowing athletic progress gauge for VO2 Max, Recovery Score, or Heart Rate Zones.
class CyraCircularGauge extends StatelessWidget {
  const CyraCircularGauge({
    super.key,
    required this.progress,
    required this.valueText,
    this.labelText,
    this.unitText,
    this.accent,
    this.size = 110.0,
    this.strokeWidth = 8.0,
    this.animate = true,
  });

  final double progress;
  final String valueText;
  final String? labelText;
  final String? unitText;
  final Color? accent;
  final double size;
  final double strokeWidth;
  final bool animate;

  @override
  Widget build(BuildContext context) {
    final effectiveAccent = accent ?? AppElevation.defaultGlow;
    final clampedProgress = progress.clamp(0.0, 1.0);
    final bool reduced = AppMotion.reduced(context);

    return Semantics(
      container: true,
      label: labelText ?? 'Progress',
      value: '$valueText${unitText ?? ''}',
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          alignment: Alignment.center,
          children: <Widget>[
            // Background track
            SizedBox(
              width: size,
              height: size,
              child: CircularProgressIndicator(
                value: 1.0,
                strokeWidth: strokeWidth,
                color: const Color(0xFFE5E5EA),
              ),
            ),
            // Animated active progress
            TweenAnimationBuilder<double>(
              tween: Tween<double>(
                begin: reduced || !animate ? clampedProgress : 0.0,
                end: clampedProgress,
              ),
              duration: reduced || !animate ? Duration.zero : AppMotion.count,
              curve: AppMotion.emphasized,
              builder: (context, value, _) {
                return SizedBox(
                  width: size,
                  height: size,
                  child: CircularProgressIndicator(
                    value: value,
                    strokeWidth: strokeWidth,
                    strokeCap: StrokeCap.round,
                    color: effectiveAccent,
                  ),
                );
              },
            ),
            // Center typography
            Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (labelText != null)
                  Text(
                    labelText!.toUpperCase(),
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.2,
                      color: AppTheme.shellMuted,
                    ),
                  ),
                Text(
                  valueText,
                  style: AppType.metricMedium().copyWith(
                    fontSize: size * 0.24,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (unitText != null)
                  Text(
                    unitText!,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: effectiveAccent,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
