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
  final bool showPanControls;
  final VoidCallback? onPanUp;
  final VoidCallback? onPanDown;
  final VoidCallback? onPanLeft;
  final VoidCallback? onPanRight;
  final bool dark;
  final Axis axis;
  final double visualSize;
  final double minTargetSize;

  const SinglePointerZoomControls({
    super.key,
    required this.onZoomIn,
    required this.onZoomOut,
    this.onReset,
    this.showPanControls = false,
    this.onPanUp,
    this.onPanDown,
    this.onPanLeft,
    this.onPanRight,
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

  /// Translates a zoomed [InteractiveViewer] transform by `(dx, dy)` in logical
  /// pixels while clamping within `[viewportSize * (1 - scale), 0]` so content
  /// stays inside the viewport. No-ops when scale is at or below `1.0`.
  static void panTransformBy(
    TransformationController controller, {
    required double dx,
    required double dy,
    required Size viewportSize,
  }) {
    final current = controller.value.clone();
    final scale = current.getMaxScaleOnAxis();
    if (scale <= 1.001) return;
    final minTx = viewportSize.width > 0
        ? viewportSize.width * (1.0 - scale)
        : -double.infinity;
    final minTy = viewportSize.height > 0
        ? viewportSize.height * (1.0 - scale)
        : -double.infinity;
    final s = current.storage;
    s[12] = (s[12] + dx).clamp(minTx, 0.0);
    s[13] = (s[13] + dy).clamp(minTy, 0.0);
    controller.value = current;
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
      if (showPanControls && onPanLeft != null)
        _ZoomIconButton(
          icon: Icons.keyboard_arrow_left_rounded,
          label: 'Pan left'.tr(context),
          bgColor: bgColor,
          borderColor: borderColor,
          iconColor: iconColor,
          visualSize: visualSize,
          minTargetSize: minTargetSize,
          onTap: onPanLeft!,
        ),
      if (showPanControls && onPanRight != null)
        _ZoomIconButton(
          icon: Icons.keyboard_arrow_right_rounded,
          label: 'Pan right'.tr(context),
          bgColor: bgColor,
          borderColor: borderColor,
          iconColor: iconColor,
          visualSize: visualSize,
          minTargetSize: minTargetSize,
          onTap: onPanRight!,
        ),
      if (showPanControls && onPanUp != null)
        _ZoomIconButton(
          icon: Icons.keyboard_arrow_up_rounded,
          label: 'Pan up'.tr(context),
          bgColor: bgColor,
          borderColor: borderColor,
          iconColor: iconColor,
          visualSize: visualSize,
          minTargetSize: minTargetSize,
          onTap: onPanUp!,
        ),
      if (showPanControls && onPanDown != null)
        _ZoomIconButton(
          icon: Icons.keyboard_arrow_down_rounded,
          label: 'Pan down'.tr(context),
          bgColor: bgColor,
          borderColor: borderColor,
          iconColor: iconColor,
          visualSize: visualSize,
          minTargetSize: minTargetSize,
          onTap: onPanDown!,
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
      return Wrap(
        alignment: WrapAlignment.end,
        runAlignment: WrapAlignment.end,
        children: buttons,
      );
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
      excludeFromSemantics: true,
      child: CyraFocusableTap(
        semanticLabel: label,
        excludeSemantics: true,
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
    );
  }
}
