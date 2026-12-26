import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

/// Wraps a pushed route's root widget with OS/browser [Title] metadata and
/// route-naming semantics (`namesRoute` + `scopesRoute`) for screen readers.
class CyraRouteTitle extends StatelessWidget {
  const CyraRouteTitle({
    super.key,
    required this.title,
    required this.child,
    this.scopesRoute = true,
  });

  final String title;
  final Widget child;
  final bool scopesRoute;

  @override
  Widget build(BuildContext context) {
    final trimmed = title.trim();
    if (trimmed.isEmpty) return child;
    return Title(
      title: '$trimmed — RunCyra',
      color: AppTheme.shellText,
      child: Semantics(
        namesRoute: true,
        scopesRoute: scopesRoute,
        explicitChildNodes: true,
        label: trimmed,
        child: child,
      ),
    );
  }
}

/// Convenience [MaterialPageRoute] that attaches [RouteSettings.name] and wraps
/// the destination screen in [CyraRouteTitle].
MaterialPageRoute<T> cyraPageRoute<T>({
  required String routeName,
  required String title,
  required WidgetBuilder builder,
  bool fullscreenDialog = false,
  bool maintainState = true,
  Object? arguments,
}) {
  return MaterialPageRoute<T>(
    settings: RouteSettings(name: routeName, arguments: arguments),
    fullscreenDialog: fullscreenDialog,
    maintainState: maintainState,
    builder: (context) => CyraRouteTitle(title: title, child: builder(context)),
  );
}
