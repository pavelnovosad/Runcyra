import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Keyboard-focusable wrapper for custom tap targets across RunCyra.
/// Supports Tab traversal, Enter/Space via [ActivateIntent], Semantics button
/// metadata, and a 2.0px #007AFF focus outline per WCAG 2.2 SC 2.1.1 & 2.4.7.
class CyraFocusableTap extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final String? semanticLabel;
  final BorderRadius borderRadius;
  final HitTestBehavior behavior;

  const CyraFocusableTap({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.semanticLabel,
    this.borderRadius = const BorderRadius.all(Radius.circular(14)),
    this.behavior = HitTestBehavior.opaque,
  });

  @override
  State<CyraFocusableTap> createState() => _CyraFocusableTapState();
}

class _CyraFocusableTapState extends State<CyraFocusableTap> {
  bool _focused = false;
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null || widget.onLongPress != null;
    final body = GestureDetector(
      behavior: widget.behavior,
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: widget.borderRadius,
          border: _focused
              ? Border.all(color: const Color(0xFF007AFF), width: 2.0)
              : (_hovered && enabled
                    ? Border.all(
                        color: const Color(0xFF007AFF).withValues(alpha: 0.25),
                        width: 1.0,
                      )
                    : null),
        ),
        child: widget.child,
      ),
    );

    if (!enabled) {
      return body;
    }

    return Semantics(
      button: true,
      enabled: true,
      label: widget.semanticLabel,
      child: FocusableActionDetector(
        onShowFocusHighlight: (focused) {
          if (_focused != focused) setState(() => _focused = focused);
        },
        onShowHoverHighlight: (hovered) {
          if (_hovered != hovered) setState(() => _hovered = hovered);
        },
        mouseCursor: SystemMouseCursors.click,
        shortcuts: const <ShortcutActivator, Intent>{
          SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
        },
        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              widget.onTap?.call();
              return null;
            },
          ),
        },
        child: body,
      ),
    );
  }
}
