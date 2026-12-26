import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';

import '../../localization/app_strings.dart';
import '../../services/haptic_service.dart';
import '../cyra/cyra_focusable_tap.dart';

/// Compact single-pointer zoom controls (`+`, `−`, optional reset) meeting
/// WCAG 2.2 SC 2.5.1 (Pointer Gestures, Level A) and 44x44 minimum target size.
class SinglePointerZoomControls extends StatelessWidget {
  final VoidCallback onZoomIn;
  final VoidCallback onZoomOut;
  final VoidCallback? onReset;
  final bool dark;
  final Axis axis;
  final double visualSize;
  final double minTargetSize;

  const SinglePointerZoomControls({
    super.key,
    required this.onZoomIn,
    required this.onZoomOut,
    this.onReset,
    this.dark = true,
    this.axis = Axis.vertical,
    this.visualSize = 36,
    this.minTargetSize = 44,
  });

  /// Safely adjusts a [FlutterMap] camera zoom level without throwing if the
  /// map controller has not finished its initial layout.
  static void zoomMapBy(
    MapController controller,
    double delta, {
    double minZoom = 2.0,
    double maxZoom = 19.0,
  }) {
    try {
      final camera = controller.camera;
      final nextZoom = (camera.zoom + delta).clamp(minZoom, maxZoom);
      controller.move(camera.center, nextZoom);
    } catch (_) {
      // MapController may not be attached yet during initial build/tests.
    }
  }

  /// Adjusts an [InteractiveViewer] transform scale by [factor], clamping to
  /// `[minScale, maxScale]` and resetting to identity when returning to `1.0`.
  static void zoomTransformBy(
    TransformationController controller,
    double factor, {
    double minScale = 1.0,
    double maxScale = 5.0,
  }) {
    final current = controller.value.getMaxScaleOnAxis();
    final next = (current * factor).clamp(minScale, maxScale);
    if ((next - current).abs() < 0.001) return;
    if (next <= minScale + 0.01 && minScale == 1.0) {
      controller.value = Matrix4.identity();
      return;
    }
    final ratio = next / current;
    final updated = controller.value.clone()
      ..multiply(Matrix4.diagonal3Values(ratio, ratio, 1.0));
    controller.value = updated;
  }

  @override
  Widget build(BuildContext context) {
    final bgColor = dark
        ? const Color(0xFF1C1C1E).withValues(alpha: 0.90)
        : Colors.white.withValues(alpha: 0.94);
    final borderColor = dark
        ? Colors.white.withValues(alpha: 0.16)
        : Colors.black.withValues(alpha: 0.10);
    final iconColor = dark ? Colors.white : const Color(0xFF1C1C1E);

    final buttons = <Widget>[
      _ZoomIconButton(
        icon: Icons.add_rounded,
        label: 'Zoom in'.tr(context),
        bgColor: bgColor,
        borderColor: borderColor,
        iconColor: iconColor,
        visualSize: visualSize,
        minTargetSize: minTargetSize,
        onTap: onZoomIn,
      ),
      _ZoomIconButton(
        icon: Icons.remove_rounded,
        label: 'Zoom out'.tr(context),
        bgColor: bgColor,
        borderColor: borderColor,
        iconColor: iconColor,
        visualSize: visualSize,
        minTargetSize: minTargetSize,
        onTap: onZoomOut,
      ),
      if (onReset != null)
        _ZoomIconButton(
          icon: Icons.restart_alt_rounded,
          label: 'Reset'.tr(context),
          bgColor: bgColor,
          borderColor: borderColor,
          iconColor: iconColor,
          visualSize: visualSize,
          minTargetSize: minTargetSize,
          onTap: onReset!,
        ),
    ];

    if (axis == Axis.horizontal) {
      return Row(mainAxisSize: MainAxisSize.min, children: buttons);
    }
    return Column(mainAxisSize: MainAxisSize.min, children: buttons);
  }
}

class _ZoomIconButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color bgColor;
  final Color borderColor;
  final Color iconColor;
  final double visualSize;
  final double minTargetSize;
  final VoidCallback onTap;

  const _ZoomIconButton({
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
                  border: Border.all(color: borderColor),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x26000000),
                      blurRadius: 6,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
                child: Icon(icon, size: 18, color: iconColor),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
