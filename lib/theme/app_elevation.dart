import 'package:flutter/material.dart';

import 'app_theme.dart';

/// A consistent depth/elevation system layered on top of the cyber-dark theme.
///
/// Each level pairs a tight *key* shadow (close, defines the edge) with a soft
/// *ambient* shadow (far, grounds the surface), optionally a coloured rim glow.
/// This replaces the ad-hoc per-screen `boxShadow` lists so that surfaces read
/// as a coherent stack instead of random floating cards.
enum CyraElevation { e0, e1, e2, e3, e4 }

class AppElevation {
  AppElevation._();

  /// Shadow stack for a given elevation level.
  static List<BoxShadow> shadows(
    CyraElevation level, {
    Color? glow,
    double glowStrength = 1,
  }) {
    final List<BoxShadow> base;
    switch (level) {
      case CyraElevation.e0:
        base = const <BoxShadow>[];
        break;
      case CyraElevation.e1:
        base = <BoxShadow>[
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.18),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ];
        break;
      case CyraElevation.e2:
        base = <BoxShadow>[
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.28),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.20),
            blurRadius: 40,
            offset: const Offset(0, 18),
          ),
        ];
        break;
      case CyraElevation.e3:
        base = <BoxShadow>[
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.34),
            blurRadius: 26,
            offset: const Offset(0, 12),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.24),
            blurRadius: 56,
            offset: const Offset(0, 26),
          ),
        ];
        break;
      case CyraElevation.e4:
        base = <BoxShadow>[
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.42),
            blurRadius: 34,
            offset: const Offset(0, 18),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.28),
            blurRadius: 72,
            offset: const Offset(0, 36),
          ),
        ];
        break;
    }

    if (glow == null || level == CyraElevation.e0) return base;
    return <BoxShadow>[
      ...base,
      BoxShadow(
        color: glow.withValues(alpha: 0.06 * glowStrength),
        blurRadius: 24,
        spreadRadius: -4,
      ),
    ];
  }

  /// Subtle top-down glass gradient used as a surface fill.
  static LinearGradient surfaceFill({double opacity = 1}) => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: <Color>[
      Colors.white.withValues(alpha: 0.045 * opacity),
      Colors.white.withValues(alpha: 0.008 * opacity),
    ],
  );

  /// Hairline border that gives glass surfaces a crisp rim.
  static Border rimBorder({Color? glow, double strength = 1}) => Border.all(
    color: (glow ?? Colors.white).withValues(alpha: 0.08 * strength),
    width: 1,
  );

  /// Concentric border radius calculator (better-ui principle 1):
  /// Inner radius = Outer radius - Padding. Prevents nested visual friction.
  static double concentricRadius(double outerRadius, double padding) {
    final computed = outerRadius - padding;
    return computed > 4.0 ? computed : 4.0;
  }

  /// Calculates a concentric inner [BorderRadius] given the outer radius and padding.
  static BorderRadius concentricBorderRadius(
    BorderRadius outer,
    EdgeInsetsGeometry padding,
  ) {
    final EdgeInsets insets = padding.resolve(TextDirection.ltr);
    final double pad = (insets.left + insets.top) / 2.0;
    return BorderRadius.only(
      topLeft: Radius.circular(concentricRadius(outer.topLeft.x, pad)),
      topRight: Radius.circular(concentricRadius(outer.topRight.x, pad)),
      bottomLeft: Radius.circular(concentricRadius(outer.bottomLeft.x, pad)),
      bottomRight: Radius.circular(concentricRadius(outer.bottomRight.x, pad)),
    );
  }

  /// Overhead-lit `1px` specular rim gradient (`14%` top -> `4%` bottom).
  static LinearGradient topLitRim({Color? tint, double strength = 1.0}) {
    final base = tint ?? Colors.white;
    final topAlpha = (tint != null ? 0.22 : 0.14) * strength;
    final bottomAlpha = (tint != null ? 0.06 : 0.04) * strength;
    return LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: <Color>[
        base.withValues(alpha: topAlpha.clamp(0.0, 1.0)),
        base.withValues(alpha: bottomAlpha.clamp(0.0, 1.0)),
      ],
    );
  }

  /// One-stop decoration for a glass surface at a given elevation.
  static BoxDecoration surface(
    CyraElevation level, {
    BorderRadius? radius,
    Color? glow,
    double glowStrength = 1,
    bool specularRim = true,
  }) {
    final effectiveRadius = radius ?? BorderRadius.circular(24);
    return BoxDecoration(
      color: const Color(0xFF131315),
      borderRadius: effectiveRadius,
      gradient: surfaceFill(),
      border: Border.all(
        color: glow != null
            ? glow.withValues(alpha: 0.14)
            : Colors.white.withValues(alpha: 0.08),
        width: 0.5,
      ),
      boxShadow: shadows(level, glow: glow, glowStrength: glowStrength),
    );
  }

  /// Apple HIG / Glass Dark UI frosted panel decoration with authentic
  /// specular rim lighting, deep obsidian tint, and ambient occlusion.
  static BoxDecoration appleGlassPanel({
    BorderRadius? radius,
    Color? accent,
    double opacity = 0.85,
    bool hasGlow = false,
  }) {
    final r = radius ?? BorderRadius.circular(24);
    final glowColor = accent ?? defaultGlow;
    return BoxDecoration(
      color: const Color(0xFF141416),
      borderRadius: r,
      border: Border.all(
        color: hasGlow
            ? glowColor.withValues(alpha: 0.18)
            : Colors.white.withValues(alpha: 0.08),
        width: 0.5,
      ),
      boxShadow: <BoxShadow>[
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.35),
          blurRadius: 28,
          offset: const Offset(0, 10),
        ),
        if (hasGlow)
          BoxShadow(
            color: glowColor.withValues(alpha: 0.08),
            blurRadius: 22,
            spreadRadius: -4,
          ),
      ],
    );
  }

  /// Default accent if a caller doesn't supply one.
  static const Color defaultGlow = AppTheme.cyanAccent;
}
