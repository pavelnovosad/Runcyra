import 'package:flutter/cupertino.dart';

import '../../services/haptic_service.dart';
import '../../theme/app_theme.dart';

/// Fluid iOS-native toggle switch with tactile haptics.
class CyraSwitch extends StatelessWidget {
  const CyraSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    this.activeColor,
    this.trackColor,
    this.semanticLabel,
  });

  /// Whether the switch is on or off.
  final bool value;

  /// Callback when state changes.
  final ValueChanged<bool>? onChanged;

  /// Active track fill color (defaults to [AppTheme.accessibleGreen]).
  final Color? activeColor;

  /// Inactive track background color.
  final Color? trackColor;

  /// Accessible label announced by screen readers for this toggle.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final resolvedActive = AppTheme.ensureContrast(
      activeColor ?? AppTheme.accessibleGreen,
      AppTheme.shellBackground,
      minRatio: 3.0,
    );
    final control = CupertinoSwitch(
      value: value,
      onChanged: onChanged == null
          ? null
          : (bool newValue) {
              HapticService.selection();
              onChanged!(newValue);
            },
      activeTrackColor: resolvedActive,
      inactiveTrackColor: trackColor ?? const Color(0xFF76767A),
      focusColor: AppTheme.focusRingColor,
    );
    if (semanticLabel == null) return control;
    return Semantics(label: semanticLabel, child: control);
  }
}
