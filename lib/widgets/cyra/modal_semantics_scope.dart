import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

/// Establishes a named, scoped dialog route boundary for modal sheets,
/// dialogs, and context menus (WCAG 2.2 SC 4.1.2, 2.4.3, 1.3.1).
class ModalSemanticsScope extends StatelessWidget {
  const ModalSemanticsScope({
    super.key,
    required this.label,
    required this.child,
  });

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      explicitChildNodes: true,
      role: SemanticsRole.dialog,
      label: label,
      child: child,
    );
  }
}
