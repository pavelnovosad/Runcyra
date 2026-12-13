import 'dart:async';

import 'package:flutter/material.dart';

import '../theme/app_motion.dart';

/// Wraps a child widget with a staggered slide-up + fade-in entrance animation.
///
/// Use inside a ListView/Column to give each item a cascading reveal effect.
/// [index] controls the delay — higher index = later appearance.
///
/// Example:
/// ```dart
/// ListView.builder(
///   itemBuilder: (context, i) => AppStaggeredEntrance(
///     index: i,
///     child: MyCard(...),
///   ),
/// )
/// ```
///
/// Implementation notes:
/// * Uses [FadeTransition]/[SlideTransition]/[ScaleTransition], which animate
///   on the compositor instead of rebuilding an `Opacity` widget every frame.
/// * Honours reduced motion: content appears immediately in its final state.
/// * The stagger delay is a cancellable [Timer], so a widget disposed before
///   its turn (fast scroll, quick navigation) leaves nothing pending.
class AppStaggeredEntrance extends StatefulWidget {
  const AppStaggeredEntrance({
    super.key,
    required this.index,
    required this.child,
    this.baseDelay = const Duration(milliseconds: 60),
    this.duration = const Duration(milliseconds: 520),
    this.slideOffset = 24.0,
    this.curve = AppMotion.emphasizedDecelerate,
    this.scaleFrom = 0.97,
  });

  /// Position in the list (0-based). Controls stagger delay.
  final int index;

  /// The widget to animate in.
  final Widget child;

  /// Delay between each item's animation start.
  final Duration baseDelay;

  /// Duration of the entrance animation.
  final Duration duration;

  /// Vertical offset to slide from (pixels).
  final double slideOffset;

  /// Animation curve for movement and scale.
  final Curve curve;

  /// Starting scale; 1.0 disables the subtle "settle" effect.
  final double scaleFrom;

  @override
  State<AppStaggeredEntrance> createState() => _AppStaggeredEntranceState();
}

class _AppStaggeredEntranceState extends State<AppStaggeredEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fade;
  late final Animation<double> _scale;
  late final Animation<double> _slide;
  Timer? _delay;
  bool _scheduled = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);

    // Opacity resolves in the first ~55 % so the card is readable while it is
    // still gliding into place — the motion supports, never delays, content.
    _fade = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.55, curve: Curves.easeOut),
    );
    final curved = CurvedAnimation(parent: _controller, curve: widget.curve);
    _scale = Tween<double>(begin: widget.scaleFrom, end: 1.0).animate(curved);
    _slide = Tween<double>(begin: 1.0, end: 0.0).animate(curved);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_scheduled) return;
    _scheduled = true;

    if (AppMotion.reduced(context)) {
      _controller.value = 1.0;
      return;
    }

    // Stagger: delay based on index (capped at 8 items = 480ms max delay).
    final delay = widget.baseDelay * widget.index.clamp(0, 8);
    if (delay == Duration.zero) {
      _controller.forward();
    } else {
      _delay = Timer(delay, () {
        if (mounted) _controller.forward();
      });
    }
  }

  @override
  void dispose() {
    _delay?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _slide,
      child: FadeTransition(
        opacity: _fade,
        child: ScaleTransition(
          scale: _scale,
          alignment: Alignment.topCenter,
          child: widget.child,
        ),
      ),
      builder: (context, child) => Transform.translate(
        offset: Offset(0, widget.slideOffset * _slide.value),
        child: child,
      ),
    );
  }
}

/// A variant that uses [SlideTransition] + [FadeTransition] with a relative
/// offset (fraction of the child's height), suited to slivers and tall rows.
class AppStaggeredSliver extends StatefulWidget {
  const AppStaggeredSliver({
    super.key,
    required this.index,
    required this.child,
  });

  final int index;
  final Widget child;

  @override
  State<AppStaggeredSliver> createState() => _AppStaggeredSliverState();
}

class _AppStaggeredSliverState extends State<AppStaggeredSliver>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<Offset> _position;
  late final Animation<double> _opacity;
  Timer? _delay;
  bool _scheduled = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 480),
    );
    _position = Tween<Offset>(begin: const Offset(0, 0.08), end: Offset.zero)
        .animate(
          CurvedAnimation(
            parent: _controller,
            curve: AppMotion.emphasizedDecelerate,
          ),
        );
    _opacity = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.6, curve: Curves.easeOut),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_scheduled) return;
    _scheduled = true;

    if (AppMotion.reduced(context)) {
      _controller.value = 1.0;
      return;
    }

    final index = widget.index.clamp(0, 10);
    if (index == 0) {
      _controller.forward();
    } else {
      _delay = Timer(Duration(milliseconds: 50 * index), () {
        if (mounted) _controller.forward();
      });
    }
  }

  @override
  void dispose() {
    _delay?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SlideTransition(
      position: _position,
      child: FadeTransition(opacity: _opacity, child: widget.child),
    );
  }
}
