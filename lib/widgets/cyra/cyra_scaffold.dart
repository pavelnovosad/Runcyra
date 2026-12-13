import 'dart:ui';

import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../app_cinematic_background.dart';

/// Standard screen scaffold for the whole app.
///
/// Wraps the body in the shared [AppCinematicBackground] and a translucent
/// glass app bar, so individual screens no longer hand-roll `Scaffold(appBar:
/// AppBar())` with a flat background. Drop-in replacement: pass a [title] (or a
/// custom [titleWidget]) and a [body].
class CyraScaffold extends StatelessWidget {
  const CyraScaffold({
    super.key,
    required this.variant,
    required this.body,
    this.title,
    this.titleWidget,
    this.actions,
    this.leading,
    this.automaticallyImplyLeading = true,
    this.bottom,
    this.floatingActionButton,
    this.floatingActionButtonLocation,
    this.bottomNavigationBar,
    this.hueShift = 0.0,
    this.show3DEffects = true,
    this.overlayStrength = 1,
    this.safeAreaTop = false,
    this.extendBodyBehindAppBar = true,
    this.resizeToAvoidBottomInset,
  });

  final AppBackgroundVariant variant;
  final Widget body;
  final String? title;
  final Widget? titleWidget;
  final List<Widget>? actions;
  final Widget? leading;
  final bool automaticallyImplyLeading;
  final PreferredSizeWidget? bottom;
  final Widget? floatingActionButton;
  final FloatingActionButtonLocation? floatingActionButtonLocation;
  final Widget? bottomNavigationBar;
  final double hueShift;
  final bool show3DEffects;
  final double overlayStrength;
  final bool safeAreaTop;
  final bool extendBodyBehindAppBar;
  final bool? resizeToAvoidBottomInset;

  @override
  Widget build(BuildContext context) {
    final bool showAppBar =
        title != null ||
        titleWidget != null ||
        actions != null ||
        bottom != null;

    return Scaffold(
      backgroundColor: AppTheme.shellBackground,
      extendBodyBehindAppBar: extendBodyBehindAppBar,
      resizeToAvoidBottomInset: resizeToAvoidBottomInset,
      appBar: showAppBar
          ? _GlassAppBar(
              title: title,
              titleWidget: titleWidget,
              actions: actions,
              leading: leading,
              automaticallyImplyLeading: automaticallyImplyLeading,
              bottom: bottom,
            )
          : null,
      floatingActionButton: floatingActionButton,
      floatingActionButtonLocation: floatingActionButtonLocation,
      bottomNavigationBar: bottomNavigationBar,
      body: ColoredBox(
        color: AppTheme.shellBackground,
        child: SafeArea(top: safeAreaTop, child: body),
      ),
    );
  }
}

/// Translucent blurred app bar used by [CyraScaffold].
class _GlassAppBar extends StatelessWidget implements PreferredSizeWidget {
  const _GlassAppBar({
    this.title,
    this.titleWidget,
    this.actions,
    this.leading,
    this.automaticallyImplyLeading = true,
    this.bottom,
  });

  final String? title;
  final Widget? titleWidget;
  final List<Widget>? actions;
  final Widget? leading;
  final bool automaticallyImplyLeading;
  final PreferredSizeWidget? bottom;

  @override
  Size get preferredSize =>
      Size.fromHeight(kToolbarHeight + (bottom?.preferredSize.height ?? 0));

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.85),
            border: const Border(
              bottom: BorderSide(color: AppTheme.hairline, width: 0.6),
            ),
          ),
          child: AppBar(
            backgroundColor: Colors.transparent,
            foregroundColor: AppTheme.shellText,
            elevation: 0,
            scrolledUnderElevation: 0,
            automaticallyImplyLeading: automaticallyImplyLeading,
            leading: leading,
            title: titleWidget ?? (title != null ? Text(title!) : null),
            actions: actions,
            bottom: bottom,
          ),
        ),
      ),
    );
  }
}
