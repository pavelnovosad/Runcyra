import 'package:flutter/material.dart';

/// The Sovereign Design System
/// Unified design tokens conforming to WHOOP 4.0 × Apple Fitness+ & HIG × Mapy.cz × Strava.
abstract final class SovereignColors {
  // Canvases
  static const Color canvasBlack = Color(0xFF000000);
  static const Color canvasObsidian = Color(0xFF0A0B0E);

  // Surfaces & Cards
  static const Color cardSurface = Color(0xFF141416);
  static const Color cardElevated = Color(0xFF1C1C1E);
  static const Color surfaceGlass = Color(0x1F141416);

  // Functional Palette
  /// Regenerace (Recovery / Ready) - Smaragdová
  static const Color recoveryEmerald = Color(0xFF00E59B);

  /// Zátěž (Strain / Pace / Speed) - Azurová
  static const Color strainCyan = Color(0xFF00B2FF);

  /// Tep / Kardio / Spánek - Malinově růžová
  static const Color cardioPink = Color(0xFFFF2D55);

  /// Varování - Jantarově žlutá
  static const Color warningAmber = Color(0xFFFFD60A);

  /// Přetrénování / Výstraha - Korálová
  static const Color alertCoral = Color(0xFFFF453A);

  /// Navigace - Sytě zelená (Mapy.cz styl)
  static const Color navigationGreen = Color(0xFF00A300);

  // Borders & Accents
  /// Decorative-only hairline separator (1.19:1 on dark surfaces).
  /// Do NOT use for interactive UI boundaries or progress tracks — use
  /// [controlBorder] or [progressTrack] to satisfy WCAG 2.2 SC 1.4.11.
  static Color get hairlineBorder => Colors.white.withValues(alpha: 0.08);
  static const double hairlineBorderWidth = 0.8;

  /// SC 1.4.11 compliant resting border for inputs and outlined buttons on dark surfaces (>=3.99:1).
  static const Color controlBorder = Color(0xFF7A7A80);

  /// SC 1.4.11 compliant unfilled progress track on dark surfaces (>=3.36:1).
  static const Color progressTrack = Color(0xFF6E6E73);

  // Typography Tones
  static const Color textPrimary = Color(0xFFFFFFFF);
  static const Color textSecondary = Color(0xFFA1A1AA);
  static const Color textMuted = Color(0xFF98989F);
  static const Color textTertiary = Color(0xFF8E8E93);

  // Ambient Glow defaults (12-18% opacity)
  static Color ambientRecoveryGlow = recoveryEmerald.withValues(alpha: 0.16);
  static Color ambientStrainGlow = strainCyan.withValues(alpha: 0.16);
  static Color ambientCardioGlow = cardioPink.withValues(alpha: 0.15);
}
