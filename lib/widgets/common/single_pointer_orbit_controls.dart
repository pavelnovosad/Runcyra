import 'package:flutter/material.dart';

import '../../localization/app_strings.dart';
import '../../services/haptic_service.dart';
import '../cyra/cyra_focusable_tap.dart';

/// Compact single-pointer 3D orbit and zoom controls (`Rotate left`,
/// `Rotate right`, optional `Zoom in`, `Zoom out`, `Reset view`) meeting
/// WCAG 2.2 SC 2.5.1 (Pointer Gestures, Level A) and 44x44 minimum target size.
class SinglePointerOrbitControls extends StatelessWidget {
  final VoidCallback onRotateLeft;
  final VoidCallback onRotateRight;
  final VoidCallback? onZoomIn;
  final VoidCallback? onZoomOut;
  final VoidCallback? onReset;
  final bool dark;
  final Axis axis;
  final double visualSize;
  final double minTargetSize;

  const SinglePointerOrbitControls({
    super.key,
    required this.onRotateLeft,
    required this.onRotateRight,
    this.onZoomIn,
    this.onZoomOut,
    this.onReset,
    this.dark = true,
    this.axis = Axis.horizontal,
    this.visualSize = 32,
    this.minTargetSize = 44,
  });

  @override
  Widget build(BuildContext context) {
    final bgColor = dark
        ? const Color(0xFF1C1C1E).withValues(alpha: 0.88)
        : Colors.white.withValues(alpha: 0.94);
    final borderColor = dark
        ? Colors.white.withValues(alpha: 0.16)
        : Colors.black.withValues(alpha: 0.12);
    final iconColor = dark ? Colors.white : const Color(0xFF1C1C1E);

    final buttons = <Widget>[
      _OrbitIconButton(
        icon: Icons.rotate_left_rounded,
        label: 'Rotate left'.tr(context),
        bgColor: bgColor,
        borderColor: borderColor,
        iconColor: iconColor,
        visualSize: visualSize,
        minTargetSize: minTargetSize,
        onTap: onRotateLeft,
      ),
      _OrbitIconButton(
        icon: Icons.rotate_right_rounded,
        label: 'Rotate right'.tr(context),
        bgColor: bgColor,
        borderColor: borderColor,
        iconColor: iconColor,
        visualSize: visualSize,
        minTargetSize: minTargetSize,
        onTap: onRotateRight,
      ),
      if (onZoomIn != null)
        _OrbitIconButton(
          icon: Icons.add_rounded,
          label: 'Zoom in'.tr(context),
          bgColor: bgColor,
          borderColor: borderColor,
          iconColor: iconColor,
          visualSize: visualSize,
          minTargetSize: minTargetSize,
          onTap: onZoomIn!,
        ),
      if (onZoomOut != null)
        _OrbitIconButton(
          icon: Icons.remove_rounded,
          label: 'Zoom out'.tr(context),
          bgColor: bgColor,
          borderColor: borderColor,
          iconColor: iconColor,
          visualSize: visualSize,
          minTargetSize: minTargetSize,
          onTap: onZoomOut!,
        ),
      if (onReset != null)
        _OrbitIconButton(
          icon: Icons.restart_alt_rounded,
          label: 'Reset view'.tr(context),
          bgColor: bgColor,
          borderColor: borderColor,
          iconColor: iconColor,
          visualSize: visualSize,
          minTargetSize: minTargetSize,
          onTap: onReset!,
        ),
    ];

    if (axis == Axis.vertical) {
      return Column(mainAxisSize: MainAxisSize.min, children: buttons);
    }
    return Row(mainAxisSize: MainAxisSize.min, children: buttons);
  }
}

class _OrbitIconButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color bgColor;
  final Color borderColor;
  final Color iconColor;
  final double visualSize;
  final double minTargetSize;
  final VoidCallback onTap;

  const _OrbitIconButton({
    required this.icon,
    required this.label,
    required this.bgColor,
    required this.borderColor,
    required this.iconColor,
    required this.visualSize,
    required this.minTargetSize,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        onTap: () {
          HapticService.selection();
          onTap();
        },
        child: CyraFocusableTap(
          semanticLabel: label,
          borderRadius: BorderRadius.circular(minTargetSize / 2),
          onTap: () {
            HapticService.selection();
            onTap();
          },
          child: SizedBox(
            width: minTargetSize,
            height: minTargetSize,
            child: Center(
              child: Container(
                width: visualSize,
                height: visualSize,
                decoration: BoxDecoration(
                  color: bgColor,
                  shape: BoxShape.circle,
                  border: Border.all(color: borderColor, width: 0.8),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.22),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Icon(icon, color: iconColor, size: visualSize * 0.54),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
