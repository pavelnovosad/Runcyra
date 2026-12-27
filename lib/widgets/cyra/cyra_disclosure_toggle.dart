import 'package:flutter/material.dart';

import 'cyra_focusable_tap.dart';

/// Accessibility wrapper for disclosure (show/hide, expand/collapse) triggers.
///
/// Enforces a required [isExpanded] boolean so disclosure controls always
/// publish `SemanticsFlag.hasExpandedState` and `SemanticsFlag.isExpanded`
/// (WCAG 2.2 SC 4.1.2, WAI-ARIA APG Disclosure Pattern).
///
/// Use the default constructor when wrapping Material buttons (`IconButton`,
/// `TextButton`), which already supply button semantics and tooltips — it does
/// **not** set `container: true` or `button: true` so the semantic node merges
/// cleanly without duplicate buttons.
///
/// Use [CyraDisclosureToggle.focusable] for custom tap targets that need the
/// standard 2.0px focus ring, 24x24 minimum hit area, and keyboard activation
/// provided by [CyraFocusableTap].
class CyraDisclosureToggle extends StatelessWidget {
  const CyraDisclosureToggle({
    super.key,
    required this.isExpanded,
    required this.child,
    this.semanticLabel,
    this.excludeSemantics = false,
  }) : _onTap = null,
       _focusable = false;

  const CyraDisclosureToggle.focusable({
    super.key,
    required this.isExpanded,
    required VoidCallback onTap,
    required this.child,
    this.semanticLabel,
    this.excludeSemantics = false,
  }) : _onTap = onTap,
       _focusable = true;

  final bool isExpanded;
  final Widget child;
  final String? semanticLabel;
  final bool excludeSemantics;
  final VoidCallback? _onTap;
  final bool _focusable;

  @override
  Widget build(BuildContext context) {
    if (_focusable) {
      return CyraFocusableTap(
        onTap: _onTap,
        expanded: isExpanded,
        semanticLabel: semanticLabel,
        excludeSemantics: excludeSemantics,
        child: child,
      );
    }
    return Semantics(
      expanded: isExpanded,
      label: semanticLabel,
      excludeSemantics: excludeSemantics,
      child: child,
    );
  }
}
