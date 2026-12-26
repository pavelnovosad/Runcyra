import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../widgets/cyra/cyra_focusable_tap.dart';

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
  static Color get hairlineBorder => Colors.white.withValues(alpha: 0.08);
  static const double hairlineBorderWidth = 0.8;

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

/// Helper styles and decorations for Sovereign Design System
abstract final class SovereignDecorations {
  static BoxDecoration card({
    Color color = SovereignColors.cardSurface,
    double borderRadius = 20.0,
    Border? border,
    List<BoxShadow>? shadows,
  }) {
    return BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(borderRadius),
      border:
          border ??
          Border.all(
            color: SovereignColors.hairlineBorder,
            width: SovereignColors.hairlineBorderWidth,
          ),
      boxShadow:
          shadows ??
          [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.45),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
    );
  }

  static BoxDecoration ambientGlow({
    required Color color,
    double opacity = 0.16,
    double radius = 120,
  }) {
    return BoxDecoration(
      shape: BoxShape.circle,
      gradient: RadialGradient(
        colors: [
          color.withValues(alpha: opacity),
          color.withValues(alpha: 0.0),
        ],
      ),
    );
  }
}

/// Tabular figure typography constants
abstract final class SovereignTypography {
  static const List<FontFeature> tabularFigures = <FontFeature>[
    FontFeature.tabularFigures(),
  ];

  static TextStyle metricHero({
    Color color = SovereignColors.textPrimary,
    double fontSize = 42,
    FontWeight fontWeight = FontWeight.w800,
    double letterSpacing = -0.6,
  }) {
    return TextStyle(
      color: color,
      fontSize: fontSize,
      fontWeight: fontWeight,
      letterSpacing: letterSpacing,
      fontFeatures: tabularFigures,
      height: 1.05,
    );
  }

  static TextStyle metricValue({
    Color color = SovereignColors.textPrimary,
    double fontSize = 22,
    FontWeight fontWeight = FontWeight.w700,
    double letterSpacing = -0.3,
  }) {
    return TextStyle(
      color: color,
      fontSize: fontSize,
      fontWeight: fontWeight,
      letterSpacing: letterSpacing,
      fontFeatures: tabularFigures,
      height: 1.1,
    );
  }

  static TextStyle metricUnit({
    Color color = SovereignColors.textSecondary,
    double fontSize = 13,
    FontWeight fontWeight = FontWeight.w500,
  }) {
    return TextStyle(color: color, fontSize: fontSize, fontWeight: fontWeight);
  }
}

/// Sovereign Touch Scale Card
///
/// Implements tactile touch scale to 0.96 over 120 ms with Curves.easeOutCubic
/// and HapticFeedback.lightImpact().
class SovereignTouchCard extends StatefulWidget {
  const SovereignTouchCard({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.backgroundColor = SovereignColors.cardSurface,
    this.borderRadius = 20.0,
    this.padding = const EdgeInsets.all(20.0),
    this.margin,
    this.border,
    this.enableHaptics = true,
    this.scaleDownTarget = 0.96,
    this.ambientGlowColor,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final Color backgroundColor;
  final double borderRadius;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final Border? border;
  final bool enableHaptics;
  final double scaleDownTarget;
  final Color? ambientGlowColor;

  @override
  State<SovereignTouchCard> createState() => _SovereignTouchCardState();
}

class _SovereignTouchCardState extends State<SovereignTouchCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scaleAnimation;
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 120),
      reverseDuration: const Duration(milliseconds: 180),
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: widget.scaleDownTarget)
        .animate(
          CurvedAnimation(
            parent: _controller,
            curve: Curves.easeOutCubic,
            reverseCurve: Curves.easeOutQuad,
          ),
        );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onTapDown(TapDownDetails details) {
    if (widget.onTap == null && widget.onLongPress == null) return;
    if (widget.enableHaptics) {
      HapticFeedback.lightImpact();
    }
    _controller.forward();
  }

  void _onTapUp(TapUpDetails details) {
    if (widget.onTap == null && widget.onLongPress == null) return;
    _controller.reverse();
    widget.onTap?.call();
  }

  void _onTapCancel() {
    _controller.reverse();
  }

  @override
  Widget build(BuildContext context) {
    final bool isInteractive =
        widget.onTap != null || widget.onLongPress != null;
    final effectiveBorder = (_focused && isInteractive)
        ? Border.all(color: const Color(0xFF007AFF), width: 2.0)
        : (widget.border ??
              Border.all(
                color: SovereignColors.hairlineBorder,
                width: SovereignColors.hairlineBorderWidth,
              ));

    final cardContent = Container(
      margin: widget.margin,
      decoration: BoxDecoration(
        color: widget.backgroundColor,
        borderRadius: BorderRadius.circular(widget.borderRadius),
        border: effectiveBorder,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.38),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
          if (widget.ambientGlowColor != null)
            BoxShadow(
              color: widget.ambientGlowColor!.withValues(alpha: 0.15),
              blurRadius: 28,
              spreadRadius: -2,
            ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(widget.borderRadius),
        child: Padding(padding: widget.padding, child: widget.child),
      ),
    );

    if (!isInteractive) {
      return cardContent;
    }

    return Semantics(
      button: true,
      enabled: true,
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      child: FocusableActionDetector(
        shortcuts: const <ShortcutActivator, Intent>{
          SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.contextMenu):
              SecondaryActionIntent(),
          SingleActivator(LogicalKeyboardKey.f10, shift: true):
              SecondaryActionIntent(),
          SingleActivator(LogicalKeyboardKey.enter, alt: true):
              SecondaryActionIntent(),
        },
        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              if (widget.onTap != null) {
                widget.onTap!();
              } else if (widget.onLongPress != null) {
                if (widget.enableHaptics) {
                  HapticFeedback.mediumImpact();
                }
                widget.onLongPress!();
              }
              return null;
            },
          ),
          SecondaryActionIntent: CallbackAction<SecondaryActionIntent>(
            onInvoke: (_) {
              if (widget.onLongPress != null) {
                if (widget.enableHaptics) {
                  HapticFeedback.mediumImpact();
                }
                widget.onLongPress!();
              }
              return null;
            },
          ),
        },
        onShowFocusHighlight: (focused) {
          if (_focused != focused) {
            setState(() => _focused = focused);
          }
        },
        child: GestureDetector(
          onTapDown: _onTapDown,
          onTapUp: _onTapUp,
          onTapCancel: _onTapCancel,
          onLongPress: widget.onLongPress != null
              ? () {
                  if (widget.enableHaptics) {
                    HapticFeedback.mediumImpact();
                  }
                  widget.onLongPress?.call();
                }
              : null,
          behavior: HitTestBehavior.opaque,
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, child) {
              return Transform.scale(
                scale: _scaleAnimation.value,
                child: child,
              );
            },
            child: cardContent,
          ),
        ),
      ),
    );
  }
}

/// Sovereign Touch Button with 0.96 scale and light impact
class SovereignButton extends StatefulWidget {
  const SovereignButton({
    super.key,
    required this.onTap,
    required this.child,
    this.backgroundColor = SovereignColors.cardElevated,
    this.foregroundColor = SovereignColors.textPrimary,
    this.borderRadius = 16.0,
    this.height = 50.0,
    this.width,
    this.border,
    this.enableHaptics = true,
  });

  final VoidCallback? onTap;
  final Widget child;
  final Color backgroundColor;
  final Color foregroundColor;
  final double borderRadius;
  final double height;
  final double? width;
  final Border? border;
  final bool enableHaptics;

  @override
  State<SovereignButton> createState() => _SovereignButtonState();
}

class _SovereignButtonState extends State<SovereignButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scaleAnimation;
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 120),
      reverseDuration: const Duration(milliseconds: 180),
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.96).animate(
      CurvedAnimation(
        parent: _controller,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeOutQuad,
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onTapDown(TapDownDetails details) {
    if (widget.onTap == null) return;
    if (widget.enableHaptics) {
      HapticFeedback.lightImpact();
    }
    _controller.forward();
  }

  void _onTapUp(TapUpDetails details) {
    if (widget.onTap == null) return;
    _controller.reverse();
    widget.onTap?.call();
  }

  void _onTapCancel() {
    _controller.reverse();
  }

  @override
  Widget build(BuildContext context) {
    final bool enabled = widget.onTap != null;
    return Semantics(
      button: true,
      enabled: enabled,
      onTap: widget.onTap,
      child: FocusableActionDetector(
        enabled: enabled,
        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              widget.onTap?.call();
              return null;
            },
          ),
        },
        onShowFocusHighlight: (focused) {
          if (_focused != focused) {
            setState(() => _focused = focused);
          }
        },
        child: GestureDetector(
          onTapDown: _onTapDown,
          onTapUp: _onTapUp,
          onTapCancel: _onTapCancel,
          behavior: HitTestBehavior.opaque,
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, child) {
              return Transform.scale(
                scale: _scaleAnimation.value,
                child: child,
              );
            },
            child: Container(
              width: widget.width,
              height: widget.height,
              decoration: BoxDecoration(
                color: widget.backgroundColor,
                borderRadius: BorderRadius.circular(widget.borderRadius),
                border: (_focused && enabled)
                    ? Border.all(color: const Color(0xFF007AFF), width: 2.0)
                    : (widget.border ??
                          Border.all(
                            color: SovereignColors.hairlineBorder,
                            width: SovereignColors.hairlineBorderWidth,
                          )),
              ),
              child: Center(child: widget.child),
            ),
          ),
        ),
      ),
    );
  }
}
