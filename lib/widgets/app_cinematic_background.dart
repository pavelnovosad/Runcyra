import 'package:flutter/material.dart';
import '../services/haptic_service.dart';
import '../theme/app_theme.dart';
import 'cyra/cyra_focusable_tap.dart';
import 'cyra/cyra_landmark_scope.dart';
import 'cyra/cyra_refresh_scope.dart';
import 'cyra/cyra_route_title.dart';

enum AppBackgroundVariant {
  profile,
  training,
  nutrition,
  athletics,
  command,
  game,
  map,
  wellness,
  social,
  recovery,
  race,
  biometric,
  neural,
  cardio,
  energy,
  arena,
  gear,
  onboarding,
  stats,
}

class AppTopChromeVeil extends StatelessWidget {
  const AppTopChromeVeil({super.key, this.tint = Colors.white});

  final Color tint;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.94),
        border: Border(
          bottom: BorderSide(
            color: Colors.black.withValues(alpha: 0.08),
            width: 0.5,
          ),
        ),
      ),
      child: const SizedBox.expand(),
    );
  }
}

class AppSectionScaffold extends StatelessWidget {
  const AppSectionScaffold({
    super.key,
    required this.variant,
    required this.body,
    this.title,
    this.routeTitle,
    this.actions,
    this.floatingActionButton,
    this.extendBodyBehindAppBar = false,
    this.overlayStrength = 1,
    this.appBarBottom,
    this.show3DEffects = true,
    this.hueShift = 0.0,
    this.onRefresh,
  });

  final AppBackgroundVariant variant;
  final Widget body;
  final Widget? title;
  final String? routeTitle;
  final List<Widget>? actions;
  final Widget? floatingActionButton;
  final bool extendBodyBehindAppBar;
  final double overlayStrength;
  final PreferredSizeWidget? appBarBottom;
  final bool show3DEffects;
  final double hueShift;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final bool showAppBar =
        title != null || actions != null || appBarBottom != null;
    final List<Widget>? effectiveActions = showAppBar && onRefresh != null
        ? <Widget>[
            CyraRefreshButton(onRefresh: onRefresh!, compact: true),
            ...?actions,
          ]
        : actions;
    final scaffold = CyraRefreshScope(
      onRefresh: onRefresh,
      child: Scaffold(
        backgroundColor: AppTheme.shellBackground,
        extendBodyBehindAppBar: extendBodyBehindAppBar,
        appBar: !showAppBar
            ? null
            : AppBar(
                backgroundColor: Colors.transparent,
                foregroundColor: AppTheme.shellText,
                elevation: 0,
                scrolledUnderElevation: 0,
                flexibleSpace: const AppTopChromeVeil(),
                leading: Navigator.canPop(context)
                    ? Center(
                        child: CyraFocusableTap(
                          semanticLabel: 'Back',
                          excludeSemantics: true,
                          onTap: () {
                            HapticService.selection();
                            Navigator.of(context).pop();
                          },
                          borderRadius: BorderRadius.circular(22),
                          child: Container(
                            width: 44,
                            height: 44,
                            alignment: Alignment.center,
                            child: Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.black.withValues(alpha: 0.07),
                                  width: 0.8,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.06),
                                    blurRadius: 8,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: const Icon(
                                Icons.arrow_back_ios_new_rounded,
                                color: Color(0xFF1C1C1E),
                                size: 16,
                              ),
                            ),
                          ),
                        ),
                      )
                    : null,
                title: title != null
                    ? Semantics(header: true, headingLevel: 1, child: title!)
                    : null,
                actions: effectiveActions,
                bottom: appBarBottom,
              ),
        body: ColoredBox(
          color: const Color(0xFFF2F2F7),
          child: CyraMainLandmark(
            label: 'Main content',
            child: RepaintBoundary(child: body),
          ),
        ),
        floatingActionButton: floatingActionButton,
      ),
    );
    String? extractTitleText(Widget? widget) {
      return switch (widget) {
        final Text t => t.data?.trim(),
        final Semantics s => extractTitleText(s.child),
        final Flex f =>
          f.children
              .map(extractTitleText)
              .firstWhere((v) => v != null && v.isNotEmpty, orElse: () => null),
        final Padding p => extractTitleText(p.child),
        final Align a => extractTitleText(a.child),
        final Flexible f => extractTitleText(f.child),
        _ => null,
      };
    }

    final String? rawTitle = (routeTitle?.trim().isNotEmpty == true)
        ? routeTitle!.trim()
        : extractTitleText(title);
    if (rawTitle != null &&
        rawTitle.isNotEmpty &&
        !CyraMainLandmarkScope.hasAncestorMain(context) &&
        context.findAncestorWidgetOfExactType<CyraRouteTitle>() == null) {
      return CyraRouteTitle(
        title: rawTitle,
        scopesRoute: false,
        child: scaffold,
      );
    }
    return scaffold;
  }
}
