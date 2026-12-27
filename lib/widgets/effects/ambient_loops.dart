import 'package:flutter/material.dart';

import '../../theme/app_motion.dart';

/// Keeps a screen's continuously running animations honest.
///
/// Two things are easy to forget and both cost the user battery: a `repeat()`
/// controller keeps ticking while the app sits in the background, and it keeps
/// ticking when the user has asked the system to minimise motion. This owns
/// those loops so a screen only has to say when the lifecycle or the motion
/// preference changed.
class AmbientLoops {
  AmbientLoops() {
    AppMotion.pauseLiveUpdates.addListener(_onPauseLiveUpdatesChanged);
  }

  final List<AnimationController> _loops = <AnimationController>[];
  bool _paused = false;
  bool _reduced = AppMotion.reduceMotionOverride.value;
  bool _livePaused = AppMotion.pauseLiveUpdates.value;

  void _onPauseLiveUpdatesChanged() {
    final bool next = AppMotion.pauseLiveUpdates.value;
    if (next == _livePaused) return;
    _livePaused = next;
    _applyAll();
  }

  /// Value the loops park at when motion is reduced. Painters read it as an
  /// ordinary frame, so nothing has to special-case a "stopped" state.
  static const double restingValue = 0.25;

  /// Registers a controller that is meant to run continuously.
  AnimationController add(AnimationController controller) {
    _loops.add(controller);
    if (_reduced) {
      controller.value = restingValue;
    } else if (!_paused && !_livePaused) {
      controller.repeat();
    }
    return controller;
  }

  /// True while the loops are frozen because the user asked for less motion.
  bool get isReduced => _reduced;

  void handleLifecycle(AppLifecycleState state) {
    final bool shouldPause = state != AppLifecycleState.resumed;
    if (shouldPause == _paused) return;
    _paused = shouldPause;
    _applyAll();
  }

  /// Call from `build` with the current preference; cheap when unchanged.
  void applyReducedMotion(bool reduced) {
    if (reduced == _reduced) return;
    _reduced = reduced;
    _applyAll();
  }

  void _applyAll() {
    for (final AnimationController loop in _loops) {
      _apply(loop);
    }
  }

  void _apply(AnimationController loop) {
    if (_reduced || _paused || _livePaused) {
      if (loop.isAnimating) loop.stop(canceled: false);
      if (_reduced) loop.value = restingValue;
      return;
    }
    if (!loop.isAnimating) loop.repeat();
  }

  /// Duration a one-shot animation should use, collapsed when motion is
  /// reduced so the outcome still lands but nothing moves.
  Duration oneShot(Duration full) => _reduced ? Duration.zero : full;

  void dispose() {
    AppMotion.pauseLiveUpdates.removeListener(_onPauseLiveUpdatesChanged);
    _loops.clear();
  }
}
