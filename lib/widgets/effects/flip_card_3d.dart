import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../services/haptic_service.dart';
import '../../theme/app_motion.dart';
import '../cyra/cyra_focusable_tap.dart';

enum FlipDirection { horizontal, vertical }

/// Controller allowing programmatic 3D card flipping.
class FlipCard3DController extends ChangeNotifier {
  bool _isFront = true;
  bool get isFront => _isFront;

  VoidCallback? _flipCallback;

  void flip() {
    _flipCallback?.call();
  }

  void _attach(VoidCallback callback, bool isFront) {
    _flipCallback = callback;
    _isFront = isFront;
  }

  void _detach() {
    _flipCallback = null;
  }
}

/// A tactile 3D flipping card widget with true perspective rotation,
/// dynamic elevation shadows, and clean backface culling.
class FlipCard3D extends StatefulWidget {
  const FlipCard3D({
    super.key,
    required this.front,
    required this.back,
    this.controller,
    this.direction = FlipDirection.horizontal,
    this.duration = const Duration(milliseconds: 320),
    this.curve = Curves.easeOutCubic,
    this.perspective = 0.0016,
    this.flipOnTap = true,
    this.enableHaptics = true,
    this.onFlipChanged,
  });

  final Widget front;
  final Widget back;
  final FlipCard3DController? controller;
  final FlipDirection direction;
  final Duration duration;
  final Curve curve;
  final double perspective;
  final bool flipOnTap;
  final bool enableHaptics;
  final ValueChanged<bool>? onFlipChanged;

  @override
  State<FlipCard3D> createState() => _FlipCard3DState();
}

class _FlipCard3DState extends State<FlipCard3D>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animController;
  late final Animation<double> _animation;
  bool _isFront = true;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: widget.duration,
    );

    _animation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _animController, curve: widget.curve));

    widget.controller?._attach(_toggleFlip, _isFront);
  }

  @override
  void didUpdateWidget(covariant FlipCard3D oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller?._detach();
      widget.controller?._attach(_toggleFlip, _isFront);
    }
  }

  @override
  void dispose() {
    widget.controller?._detach();
    _animController.dispose();
    super.dispose();
  }

  void _toggleFlip() {
    if (_animController.isAnimating) return;

    if (widget.enableHaptics) {
      HapticService.medium();
    }

    if (AppMotion.reduced(context)) {
      if (_isFront) {
        _animController.value = 1.0;
        _isFront = false;
        widget.controller?._isFront = false;
        widget.onFlipChanged?.call(false);
      } else {
        _animController.value = 0.0;
        _isFront = true;
        widget.controller?._isFront = true;
        widget.onFlipChanged?.call(true);
      }
      return;
    }

    if (_isFront) {
      _animController.forward().then((_) {
        _isFront = false;
        widget.controller?._isFront = false;
        widget.onFlipChanged?.call(false);
      });
    } else {
      _animController.reverse().then((_) {
        _isFront = true;
        widget.controller?._isFront = true;
        widget.onFlipChanged?.call(true);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return CyraFocusableTap(
      onTap: widget.flipOnTap ? _toggleFlip : null,
      child: AnimatedBuilder(
        animation: _animation,
        builder: (context, _) {
          final double progress = _animation.value;
          final double angle = progress * math.pi;

          // Determine which side is facing the camera
          final bool isUnder = angle > (math.pi / 2);

          // Elevation simulation: rises off the table at midpoint (angle ~ pi/2)
          final double liftFactor = math.sin(progress * math.pi);
          final double elevationBlur = 12.0 + liftFactor * 32.0;
          final double elevationSpread = liftFactor * 4.0;

          final Matrix4 transform = Matrix4.identity()
            ..setEntry(3, 2, widget.perspective);

          if (widget.direction == FlipDirection.horizontal) {
            transform.rotateY(angle);
          } else {
            transform.rotateX(angle);
          }

          Widget displayChild;
          if (isUnder) {
            // Back face: rotate 180 degrees to preserve natural text/image orientation
            displayChild = Transform(
              alignment: Alignment.center,
              transform: widget.direction == FlipDirection.horizontal
                  ? Matrix4.rotationY(math.pi)
                  : Matrix4.rotationX(math.pi),
              child: widget.back,
            );
          } else {
            displayChild = widget.front;
          }

          return Container(
            decoration: BoxDecoration(
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(
                    alpha: 0.25 + liftFactor * 0.25,
                  ),
                  blurRadius: elevationBlur,
                  spreadRadius: elevationSpread,
                  offset: Offset(0, 8.0 + liftFactor * 14.0),
                ),
              ],
            ),
            child: Transform(
              alignment: Alignment.center,
              transform: transform,
              child: RepaintBoundary(child: displayChild),
            ),
          );
        },
      ),
    );
  }
}
