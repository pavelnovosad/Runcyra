import 'package:flutter/material.dart';

/// Iconic WHOOP 4.0 & Apple Minimalist Design System Colors.
///
/// Designed specifically for deep OLED blacks and high-contrast neon luminescence.
abstract final class WhoopColors {
  /// Deep OLED void black background (#000000).
  static const Color voidBlack = Color(0xFF000000);

  /// Ultra-subtle dark obsidian background (#0A0B0E).
  static const Color darkSurface = Color(0xFF0A0B0E);

  /// Sovereign card surface (#141416).
  static const Color cardSurface = Color(0xFF141416);

  /// Recovery Green (#00E59B) - Optimal autonomic balance & ready for high strain (67-100%).
  static const Color recoveryGreen = Color(0xFF00E59B);

  /// Warning Yellow (#FFD60A) - Moderate recovery & maintenance (34-66%).
  static const Color warningYellow = Color(0xFFFFD60A);

  /// Alert Coral Red (#FF453A) - Suppressed recovery, fatigue, illness (< 34%).
  static const Color alertRed = Color(0xFFFF453A);

  /// Day Strain Cyan (#00B2FF) - Cardiovascular accumulation (0.0 to 21.0).
  static const Color strainBlue = Color(0xFF00B2FF);

  /// Sleep Cyan / Turquoise (#00B2FF) - Restorative sleep performance & gradient accents.
  static const Color sleepCyan = Color(0xFF00B2FF);

  /// Sleep / Cardio Raspberry Pink (#FF2D55) - Deep restorative sleep & heart tone.
  static const Color sleepPurple = Color(0xFFFF2D55);

  /// Weekly Mileage Neon Orange (#FF5E3A to #FF9500).
  static const Color mileageOrange = Color(0xFFFF5E3A);
  static const Color mileageAmber = Color(0xFFFF9500);

  /// Modern Minimalist Apple & Refined Sovereign Palettes
  static const Color emeraldGreen = Color(0xFF00E59B);
  static const Color coralRed = Color(0xFFFF453A);
  static const Color amberGold = Color(0xFFFFD60A);
  static const Color iceCyan = Color(0xFF00B2FF);
  static const Color electricViolet = Color(0xFFFF2D55);
  static const Color surfaceGraphite = Color(0xFF141416);
  static const Color surfaceElevated = Color(0xFF1C1C1E);
  static const Color surfaceSheet = Color(0xFF0A0B0E);

  /// Habit Impact Correlation tokens
  static const Color habitPositive = Color(0xFF00E59B);
  static const Color habitNegative = Color(0xFFFF453A);
  static const List<Color> habitPositiveGradient = [
    Color(0xFF00E59B),
    Color(0xFF00B2FF),
  ];
  static const List<Color> habitNegativeGradient = [
    Color(0xFFFF453A),
    Color(0xFFFF2D55),
  ];

  /// Ultra-subtle background track for dials (Colors.white with 6% opacity).
  static const Color trackDefault = Color(0x0FFFFFFF);

  /// Subtle border highlight for glass surfaces.
  static const Color glassBorder = Color(0x1AFFFFFF);

  /// Resolves recovery color according to WHOOP 4.0 3-zone system.
  static Color recoveryForScore(int score) {
    if (score >= 67) return recoveryGreen;
    if (score >= 34) return warningYellow;
    return alertRed;
  }

  /// Resolves recovery gradient for score.
  static List<Color> recoveryGradientForScore(int score) {
    if (score >= 67) {
      return const [recoveryGreen, sleepCyan];
    }
    if (score >= 34) {
      return const [warningYellow, Color(0xFFFF9500)];
    }
    return const [alertRed, Color(0xFFFF5252)];
  }

  /// Resolves shoe foam cushioning integrity color.
  /// - Green (> 65% integrity, < 450 km)
  /// - Yellow (40-65% integrity, 450-650 km)
  /// - Red (< 40% integrity, > 750 km replacement needed)
  static Color cushioningColor(double integrity) {
    if (integrity >= 0.65) return recoveryGreen;
    if (integrity >= 0.40) return warningYellow;
    return alertRed;
  }
}

/// CYRA PULSE color system aliases
typedef CyraPulseColors = WhoopColors;
typedef CyraColors = WhoopColors;
