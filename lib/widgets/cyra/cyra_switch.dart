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

  /// Active track fill color (defaults to Apple Green [Color(0xFF34C759)] or [AppTheme.neonCyan]).
  final Color? activeColor;

  /// Inactive track background color.
  final Color? trackColor;

  /// Accessible label announced by screen readers for this toggle.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final control = CupertinoSwitch(
      value: value,
      onChanged: onChanged == null
          ? null
          : (bool newValue) {
              HapticService.selection();
              onChanged!(newValue);
            },
      activeTrackColor: activeColor ?? const Color(0xFF34C759),
      inactiveTrackColor: trackColor ?? CupertinoColors.systemFill,
      focusColor: AppTheme.focusRingColor,
    );
    if (semanticLabel == null) return control;
    return Semantics(label: semanticLabel, child: control);
  }
}
