import 'package:flutter/material.dart';

/// Ultra-performant cyber-glassmorphic container.
///
/// Uses high-performance dual gradient shading and ambient occlusion shadows
/// instead of GPU-bound [BackdropFilter] and gesture-intercepting pan listeners.
/// Ensures consistent 60/120 FPS during complex scrolling on the Today dashboard.
class GlassmorphicContainer extends StatelessWidget {
  const GlassmorphicContainer({
    super.key,
    required this.child,
    this.borderRadius,
    this.padding,
    this.margin,
    this.borderWidth = 1.0,
    this.blurSigma = 16.0,
    this.hasInteractiveShine = false,
    this.glowColor = const Color(0xFF39E9FF),
    this.showGlow = false,
  });

  final Widget child;
  final BorderRadius? borderRadius;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double borderWidth;
  final double blurSigma;
  final bool hasInteractiveShine;
  final Color glowColor;
  final bool showGlow;

  @override
  Widget build(BuildContext context) {
    final effectiveRadius = borderRadius ?? BorderRadius.circular(24);

    return Container(
      margin: margin,
      decoration: BoxDecoration(
        borderRadius: effectiveRadius,
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.12),
          width: borderWidth,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
          if (showGlow)
            BoxShadow(
              color: glowColor.withValues(alpha: 0.15),
              blurRadius: 28,
              spreadRadius: -2,
            ),
        ],
      ),
      child: ClipRRect(
        borderRadius: effectiveRadius,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                const Color(0xFF0F1B2B).withValues(alpha: 0.78),
                const Color(0xFF0A121E).withValues(alpha: 0.85),
                const Color(0xFF060B12).withValues(alpha: 0.92),
              ],
              stops: const [0.0, 0.45, 1.0],
            ),
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Colors.white.withValues(alpha: 0.08),
                  glowColor.withValues(alpha: 0.03),
                  Colors.transparent,
                  glowColor.withValues(alpha: 0.02),
                ],
                stops: const [0.0, 0.25, 0.6, 1.0],
              ),
            ),
            child: Padding(
              padding: padding ?? const EdgeInsets.all(20),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}
