import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_page_transitions.dart';
import 'app_typography.dart';

class AppTheme {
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

  // The Sovereign System - Clean Obsidian & True Black
  static const Color primaryDarkBlue = Color(0xFF0A0B0E); // Deep Obsidian
  static const Color primaryRed = cardioPink; // Raspberry / Cardio
  static const Color primaryWhite = Colors.white;
  static const Color primaryBlack = Colors.black;
  static const Color primaryGray = Color(
    0xFF8E8E93,
  ); // Apple HIG secondary text
  static const Color primaryLightGray = Color(
    0xFF1C1C1E,
  ); // Elevated card container
  static const Color shellBackground = Color(
    0xFFF2F2F7,
  ); // Apple iOS systemGroupedBackground
  static const Color shellSurface = Color(0xFFFFFFFF); // Pure crisp white card
  static const Color shellSurfaceAlt = Color(
    0xFFE5E5EA,
  ); // Apple iOS systemGray5
  static const Color shellBorder = Color(0x14000000); // 8% black subtle border
  static const Color hairline = Color(0x1F3C3C43); // Apple iOS separator
  static const Color trackOrange = Color(
    0xFFFF5E3A,
  ); // Vibrant daylight athletic orange
  static const Color shellText = Color(0xFF1C1C1E); // Apple iOS primary label
  static const Color shellMuted = Color(
    0xFF6C6C70,
  ); // Apple iOS secondary label

  // Universal WCAG 2.2 focus ring color (>=3.30:1 across #000000–#FFFFFF).
  static const Color focusRingColor = Color(0xFF1476FF);

  // SC 1.4.11 compliant non-text contrast tokens for light surfaces.
  static const Color inputBorderColor = Color(0xFF7A7A80);
  static const Color outlinedButtonBorderColor = Color(0xFF7A7A80);
  static const Color progressTrackColor = Color(0xFF8A8A8E);

  static final Map<int, Color> _lightForegroundCache = <int, Color>{};

  /// Memoized contrast-safe foreground resolver for light surfaces (WCAG 2.2
  /// SC 1.4.3 >= 4.5 for text, SC 1.4.11 >= 3.0 for icons/borders).
  static Color resolveLightForeground(
    Color accent,
    Color surface, {
    double? tintAlpha,
    double minRatio = 4.5,
  }) {
    final key = Object.hash(
      accent.toARGB32(),
      surface.toARGB32(),
      tintAlpha,
      minRatio,
    );
    final cached = _lightForegroundCache[key];
    if (cached != null) return cached;
    final effectiveSurface = tintAlpha == null
        ? surface
        : Color.alphaBlend(accent.withValues(alpha: tintAlpha), surface);
    // Avoid darkening near-white accents (e.g. Colors.white on #E5E5EA) into
    // low-contrast mid-gray; snap deterministically to shellText (#1C1C1E).
    if (effectiveSurface.computeLuminance() >= 0.35 &&
        accent.computeLuminance() >= 0.85) {
      _lightForegroundCache[key] = shellText;
      return shellText;
    }
    final resolved = tintAlpha == null
        ? ensureContrast(accent, surface, minRatio: minRatio)
        : ensureContrastOnTint(
            accent,
            accent,
            surface,
            alpha: tintAlpha,
            minRatio: minRatio,
          );
    final safe = contrastRatio(resolved, effectiveSurface) >= minRatio
        ? resolved
        : shellText;
    _lightForegroundCache[key] = safe;
    return safe;
  }

  /// SC 1.4.11 compliant disclosure chevron color for light surfaces
  /// (`#6C6C70`: 5.23:1 on `#FFFFFF`, 4.69:1 on `#F2F2F7`).
  static const Color lightDisclosureChevronColor = shellMuted;

  /// SC 1.4.3 compliant hint [TextStyle] for light surfaces using opaque
  /// [shellMuted] (`#6C6C70`: 5.23:1 on `#FFFFFF`, 4.69:1 on `#F2F2F7`,
  /// 5.00:1 on `#F8FAFC`). Prefer inheriting [inputDecorationTheme.hintStyle]
  /// unless overriding [fontSize] or [fontWeight].
  static TextStyle lightHintStyle({double? fontSize, FontWeight? fontWeight}) =>
      TextStyle(color: shellMuted, fontSize: fontSize, fontWeight: fontWeight);

  /// Resolves a semantic status [accent] color for light surfaces under
  /// WCAG 2.2 SC 1.4.3 (>= 4.5:1 text) or SC 1.4.11 (>= 3.0:1 non-text).
  static Color resolveLightStatusTone(
    Color accent, {
    Color surface = shellSurface,
    double? tintAlpha,
    bool isNonText = false,
  }) => resolveLightForeground(
    accent,
    surface,
    tintAlpha: tintAlpha,
    minRatio: isNonText ? 3.0 : 4.5,
  );

  /// SC 1.4.11 compliant focused [OutlineInputBorder] for light surfaces using
  /// [focusRingColor] (`#1476FF`).
  static OutlineInputBorder lightFocusedBorder({
    double borderRadius = 12,
    double width = 1.5,
  }) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(borderRadius),
    borderSide: BorderSide(color: focusRingColor, width: width),
  );

  /// SC 1.4.11 compliant input border for light or dark surfaces (>= 3.0:1).
  static OutlineInputBorder inputBorder({
    double radius = 14,
    bool dark = false,
  }) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(radius),
    borderSide: BorderSide(
      color: dark ? controlBorder : inputBorderColor,
      width: 1.0,
    ),
  );

  /// SC 1.4.11 compliant unfilled progress track token for light or dark surfaces.
  static Color progressTrackFor({required bool dark}) =>
      dark ? progressTrack : progressTrackColor;

  /// Adjusts [accent] lightness until it reaches at least 3.0:1 contrast
  /// against [surface] for SC 1.4.11 interactive control boundaries.
  static Color accentBorderColor(Color accent, {required Color surface}) =>
      ensureContrast(accent, surface, minRatio: 3.0);

  /// Builds an [OutlinedButton] style whose resting border meets SC 1.4.11
  /// (>= 3.0:1) against [surface] and highlights with [focusRingColor] when
  /// focused.
  static ButtonStyle outlinedButtonStyle({
    Color? borderColor,
    Color? surface,
    Color? foregroundColor,
    EdgeInsetsGeometry? padding,
    OutlinedBorder? shape,
    Size? minimumSize,
    TextStyle? textStyle,
    double width = 1.0,
    bool dark = false,
  }) {
    final baseSurface = surface ?? (dark ? primaryDarkBlue : shellSurface);
    final restingBorder = borderColor == null
        ? (dark ? controlBorder : outlinedButtonBorderColor)
        : accentBorderColor(borderColor, surface: baseSurface);
    return OutlinedButton.styleFrom(
      foregroundColor: foregroundColor,
      padding: padding,
      shape: shape,
      minimumSize: minimumSize,
      textStyle: textStyle,
    ).copyWith(side: focusableBorderSide(restingBorder, width: width));
  }

  /// Returns a [WidgetStateProperty<BorderSide>] preserving [focusRingColor]
  /// when focused and applying [restingColor] otherwise (WCAG 2.2 SC 1.4.11).
  static WidgetStateProperty<BorderSide> focusableBorderSide(
    Color restingColor, {
    double width = 1.0,
    double focusedWidth = 2.5,
  }) => WidgetStateProperty.resolveWith((states) {
    if (states.contains(WidgetState.focused)) {
      return BorderSide(color: focusRingColor, width: focusedWidth);
    }
    return BorderSide(color: restingColor, width: width);
  });

  // High-contrast accessible blue (>=5.45:1 on #F2F2F7, >=6.08:1 white text on it).
  static const Color accessibleBlue = Color(0xFF005FC6);

  // High-contrast accessible green (>=4.85:1 on #F2F2F7, >=5.41:1 on #FFFFFF).
  static const Color accessibleGreen = Color(0xFF1D7A32);

  // High-contrast accessible cyan (>=5.87:1 on #F2F2F7, >=6.55:1 on #FFFFFF).
  static const Color accessibleCyan = Color(0xFF006299);

  // High-contrast accessible amber (>=5.48:1 on #F2F2F7, >=6.11:1 on #FFFFFF).
  static const Color accessibleAmber = Color(0xFF9A4D00);

  // High-contrast accessible red (>=5.80:1 on #F2F2F7, >=6.47:1 on #FFFFFF).
  static const Color accessibleRed = Color(0xFFB91C1C);

  /// Computes WCAG 2.2 relative contrast ratio between [a] and [b].
  static double contrastRatio(Color a, Color b) {
    final la = a.computeLuminance();
    final lb = b.computeLuminance();
    final lighter = la > lb ? la : lb;
    final darker = la > lb ? lb : la;
    return (lighter + 0.05) / (darker + 0.05);
  }

  /// Adjusts [foreground] lightness until it reaches at least [minRatio]
  /// contrast against [background], preserving hue and saturation.
  static Color ensureContrast(
    Color foreground,
    Color background, {
    double minRatio = 4.5,
  }) {
    if (contrastRatio(foreground, background) >= minRatio) {
      return foreground;
    }
    final hsl = HSLColor.fromColor(foreground);
    final darken = background.computeLuminance() >= 0.35;
    var candidate = hsl;
    for (var i = 0; i < 40; i++) {
      final nextLightness = darken
          ? (candidate.lightness - 0.025).clamp(0.0, 1.0)
          : (candidate.lightness + 0.025).clamp(0.0, 1.0);
      candidate = candidate.withLightness(nextLightness);
      final color = candidate.toColor();
      if (contrastRatio(color, background) >= minRatio) {
        return color;
      }
      if (nextLightness == 0.0 || nextLightness == 1.0) break;
    }
    return darken ? const Color(0xFF1C1C1E) : Colors.white;
  }

  /// Returns a contrast-safe foreground color for [background] under WCAG 2.2
  /// SC 1.4.3 (>= [minRatio]). Evaluates white, [shellText] (`#1C1C1E`), then
  /// obsidian dark (`#05070B`) so bright and mid-tone fills preserve their hue.
  static Color onSurfaceForBackground(
    Color background, {
    double minRatio = 4.5,
  }) {
    if (contrastRatio(Colors.white, background) >= minRatio) {
      return Colors.white;
    }
    if (contrastRatio(shellText, background) >= minRatio) {
      return shellText;
    }
    const darkBg = Color(0xFF05070B);
    if (contrastRatio(darkBg, background) >= minRatio) {
      return darkBg;
    }
    return contrastRatio(Colors.white, background) >=
            contrastRatio(darkBg, background)
        ? Colors.white
        : darkBg;
  }

  /// Builds an [ElevatedButton] style whose text and icons automatically meet
  /// WCAG 2.2 SC 1.4.3 contrast against [background].
  static ButtonStyle elevatedButtonStyleFor(
    Color background, {
    EdgeInsetsGeometry? padding,
    OutlinedBorder? shape,
    double? elevation,
    Size? minimumSize,
    TextStyle? textStyle,
    BorderSide? side,
    double minRatio = 4.5,
  }) {
    final fg = onSurfaceForBackground(background, minRatio: minRatio);
    return ElevatedButton.styleFrom(
      backgroundColor: background,
      foregroundColor: fg,
      iconColor: fg,
      padding: padding,
      shape: shape,
      elevation: elevation,
      minimumSize: minimumSize,
      textStyle: textStyle,
      side: side,
    ).withDualContrastFocus().withFocusRingSide();
  }

  /// Builds a [FilledButton] style whose text and icons automatically meet
  /// WCAG 2.2 SC 1.4.3 contrast against [background].
  static ButtonStyle filledButtonStyleFor(
    Color background, {
    EdgeInsetsGeometry? padding,
    OutlinedBorder? shape,
    double? elevation,
    Size? minimumSize,
    TextStyle? textStyle,
    BorderSide? side,
    double minRatio = 4.5,
  }) {
    final fg = onSurfaceForBackground(background, minRatio: minRatio);
    return FilledButton.styleFrom(
      backgroundColor: background,
      foregroundColor: fg,
      iconColor: fg,
      padding: padding,
      shape: shape,
      elevation: elevation,
      minimumSize: minimumSize,
      textStyle: textStyle,
      side: side,
    ).withDualContrastFocus().withFocusRingSide();
  }

  /// Dark-surface button theme scoped to [SpaceCommandScaffold] (`#1C1C1E`
  /// panels) so inherited light-theme button styles never lose contrast.
  static ThemeData darkCommandTheme(BuildContext context) {
    final base = Theme.of(context);
    return base.copyWith(
      brightness: Brightness.dark,
      colorScheme: base.colorScheme.copyWith(
        brightness: Brightness.dark,
        surface: cardElevated,
        onSurface: textPrimary,
      ),
      textButtonTheme: TextButtonThemeData(
        style:
            TextButton.styleFrom(
              foregroundColor: strainCyan,
              iconColor: strainCyan,
            ).copyWith(
              side: WidgetStateProperty.resolveWith((states) {
                if (states.contains(WidgetState.focused)) {
                  return const BorderSide(color: focusRingColor, width: 2.0);
                }
                return BorderSide.none;
              }),
            ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: outlinedButtonStyle(
          dark: true,
          surface: cardElevated,
          foregroundColor: textPrimary,
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 13),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: filledButtonStyleFor(strainCyan).copyWith(
          side: WidgetStateProperty.all(BorderSide.none),
          shape: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.focused)) {
              return _DualContrastFocusBorder(
                borderRadius: BorderRadius.circular(9999),
              );
            }
            return const StadiumBorder();
          }),
        ),
      ),
    );
  }

  /// Composites [tintColor] at [alpha] over [surface] and adjusts [foreground]
  /// until it satisfies [minRatio] contrast against the true blended background.
  static Color ensureContrastOnTint(
    Color foreground,
    Color tintColor,
    Color surface, {
    double alpha = 0.15,
    double minRatio = 4.5,
  }) {
    final composited = Color.alphaBlend(
      tintColor.withValues(alpha: alpha),
      surface,
    );
    return ensureContrast(foreground, composited, minRatio: minRatio);
  }

  /// Exposed accessible slider track border color (>=4.05:1 on #F2F2F7/#FFFFFF).
  static const Color sliderTrackBorderColor = Color(0xFF76767A);

  // Sovereign Functional Accents
  static const Color cyanAccent = strainCyan; // Strain / Pace / Speed #00B2FF
  static const Color blueAccent = Color(0xFF007AFF); // Apple System Blue
  static const Color magentaAccent = cardioPink; // Cardio / Heart #FF2D55
  static const Color orangeAccent = Color(0xFFFF9500); // Apple Orange
  static const Color greenAccent = recoveryEmerald; // Recovery Emerald #00E59B
  static const Color goldAccent = warningAmber; // Warning Amber #FFD60A
  static const Color purpleAccent = Color(
    0xFFBF5AF2,
  ); // Apple Sleep Deep Violet

  // Semantic status colors
  static const Color success = recoveryEmerald;
  static const Color warning = warningAmber;
  static const Color danger = alertCoral;
  static const Color info = strainCyan;

  // Signature accent per functional module
  static const Color accentTraining = strainCyan;
  static const Color accentWellness = recoveryEmerald;
  static const Color accentNutrition = recoveryEmerald;
  static const Color accentGame = Color(0xFF007AFF);
  static const Color accentSocial = cardioPink;
  static const Color accentRecords = warningAmber;

  // Habit impact gradients
  static const List<Color> habitPositiveGradient = [
    recoveryEmerald,
    strainCyan,
  ];
  static const List<Color> habitNegativeGradient = [alertCoral, cardioPink];

  /// Resolves recovery color according to the 3-zone autonomic scale.
  static Color recoveryForScore(int score) {
    if (score >= 67) return recoveryEmerald;
    if (score >= 34) return warningAmber;
    return alertCoral;
  }

  /// Resolves recovery gradient for score.
  static List<Color> recoveryGradientForScore(int score) {
    if (score >= 67) {
      return const [recoveryEmerald, strainCyan];
    }
    if (score >= 34) {
      return const [warningAmber, orangeAccent];
    }
    return const [alertCoral, Color(0xFFFF5252)];
  }

  /// Resolves shoe foam cushioning integrity color.
  /// - Green (>= 65% integrity)
  /// - Yellow (40-64% integrity)
  /// - Red (< 40% integrity)
  static Color cushioningColor(double integrity) {
    if (integrity >= 0.65) return recoveryEmerald;
    if (integrity >= 0.40) return warningAmber;
    return alertCoral;
  }

  static ThemeData? _cachedTheme;

  static ThemeData getTheme() {
    return _cachedTheme ??= _buildTheme();
  }

  @visibleForTesting
  static void clearThemeCache() {
    _cachedTheme = null;
  }

  static ThemeData _buildTheme() {
    // Refined dual-font scale (Outfit body, corrected line-heights).
    final themeText = AppType.bodyTextTheme();

    return ThemeData(
      brightness: Brightness.light,
      scaffoldBackgroundColor: shellBackground,
      canvasColor: shellBackground,
      dividerColor: hairline,
      splashFactory: InkSparkle.splashFactory,
      highlightColor: Colors.black.withValues(alpha: 0.04),
      splashColor: Colors.black.withValues(alpha: 0.06),

      // Apple iOS Light color scheme
      colorScheme: const ColorScheme.light(
        primary: blueAccent,
        secondary: trackOrange,
        surface: shellSurface,
        onSurface: shellText,
        inverseSurface: shellText,
        onInverseSurface: primaryWhite,
      ),

      // Universal high-contrast keyboard focus color (>=3.30:1 on #000000–#FFFFFF, WCAG 2.2 SC 2.4.7 / 1.4.11 / 2.4.13).
      focusColor: focusRingColor,

      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: shellText,
        elevation: 0,
        centerTitle: true,
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarBrightness: Brightness.light,
          statusBarIconBrightness: Brightness.dark,
          systemStatusBarContrastEnforced: false,
          systemNavigationBarIconBrightness: Brightness.dark,
          systemNavigationBarContrastEnforced: false,
        ),
        titleTextStyle: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.4,
          color: shellText,
        ),
      ),

      // Unified cinematic page transitions across all platforms.
      pageTransitionsTheme: cyraPageTransitionsTheme,

      cardTheme: CardThemeData(
        color: shellSurface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(
            color: Colors.black.withValues(alpha: 0.06),
            width: 0.8,
          ),
        ),
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      ),

      elevatedButtonTheme: ElevatedButtonThemeData(
        style:
            ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF005FC6),
              foregroundColor: primaryWhite,
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 13),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              elevation: 0,
            ).copyWith(
              side: WidgetStateProperty.all(BorderSide.none),
              shape: WidgetStateProperty.resolveWith((states) {
                if (states.contains(WidgetState.focused)) {
                  return _DualContrastFocusBorder(
                    borderRadius: BorderRadius.circular(14),
                  );
                }
                return RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                );
              }),
            ),
      ),

      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          side: const BorderSide(color: outlinedButtonBorderColor, width: 1.0),
          foregroundColor: shellText,
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 13),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ).copyWith(side: focusableBorderSide(outlinedButtonBorderColor)),
      ),

      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: const Color(0xFF0055CC))
            .copyWith(
              side: WidgetStateProperty.resolveWith((states) {
                if (states.contains(WidgetState.focused)) {
                  return const BorderSide(color: focusRingColor, width: 2.0);
                }
                return BorderSide.none;
              }),
            ),
      ),

      filledButtonTheme: FilledButtonThemeData(
        style:
            FilledButton.styleFrom(
              backgroundColor: const Color(0xFF005FC6),
              foregroundColor: primaryWhite,
            ).copyWith(
              side: WidgetStateProperty.all(BorderSide.none),
              shape: WidgetStateProperty.resolveWith((states) {
                if (states.contains(WidgetState.focused)) {
                  return _DualContrastFocusBorder(
                    borderRadius: BorderRadius.circular(9999),
                  );
                }
                return const StadiumBorder();
              }),
            ),
      ),

      iconButtonTheme: IconButtonThemeData(
        style: ButtonStyle(
          side: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.focused)) {
              return const BorderSide(color: focusRingColor, width: 2.0);
            }
            return BorderSide.none;
          }),
        ),
      ),

      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: shellSurface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: inputBorderColor, width: 1.0),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: inputBorderColor, width: 1.0),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFF005FC6), width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFC62828), width: 1.5),
        ),
        labelStyle: const TextStyle(color: shellMuted, fontSize: 13.5),
        // Prefer inheriting inputDecorationTheme.hintStyle over local overrides;
        // use AppTheme.lightHintStyle() only when changing fontSize/fontWeight.
        hintStyle: const TextStyle(color: shellMuted, fontSize: 13.5),
        prefixIconColor: shellMuted,
        suffixIconColor: shellMuted,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
      ),

      textTheme: themeText,

      dialogTheme: DialogThemeData(
        backgroundColor: shellSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(
            color: Colors.black.withValues(alpha: 0.06),
            width: 0.8,
          ),
        ),
      ),

      dividerTheme: const DividerThemeData(
        color: hairline,
        thickness: 0.5,
        space: 1,
      ),

      chipTheme: ChipThemeData(
        backgroundColor: shellSurfaceAlt,
        disabledColor: shellBackground,
        selectedColor: accessibleBlue,
        secondarySelectedColor: accessibleBlue,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        labelStyle: const TextStyle(
          color: shellText,
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
        ),
        secondaryLabelStyle: const TextStyle(
          color: Colors.white,
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
        ),
        brightness: Brightness.light,
      ),

      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.all(Colors.white),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const Color(0xFF1D7A32);
          }
          return const Color(0xFF8E8E93);
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.focused)) {
            return focusRingColor;
          }
          return const Color(0xFF636366);
        }),
        trackOutlineWidth: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.focused)) {
            return 2.5;
          }
          return 1.0;
        }),
      ),

      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: Color(0xFF003380),
        // Dual-contrast pair (>=3.0:1 active-vs-track and track-vs-surface).
        linearTrackColor: progressTrackColor,
        circularTrackColor: progressTrackColor,
      ),

      sliderTheme: SliderThemeData(
        activeTrackColor: accessibleBlue,
        inactiveTrackColor: const Color(0xFFE5E5EA),
        thumbColor: Colors.white,
        overlayColor: focusRingColor,
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
        trackShape: const _BorderedSliderTrackShape(),
        trackHeight: 4,
      ),

      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: shellText,
          borderRadius: BorderRadius.circular(10),
        ),
        textStyle: const TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      ),

      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: shellSurface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        dragHandleColor: Colors.black.withValues(alpha: 0.18),
        dragHandleSize: const Size(36, 4),
        clipBehavior: Clip.antiAlias,
      ),

      popupMenuTheme: PopupMenuThemeData(
        color: shellSurface,
        elevation: 8,
        shadowColor: Colors.black.withValues(alpha: 0.12),
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: Colors.black.withValues(alpha: 0.06),
            width: 0.8,
          ),
        ),
        textStyle: const TextStyle(
          color: shellText,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
      ),

      listTileTheme: ListTileThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        iconColor: shellMuted,
        textColor: shellText,
      ),

      scrollbarTheme: ScrollbarThemeData(
        radius: const Radius.circular(8),
        thickness: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.dragged) ? 6.0 : 3.5,
        ),
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.dragged)
              ? blueAccent.withValues(alpha: 0.7)
              : Colors.black.withValues(alpha: 0.22),
        ),
        crossAxisMargin: 3,
        mainAxisMargin: 6,
      ),

      textSelectionTheme: TextSelectionThemeData(
        cursorColor: blueAccent,
        selectionColor: blueAccent.withValues(alpha: 0.22),
        selectionHandleColor: blueAccent,
      ),

      tabBarTheme: const TabBarThemeData(
        labelColor: shellText,
        unselectedLabelColor: shellMuted,
        indicatorSize: TabBarIndicatorSize.tab,
        indicator: UnderlineTabIndicator(
          borderSide: BorderSide(color: blueAccent, width: 2.5),
          insets: EdgeInsets.symmetric(horizontal: 16),
        ),
        labelStyle: TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: 14.5,
          letterSpacing: -0.2,
        ),
        unselectedLabelStyle: TextStyle(
          fontWeight: FontWeight.w500,
          fontSize: 14.5,
          letterSpacing: -0.2,
        ),
      ),

      snackBarTheme: SnackBarThemeData(
        backgroundColor: shellText,
        closeIconColor: primaryWhite,
        contentTextStyle: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w600,
          fontSize: 13.5,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        behavior: SnackBarBehavior.floating,
        elevation: 6,
        insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
      ),

      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: blueAccent,
        foregroundColor: onSurfaceForBackground(blueAccent),
        elevation: 4,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
    );
  }
}

/// Composable focus-ring preservation helpers for `*.styleFrom(...)` button
/// styles so static `shape:` or `side:` overrides never erase WCAG 2.2 AA
/// keyboard focus indicators (`SC 2.4.7`, `SC 1.4.11`, Failure `F78`).
extension FocusPreservingButtonStyle on ButtonStyle {
  /// Wraps a non-null [shape] property so [WidgetState.focused] resolves to
  /// [_DualContrastFocusBorder] matching the resting corner radius while
  /// delegating all non-focused states to the original resolver.
  ButtonStyle withDualContrastFocus() {
    final originalShape = shape;
    if (originalShape == null) return this;
    return copyWith(
      shape: WidgetStateProperty.resolveWith<OutlinedBorder?>((states) {
        final resolved = originalShape.resolve(states);
        if (states.contains(WidgetState.focused)) {
          final radius = switch (resolved) {
            RoundedRectangleBorder(:final borderRadius) => borderRadius,
            StadiumBorder() || CircleBorder() => BorderRadius.circular(9999),
            _ => BorderRadius.circular(12),
          };
          return _DualContrastFocusBorder(borderRadius: radius);
        }
        return resolved;
      }),
    );
  }

  /// Wraps a non-null [side] property so [WidgetState.focused] resolves to
  /// [AppTheme.focusRingColor] while delegating all non-focused states to the
  /// original resolver.
  ButtonStyle withFocusRingSide({double focusedWidth = 2.5}) {
    final originalSide = side;
    if (originalSide == null) return this;
    return copyWith(
      side: WidgetStateProperty.resolveWith<BorderSide?>((states) {
        if (states.contains(WidgetState.focused)) {
          return BorderSide(
            color: AppTheme.focusRingColor,
            width: focusedWidth,
          );
        }
        return originalSide.resolve(states);
      }),
    );
  }
}

/// Dual-contrast focus border (outer 2px #FFFFFF + inner 2px #000000) ensuring
/// >=15.7:1 focus indicator visibility across both dark and light surfaces and
/// against #005FC6 filled button backgrounds.
class _DualContrastFocusBorder extends RoundedRectangleBorder {
  const _DualContrastFocusBorder({super.borderRadius});

  @override
  _DualContrastFocusBorder copyWith({
    BorderSide? side,
    BorderRadiusGeometry? borderRadius,
  }) {
    return _DualContrastFocusBorder(
      borderRadius: borderRadius ?? this.borderRadius,
    );
  }

  @override
  _DualContrastFocusBorder scale(double t) {
    return _DualContrastFocusBorder(borderRadius: borderRadius * t);
  }

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    final RRect outer = borderRadius
        .resolve(textDirection)
        .toRRect(rect)
        .deflate(1.0);
    final RRect inner = outer.deflate(2.0);

    final Paint outerPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;
    final Paint innerPaint = Paint()
      ..color = Colors.black
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    canvas.drawRRect(outer, outerPaint);
    canvas.drawRRect(inner, innerPaint);
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is _DualContrastFocusBorder &&
        other.borderRadius == borderRadius;
  }

  @override
  int get hashCode => borderRadius.hashCode;
}

/// Slider track shape that paints a 1px `#76767A` border around the neutral
/// `#E5E5EA` inactive track so both active-vs-track (>=4.85:1) and
/// track-border-vs-surface (>=4.05:1) satisfy WCAG 2.2 SC 1.4.11.
class _BorderedSliderTrackShape extends RoundedRectSliderTrackShape {
  const _BorderedSliderTrackShape();

  @override
  void paint(
    PaintingContext context,
    Offset offset, {
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required Animation<double> enableAnimation,
    required TextDirection textDirection,
    required Offset thumbCenter,
    Offset? secondaryOffset,
    bool isDiscrete = false,
    bool isEnabled = false,
    double additionalActiveTrackHeight = 0,
  }) {
    final trackRect = getPreferredRect(
      parentBox: parentBox,
      offset: offset,
      sliderTheme: sliderTheme,
      isEnabled: isEnabled,
      isDiscrete: isDiscrete,
    );
    final radius = Radius.circular(trackRect.height / 2);
    final fullRRect = RRect.fromRectAndRadius(trackRect, radius);
    final canvas = context.canvas;

    // Inactive neutral track fill.
    final inactiveColor =
        sliderTheme.inactiveTrackColor ?? const Color(0xFFE5E5EA);
    canvas.drawRRect(fullRRect, Paint()..color = inactiveColor);

    // 1.0px high-contrast outline around the full track.
    canvas.drawRRect(
      fullRRect.inflate(0.5),
      Paint()
        ..color = AppTheme.sliderTrackBorderColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );

    // Active filled segment.
    final activeColor = sliderTheme.activeTrackColor ?? AppTheme.accessibleBlue;
    final activeRect = switch (textDirection) {
      TextDirection.ltr => Rect.fromLTRB(
        trackRect.left,
        trackRect.top - additionalActiveTrackHeight / 2,
        thumbCenter.dx.clamp(trackRect.left, trackRect.right),
        trackRect.bottom + additionalActiveTrackHeight / 2,
      ),
      TextDirection.rtl => Rect.fromLTRB(
        thumbCenter.dx.clamp(trackRect.left, trackRect.right),
        trackRect.top - additionalActiveTrackHeight / 2,
        trackRect.right,
        trackRect.bottom + additionalActiveTrackHeight / 2,
      ),
    };
    if (!activeRect.isEmpty) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(activeRect, radius),
        Paint()..color = activeColor,
      );
    }
  }
}
