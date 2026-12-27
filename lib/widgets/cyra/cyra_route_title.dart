import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme/app_theme.dart';

/// Synchronizes pushed route [RouteSettings.name] values to the OS/browser
/// task switcher title and exposes [activeTitle] for root [Title] widgets.
class CyraRouteTitleObserver extends NavigatorObserver {
  CyraRouteTitleObserver._();

  static final CyraRouteTitleObserver instance = CyraRouteTitleObserver._();

  final ValueNotifier<String> activeTitle = ValueNotifier<String>('RunCyra');

  static String formatRouteName(String? rawName) {
    if (rawName == null) return 'RunCyra';
    final cleaned = rawName.trim().replaceAll(RegExp(r'^/+'), '');
    if (cleaned.isEmpty || cleaned == 'home' || cleaned == 'main') {
      return 'RunCyra';
    }
    final words = cleaned
        .split(RegExp(r'[/_\-]+'))
        .where((w) => w.isNotEmpty)
        .map((w) => '${w[0].toUpperCase()}${w.substring(1)}');
    final joined = words.join(' ');
    return joined.isEmpty ? 'RunCyra' : joined;
  }

  void _syncFrom(Route<dynamic>? route) {
    final formatted = formatRouteName(route?.settings.name);
    if (activeTitle.value != formatted) {
      activeTitle.value = formatted;
    }
    final label = formatted == 'RunCyra' ? 'RunCyra' : '$formatted — RunCyra';
    SystemChrome.setApplicationSwitcherDescription(
      ApplicationSwitcherDescription(
        label: label,
        primaryColor: AppTheme.shellText.toARGB32(),
      ),
    );
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPush(route, previousRoute);
    _syncFrom(route);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPop(route, previousRoute);
    _syncFrom(previousRoute);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute);
    _syncFrom(newRoute);
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didRemove(route, previousRoute);
    if (previousRoute != null) _syncFrom(previousRoute);
  }
}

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
