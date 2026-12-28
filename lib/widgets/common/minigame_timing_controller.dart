import 'dart:async';

import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

import '../../services/accessibility_announcer.dart';
import '../../theme/app_motion.dart';

/// Timing control modes for oscillating-gauge minigames (WCAG 2.2 SC 2.2.1
/// Timing Adjustable, Level A): supports default speed, >=10x slower speed
/// (Adjust), and non-timed manual pointer positioning (Turn Off).
enum MinigameTimingMode { standard, slow, noTimer }

typedef MinigameStatusAnnouncer =
    Future<void> Function(
      BuildContext context,
      String message, {
      Assertiveness assertiveness,
    });

/// Shared [ChangeNotifier] controller that owns an oscillating timing-gauge
/// [AnimationController], enforces safe Reduce Motion defaults (`noTimer` at
/// [initialValue] = 0.5 instead of 0.0), scales speed cleanly for SC 2.2.1,
/// and centralizes throttled/deduplicated SC 4.1.3 live status announcements.
class MinigameTimingController extends ChangeNotifier {
  final Duration baseDuration;
  final double slowMultiplier;
  final double initialValue;
  final Duration announcementThrottle;
  final MinigameStatusAnnouncer _announcer;
  final DateTime Function() _clock;

  late final AnimationController animation;
  MinigameTimingMode _mode;
  bool _reducedMotion = false;
  bool _shouldAnimate = true;
  bool _manualValueAdjusted = false;
  bool _disposed = false;

  String? _lastAnnouncement;
  DateTime? _lastAnnouncementAt;
  int _announcementCount = 0;

  MinigameTimingController({
    required TickerProvider vsync,
    required this.baseDuration,
    this.slowMultiplier = 10.0,
    this.initialValue = 0.5,
    this.announcementThrottle = const Duration(milliseconds: 250),
    MinigameTimingMode initialMode = MinigameTimingMode.standard,
    MinigameStatusAnnouncer? announcer,
    DateTime Function()? clock,
  }) : assert(slowMultiplier >= 1.0, 'slowMultiplier must be >= 1.0'),
       assert(
         initialValue >= 0.0 && initialValue <= 1.0,
         'initialValue must be within [0.0, 1.0]',
       ),
       _mode = initialMode,
       _announcer = announcer ?? AccessibilityAnnouncer.announce,
       _clock = clock ?? DateTime.now {
    animation = AnimationController(
      vsync: vsync,
      duration: _durationForMode(_mode),
      value: initialValue,
    );
    AppMotion.reduceMotionOverride.addListener(_onReduceMotionOverrideChanged);
  }

  MinigameTimingMode get mode => _mode;

  bool get isReducedMotion => _reducedMotion;

  bool get isManualMode => _mode == MinigameTimingMode.noTimer;

  bool get isRunning => animation.isAnimating;

  double get value => animation.value;

  int get announcementCount => _announcementCount;

  Duration get effectiveDuration => _durationForMode(_mode);

  bool canSelectMode(MinigameTimingMode candidate) =>
      !_reducedMotion || candidate == MinigameTimingMode.noTimer;

  Duration _durationForMode(MinigameTimingMode targetMode) {
    if (targetMode == MinigameTimingMode.slow) {
      return Duration(
        microseconds: (baseDuration.inMicroseconds * slowMultiplier).round(),
      );
    }
    return baseDuration;
  }

  void _onReduceMotionOverrideChanged() {
    if (_disposed) return;
    if (AppMotion.reduceMotionOverride.value) {
      _applyReducedMotion(true, shouldAnimate: _shouldAnimate);
    }
  }

  void _applyReducedMotion(bool reduced, {required bool shouldAnimate}) {
    final wasReduced = _reducedMotion;
    final previousMode = _mode;
    _reducedMotion = reduced;
    _shouldAnimate = shouldAnimate;

    if (reduced) {
      if (animation.isAnimating) {
        animation.stop();
      }
      _mode = MinigameTimingMode.noTimer;
      if (!wasReduced || (animation.value == 0.0 && !_manualValueAdjusted)) {
        animation.value = initialValue;
      }
      if (!wasReduced || previousMode != _mode) {
        notifyListeners();
      }
      return;
    }

    animation.duration = effectiveDuration;
    if (shouldAnimate && _mode != MinigameTimingMode.noTimer) {
      if (!animation.isAnimating) {
        animation.repeat(reverse: true);
      }
    } else if (animation.isAnimating) {
      animation.stop();
    }

    if (wasReduced != reduced) {
      notifyListeners();
    }
  }

  /// Synchronizes animation playback and mode with the current
  /// [AppMotion.reduced] state from [context].
  void syncWithContext(BuildContext context, {bool shouldAnimate = true}) {
    if (_disposed) return;
    _applyReducedMotion(
      AppMotion.reduced(context),
      shouldAnimate: shouldAnimate,
    );
  }

  /// Updates the active [MinigameTimingMode]. When Reduce Motion is active,
  /// oscillating modes are ignored to preserve non-animated play.
  void setMode(
    MinigameTimingMode nextMode, {
    bool shouldAnimate = true,
    BuildContext? context,
  }) {
    if (_disposed) return;
    if (context != null) {
      _reducedMotion = AppMotion.reduced(context);
    }
    _shouldAnimate = shouldAnimate;

    if (!canSelectMode(nextMode)) {
      return;
    }

    final changed = _mode != nextMode;
    _mode = nextMode;
    animation.duration = effectiveDuration;

    if (_mode == MinigameTimingMode.noTimer) {
      if (animation.isAnimating) {
        animation.stop();
      }
      if (animation.value == 0.0 && !_manualValueAdjusted) {
        animation.value = initialValue;
      }
    } else if (shouldAnimate && !_reducedMotion) {
      if (!animation.isAnimating) {
        animation.repeat(reverse: true);
      } else {
        // Restart repeat with the newly assigned duration from current value.
        final current = animation.value;
        animation.stop();
        animation.value = current;
        animation.repeat(reverse: true);
      }
    } else if (animation.isAnimating) {
      animation.stop();
    }

    if (changed) {
      notifyListeners();
    }
  }

  /// Prepares the gauge for a new round/exchange. Under Reduce Motion or
  /// `noTimer` mode, centers the pointer at [initialValue] (never `0.0`).
  void resetForNextRound({bool shouldAnimate = true, BuildContext? context}) {
    if (_disposed) return;
    if (context != null) {
      _reducedMotion = AppMotion.reduced(context);
    }
    _shouldAnimate = shouldAnimate;
    _manualValueAdjusted = false;

    if (_reducedMotion) {
      _mode = MinigameTimingMode.noTimer;
    }

    if (_mode == MinigameTimingMode.noTimer) {
      animation.stop();
      animation.value = initialValue;
    } else {
      animation.duration = effectiveDuration;
      animation.reset();
      if (shouldAnimate) {
        animation.repeat(reverse: true);
      }
    }
    notifyListeners();
  }

  /// Stops oscillation immediately and returns the captured normalized value.
  double stopAndCaptureValue() {
    if (animation.isAnimating) {
      animation.stop();
    }
    return animation.value;
  }

  /// Sets the pointer position directly from manual slider/stepper controls.
  void setManualValue(double nextValue) {
    if (_disposed) return;
    _manualValueAdjusted = true;
    if (animation.isAnimating) {
      animation.stop();
    }
    final clamped = nextValue.clamp(0.0, 1.0);
    if ((clamped - animation.value).abs() < 1e-9) return;
    animation.value = clamped;
    notifyListeners();
  }

  /// Announces a transient status message via [AccessibilityAnnouncer.announce]
  /// with deduplication and throttling so repeated bridge updates do not spam
  /// screen readers (WCAG 2.2 SC 4.1.3 Level AA, Failure F103).
  void announceStatus(
    BuildContext context,
    String message, {
    bool assertive = false,
    bool force = false,
  }) {
    if (_disposed) return;
    final trimmed = message.trim();
    if (trimmed.isEmpty) return;

    final now = _clock();
    if (!force) {
      if (trimmed == _lastAnnouncement) return;
      if (_lastAnnouncementAt != null &&
          now.difference(_lastAnnouncementAt!) < announcementThrottle) {
        return;
      }
    }

    _lastAnnouncement = trimmed;
    _lastAnnouncementAt = now;
    _announcementCount += 1;
    unawaited(
      _announcer(
        context,
        trimmed,
        assertiveness: assertive
            ? Assertiveness.assertive
            : Assertiveness.polite,
      ),
    );
  }

  /// Clears deduplication state so a future identical message can announce.
  void clearAnnouncementDedup() {
    _lastAnnouncement = null;
    _lastAnnouncementAt = null;
  }

  @override
  void dispose() {
    _disposed = true;
    AppMotion.reduceMotionOverride.removeListener(
      _onReduceMotionOverrideChanged,
    );
    animation.dispose();
    super.dispose();
  }
}
