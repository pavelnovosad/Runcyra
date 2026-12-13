import 'package:flutter/material.dart';

import '../../theme/app_elevation.dart';
import '../../theme/app_theme.dart';
import '../../theme/app_typography.dart';
import 'cyra_focusable_tap.dart';

/// A sleek athletic metric pill displaying a telemetry reading with icon,
/// formatted value, unit, and subtle ambient border glow.
///
/// Ideal for in-race HUD overlays, training session headers, and bio-marker cards.
class CyraMetricPill extends StatelessWidget {
  const CyraMetricPill({
    super.key,
    required this.value,
    this.unit,
    this.icon,
    this.label,
    this.accent,
    this.compact = false,
    this.onTap,
  });

  final String value;
  final String? unit;
  final IconData? icon;
  final String? label;
  final Color? accent;
  final bool compact;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final effectiveAccent = accent ?? AppElevation.defaultGlow;

    Widget pill = Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 10 : 12,
        vertical: compact ? 5 : 7,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Colors.black.withValues(alpha: 0.06),
          width: 0.8,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          if (icon != null) ...<Widget>[
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: effectiveAccent.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Icon(
                icon,
                size: compact ? 12 : 14,
                color: effectiveAccent,
              ),
            ),
            const SizedBox(width: 7),
          ],
          if (label != null) ...<Widget>[
            Flexible(
              child: Text(
                '${label!.toUpperCase()}: ',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: compact ? 10 : 11,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.shellMuted,
                  letterSpacing: 0.5,
                ),
              ),
            ),
          ],
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    value,
                    style: AppType.metricSmall(color: AppTheme.shellText)
                        .copyWith(
                          fontSize: compact ? 14 : 16,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  if (unit != null) ...<Widget>[
                    const SizedBox(width: 3),
                    Text(
                      unit!,
                      style: TextStyle(
                        fontSize: compact ? 10 : 11,
                        fontWeight: FontWeight.w600,
                        color: effectiveAccent,
                        letterSpacing: 0.2,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );

    if (onTap == null) return pill;

    return CyraFocusableTap(onTap: onTap, child: pill);
  }
}
