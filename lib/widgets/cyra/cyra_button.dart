import 'package:flutter/material.dart';

import '../../localization/app_strings.dart';
import '../../services/haptic_service.dart';
import '../../theme/app_elevation.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_theme.dart';

enum CyraButtonVariant { primary, secondary, ghost, danger }

/// Unified Apple HIG button with instant tap-down scale feedback, accent glow,
/// optical alignment, and a built-in async loading state (disables + shows a
/// spinner so callers can't double-submit).
class CyraButton extends StatefulWidget {
  const CyraButton({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.variant = CyraButtonVariant.primary,
    this.accent,
    this.loading = false,
    this.expand = false,
    this.compact = false,
    this.padding,
    this.semanticLabel,
    this.toggled,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final CyraButtonVariant variant;
  final Color? accent;
  final bool loading;
  final bool expand;
  final bool compact;
  final EdgeInsetsGeometry? padding;

  /// Optional accessible label override for repeated row actions.
  final String? semanticLabel;

  /// Optional boolean toggle state for toggle buttons.
  final bool? toggled;

  @override
  State<CyraButton> createState() => _CyraButtonState();
}

class _CyraButtonState extends State<CyraButton> {
  bool _pressed = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final accent =
        widget.accent ??
        (widget.variant == CyraButtonVariant.danger
            ? AppTheme.primaryRed
            : AppTheme.cyanAccent);
    final bool enabled = widget.onPressed != null && !widget.loading;

    final bool isPrimary = widget.variant == CyraButtonVariant.primary;
    final bool isSecondary = widget.variant == CyraButtonVariant.secondary;
    final bool isDanger = widget.variant == CyraButtonVariant.danger;

    final bool isLightAccent =
        ThemeData.estimateBrightnessForColor(accent) == Brightness.light;
    final Color aaAccent = accent.computeLuminance() > 0.14
        ? Color.lerp(accent, Colors.black, 0.36)!
        : accent;
    final Color primaryFill =
        isPrimary && !isLightAccent && accent.computeLuminance() > 0.175
        ? Color.lerp(accent, Colors.black, 0.28)!
        : accent;
    final Color fg = isPrimary
        ? (isLightAccent ? const Color(0xFF1C1C1E) : Colors.white)
        : (isDanger
              ? const Color(0xFFB91C1C)
              : (isLightAccent ? const Color(0xFF1C1C1E) : aaAccent));

    final EdgeInsetsGeometry effectivePadding =
        widget.padding ??
        (widget.compact
            ? const EdgeInsets.symmetric(horizontal: 14, vertical: 8)
            : const EdgeInsets.symmetric(horizontal: 22, vertical: 15));
    final double radius = widget.compact ? 12 : 16;
    final double iconSize = widget.compact ? 16 : 18;
    final double fontSize = widget.compact ? 13 : 15;

    final content = AnimatedScale(
      scale: _pressed && enabled ? 0.96 : 1.0,
      duration: AppMotion.adapt(context, AppMotion.micro),
      curve: AppMotion.applePress,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
        child: Container(
          padding: effectivePadding,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius),
            gradient: isPrimary
                ? LinearGradient(colors: <Color>[primaryFill, primaryFill])
                : null,
            color: isPrimary
                ? null
                : (isSecondary
                      ? accent.withValues(alpha: 0.14)
                      : (isDanger
                            ? const Color(0xFFB91C1C).withValues(alpha: 0.10)
                            : accent.withValues(alpha: 0.05))),
            border: Border.all(
              color: _focused && enabled
                  ? (isPrimary
                        ? (primaryFill.computeLuminance() > 0.30
                              ? const Color(0xFF000000)
                              : const Color(0xFFFFFFFF))
                        : const Color(0xFF000000))
                  : (isPrimary
                        ? Colors.white.withValues(alpha: 0.18)
                        : (isDanger ? const Color(0xFFB91C1C) : aaAccent)),
              width: _focused && enabled ? 2.5 : 1.2,
            ),
            boxShadow: _focused && enabled
                ? const <BoxShadow>[
                    BoxShadow(
                      color: Color(0xFF000000),
                      blurRadius: 0,
                      spreadRadius: 4.0,
                    ),
                    BoxShadow(
                      color: Color(0xFFFFFFFF),
                      blurRadius: 0,
                      spreadRadius: 2.0,
                    ),
                  ]
                : (isPrimary && enabled
                      ? AppElevation.shadows(CyraElevation.e1, glow: accent)
                      : null),
          ),
          child: Row(
            mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              if (widget.loading)
                Semantics(
                  liveRegion: true,
                  label: 'Loading...'.tr(context),
                  child: SizedBox(
                    width: iconSize,
                    height: iconSize,
                    child: Semantics(
                      liveRegion: true,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: fg,
                        semanticsLabel: 'Loading'.tr(),
                      ),
                    ),
                  ),
                )
              else if (widget.icon != null) ...<Widget>[
                Icon(widget.icon, size: iconSize, color: fg),
                const SizedBox(width: 8),
              ],
              if (!widget.loading)
                Flexible(
                  child: Text(
                    widget.label,
                    textAlign: TextAlign.center,
                    softWrap: true,
                    style: TextStyle(
                      color: fg,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.3,
                      fontSize: fontSize,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );

    final opacity = enabled ? 1.0 : 0.45;

    return Semantics(
      container: true,
      button: true,
      toggled: widget.toggled,
      enabled: enabled,
      label: widget.semanticLabel ?? widget.label,
      onTap: enabled ? widget.onPressed : null,
      child: Opacity(
        opacity: opacity,
        child: FocusableActionDetector(
          enabled: enabled,
          onShowFocusHighlight: (focused) {
            if (_focused != focused) setState(() => _focused = focused);
          },
          actions: <Type, Action<Intent>>{
            ActivateIntent: CallbackAction<ActivateIntent>(
              onInvoke: (_) {
                if (enabled) {
                  HapticService.light();
                  widget.onPressed?.call();
                }
                return null;
              },
            ),
          },
          child: ExcludeSemantics(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: enabled
                  ? (_) {
                      HapticService.light();
                      setState(() => _pressed = true);
                    }
                  : null,
              onTapUp: enabled ? (_) => setState(() => _pressed = false) : null,
              onTapCancel: enabled
                  ? () => setState(() => _pressed = false)
                  : null,
              onTap: enabled ? widget.onPressed : null,
              child: content,
            ),
          ),
        ),
      ),
    );
  }
}
