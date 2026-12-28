import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'modal_semantics_scope.dart';

/// Marks obscured background content inert while an in-tree [Stack] overlay is
/// active so keyboard focus, screen-reader traversal, and pointer events cannot
/// leak behind the overlay (WCAG 2.2 SC 2.4.3, SC 2.4.11).
class InertBackgroundScope extends StatelessWidget {
  const InertBackgroundScope({
    super.key,
    required this.inert,
    required this.child,
  });

  final bool inert;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ExcludeFocus(
      excluding: inert,
      child: ExcludeSemantics(
        excluding: inert,
        child: IgnorePointer(ignoring: inert, child: child),
      ),
    );
  }
}

/// Shared accessibility wrapper for in-tree `Stack` overlays (modal scrims,
/// loading blockers, and dismissible callout cards).
///
/// Composes:
/// - [BlockSemantics] (blocking underlying siblings when [isModal] is true)
/// - [ModalSemanticsScope] (`SemanticsRole.dialog`, `scopesRoute`, `namesRoute`)
///   for modal overlays, or a labeled semantic container for non-modal callouts
/// - [CallbackShortcuts] mapping [LogicalKeyboardKey.escape] to [onDismiss]
/// - [FocusScope] (`autofocus: true`) with [WidgetOrderTraversalPolicy]
/// - Safe capture/restoration of the previously focused node on dispose
class AccessibleInTreeOverlayScope extends StatefulWidget {
  const AccessibleInTreeOverlayScope({
    super.key,
    required this.semanticLabel,
    required this.child,
    this.active = true,
    this.onDismiss,
    this.isModal = true,
    this.trapFocus = true,
    this.restoreFocusOnDispose = true,
  });

  final String semanticLabel;
  final Widget child;
  final bool active;
  final VoidCallback? onDismiss;
  final bool isModal;
  final bool trapFocus;
  final bool restoreFocusOnDispose;

  @override
  State<AccessibleInTreeOverlayScope> createState() =>
      _AccessibleInTreeOverlayScopeState();
}

class _AccessibleInTreeOverlayScopeState
    extends State<AccessibleInTreeOverlayScope> {
  FocusNode? _previousFocus;

  @override
  void initState() {
    super.initState();
    if (widget.active) {
      _previousFocus = FocusManager.instance.primaryFocus;
    }
  }

  @override
  void didUpdateWidget(covariant AccessibleInTreeOverlayScope oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.active && widget.active) {
      _previousFocus = FocusManager.instance.primaryFocus;
    } else if (oldWidget.active && !widget.active) {
      _restorePreviousFocus();
    }
  }

  void _restorePreviousFocus() {
    final previous = _previousFocus;
    _previousFocus = null;
    if (widget.restoreFocusOnDispose &&
        previous != null &&
        previous.context != null &&
        previous.canRequestFocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (previous.context != null && previous.canRequestFocus) {
          previous.requestFocus();
        }
      });
    }
  }

  @override
  void dispose() {
    if (widget.active) {
      _restorePreviousFocus();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.active) {
      return InertBackgroundScope(inert: true, child: widget.child);
    }

    Widget content = FocusTraversalGroup(
      policy: WidgetOrderTraversalPolicy(),
      child: widget.child,
    );

    if (widget.trapFocus) {
      content = FocusScope(autofocus: true, child: content);
    }

    if (widget.onDismiss != null) {
      content = CallbackShortcuts(
        bindings: <ShortcutActivator, VoidCallback>{
          const SingleActivator(LogicalKeyboardKey.escape): widget.onDismiss!,
        },
        child: content,
      );
    }

    if (widget.isModal) {
      content = ModalSemanticsScope(
        label: widget.semanticLabel,
        child: content,
      );
    } else {
      content = Semantics(
        container: true,
        explicitChildNodes: true,
        label: widget.semanticLabel,
        child: content,
      );
    }

    return BlockSemantics(blocking: widget.isModal, child: content);
  }
}
