import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

/// Tinted light-surface badge/pill that guarantees WCAG 2.2 SC 1.4.3 (>= 4.5:1)
/// text and icon contrast against its alpha-composited background.
class LightSurfaceAccentPill extends StatelessWidget {
  const LightSurfaceAccentPill({
    super.key,
    required this.label,
    required this.accent,
    this.surface = AppTheme.shellSurface,
    this.tintAlpha = 0.12,
    this.icon,
    this.padding = const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    this.borderRadius = 8,
    this.textStyle,
    this.iconSize = 13,
    this.minRatio = 4.5,
    this.showBorder = false,
  });

  final String label;
  final Color accent;
  final Color surface;
  final double tintAlpha;
  final IconData? icon;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final TextStyle? textStyle;
  final double iconSize;
  final double minRatio;
  final bool showBorder;

  @override
  Widget build(BuildContext context) {
    final fg = AppTheme.resolveLightForeground(
      accent,
      surface,
      tintAlpha: tintAlpha,
      minRatio: minRatio,
    );
    final borderColor = showBorder
        ? AppTheme.resolveLightForeground(accent, surface, minRatio: 3.0)
        : null;
    final resolvedStyle =
        (textStyle ??
                const TextStyle(fontSize: 11, fontWeight: FontWeight.w700))
            .copyWith(color: fg);

    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: accent.withValues(alpha: tintAlpha),
        borderRadius: BorderRadius.circular(borderRadius),
        border: borderColor == null ? null : Border.all(color: borderColor),
      ),
      child: icon == null
          ? Text(label, style: resolvedStyle)
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, color: fg, size: iconSize),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: resolvedStyle,
                  ),
                ),
              ],
            ),
    );
  }
}

/// Tinted light-surface icon container enforcing WCAG 2.2 SC 1.4.11 (>= 3.0:1)
/// icon contrast against its composited background.
class LightSurfaceTintedIconBox extends StatelessWidget {
  const LightSurfaceTintedIconBox({
    super.key,
    required this.icon,
    required this.accent,
    this.surface = AppTheme.shellSurfaceAlt,
    this.tintAlpha = 0.12,
    this.size = 38,
    this.iconSize = 20,
    this.borderRadius = 10,
  });

  final IconData icon;
  final Color accent;
  final Color surface;
  final double tintAlpha;
  final double size;
  final double iconSize;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    final fg = AppTheme.resolveLightForeground(
      accent,
      surface,
      tintAlpha: tintAlpha,
      minRatio: 3.0,
    );
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: accent.withValues(alpha: tintAlpha),
        borderRadius: BorderRadius.circular(borderRadius),
      ),
      child: Icon(icon, color: fg, size: iconSize),
    );
  }
}
