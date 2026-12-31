import 'package:flutter/material.dart';

import '../../localization/app_strings.dart';
import '../../theme/app_theme.dart';
import 'whoop_radial_ring.dart';

/// WHOOP-styled Foam Cushioning Decay ring for running shoes and track spikes.
///
/// Features dynamic chromatic degradation:
/// - 🟢 Green (#00F59B): Fresh foam (< 450 km, > 65% integrity)
/// - 🟡 Yellow (#FFC700): Mid-life fatigue (450–650 km, 40–65% integrity)
/// - 🔴 Red (#FF0055): High risk/impact breakthrough (> 750 km, < 40% integrity - replacement required)
class ShoeCushioningWhoopRing extends StatelessWidget {
  const ShoeCushioningWhoopRing({
    super.key,
    required this.cushioningIntegrity,
    this.effectiveDistanceKm = 0.0,
    this.size = 90.0,
    this.shoeName,
    this.showBadge = false,
  });

  /// Cushioning health ratio from 0.0 to 1.0 (e.g. 0.82 = 82%).
  final double cushioningIntegrity;

  /// Effective wear kilometers logged in this shoe.
  final double effectiveDistanceKm;

  /// Outer dial diameter.
  final double size;

  /// Optional model name of the shoe.
  final String? shoeName;

  /// If true, displays a status chip below the ring.
  final bool showBadge;

  @override
  Widget build(BuildContext context) {
    final clamped = cushioningIntegrity.clamp(0.0, 1.0);
    final percent = (clamped * 100).round();

    final Color statusColor;
    final String statusLabel;

    if (effectiveDistanceKm > 750 || clamped < 0.40) {
      statusColor = AppTheme.alertCoral;
      statusLabel = 'Replacement needed'.tr(context);
    } else if (effectiveDistanceKm >= 450 || clamped < 0.65) {
      statusColor = AppTheme.warningAmber;
      statusLabel = 'Foam wear'.tr(context);
    } else {
      statusColor = AppTheme.recoveryEmerald;
      statusLabel = 'Excellent condition'.tr(context);
    }

    final gradient = [
      statusColor,
      Color.lerp(statusColor, AppTheme.strainCyan, 0.35)!,
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        WhoopRadialRing(
          value: percent.toDouble(),
          maxValue: 100.0,
          size: size,
          strokeWidth: size >= 100 ? 5.8 : 4.6,
          trackStrokeWidth: size >= 100 ? 6.4 : 5.0,
          gradientColors: gradient,
          glowColor: statusColor,
          label: 'CUSHIONING'.tr(context),
          statusDotColor: statusColor,
          valueFormatter: (v) => '${v.round()}',
          unitText: '%',
        ),
        if (showBadge) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: statusColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: statusColor.withValues(alpha: 0.25),
                width: 0.5,
              ),
            ),
            child: Text(
              statusLabel,
              style: TextStyle(
                color: statusColor,
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.2,
              ),
            ),
          ),
        ],
      ],
    );
  }
}
