import 'package:flutter/material.dart';

import '../../localization/app_strings.dart';
import '../../services/haptic_service.dart';
import '../../theme/app_motion.dart';
import '../cyra/cyra_focusable_tap.dart';

/// Shared pause/resume controller mixin for continuously animating `Spatial3D*`
/// widgets (WCAG 2.2 SC 2.2.2 Pause, Stop, Hide, Level A).
///
/// Subscribes to [AppMotion.pauseLiveUpdates] independently from
/// [AppMotion.reduceMotionOverride] so toggling "Pause live updates" in
/// Settings freezes every 3D loop immediately on its current frame without
/// disabling standard navigation transitions.
mixin Spatial3DAnimationPauseMixin<T extends StatefulWidget> on State<T> {
  bool _isUserPaused = false;

  /// True when either the user paused this widget locally or global
  /// [AppMotion.pauseLiveUpdates] is active.
  bool get isSpatialAnimationPaused =>
      _isUserPaused || AppMotion.pauseLiveUpdates.value;

  /// True when the widget's continuous animation should be running.
  bool shouldAnimateSpatial(BuildContext context, {bool enabled = true}) {
    return enabled && !isSpatialAnimationPaused && !AppMotion.reduced(context);
  }

  /// Override to synchronize your widget's [AnimationController]s whenever
  /// pause state changes (either via [toggleSpatialAnimationPause] or via
  /// [AppMotion.pauseLiveUpdates]).
  void onSpatialPauseStateChanged() {}

  /// Toggles the local pause state for this widget instance.
  void toggleSpatialAnimationPause() {
    if (!mounted) return;
    setState(() {
      _isUserPaused = !_isUserPaused;
    });
    onSpatialPauseStateChanged();
  }

  /// Starts or freezes [controller] without jumping back to frame zero.
  void syncSpatialAnimationController(
    AnimationController controller, {
    bool enabled = true,
    VoidCallback? startRepeat,
  }) {
    if (!mounted) return;
    if (shouldAnimateSpatial(context, enabled: enabled)) {
      if (!controller.isAnimating) {
        if (startRepeat != null) {
          startRepeat();
        } else {
          controller.repeat();
        }
      }
    } else if (controller.isAnimating) {
      controller.stop(canceled: false);
    }
  }

  void _handleGlobalPauseChanged() {
    if (!mounted) return;
    setState(() {});
    onSpatialPauseStateChanged();
  }

  @override
  void initState() {
    super.initState();
    AppMotion.pauseLiveUpdates.addListener(_handleGlobalPauseChanged);
  }

  @override
  void dispose() {
    AppMotion.pauseLiveUpdates.removeListener(_handleGlobalPauseChanged);
    super.dispose();
  }
}

/// Standalone accessible Pause/Resume corner toggle for animated `Spatial3D*`
/// canvases without [SinglePointerOrbitControls] (or when interactive orbit
/// controls are hidden). Meets 44x44 minimum target size.
class Spatial3DPauseToggleButton extends StatelessWidget {
  const Spatial3DPauseToggleButton({
    super.key,
    required this.isPaused,
    required this.onToggle,
    this.dark = true,
    this.visualSize = 28,
    this.minTargetSize = 44,
  });

  final bool isPaused;
  final VoidCallback onToggle;
  final bool dark;
  final double visualSize;
  final double minTargetSize;

  @override
  Widget build(BuildContext context) {
    final label = (isPaused ? 'Resume animation' : 'Pause animation').tr(
      context,
    );
    final bgColor = dark
        ? const Color(0xFF1C1C1E).withValues(alpha: 0.88)
        : Colors.white.withValues(alpha: 0.94);
    final borderColor = dark
        ? Colors.white.withValues(alpha: 0.16)
        : Colors.black.withValues(alpha: 0.12);
    final iconColor = dark ? Colors.white : const Color(0xFF1C1C1E);

    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        toggled: isPaused,
        label: label,
        excludeSemantics: true,
        onTap: () {
          HapticService.selection();
          onToggle();
        },
        child: CyraFocusableTap(
          semanticLabel: label,
          borderRadius: BorderRadius.circular(minTargetSize / 2),
          onTap: () {
            HapticService.selection();
            onToggle();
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
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Icon(
                  isPaused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                  size: visualSize * 0.62,
                  color: iconColor,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
