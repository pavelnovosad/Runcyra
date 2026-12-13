import 'package:flutter/material.dart';

import '../theme/app_motion.dart';

/// Animates switches between top-level shell tabs while keeping every tab
/// alive (wrap an [IndexedStack] with it — state, scroll offsets and loaded
/// data survive tab changes).
///
/// The incoming tab runs a Material "shared axis X" style entrance: it fades in
/// quickly while gliding a few pixels in from the side the user navigated
/// toward and settling from a hair below full scale. Direction comes from the
/// index delta, so moving right feels like moving right.
///
/// Honours reduced motion with an instant cut.
class ShellTabTransition extends StatefulWidget {
  const ShellTabTransition({
    super.key,
    required this.index,
    required this.child,
    this.travel = 18.0,
  });

  /// The currently visible tab; a change triggers the entrance animation.
  final int index;

  /// Usually an [IndexedStack] driven by the same [index].
  final Widget child;

  /// Horizontal glide distance in logical pixels.
  final double travel;

  @override
  State<ShellTabTransition> createState() => _ShellTabTransitionState();
}

class _ShellTabTransitionState extends State<ShellTabTransition>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: AppMotion.tab,
    value: 1.0,
  );

  late final Animation<double> _fade = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0.0, 0.7, curve: Curves.easeOut),
  );

  late final Animation<double> _motion = CurvedAnimation(
    parent: _controller,
    curve: AppMotion.emphasizedDecelerate,
  );

  double _direction = 1.0;

  @override
  void didUpdateWidget(covariant ShellTabTransition oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.index == widget.index) return;
    _direction = widget.index > oldWidget.index ? 1.0 : -1.0;
    if (AppMotion.reduced(context)) {
      _controller.value = 1.0;
    } else {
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
    return AnimatedBuilder(
      animation: _motion,
      builder: (context, child) {
        final remaining = 1.0 - _motion.value;
        return Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..translateByDouble(
              widget.travel * _direction * remaining,
              0.0,
              0.0,
              1.0,
            )
            ..scaleByDouble(
              1.0 - 0.015 * remaining,
              1.0 - 0.015 * remaining,
              1.0,
              1.0,
            ),
          child: child,
        );
      },
      child: FadeTransition(opacity: _fade, child: widget.child),
    );
  }
}
