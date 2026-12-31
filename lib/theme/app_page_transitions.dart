import 'package:flutter/material.dart';

import 'app_motion.dart';

/// One cinematic page transition used across platforms so navigation feels
/// consistent: the incoming page fades in while rising slightly and settling
/// from a hair below full scale; the outgoing page dims and recedes behind it.
///
/// Honours reduced-motion: when the user/platform asks to minimise animation we
/// return the child directly (instant cut, no movement).
class CyraPageTransitionsBuilder extends PageTransitionsBuilder {
  const CyraPageTransitionsBuilder();

  @override
  Duration get transitionDuration => const Duration(milliseconds: 420);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 300);

  static final Animatable<double> _enterFade = CurveTween(
    curve: const Interval(0.0, 0.6, curve: Curves.easeOut),
  );
  static final Animatable<Offset> _enterSlide = Tween<Offset>(
    begin: const Offset(0, 0.035),
    end: Offset.zero,
  ).chain(CurveTween(curve: AppMotion.emphasizedDecelerate));
  static final Animatable<double> _enterScale = Tween<double>(
    begin: 0.975,
    end: 1.0,
  ).chain(CurveTween(curve: AppMotion.emphasizedDecelerate));

  static final Animatable<double> _exitScale = Tween<double>(
    begin: 1.0,
    end: 0.965,
  ).chain(CurveTween(curve: AppMotion.standard));
  static final Animatable<double> _exitDim = Tween<double>(
    begin: 0.0,
    end: 0.35,
  ).chain(CurveTween(curve: AppMotion.standard));

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (AppMotion.reduced(context)) return child;

    // Outgoing page: recede and dim (depth cue), without moving sideways so the
    // incoming page clearly reads as "on top". The tree shape stays identical
    // for every frame so the page's State is never torn down.
    final Widget receding = ScaleTransition(
      scale: _exitScale.animate(secondaryAnimation),
      child: Stack(
        fit: StackFit.passthrough,
        children: <Widget>[
          child,
          Positioned.fill(
            child: IgnorePointer(
              child: FadeTransition(
                opacity: _exitDim.animate(secondaryAnimation),
                child: const ColoredBox(color: Colors.black),
              ),
            ),
          ),
        ],
      ),
    );

    // Incoming page: fade quickly, rise and settle into place.
    return FadeTransition(
      opacity: _enterFade.animate(animation),
      child: SlideTransition(
        position: _enterSlide.animate(animation),
        child: ScaleTransition(
          scale: _enterScale.animate(animation),
          child: receding,
        ),
      ),
    );
  }
}

/// iOS keeps the native Cupertino slide because it is the only builder that
/// provides the interactive edge swipe-back gesture. Replacing it with a custom
/// transition silently removes "swipe from the left edge to go back", which is
/// the single most-used navigation gesture on iPhone.
class _CyraCupertinoTransitionsBuilder extends PageTransitionsBuilder {
  const _CyraCupertinoTransitionsBuilder();

  // TODO(sdk-upgrade): Flutter 3.50+ moves CupertinoPageTransitionsBuilder to
  // package:flutter/cupertino.dart; keep using material.dart export while CI is
  // pinned to Flutter 3.41.6 (where cupertino.dart does not export it).
  static const CupertinoPageTransitionsBuilder _native =
      CupertinoPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (AppMotion.reduced(context)) return child;
    return _native.buildTransitions<T>(
      route,
      context,
      animation,
      secondaryAnimation,
      child,
    );
  }
}

/// Page transitions theme: native predictive back on Android, native swipe-back on iOS,
/// and cinematic [CyraPageTransitionsBuilder] on desktop/web platforms.
const PageTransitionsTheme cyraPageTransitionsTheme = PageTransitionsTheme(
  builders: <TargetPlatform, PageTransitionsBuilder>{
    TargetPlatform.android: PredictiveBackPageTransitionsBuilder(),
    TargetPlatform.iOS: _CyraCupertinoTransitionsBuilder(),
    TargetPlatform.macOS: CyraPageTransitionsBuilder(),
    TargetPlatform.windows: CyraPageTransitionsBuilder(),
    TargetPlatform.linux: CyraPageTransitionsBuilder(),
    TargetPlatform.fuchsia: CyraPageTransitionsBuilder(),
  },
);
