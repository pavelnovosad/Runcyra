import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

/// Marks that an ancestor in the widget tree already provides a
/// [SemanticsRole.main] landmark.
///
/// Flutter 3.41+ validates that a `main` landmark is never nested inside
/// another landmark role (`main`, `navigation`, `complementary`,
/// `contentInfo`, or `region`). [CyraMainLandmark] consults this scope so
/// standalone pushed routes expose `main` while screens embedded inside
/// `MainShell` avoid triggering a nested-landmark `FlutterError`.
class CyraMainLandmarkScope extends InheritedWidget {
  const CyraMainLandmarkScope({super.key, required super.child});

  static bool hasAncestorMain(BuildContext context) {
    return context
            .dependOnInheritedWidgetOfExactType<CyraMainLandmarkScope>() !=
        null;
  }

  @override
  bool updateShouldNotify(CyraMainLandmarkScope oldWidget) => false;
}

/// Exposes a top-level [SemanticsRole.main] landmark unless an ancestor
/// [CyraMainLandmarkScope] is already present.
class CyraMainLandmark extends StatelessWidget {
  const CyraMainLandmark({
    super.key,
    required this.child,
    this.label = 'Main content',
  });

  final Widget child;
  final String label;

  @override
  Widget build(BuildContext context) {
    if (CyraMainLandmarkScope.hasAncestorMain(context)) {
      return child;
    }
    return CyraMainLandmarkScope(
      child: Semantics(
        role: SemanticsRole.main,
        container: true,
        explicitChildNodes: true,
        label: label,
        child: child,
      ),
    );
  }
}
