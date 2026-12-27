import 'package:flutter/widgets.dart';

import '../../services/accessibility_announcer.dart';

/// Layout-agnostic accessibility wrapper for custom numeric stepper controls
/// (WCAG 2.2 SC 4.1.2 Name, Role, Value & SC 4.1.3 Status Messages).
///
/// Wraps [child] in an adjustable [Semantics] node exposing [label],
/// [valueText], optional [increasedValueText]/[decreasedValueText], and
/// [onIncrease]/[onDecrease] callbacks without changing visual layout.
///
/// When [announceOnChange] is true, speaks value updates politely through
/// [AccessibilityAnnouncer.announce] strictly when [valueText] changes while
/// mounted (never on initial build or unrelated rebuilds).
class AccessibleStepperScope extends StatefulWidget {
  const AccessibleStepperScope({
    super.key,
    required this.label,
    required this.valueText,
    this.increasedValueText,
    this.decreasedValueText,
    this.onIncrease,
    this.onDecrease,
    this.announceOnChange = true,
    required this.child,
  });

  final String label;
  final String valueText;
  final String? increasedValueText;
  final String? decreasedValueText;
  final VoidCallback? onIncrease;
  final VoidCallback? onDecrease;
  final bool announceOnChange;
  final Widget child;

  @override
  State<AccessibleStepperScope> createState() => _AccessibleStepperScopeState();
}

class _AccessibleStepperScopeState extends State<AccessibleStepperScope> {
  @override
  void didUpdateWidget(covariant AccessibleStepperScope oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.announceOnChange &&
        oldWidget.valueText != widget.valueText &&
        mounted) {
      AccessibilityAnnouncer.announce(
        context,
        '${widget.label}: ${widget.valueText}',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: widget.label,
      value: widget.valueText,
      increasedValue: widget.increasedValueText,
      decreasedValue: widget.decreasedValueText,
      onIncrease: widget.onIncrease,
      onDecrease: widget.onDecrease,
      child: widget.child,
    );
  }
}
