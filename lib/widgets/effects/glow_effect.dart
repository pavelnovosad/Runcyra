import 'package:flutter/material.dart';
import '../../theme/app_motion.dart';

class PulsingGlow extends StatefulWidget {
  const PulsingGlow({
    super.key,
    required this.child,
    this.glowColor = const Color(0xFF39E9FF),
    this.blurRadius = 24.0,
    this.spreadRadius = 1.0,
    this.duration = const Duration(milliseconds: 1350),
    this.isAnimated = true,
  });

  final Widget child;
  final Color glowColor;
  final double blurRadius;
  final double spreadRadius;
  final Duration duration;
  final bool isAnimated;

  @override
  State<PulsingGlow> createState() => _PulsingGlowState();
}

class _PulsingGlowState extends State<PulsingGlow>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);
    _animation = Tween<double>(
      begin: 0.35,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));
  }

  bool _playedOnce = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppMotion.shouldPauseContinuous(context) || !widget.isAnimated) {
      _controller.stop(canceled: false);
      _controller.value = 1.0;
      _playedOnce = true;
    } else if (!_playedOnce && !_controller.isAnimating) {
      _playedOnce = true;
      _controller.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.isAnimated) {
      return Container(
        decoration: BoxDecoration(
          boxShadow: [
            BoxShadow(
              color: widget.glowColor.withValues(alpha: 0.42),
              blurRadius: widget.blurRadius,
              spreadRadius: widget.spreadRadius,
            ),
          ],
        ),
        child: widget.child,
      );
    }

    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _animation,
        builder: (context, child) {
          return Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              boxShadow: [
                BoxShadow(
                  color: widget.glowColor.withValues(
                    alpha: 0.24 * _animation.value,
                  ),
                  blurRadius: widget.blurRadius * _animation.value,
                  spreadRadius: widget.spreadRadius * _animation.value,
                ),
              ],
            ),
            child: child,
          );
        },
        child: RepaintBoundary(child: widget.child),
      ),
    );
  }
}

class GlowingBorder extends StatefulWidget {
  const GlowingBorder({
    super.key,
    required this.child,
    this.borderRadius,
    this.borderWidth = 1.5,
    this.colors,
    this.duration = const Duration(milliseconds: 2500),
  });

  final Widget child;
  final BorderRadius? borderRadius;
  final double borderWidth;
  final List<Color>? colors;
  final Duration duration;

  @override
  State<GlowingBorder> createState() => _GlowingBorderState();
}

class _GlowingBorderState extends State<GlowingBorder>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);
  }

  bool _playedOnce = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppMotion.shouldPauseContinuous(context)) {
      _controller.stop(canceled: false);
      _playedOnce = true;
    } else if (!_playedOnce && !_controller.isAnimating) {
      _playedOnce = true;
      _controller.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final effectiveRadius = widget.borderRadius ?? BorderRadius.circular(24);
    final borderColors =
        widget.colors ??
        const [
          Color(0xFF39E9FF),
          Color(0xFF3778FF),
          Color(0xFFFF31E3),
          Color(0xFF39E9FF),
        ];

    return Stack(
      children: [
        Positioned.fill(
          child: RepaintBoundary(
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, _) {
                return Container(
                  decoration: BoxDecoration(
                    borderRadius: effectiveRadius,
                    gradient: SweepGradient(
                      center: Alignment.center,
                      startAngle: 0.0,
                      endAngle: 3.14 * 2,
                      transform: GradientRotation(_controller.value * 3.14 * 2),
                      colors: borderColors,
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        RepaintBoundary(
          child: Container(
            margin: EdgeInsets.all(widget.borderWidth),
            decoration: BoxDecoration(
              borderRadius:
                  effectiveRadius - BorderRadius.circular(widget.borderWidth),
              color: const Color(0xFF0C0C0E), // Match card background base
            ),
            child: widget.child,
          ),
        ),
      ],
    );
  }
}

// Simple extension helper to subtract double border margins from BorderRadius
extension BorderRadiusExtension on BorderRadius {
  BorderRadius operator -(BorderRadius other) {
    return BorderRadius.only(
      topLeft: Radius.elliptical(
        (topLeft.x - other.topLeft.x).clamp(0, double.infinity),
        (topLeft.y - other.topLeft.y).clamp(0, double.infinity),
      ),
      topRight: Radius.elliptical(
        (topRight.x - other.topRight.x).clamp(0, double.infinity),
        (topRight.y - other.topRight.y).clamp(0, double.infinity),
      ),
      bottomLeft: Radius.elliptical(
        (bottomLeft.x - other.bottomLeft.x).clamp(0, double.infinity),
        (bottomLeft.y - other.bottomLeft.y).clamp(0, double.infinity),
      ),
      bottomRight: Radius.elliptical(
        (bottomRight.x - other.bottomRight.x).clamp(0, double.infinity),
        (bottomRight.y - other.bottomRight.y).clamp(0, double.infinity),
      ),
    );
  }
}
