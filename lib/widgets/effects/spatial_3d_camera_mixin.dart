import 'dart:collection';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../services/haptic_service.dart';
import '../common/single_pointer_orbit_controls.dart';
import 'spatial_3d_animation_pause_mixin.dart';

/// Shared interactive orbit/pinch/inertia camera controller mixin for `Spatial3D*`
/// studio widgets.
mixin Spatial3DCameraMixin<T extends StatefulWidget> on State<T> {
  double cameraPitch = 0.30;
  double cameraYaw = -0.45;
  double cameraZoom = 1.0;

  double cameraPitchVelocity = 0.0;
  double cameraYawVelocity = 0.0;
  double _basePinchZoom = 1.0;

  double get defaultCameraPitch => 0.30;
  double get defaultCameraYaw => -0.45;
  double get defaultCameraZoom => 1.0;

  double get minCameraPitch => -0.45;
  double get maxCameraPitch => 1.05;
  double get minCameraZoom => 0.55;
  double get maxCameraZoom => 2.25;
  double get cameraInertiaDamping => 0.92;
  double get cameraInertiaThreshold => 0.0001;

  /// Called when camera angles/zoom change via drag, pinch, inertia, or buttons.
  void onSpatialCameraChanged() {
    if (mounted) setState(() {});
  }

  /// Resets camera to its default orientation and zeroes velocity.
  void resetCamera() {
    cameraPitch = defaultCameraPitch;
    cameraYaw = defaultCameraYaw;
    cameraZoom = defaultCameraZoom;
    cameraPitchVelocity = 0.0;
    cameraYawVelocity = 0.0;
    onSpatialCameraChanged();
  }

  /// Applies a specific camera preset and clears momentum.
  void applyCameraPreset({
    required double pitch,
    required double yaw,
    required double zoom,
  }) {
    cameraPitch = pitch.clamp(minCameraPitch, maxCameraPitch);
    cameraYaw = yaw;
    cameraZoom = zoom.clamp(minCameraZoom, maxCameraZoom);
    cameraPitchVelocity = 0.0;
    cameraYawVelocity = 0.0;
    HapticService.selection();
    onSpatialCameraChanged();
  }

  /// Captures the starting zoom factor at pinch start.
  void handleOrbitScaleStart(ScaleStartDetails details) {
    _basePinchZoom = cameraZoom;
    cameraPitchVelocity = 0.0;
    cameraYawVelocity = 0.0;
  }

  /// Handles both single-finger orbit dragging and two-finger pinch zoom.
  void handleOrbitScaleUpdate(
    ScaleUpdateDetails details, {
    double sensitivity = 0.008,
    double pitchSign = 1.0,
    double velocityFactor = 0.45,
  }) {
    if (details.pointerCount >= 2 && details.scale != 1.0) {
      cameraZoom = (_basePinchZoom * details.scale).clamp(
        minCameraZoom,
        maxCameraZoom,
      );
    }
    final delta = details.focalPointDelta;
    if (delta != Offset.zero) {
      cameraYaw += delta.dx * sensitivity;
      cameraPitch = (cameraPitch + delta.dy * sensitivity * pitchSign).clamp(
        minCameraPitch,
        maxCameraPitch,
      );
      cameraYawVelocity = delta.dx * sensitivity * velocityFactor;
      cameraPitchVelocity = delta.dy * sensitivity * pitchSign * velocityFactor;
    }
    onSpatialCameraChanged();
  }

  /// Seeds gentle inertial glide velocity from a fling gesture.
  void handleOrbitScaleEnd(
    ScaleEndDetails details, {
    double pitchSign = 1.0,
    double speedThreshold = 120,
    double velocityScale = 0.00008,
    double maxYawVelocity = 0.08,
    double maxPitchVelocity = 0.06,
  }) {
    final v = details.velocity.pixelsPerSecond;
    if (v.distance > speedThreshold) {
      cameraYawVelocity = (v.dx * velocityScale).clamp(
        -maxYawVelocity,
        maxYawVelocity,
      );
      cameraPitchVelocity = (v.dy * velocityScale * pitchSign).clamp(
        -maxPitchVelocity,
        maxPitchVelocity,
      );
    }
  }

  /// Steps damped inertia glide; returns `true` when camera values changed.
  bool stepCameraInertia() {
    if (cameraPitchVelocity.abs() <= cameraInertiaThreshold &&
        cameraYawVelocity.abs() <= cameraInertiaThreshold) {
      cameraPitchVelocity = 0.0;
      cameraYawVelocity = 0.0;
      return false;
    }
    cameraYaw += cameraYawVelocity;
    cameraPitch = (cameraPitch + cameraPitchVelocity).clamp(
      minCameraPitch,
      maxCameraPitch,
    );
    cameraYawVelocity *= cameraInertiaDamping;
    cameraPitchVelocity *= cameraInertiaDamping;
    return true;
  }

  /// Builds [SinglePointerOrbitControls] wired directly to this mixin's state
  /// and optional pause callback.
  Widget buildSpatialOrbitControls({
    double yawStep = 0.25,
    double pitchStep = 0.16,
    double zoomStep = 0.15,
    bool? isPaused,
    VoidCallback? onTogglePause,
    bool dark = true,
    double visualSize = 32,
    double minTargetSize = 44,
  }) {
    final pauseMixin = this is Spatial3DAnimationPauseMixin
        ? this as Spatial3DAnimationPauseMixin
        : null;
    final effectivePaused = isPaused ?? pauseMixin?.isSpatialAnimationPaused;
    final effectiveTogglePause =
        onTogglePause ?? pauseMixin?.toggleSpatialAnimationPause;

    return SinglePointerOrbitControls(
      onRotateLeft: () {
        cameraYaw -= yawStep;
        cameraYawVelocity = 0.0;
        onSpatialCameraChanged();
      },
      onRotateRight: () {
        cameraYaw += yawStep;
        cameraYawVelocity = 0.0;
        onSpatialCameraChanged();
      },
      onTiltUp: () {
        cameraPitch = (cameraPitch - pitchStep).clamp(
          minCameraPitch,
          maxCameraPitch,
        );
        cameraPitchVelocity = 0.0;
        onSpatialCameraChanged();
      },
      onTiltDown: () {
        cameraPitch = (cameraPitch + pitchStep).clamp(
          minCameraPitch,
          maxCameraPitch,
        );
        cameraPitchVelocity = 0.0;
        onSpatialCameraChanged();
      },
      onZoomIn: () {
        cameraZoom = (cameraZoom + zoomStep).clamp(
          minCameraZoom,
          maxCameraZoom,
        );
        onSpatialCameraChanged();
      },
      onZoomOut: () {
        cameraZoom = (cameraZoom - zoomStep).clamp(
          minCameraZoom,
          maxCameraZoom,
        );
        onSpatialCameraChanged();
      },
      onReset: resetCamera,
      isPaused: effectivePaused,
      onTogglePause: effectiveTogglePause,
      dark: dark,
      visualSize: visualSize,
      minTargetSize: minTargetSize,
    );
  }
}

/// Visual layout variants for [Spatial3DHudBadge].
enum Spatial3DHudBadgeLayout { compact, sideIcon, stackedHeader }

/// Shared compact HUD badge used across 3D biomechanics studios.
class Spatial3DHudBadge extends StatelessWidget {
  const Spatial3DHudBadge({
    super.key,
    required this.label,
    required this.value,
    this.accent = const Color(0xFF38BDF8),
    this.icon,
    this.layout = Spatial3DHudBadgeLayout.compact,
  });

  final String label;
  final String value;
  final Color accent;
  final IconData? icon;
  final Spatial3DHudBadgeLayout layout;

  @override
  Widget build(BuildContext context) {
    if (layout == Spatial3DHudBadgeLayout.sideIcon) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: const Color(0xFF0D1527).withValues(alpha: 0.88),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: accent.withValues(alpha: 0.4)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 13, color: accent),
              const SizedBox(width: 5),
            ],
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    color: Color(0xFF8A9BB5),
                    fontSize: 7.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                  ),
                ),
                Text(
                  value,
                  style: TextStyle(
                    color: accent,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    if (layout == Spatial3DHudBadgeLayout.stackedHeader) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xFF0D1527).withValues(alpha: 0.88),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: accent.withValues(alpha: 0.35)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 12, color: accent),
                  const SizedBox(width: 4),
                ],
                Text(
                  label,
                  style: TextStyle(
                    color: accent,
                    fontSize: 8.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.45,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.56),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: accent.withValues(alpha: 0.35), width: 0.8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFFA1A1AA),
              fontSize: 9,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.4,
            ),
          ),
          const SizedBox(width: 5),
          Text(
            value,
            style: TextStyle(
              color: accent,
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              fontFeatures: const [ui.FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

/// Shared key-value metric row used in 3D studio telemetry cards.
class Spatial3DMetricRow extends StatelessWidget {
  const Spatial3DMetricRow({
    super.key,
    required this.label,
    required this.value,
    this.valueColor = Colors.white,
    this.inline = false,
  });

  final String label;
  final String value;
  final Color valueColor;
  final bool inline;

  @override
  Widget build(BuildContext context) {
    if (inline) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 1.5),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '$label: ',
              style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 10.0),
            ),
            Text(
              value,
              style: TextStyle(
                color: valueColor,
                fontSize: 10.0,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      );
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Color(0xFFA1A1AA),
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            color: valueColor,
            fontSize: 11,
            fontWeight: FontWeight.w800,
            fontFeatures: const [ui.FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

/// Bounded LRU cache for `TextPainter` instances inside 3D painters to prevent
/// unbounded memory growth during long interactive sessions.
class Spatial3DTextCache {
  Spatial3DTextCache({this.maxEntries = 64});

  final int maxEntries;
  final LinkedHashMap<String, TextPainter> _entries =
      LinkedHashMap<String, TextPainter>();

  int get length => _entries.length;

  /// Returns a laid-out [TextPainter] for [key], creating and caching it on miss.
  TextPainter getOrCreate({
    required String key,
    required String text,
    required TextStyle style,
    TextDirection textDirection = TextDirection.ltr,
  }) {
    final existing = _entries.remove(key);
    if (existing != null) {
      _entries[key] = existing;
      return existing;
    }
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: textDirection,
    )..layout();
    _entries[key] = painter;
    while (_entries.length > maxEntries) {
      _entries.remove(_entries.keys.first)?.dispose();
    }
    return painter;
  }

  void clear() {
    for (final painter in _entries.values) {
      painter.dispose();
    }
    _entries.clear();
  }
}
