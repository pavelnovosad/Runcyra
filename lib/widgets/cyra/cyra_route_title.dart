import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme/app_theme.dart';

/// Synchronizes pushed route [RouteSettings.name] values to the OS/browser
/// task switcher title and exposes [activeTitle] for root [Title] widgets.
class CyraRouteTitleObserver extends NavigatorObserver {
  CyraRouteTitleObserver._();

  static final CyraRouteTitleObserver instance = CyraRouteTitleObserver._();

  final ValueNotifier<String> activeTitle = ValueNotifier<String>('RunCyra');
  String? _lastTabTitle;

  static String _stripBrandSuffix(String raw) {
    var value = raw.trim();
    value = value.replaceFirst(
      RegExp(r'^Runcyra\s+[—\-]\s+', caseSensitive: false),
      '',
    );
    while (RegExp(
      r'\s+[—\-]\s+RunCyra$',
      caseSensitive: false,
    ).hasMatch(value)) {
      value = value
          .replaceFirst(
            RegExp(r'\s+[—\-]\s+RunCyra$', caseSensitive: false),
            '',
          )
          .trim();
    }
    return value.isEmpty ? 'RunCyra' : value;
  }

  static String formatBrandLabel(String raw) {
    final cleaned = _stripBrandSuffix(raw);
    return cleaned.toLowerCase() == 'runcyra'
        ? 'RunCyra'
        : '$cleaned — RunCyra';
  }

  void setActiveTabTitle(String title) {
    final formatted = _stripBrandSuffix(title);
    _lastTabTitle = formatted.toLowerCase() == 'runcyra' ? null : formatted;
    if (activeTitle.value != formatted) {
      activeTitle.value = formatted;
    }
    SystemChrome.setApplicationSwitcherDescription(
      ApplicationSwitcherDescription(
        label: formatBrandLabel(formatted),
        primaryColor: AppTheme.shellText.toARGB32(),
      ),
    );
  }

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
    if (route == null || route is! PageRoute) return;
    final rawName = route.settings.name?.trim();
    final isRootRoute =
        rawName == null ||
        rawName.isEmpty ||
        rawName == '/' ||
        rawName == '/home' ||
        rawName == '/main';
    final formatted = isRootRoute && _lastTabTitle != null
        ? _lastTabTitle!
        : formatRouteName(rawName);
    if (activeTitle.value != formatted) {
      activeTitle.value = formatted;
    }
    SystemChrome.setApplicationSwitcherDescription(
      ApplicationSwitcherDescription(
        label: formatBrandLabel(formatted),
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
    if (route is PageRoute && previousRoute is PageRoute) {
      _syncFrom(previousRoute);
    }
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute);
    if (newRoute is PageRoute) {
      _syncFrom(newRoute);
    }
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didRemove(route, previousRoute);
    if (route is PageRoute && previousRoute is PageRoute) {
      _syncFrom(previousRoute);
    }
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
    final trimmed = CyraRouteTitleObserver._stripBrandSuffix(title);
    if (title.trim().isEmpty) return child;
    if (context.findAncestorWidgetOfExactType<CyraRouteTitle>() != null) {
      return child;
    }
    return Title(
      title: CyraRouteTitleObserver.formatBrandLabel(trimmed),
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

/// Convenience [CupertinoPageRoute] that attaches [RouteSettings.name] and
/// wraps the destination screen in [CyraRouteTitle].
CupertinoPageRoute<T> cyraCupertinoPageRoute<T>({
  required String routeName,
  required String title,
  required WidgetBuilder builder,
  bool fullscreenDialog = false,
  bool maintainState = true,
  Object? arguments,
}) {
  return CupertinoPageRoute<T>(
    settings: RouteSettings(name: routeName, arguments: arguments),
    fullscreenDialog: fullscreenDialog,
    maintainState: maintainState,
    builder: (context) => CyraRouteTitle(title: title, child: builder(context)),
  );
}

/// Convenience [PageRouteBuilder] that attaches [RouteSettings.name] and wraps
/// the destination screen in [CyraRouteTitle].
PageRouteBuilder<T> cyraTransitionPageRoute<T>({
  required String routeName,
  required String title,
  required RoutePageBuilder pageBuilder,
  RouteTransitionsBuilder? transitionsBuilder,
  Duration transitionDuration = const Duration(milliseconds: 300),
  Duration reverseTransitionDuration = const Duration(milliseconds: 300),
  bool opaque = true,
  bool barrierDismissible = false,
  Color? barrierColor,
  String? barrierLabel,
  bool maintainState = true,
  bool fullscreenDialog = false,
  Object? arguments,
}) {
  return PageRouteBuilder<T>(
    settings: RouteSettings(name: routeName, arguments: arguments),
    pageBuilder: (context, animation, secondaryAnimation) => CyraRouteTitle(
      title: title,
      child: pageBuilder(context, animation, secondaryAnimation),
    ),
    transitionsBuilder: transitionsBuilder ?? (_, _, _, child) => child,
    transitionDuration: transitionDuration,
    reverseTransitionDuration: reverseTransitionDuration,
    opaque: opaque,
    barrierDismissible: barrierDismissible,
    barrierColor: barrierColor,
    barrierLabel: barrierLabel,
    maintainState: maintainState,
    fullscreenDialog: fullscreenDialog,
  );
}
