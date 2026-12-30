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

/// Tinted light-surface status banner that composites [tintAlpha] over
/// [surface] and resolves both icon (SC 1.4.11 >= 3.0:1) and heading text
/// (SC 1.4.3 >= 4.5:1) contrast automatically.
class LightSurfaceStatusBanner extends StatelessWidget {
  const LightSurfaceStatusBanner({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.accent,
    this.surface = AppTheme.shellSurface,
    this.tintAlpha = 0.10,
    this.borderAlpha = 0.30,
    this.padding = const EdgeInsets.all(14),
    this.borderRadius = 16,
    this.iconSize = 28,
    this.titleStyle,
    this.subtitleStyle,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color accent;
  final Color surface;
  final double tintAlpha;
  final double borderAlpha;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final double iconSize;
  final TextStyle? titleStyle;
  final TextStyle? subtitleStyle;

  @override
  Widget build(BuildContext context) {
    final iconColor = AppTheme.resolveLightStatusTone(
      accent,
      surface: surface,
      tintAlpha: tintAlpha,
      isNonText: true,
    );
    final titleColor = AppTheme.resolveLightStatusTone(
      accent,
      surface: surface,
      tintAlpha: tintAlpha,
    );

    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: accent.withValues(alpha: tintAlpha),
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: accent.withValues(alpha: borderAlpha)),
      ),
      child: Row(
        children: [
          Icon(icon, color: iconColor, size: iconSize),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style:
                      (titleStyle ??
                              const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.6,
                              ))
                          .copyWith(color: titleColor),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style:
                      subtitleStyle ??
                      const TextStyle(color: AppTheme.shellMuted, fontSize: 10),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
