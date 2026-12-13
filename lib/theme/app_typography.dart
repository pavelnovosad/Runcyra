import 'package:flutter/material.dart';

import 'app_theme.dart';

/// Offline-safe athletic typography scale.
///
/// Uses native platform system UI typography (`SF Pro Text` / `Roboto`) for calm
/// legibility and `SF Pro Display` tabular numerals for metrics so the app
/// never triggers runtime `fonts.gstatic.com` HTTP fetches when offline.
class AppType {
  AppType._();

  static TextTheme? _cachedBodyTextTheme;

  @visibleForTesting
  static void clearTypographyCache() {
    _cachedBodyTextTheme = null;
  }

  /// Body/UI text theme with a corrected scale. The previous theme used
  /// `height` up to 2.0 on titles which made headings float; this tightens
  /// headings and keeps body line-height in the comfortable 1.4–1.6 range.
  static TextTheme bodyTextTheme() {
    final cached = _cachedBodyTextTheme;
    if (cached != null) {
      return cached;
    }
    const base = TextTheme(
      displayLarge: TextStyle(
        fontSize: 34,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.5,
        height: 1.1,
      ),
      displayMedium: TextStyle(
        fontSize: 28,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
        height: 1.15,
      ),
      displaySmall: TextStyle(
        fontSize: 24,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.2,
        height: 1.2,
      ),
      headlineLarge: TextStyle(
        fontSize: 22,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.15,
        height: 1.25,
      ),
      headlineMedium: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.1,
        height: 1.3,
      ),
      headlineSmall: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.05,
        height: 1.35,
      ),
      titleLarge: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        letterSpacing: 0,
        height: 1.4,
      ),
      titleMedium: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        letterSpacing: 0,
        height: 1.45,
      ),
      titleSmall: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.1,
        height: 1.45,
      ),
      bodyLarge: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.normal,
        letterSpacing: 0.1,
        height: 1.55,
      ),
      bodyMedium: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.normal,
        letterSpacing: 0.1,
        height: 1.55,
      ),
      bodySmall: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.normal,
        letterSpacing: 0.2,
        height: 1.5,
      ),
      labelLarge: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.6,
        height: 1.4,
      ),
      labelMedium: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.5,
        height: 1.4,
      ),
      labelSmall: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.5,
        height: 1.4,
      ),
    );
    final theme = base.apply(
      bodyColor: AppTheme.shellText,
      displayColor: AppTheme.shellText,
    );
    _cachedBodyTextTheme = theme;
    return theme;
  }

  // Numeric / display (offline-safe native tabular figures) -----------------

  static const List<FontFeature> _tabular = <FontFeature>[
    FontFeature.tabularFigures(),
  ];

  static const List<String> _displayFallback = <String>[
    'SF Pro Display',
    'Helvetica Neue',
    'Roboto',
  ];

  /// Hero metric, e.g. the big number on a stat card.
  static TextStyle metricHero({Color? color}) => TextStyle(
    fontFamilyFallback: _displayFallback,
    fontSize: 52,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.5,
    height: 1.0,
    color: color ?? AppTheme.shellText,
    fontFeatures: _tabular,
  );

  /// Large metric inside cards.
  static TextStyle metricLarge({Color? color}) => TextStyle(
    fontFamilyFallback: _displayFallback,
    fontSize: 36,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.3,
    height: 1.0,
    color: color ?? AppTheme.shellText,
    fontFeatures: _tabular,
  );

  /// Medium metric for compact stat rows.
  static TextStyle metricMedium({Color? color}) => TextStyle(
    fontFamilyFallback: _displayFallback,
    fontSize: 24,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.2,
    height: 1.05,
    color: color ?? AppTheme.shellText,
    fontFeatures: _tabular,
  );

  /// Small metric / inline figure.
  static TextStyle metricSmall({Color? color}) => TextStyle(
    fontFamilyFallback: _displayFallback,
    fontSize: 18,
    fontWeight: FontWeight.w600,
    height: 1.1,
    color: color ?? AppTheme.shellText,
    fontFeatures: _tabular,
  );

  /// Uppercase condensed eyebrow/label used above metrics and section titles.
  static TextStyle eyebrow({Color? color}) => TextStyle(
    fontFamilyFallback: _displayFallback,
    fontSize: 13,
    fontWeight: FontWeight.w600,
    letterSpacing: 1.6,
    height: 1.2,
    color: color ?? AppTheme.shellMuted,
  );

  /// Editorial italic serif display style (system offline-safe New York /
  /// Georgia fallback) used sparingly for calm human greetings & AI headers.
  static TextStyle editorialSerif({
    double fontSize = 26,
    FontWeight fontWeight = FontWeight.w500,
    FontStyle fontStyle = FontStyle.italic,
    Color? color,
    double letterSpacing = -0.3,
    double height = 1.15,
  }) => TextStyle(
    fontFamily: 'New York',
    fontFamilyFallback: const <String>['Georgia', 'Times New Roman', 'serif'],
    fontSize: fontSize,
    fontWeight: fontWeight,
    fontStyle: fontStyle,
    letterSpacing: letterSpacing,
    height: height,
    color: color ?? AppTheme.shellText,
  );
}
