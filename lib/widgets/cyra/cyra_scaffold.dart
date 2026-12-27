import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../app_cinematic_background.dart';
import 'cyra_focus_visibility_scope.dart';
import 'cyra_landmark_scope.dart';
import 'cyra_refresh_scope.dart';
import 'cyra_route_title.dart';

/// Standard screen scaffold for the whole app.
///
/// Wraps the body in a clean `#F2F2F7` light canvas and a translucent
/// glass app bar, so individual screens no longer hand-roll `Scaffold(appBar:
/// AppBar())` with a flat background. Drop-in replacement: pass a [title] (or a
/// custom [titleWidget]) and a [body].
class CyraScaffold extends StatelessWidget {
  const CyraScaffold({
    super.key,
    required this.variant,
    required this.body,
    this.title,
    this.routeTitle,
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
    this.onRefresh,
  });

  final AppBackgroundVariant variant;
  final Widget body;
  final String? title;
  final String? routeTitle;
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
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final bool showAppBar =
        title != null ||
        titleWidget != null ||
        actions != null ||
        bottom != null;

    final List<Widget>? effectiveActions = showAppBar && onRefresh != null
        ? <Widget>[
            CyraRefreshButton(onRefresh: onRefresh!, compact: true),
            ...?actions,
          ]
        : actions;

    final topObscured = showAppBar && extendBodyBehindAppBar
        ? kToolbarHeight +
              MediaQuery.paddingOf(context).top +
              (bottom?.preferredSize.height ?? 0)
        : 0.0;
    final scaffold = CyraRefreshScope(
      onRefresh: onRefresh,
      child: Scaffold(
        backgroundColor: AppTheme.shellBackground,
        extendBodyBehindAppBar: extendBodyBehindAppBar,
        resizeToAvoidBottomInset: resizeToAvoidBottomInset,
        appBar: showAppBar
            ? _GlassAppBar(
                title: title,
                titleWidget: titleWidget,
                actions: effectiveActions,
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
          child: SafeArea(
            top: safeAreaTop,
            child: CyraFocusVisibilityScope(
              topObscuredHeight: safeAreaTop ? 0.0 : topObscured,
              bottomObscuredHeight: floatingActionButton != null ? 88.0 : 0.0,
              child: CyraMainLandmark(
                label: title ?? 'Main content',
                child: body,
              ),
            ),
          ),
        ),
      ),
    );
    final resolvedTitle = (routeTitle ?? title)?.trim();
    if (resolvedTitle != null &&
        resolvedTitle.isNotEmpty &&
        !CyraMainLandmarkScope.hasAncestorMain(context) &&
        context.findAncestorWidgetOfExactType<CyraRouteTitle>() == null) {
      return CyraRouteTitle(
        title: resolvedTitle,
        scopesRoute: false,
        child: scaffold,
      );
    }
    return scaffold;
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
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.94),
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
        title: titleWidget != null
            ? Semantics(header: true, headingLevel: 1, child: titleWidget)
            : (title != null
                  ? Semantics(
                      header: true,
                      headingLevel: 1,
                      child: Text(title!),
                    )
                  : null),
        actions: actions,
        bottom: bottom,
      ),
    );
  }
}
