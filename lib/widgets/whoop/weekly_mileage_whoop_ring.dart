import 'package:flutter/material.dart';

import '../../localization/app_strings.dart';
import '../../services/preferences/unit_preferences_service.dart';
import '../../theme/app_theme.dart';
import 'whoop_radial_ring.dart';

/// WHOOP-styled Weekly Mileage Goal dial ring with neon athletic orange gradient.
///
/// Visualizes progress towards weekly kilometer/mile volume target.
class WeeklyMileageWhoopRing extends StatelessWidget {
  const WeeklyMileageWhoopRing({
    super.key,
    required this.currentKm,
    required this.targetKm,
    this.size = 100.0,
    this.label = 'WEEK',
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

    return ValueListenableBuilder<bool>(
      valueListenable: UnitPreferencesService.instance.isImperialNotifier,
      builder: (context, _, _) {
        final units = UnitPreferencesService.instance;
        final displayCurrent = units.distanceInPreferredUnit(currentKm);
        final displayTarget = units.distanceInPreferredUnit(effectiveTarget);
        return WhoopRadialRing(
          value: displayCurrent,
          maxValue: displayTarget,
          size: size,
          strokeWidth: size >= 100 ? 5.8 : 4.6,
          trackStrokeWidth: size >= 100 ? 6.4 : 5.0,
          gradientColors: const [AppTheme.trackOrange, AppTheme.orangeAccent],
          glowColor: AppTheme.trackOrange,
          label: label.tr(context),
          statusDotColor: percent >= 100
              ? AppTheme.recoveryEmerald
              : AppTheme.trackOrange,
          valueFormatter: (v) =>
              v >= 10 ? v.toStringAsFixed(0) : v.toStringAsFixed(1),
          unitText: units.distanceUnit,
        );
      },
    );
  }
}
