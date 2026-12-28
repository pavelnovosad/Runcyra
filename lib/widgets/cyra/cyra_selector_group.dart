import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

/// Inherited scope published by [CyraSelectorGroup] and [SliverCyraSelectorGroup]
/// so descendant [CyraFocusableTap] controls automatically inherit group role
/// (`radioGroup` / `tabBar`) and mutual-exclusion semantics (WCAG 2.2 SC 1.3.1,
/// SC 4.1.2).
class CyraSelectorGroupScope extends InheritedWidget {
  const CyraSelectorGroupScope({
    super.key,
    required this.role,
    required super.child,
  });

  final SemanticsRole role;

  static CyraSelectorGroupScope? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CyraSelectorGroupScope>();

  @override
  bool updateShouldNotify(covariant CyraSelectorGroupScope oldWidget) =>
      oldWidget.role != role;
}

/// Accessible container for mutually exclusive single-select controls.
///
/// Place [CyraSelectorGroup.radio] or [CyraSelectorGroup.tabBar] *outside* a
/// `Row`/`Wrap`/`Column` so `Expanded` children remain direct `Flex` children.
class CyraSelectorGroup extends StatelessWidget {
  const CyraSelectorGroup.radio({
    super.key,
    this.semanticLabel,
    required this.child,
  }) : role = SemanticsRole.radioGroup;

  const CyraSelectorGroup.tabBar({
    super.key,
    this.semanticLabel,
    required this.child,
  }) : role = SemanticsRole.tabBar;

  final SemanticsRole role;
  final String? semanticLabel;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      role: role,
      container: true,
      explicitChildNodes: true,
      label: semanticLabel,
      child: CyraSelectorGroupScope(role: role, child: child),
    );
  }
}

/// Sliver variant of [CyraSelectorGroup].
class SliverCyraSelectorGroup extends StatelessWidget {
  const SliverCyraSelectorGroup.radio({
    super.key,
    this.semanticLabel,
    required this.sliver,
  }) : role = SemanticsRole.radioGroup;

  const SliverCyraSelectorGroup.tabBar({
    super.key,
    this.semanticLabel,
    required this.sliver,
  }) : role = SemanticsRole.tabBar;

  final SemanticsRole role;
  final String? semanticLabel;
  final Widget sliver;

  @override
  Widget build(BuildContext context) {
    return SliverSemantics(
      role: role,
      container: true,
      explicitChildNodes: true,
      label: semanticLabel,
      sliver: CyraSelectorGroupScope(role: role, child: sliver),
    );
  }
}
