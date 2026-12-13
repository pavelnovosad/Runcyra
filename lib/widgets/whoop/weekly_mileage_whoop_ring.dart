import 'package:flutter/material.dart';

import 'whoop_colors.dart';
import 'whoop_radial_ring.dart';

/// WHOOP-styled Weekly Mileage Goal dial ring with neon athletic orange gradient.
///
/// Visualizes progress towards weekly kilometer volume target (e.g. 38 / 50 km).
class WeeklyMileageWhoopRing extends StatelessWidget {
  const WeeklyMileageWhoopRing({
    super.key,
    required this.currentKm,
    required this.targetKm,
    this.size = 100.0,
    this.label = 'TÝDEN',
  });

  /// Logged kilometers this week (e.g. 38.0).
  final double currentKm;

  /// Goal kilometers for this week (e.g. 50.0).
  final double targetKm;

  /// Diameter of the ring.
  final double size;

  /// Sub-label (default 'TÝDEN').
  final String label;

  @override
  Widget build(BuildContext context) {
    final effectiveTarget = targetKm > 0 ? targetKm : 50.0;
    final percent = ((currentKm / effectiveTarget) * 100).round();

    return WhoopRadialRing(
      value: currentKm,
      maxValue: effectiveTarget,
      size: size,
      strokeWidth: size >= 100 ? 5.8 : 4.6,
      trackStrokeWidth: size >= 100 ? 6.4 : 5.0,
      gradientColors: const [
        WhoopColors.mileageOrange,
        WhoopColors.mileageAmber,
      ],
      glowColor: WhoopColors.mileageOrange,
      label: label,
      statusDotColor: percent >= 100
          ? WhoopColors.recoveryGreen
          : WhoopColors.mileageOrange,
      valueFormatter: (v) =>
          v >= 10 ? v.toStringAsFixed(0) : v.toStringAsFixed(1),
      unitText: 'km',
    );
  }
}
