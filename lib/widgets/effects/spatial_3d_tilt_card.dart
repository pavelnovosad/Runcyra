import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../services/haptic_service.dart';
import '../../theme/app_motion.dart';
import '../cyra/cyra_focusable_tap.dart';

/// Represents a single layer with distinct depth within a [Spatial3DTiltCard].
class Spatial3DLayer {
  final double depth; // Depth offset in virtual 3D space (-40 to +60)
  final Widget child;

  const Spatial3DLayer({required this.depth, required this.child});
}

/// A premium, hardware-accelerated 3D tilt card with perspective transformation,
/// dynamic specular glare, holographic iridescence, and multi-layer parallax depth.
class Spatial3DTiltCard extends StatefulWidget {
  const Spatial3DTiltCard({
    super.key,
    required this.child,
    this.layers = const [],
    this.width,
    this.height,
    this.maxPitch = 0.35, // Max rotation on X axis in radians (~20 deg)
    this.maxYaw = 0.35, // Max rotation on Y axis in radians (~20 deg)
    this.perspective = 0.0016, // Perspective projection coefficient
    this.borderRadius = 22.0,
    this.border,
    this.backgroundColor,
    this.elevation = 16.0,
    this.shadowColor,
    this.enableGlare = true,
    this.enableHolographicShine = true,
    this.glareIntensity = 0.55,
    this.enableHaptics = true,
    this.onTap,
    this.onLongPress,
    this.duration = const Duration(milliseconds: 240),
    this.curve = Curves.easeOutCubic,
  });

  final Widget child;
  final List<Spatial3DLayer> layers;
  final double? width;
  final double? height;
  final double maxPitch;
  final double maxYaw;
  final double perspective;
  final double borderRadius;
  final BoxBorder? border;
  final Color? backgroundColor;
  final double elevation;
  final Color? shadowColor;
  final bool enableGlare;
  final bool enableHolographicShine;
  final double glareIntensity;
  final bool enableHaptics;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final Duration duration;
  final Curve curve;

  @override
  State<Spatial3DTiltCard> createState() => _Spatial3DTiltCardState();
}

class _Spatial3DTiltCardState extends State<Spatial3DTiltCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _resetController;
  late Animation<double> _pitchAnimation;
  late Animation<double> _yawAnimation;

  double _pitch = 0.0; // Rotation around X (nodding)
  double _yaw = 0.0; // Rotation around Y (turning)
  bool _isInteracting = false;
  bool _hapticTriggered = false;
  final ValueNotifier<({double pitch, double yaw, bool interacting})>
  _tiltNotifier = ValueNotifier((pitch: 0.0, yaw: 0.0, interacting: false));

  @override
  void initState() {
    super.initState();
    _resetController =
        AnimationController(vsync: this, duration: widget.duration)
          ..addListener(() {
            if (!_isInteracting) {
              _pitch = _pitchAnimation.value;
              _yaw = _yawAnimation.value;
              _tiltNotifier.value = (
                pitch: _pitch,
                yaw: _yaw,
                interacting: false,
              );
            }
          });
  }

  @override
  void dispose() {
    _resetController.dispose();
    _tiltNotifier.dispose();
    super.dispose();
  }

  void _onPointerMove(PointerMoveEvent event, BoxConstraints constraints) {
    if (AppMotion.reduced(context)) {
      _pitch = 0.0;
      _yaw = 0.0;
      _tiltNotifier.value = (pitch: 0.0, yaw: 0.0, interacting: false);
      return;
    }

    final double cardWidth = widget.width ?? constraints.maxWidth;
    final double cardHeight = widget.height ?? constraints.maxHeight;

    if (cardWidth <= 0 || cardHeight <= 0) return;

    // Local coordinates relative to center (-1.0 to 1.0)
    final double normalizedX =
        ((event.localPosition.dx / cardWidth) - 0.5) * 2.0;
    final double normalizedY =
        ((event.localPosition.dy / cardHeight) - 0.5) * 2.0;

    final double clampedX = normalizedX.clamp(-1.0, 1.0);
    final double clampedY = normalizedY.clamp(-1.0, 1.0);

    final double newYaw = clampedX * widget.maxYaw;
    final double newPitch = -clampedY * widget.maxPitch;

    // Trigger subtle haptic click once when tilting near the edge
    if (widget.enableHaptics && !_hapticTriggered) {
      if (clampedX.abs() > 0.75 || clampedY.abs() > 0.75) {
        HapticService.selection();
        _hapticTriggered = true;
      }
    } else if (clampedX.abs() < 0.5 && clampedY.abs() < 0.5) {
      _hapticTriggered = false;
    }

    _yaw = newYaw;
    _pitch = newPitch;
    _tiltNotifier.value = (
      pitch: _pitch,
      yaw: _yaw,
      interacting: _isInteracting,
    );
  }

  void _onPointerDown(PointerDownEvent event) {
    _resetController.stop();
    if (AppMotion.reduced(context)) {
      _isInteracting = false;
      _pitch = 0.0;
      _yaw = 0.0;
      _tiltNotifier.value = (pitch: 0.0, yaw: 0.0, interacting: false);
      return;
    }
    _isInteracting = true;
    _tiltNotifier.value = (pitch: _pitch, yaw: _yaw, interacting: true);
  }

  void _onPointerUp(PointerUpEvent event) {
    _animateBackToRest();
  }

  void _onPointerCancel(PointerCancelEvent event) {
    _animateBackToRest();
  }

  void _animateBackToRest() {
    _isInteracting = false;
    _hapticTriggered = false;

    if (AppMotion.reduced(context)) {
      _pitch = 0.0;
      _yaw = 0.0;
      _tiltNotifier.value = (pitch: 0.0, yaw: 0.0, interacting: false);
      return;
    }

    _pitchAnimation = Tween<double>(
      begin: _pitch,
      end: 0.0,
    ).animate(CurvedAnimation(parent: _resetController, curve: widget.curve));
    _yawAnimation = Tween<double>(
      begin: _yaw,
      end: 0.0,
    ).animate(CurvedAnimation(parent: _resetController, curve: widget.curve));

    _resetController.forward(from: 0.0);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double? effectiveWidth =
            widget.width ??
            (constraints.maxWidth.isFinite ? constraints.maxWidth : null);
        final double? effectiveHeight =
            widget.height ??
            (constraints.maxHeight.isFinite ? constraints.maxHeight : null);

        final Color baseShadow =
            widget.shadowColor ??
            const Color(0xFF00D1FA).withValues(alpha: 0.22);

        final staticBaseChild = RepaintBoundary(child: widget.child);

        return Listener(
          onPointerDown: _onPointerDown,
          onPointerMove: (e) => _onPointerMove(e, constraints),
          onPointerUp: _onPointerUp,
          onPointerCancel: _onPointerCancel,
          behavior: HitTestBehavior.opaque,
          child: CyraFocusableTap(
            onTap: widget.onTap,
            onLongPress: widget.onLongPress,
            child: SizedBox(
              width: effectiveWidth,
              height: effectiveHeight,
              child: Center(
                child:
                    ValueListenableBuilder<
                      ({double pitch, double yaw, bool interacting})
                    >(
                      valueListenable: _tiltNotifier,
                      child: staticBaseChild,
                      builder: (context, tilt, cachedChild) {
                        final bool reduced = AppMotion.reduced(context);
                        final Matrix4 transform = reduced
                            ? Matrix4.identity()
                            : (Matrix4.identity()
                                ..setEntry(3, 2, widget.perspective)
                                ..rotateX(tilt.pitch)
                                ..rotateY(tilt.yaw));

                        final double shadowOffsetX = -tilt.yaw * 28.0;
                        final double shadowOffsetY =
                            tilt.pitch * 28.0 + widget.elevation * 0.4;
                        final double shadowBlur =
                            widget.elevation + (tilt.interacting ? 14.0 : 4.0);

                        return Transform(
                          alignment: FractionalOffset.center,
                          transform: transform,
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(
                                widget.borderRadius,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: baseShadow.withValues(
                                    alpha: tilt.interacting ? 0.35 : 0.18,
                                  ),
                                  offset: Offset(shadowOffsetX, shadowOffsetY),
                                  blurRadius: shadowBlur,
                                  spreadRadius: tilt.interacting ? 2.0 : 0.0,
                                ),
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.55),
                                  offset: Offset(
                                    shadowOffsetX * 0.5,
                                    shadowOffsetY * 0.5,
                                  ),
                                  blurRadius: widget.elevation * 0.8,
                                ),
                              ],
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(
                                widget.borderRadius,
                              ),
                              child: Stack(
                                clipBehavior: Clip.antiAlias,
                                children: [
                                  // Base background and content
                                  Container(
                                    decoration: BoxDecoration(
                                      color:
                                          widget.backgroundColor ??
                                          const Color(0xFF161618),
                                      border: widget.border,
                                    ),
                                    child: cachedChild,
                                  ),

                                  // Dynamic parallax layers
                                  for (final layer in widget.layers)
                                    Positioned.fill(
                                      child: Transform.translate(
                                        offset: Offset(
                                          tilt.yaw * layer.depth * 1.5,
                                          -tilt.pitch * layer.depth * 1.5,
                                        ),
                                        child: layer.child,
                                      ),
                                    ),

                                  // Dynamic Specular Glare / Holographic Light Sheen
                                  if (widget.enableGlare)
                                    Positioned.fill(
                                      child: IgnorePointer(
                                        child: ExcludeSemantics(
                                          child: RepaintBoundary(
                                            child: CustomPaint(
                                              isComplex: true,
                                              willChange: true,
                                              painter: _SpatialGlarePainter(
                                                pitch: tilt.pitch,
                                                yaw: tilt.yaw,
                                                maxPitch: widget.maxPitch,
                                                maxYaw: widget.maxYaw,
                                                intensity:
                                                    widget.glareIntensity,
                                                isHolographic: widget
                                                    .enableHolographicShine,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),

                                  // Subtle 3D Edge Bevel / Inner Highlight
                                  Positioned.fill(
                                    child: IgnorePointer(
                                      child: Container(
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(
                                            widget.borderRadius,
                                          ),
                                          border: Border.all(
                                            color: Colors.white.withValues(
                                              alpha:
                                                  0.12 +
                                                  (tilt.yaw.abs() +
                                                          tilt.pitch.abs()) *
                                                      0.18,
                                            ),
                                            width: 1.2,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Custom painter rendering dynamic specular glare and holographic rainbow sheen.
class _SpatialGlarePainter extends CustomPainter {
  final double pitch;
  final double yaw;
  final double maxPitch;
  final double maxYaw;
  final double intensity;
  final bool isHolographic;

  _SpatialGlarePainter({
    required this.pitch,
    required this.yaw,
    required this.maxPitch,
    required this.maxYaw,
    required this.intensity,
    required this.isHolographic,
  });

  static final Paint _glarePaint = Paint()..blendMode = BlendMode.screen;

  @override
  void paint(Canvas canvas, Size size) {
    if (intensity <= 0 || size.isEmpty) return;

    // Glare position reflects opposite to tilt
    final double normX = maxYaw > 0 ? (yaw / maxYaw).clamp(-1.0, 1.0) : 0.0;
    final double normY = maxPitch > 0
        ? (pitch / maxPitch).clamp(-1.0, 1.0)
        : 0.0;

    final Offset glareCenter = Offset(
      size.width * (0.5 - normX * 0.45),
      size.height * (0.5 + normY * 0.45),
    );

    if (isHolographic) {
      // Dynamic iridescent spectrum that shifts hue as angle changes
      final double angle = math.atan2(normY, normX);

      _glarePaint.shader = RadialGradient(
        center: Alignment(
          (glareCenter.dx / size.width) * 2 - 1,
          (glareCenter.dy / size.height) * 2 - 1,
        ),
        radius: 0.95,
        colors: [
          Colors.white.withValues(alpha: (0.35 * intensity).clamp(0.0, 1.0)),
          HSLColor.fromAHSL(
            (0.25 * intensity).clamp(0.0, 1.0),
            ((angle * 180 / math.pi) + 180) % 360,
            0.9,
            0.6,
          ).toColor(),
          HSLColor.fromAHSL(
            (0.18 * intensity).clamp(0.0, 1.0),
            ((angle * 180 / math.pi) + 260) % 360,
            0.85,
            0.55,
          ).toColor(),
          Colors.transparent,
        ],
        stops: const [0.0, 0.35, 0.65, 1.0],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    } else {
      // Clean white specular highlight
      _glarePaint.shader = RadialGradient(
        center: Alignment(
          (glareCenter.dx / size.width) * 2 - 1,
          (glareCenter.dy / size.height) * 2 - 1,
        ),
        radius: 0.8,
        colors: [
          Colors.white.withValues(alpha: (0.30 * intensity).clamp(0.0, 1.0)),
          Colors.white.withValues(alpha: (0.08 * intensity).clamp(0.0, 1.0)),
          Colors.transparent,
        ],
        stops: const [0.0, 0.4, 1.0],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    }

    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), _glarePaint);
  }

  @override
  bool shouldRepaint(covariant _SpatialGlarePainter oldDelegate) {
    return oldDelegate.pitch != pitch ||
        oldDelegate.yaw != yaw ||
        oldDelegate.intensity != intensity ||
        oldDelegate.isHolographic != isHolographic;
  }
}
