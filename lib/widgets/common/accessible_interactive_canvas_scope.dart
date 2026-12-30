import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../services/accessibility_announcer.dart';

/// Unified keyboard, focus-ring, and assistive-technology semantics wrapper for
/// single-focus interactive custom canvases (`CustomPaint`, `InteractiveViewer`,
/// or gesture-driven arenas).
///
/// Mirrors [AccessibleStepperScope] and [AccessibleSpatialPickerScope] while
/// guaranteeing that `Semantics.onTap`, `onIncrease`, and `onDecrease` invoke
/// the exact same handlers as keyboard [ActivateIntent] and
/// [DirectionalFocusIntent] (WCAG 2.2 SC 4.1.2 & SC 1.3.1).
///
/// The wrapped [child] has its inner semantics excluded via
/// [excludeSemantics: true] so raw pointer `GestureDetector` widgets cannot
/// leak conflicting button nodes or fallback center-point taps. Do NOT place
/// peer interactive buttons/overlays inside [child]; render them as siblings
/// in an enclosing [Stack].
class AccessibleInteractiveCanvasScope extends StatefulWidget {
  const AccessibleInteractiveCanvasScope({
    super.key,
    required this.label,
    this.value,
    this.increasedValue,
    this.decreasedValue,
    this.hint,
    this.onActivate,
    this.onNext,
    this.onPrevious,
    this.enabled = true,
    this.announceOnValueChange = true,
    this.borderRadius = 18.0,
    this.focusColor = const Color(0xFF0055CC),
    this.secondaryFocusColor,
    this.focusWidth = 2.5,
    this.includeVerticalArrows = false,
    required this.child,
  });

  final String label;
  final String? value;
  final String? increasedValue;
  final String? decreasedValue;
  final String? hint;
  final VoidCallback? onActivate;
  final VoidCallback? onNext;
  final VoidCallback? onPrevious;
  final bool enabled;
  final bool announceOnValueChange;
  final double borderRadius;
  final Color focusColor;
  final Color? secondaryFocusColor;
  final double focusWidth;
  final bool includeVerticalArrows;
  final Widget child;

  @override
  State<AccessibleInteractiveCanvasScope> createState() =>
      _AccessibleInteractiveCanvasScopeState();
}

class _AccessibleInteractiveCanvasScopeState
    extends State<AccessibleInteractiveCanvasScope> {
  bool _focused = false;

  @override
  void didUpdateWidget(covariant AccessibleInteractiveCanvasScope oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextValue = widget.value;
    if (widget.announceOnValueChange &&
        widget.enabled &&
        nextValue != null &&
        nextValue.isNotEmpty &&
        oldWidget.value != nextValue &&
        mounted) {
      AccessibilityAnnouncer.announce(context, nextValue);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) {
      return ExcludeSemantics(child: widget.child);
    }

    final shortcuts = <ShortcutActivator, Intent>{
      if (widget.onActivate != null) ...const <ShortcutActivator, Intent>{
        SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
        SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
      },
      if (widget.onPrevious != null)
        const SingleActivator(LogicalKeyboardKey.arrowLeft):
            const DirectionalFocusIntent(TraversalDirection.left),
      if (widget.onNext != null)
        const SingleActivator(LogicalKeyboardKey.arrowRight):
            const DirectionalFocusIntent(TraversalDirection.right),
      if (widget.includeVerticalArrows && widget.onPrevious != null)
        const SingleActivator(LogicalKeyboardKey.arrowUp):
            const DirectionalFocusIntent(TraversalDirection.up),
      if (widget.includeVerticalArrows && widget.onNext != null)
        const SingleActivator(LogicalKeyboardKey.arrowDown):
            const DirectionalFocusIntent(TraversalDirection.down),
    };

    final actions = <Type, Action<Intent>>{
      if (widget.onActivate != null)
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) {
            widget.onActivate!();
            return null;
          },
        ),
      if (widget.onNext != null || widget.onPrevious != null)
        DirectionalFocusIntent: CallbackAction<DirectionalFocusIntent>(
          onInvoke: (intent) {
            final isForward =
                intent.direction == TraversalDirection.right ||
                intent.direction == TraversalDirection.down;
            if (isForward) {
              widget.onNext?.call();
            } else {
              widget.onPrevious?.call();
            }
            return null;
          },
        ),
    };

    Widget body = widget.child;
    if (_focused) {
      if (widget.secondaryFocusColor != null) {
        body = DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.borderRadius),
            border: Border.all(
              color: widget.focusColor,
              width: widget.focusWidth,
            ),
          ),
          child: Padding(
            padding: EdgeInsets.all(widget.focusWidth),
            child: DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(
                  (widget.borderRadius - widget.focusWidth).clamp(
                    0.0,
                    double.infinity,
                  ),
                ),
                border: Border.all(
                  color: widget.secondaryFocusColor!,
                  width: widget.focusWidth,
                ),
              ),
              child: body,
            ),
          ),
        );
      } else {
        body = DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.borderRadius),
            border: Border.all(
              color: widget.focusColor,
              width: widget.focusWidth,
            ),
          ),
          child: body,
        );
      }
    }

    return FocusableActionDetector(
      onShowFocusHighlight: (focused) {
        if (_focused != focused && mounted) {
          setState(() => _focused = focused);
        }
      },
      shortcuts: shortcuts,
      actions: actions,
      child: Semantics(
        container: true,
        button: widget.onActivate != null,
        excludeSemantics: true,
        label: widget.label,
        value: widget.value,
        increasedValue: widget.onNext != null
            ? (widget.increasedValue ??
                  (widget.value != null && widget.value!.isNotEmpty
                      ? widget.value
                      : null))
            : null,
        decreasedValue: widget.onPrevious != null
            ? (widget.decreasedValue ??
                  (widget.value != null && widget.value!.isNotEmpty
                      ? widget.value
                      : null))
            : null,
        hint: widget.hint,
        onTap: widget.onActivate,
        onIncrease: widget.onNext,
        onDecrease: widget.onPrevious,
        child: body,
      ),
    );
  }
}
