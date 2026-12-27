import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Centralised motion tokens for the whole app.
///
/// Goal: every screen animates with the same rhythm and respects the user's
/// reduced-motion / battery-saver preference. Use these instead of hand-picking
/// durations and curves per screen.
class AppMotion {
  AppMotion._();

  static const String _reduceMotionKey = 'reduce_motion_override';
  static const String _pauseLiveUpdatesKey = 'pause_live_updates';

  /// User-controlled in-app override to minimize animations (WCAG 2.2 SC 2.3.3).
  static final ValueNotifier<bool> reduceMotionOverride = ValueNotifier<bool>(
    false,
  );

  /// User-controlled toggle to pause auto-updating telemetry timers (SC 2.2.2).
  static final ValueNotifier<bool> pauseLiveUpdates = ValueNotifier<bool>(
    false,
  );

  static Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      reduceMotionOverride.value = prefs.getBool(_reduceMotionKey) ?? false;
      pauseLiveUpdates.value = prefs.getBool(_pauseLiveUpdatesKey) ?? false;
    } catch (e) {
      debugPrint('[AppMotion] init failed: $e');
    }
  }

  static Future<void> setReduceMotion(bool value) async {
    reduceMotionOverride.value = value;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_reduceMotionKey, value);
    } catch (e) {
      debugPrint('[AppMotion] setReduceMotion failed: $e');
    }
  }

  static Future<void> setPauseLiveUpdates(bool value) async {
    pauseLiveUpdates.value = value;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_pauseLiveUpdatesKey, value);
    } catch (e) {
      debugPrint('[AppMotion] setPauseLiveUpdates failed: $e');
    }
  }

  // Durations -----------------------------------------------------------------
  /// Tap feedback, toggles, tiny state changes.
  static const Duration micro = Duration(milliseconds: 120);

  /// Standard element entrance / hover / expand.
  static const Duration fast = Duration(milliseconds: 220);

  /// Content reveal, card entrance.
  static const Duration medium = Duration(milliseconds: 400);

  /// Hero / page level transitions.
  static const Duration slow = Duration(milliseconds: 600);

  /// Number count-up, progress fills.
  static const Duration count = Duration(milliseconds: 900);

  /// Switching between top-level shell tabs (fade-through).
  static const Duration tab = Duration(milliseconds: 280);

  /// Navigation indicator travel between destinations.
  static const Duration indicator = Duration(milliseconds: 420);

  // Curves --------------------------------------------------------------------
  static const Curve standard = Curves.easeOutCubic;
  static const Curve emphasized = Curves.easeOutQuint;
  static const Curve springy = Curves.easeOutBack;
  static const Curve decelerate = Curves.decelerate;

  /// Material 3 emphasized decelerate — incoming content that should feel
  /// confident but never bouncy.
  static const Curve emphasizedDecelerate = Cubic(0.05, 0.7, 0.1, 1.0);

  /// Material 3 emphasized accelerate — outgoing content.
  static const Curve emphasizedAccelerate = Cubic(0.3, 0.0, 0.8, 0.15);

  /// Gentle overshoot (≈4 %) for selection feedback. Softer than
  /// [Curves.easeOutBack], which reads as cartoonish on small elements.
  static const Curve softSpring = Cubic(0.34, 1.36, 0.64, 1.0);

  // Apple Human Interface & Fluid Motion Curves -------------------------------
  /// iOS system standard bezier curve (critically damped, calm, confident).
  static const Curve appleDefault = Cubic(0.25, 0.1, 0.25, 1.0);

  /// Apple fluid interactive gesture curve (responds instantly, settles smoothly).
  static const Curve appleFluid = Cubic(0.32, 0.72, 0.0, 1.0);

  /// Apple modal and sheet presentation curve with subtle physical deceleration.
  static const Curve appleSheet = Cubic(0.32, 0.85, 0.12, 1.0);

  /// Apple instantaneous tap-down press curve (kills tactile latency).
  static const Curve applePress = Cubic(0.2, 0.9, 0.25, 1.0);

  /// Apple momentum bounce curve (damping ≈ 0.8, used only on momentum gestures).
  static const Curve appleBounce = Cubic(0.34, 1.22, 0.64, 1.0);

  /// iOS native scroll physics with momentum bounce across all scrollable views.
  static const ScrollPhysics bouncingScroll = BouncingScrollPhysics(
    parent: AlwaysScrollableScrollPhysics(),
  );

  /// Per-item delay used for staggered list/grid entrances.
  static const Duration stagger = Duration(milliseconds: 55);

  /// Returns true when the platform/user asked to minimise motion. Honour this
  /// everywhere: skip non-essential animations and jump to the end state.
  static bool reduced(BuildContext context) {
    // Aspektový odběr: widget se překreslí jen při změně tohohle nastavení,
    // ne při každé změně velikosti okna nebo klávesnice.
    return (MediaQuery.maybeDisableAnimationsOf(context) ?? false) ||
        reduceMotionOverride.value;
  }

  /// Returns true when continuous/non-essential live animations should pause
  /// (either because Reduce Motion is enabled or "Pause live updates" is on).
  static bool shouldPauseContinuous(BuildContext context) =>
      reduced(context) || pauseLiveUpdates.value;

  /// Clamp a duration to zero when reduced motion is active.
  static Duration adapt(BuildContext context, Duration d) =>
      reduced(context) ? Duration.zero : d;
}

/// Playback mode for a controller registered with [PausableAnimationMixin].
enum PausableAnimationMode { repeat, repeatReverse, oneShotCapped }

class _PausableEntry {
  _PausableEntry({
    required this.controller,
    required this.mode,
    required this.shouldRun,
  });

  final AnimationController controller;
  final PausableAnimationMode mode;
  final bool Function()? shouldRun;
  bool playedOnce = false;
}

/// Reusable lifecycle mixin that centralizes [AppMotion.pauseLiveUpdates],
/// [AppMotion.reduceMotionOverride], [MediaQuery.disableAnimations], and
/// `<= 5s` decorative caps (WCAG 2.2 SC 2.2.2 & Technique G11).
mixin PausableAnimationMixin<T extends StatefulWidget> on State<T> {
  final List<_PausableEntry> _pausableEntries = <_PausableEntry>[];

  /// Registers [controller] so it automatically pauses/resumes with
  /// [AppMotion.pauseLiveUpdates] and [AppMotion.reduceMotionOverride].
  void registerPausableAnimation(
    AnimationController controller, {
    PausableAnimationMode mode = PausableAnimationMode.repeat,
    bool Function()? shouldRun,
  }) {
    _pausableEntries.add(
      _PausableEntry(controller: controller, mode: mode, shouldRun: shouldRun),
    );
  }

  /// Re-evaluates all registered controllers against global motion preferences
  /// and each controller's optional `shouldRun` predicate.
  void syncPausableAnimations() {
    if (!mounted) return;
    final globalPaused = AppMotion.shouldPauseContinuous(context);
    for (final entry in _pausableEntries) {
      final allowed = !globalPaused && (entry.shouldRun?.call() ?? true);
      if (!allowed) {
        if (entry.controller.isAnimating) {
          entry.controller.stop(canceled: false);
        }
        if (entry.mode == PausableAnimationMode.oneShotCapped) {
          entry.playedOnce = true;
        }
        continue;
      }
      switch (entry.mode) {
        case PausableAnimationMode.repeat:
          if (!entry.controller.isAnimating) {
            entry.controller.repeat();
          }
        case PausableAnimationMode.repeatReverse:
          if (!entry.controller.isAnimating) {
            entry.controller.repeat(reverse: true);
          }
        case PausableAnimationMode.oneShotCapped:
          if (!entry.playedOnce && !entry.controller.isAnimating) {
            final d = entry.controller.duration;
            if (d != null && d > const Duration(seconds: 5)) {
              entry.controller.duration = const Duration(milliseconds: 4500);
            }
            entry.playedOnce = true;
            entry.controller.forward(from: 0.0);
          }
      }
    }
  }

  @override
  void initState() {
    super.initState();
    AppMotion.pauseLiveUpdates.addListener(syncPausableAnimations);
    AppMotion.reduceMotionOverride.addListener(syncPausableAnimations);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    syncPausableAnimations();
  }

  @override
  void dispose() {
    AppMotion.pauseLiveUpdates.removeListener(syncPausableAnimations);
    AppMotion.reduceMotionOverride.removeListener(syncPausableAnimations);
    _pausableEntries.clear();
    super.dispose();
  }
}

/// System-wide scroll behavior providing fluid iOS-like momentum and bounce
/// on all platforms (Android, iOS, desktop), eliminating rigid clamping and glowing arcs.
class CyraScrollBehavior extends MaterialScrollBehavior {
  const CyraScrollBehavior();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) {
    return const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics());
  }

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    return child;
  }
}
