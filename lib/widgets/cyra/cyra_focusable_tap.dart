import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';

import 'cyra_selector_group.dart';

/// Joins non-empty semantic segments with `, `, trimming whitespace and
/// skipping adjacent duplicates for clean screen-reader cadence.
String cyraJoinSemanticParts(Iterable<String?> parts) {
  final cleaned = <String>[];
  for (final part in parts) {
    final trimmed = part?.trim() ?? '';
    if (trimmed.isEmpty) continue;
    if (cleaned.isNotEmpty && cleaned.last == trimmed) continue;
    cleaned.add(trimmed);
  }
  return cleaned.join(', ');
}

/// Intent fired when a keyboard user requests a control's secondary /
/// long-press action (e.g. `ContextMenu`, `Shift+F10`, or `Alt+Enter`).
class SecondaryActionIntent extends Intent {
  const SecondaryActionIntent();
}

/// Keyboard-focusable wrapper for custom tap targets across RunCyra.
/// Supports Tab traversal, Enter/Space via [ActivateIntent], Semantics button
/// metadata, and a high-contrast 2.0px #1476FF focus ring (`AppTheme.focusRingColor`)
/// with a contrasting white halo per WCAG 2.2 SC 2.1.1, 2.4.7 & 1.4.11.
class CyraFocusableTap extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onActivate;
  final VoidCallback? onDoubleTap;
  final VoidCallback? onLongPress;
  final GestureTapDownCallback? onTapDown;
  final GestureTapUpCallback? onTapUp;
  final GestureTapCancelCallback? onTapCancel;
  final String? semanticLabel;

  /// Optional status announcement (e.g. "Sending" or "Loading") rendered as
  /// a sibling live-region outside [ExcludeSemantics] so assistive tech hears
  /// async progress even while [semanticLabel] auto-excludes child text.
  final String? liveStatusLabel;
  final bool? selected;
  final bool? checked;
  final bool? toggled;
  final bool? expanded;
  final bool excludeSemantics;
  final bool inMutuallyExclusiveGroup;
  final SemanticsRole? semanticRole;
  final BorderRadius borderRadius;
  final ShapeBorder? customBorder;
  final HitTestBehavior behavior;
  final bool useMaterialInk;
  final Color? splashColor;
  final Color? highlightColor;
  final Color? hoverColor;
  final bool exposeDisabledSemantics;
  final bool enforceMinTargetSize;
  final bool expand;

  const CyraFocusableTap({
    super.key,
    required this.child,
    this.onTap,
    this.onActivate,
    this.onDoubleTap,
    this.onLongPress,
    this.onTapDown,
    this.onTapUp,
    this.onTapCancel,
    this.semanticLabel,
    this.liveStatusLabel,
    this.selected,
    this.checked,
    this.toggled,
    this.expanded,
    this.excludeSemantics = false,
    this.inMutuallyExclusiveGroup = false,
    this.semanticRole,
    this.borderRadius = const BorderRadius.all(Radius.circular(14)),
    this.customBorder,
    this.behavior = HitTestBehavior.opaque,
    this.useMaterialInk = false,
    this.splashColor,
    this.highlightColor,
    this.hoverColor,
    this.exposeDisabledSemantics = false,
    this.enforceMinTargetSize = true,
    this.expand = false,
  });

  @override
  State<CyraFocusableTap> createState() => _CyraFocusableTapState();
}

class _CyraFocusableTapState extends State<CyraFocusableTap> {
  bool _focused = false;
  bool _hovered = false;

  void _handleActivate() {
    if (widget.onActivate != null) {
      widget.onActivate!();
      return;
    }
    if (widget.onTap != null) {
      widget.onTap!();
      return;
    }
    if (widget.onTapUp != null || widget.onTapDown != null) {
      widget.onTapDown?.call(TapDownDetails(kind: PointerDeviceKind.unknown));
      widget.onTapUp?.call(TapUpDetails(kind: PointerDeviceKind.unknown));
      return;
    }
    if (widget.onLongPress != null) {
      widget.onLongPress!();
    }
  }

  @override
  Widget build(BuildContext context) {
    final enabled =
        widget.onActivate != null ||
        widget.onTap != null ||
        widget.onDoubleTap != null ||
        widget.onLongPress != null ||
        widget.onTapDown != null ||
        widget.onTapUp != null;

    final innerContent = (enabled && !widget.expand)
        ? Align(
            widthFactor: 1.0,
            heightFactor: 1.0,
            alignment: Alignment.center,
            child: widget.child,
          )
        : widget.child;

    // Mirrors AppTheme.focusRingColor (#1476FF) without pulling theme transitions
    // into lightweight widget tests.
    const focusRingColor = Color(0xFF1476FF);
    final customBorder = widget.customBorder;
    final Decoration? focusDecoration;
    if (_focused) {
      if (customBorder is OutlinedBorder) {
        focusDecoration = ShapeDecoration(
          shape: customBorder.copyWith(
            side: const BorderSide(color: focusRingColor, width: 2.0),
          ),
          shadows: const <BoxShadow>[
            BoxShadow(color: Colors.white, spreadRadius: 1.5),
          ],
        );
      } else {
        focusDecoration = BoxDecoration(
          borderRadius: widget.borderRadius,
          border: Border.all(color: focusRingColor, width: 2.0),
          boxShadow: const <BoxShadow>[
            BoxShadow(color: Colors.white, spreadRadius: 1.5),
          ],
        );
      }
    } else if (_hovered && enabled) {
      if (customBorder is OutlinedBorder) {
        focusDecoration = ShapeDecoration(
          shape: customBorder.copyWith(
            side: BorderSide(
              color: focusRingColor.withValues(alpha: 0.25),
              width: 1.0,
            ),
          ),
        );
      } else {
        focusDecoration = BoxDecoration(
          borderRadius: widget.borderRadius,
          border: Border.all(
            color: focusRingColor.withValues(alpha: 0.25),
            width: 1.0,
          ),
        );
      }
    } else {
      focusDecoration = null;
    }

    final focusedDecorated = focusDecoration == null
        ? innerContent
        : DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: focusDecoration,
            child: innerContent,
          );

    final constrained = ConstrainedBox(
      constraints: enabled && widget.enforceMinTargetSize
          ? const BoxConstraints(minWidth: 24, minHeight: 24)
          : const BoxConstraints(),
      child: focusedDecorated,
    );

    final body = widget.useMaterialInk
        ? Material(
            type: MaterialType.transparency,
            child: InkWell(
              canRequestFocus: false,
              excludeFromSemantics: enabled,
              borderRadius: widget.customBorder == null
                  ? widget.borderRadius
                  : null,
              customBorder: widget.customBorder,
              splashColor: widget.splashColor,
              highlightColor: widget.highlightColor,
              hoverColor: widget.hoverColor,
              onTap: widget.onTap,
              onDoubleTap: widget.onDoubleTap,
              onLongPress: widget.onLongPress,
              onTapDown: widget.onTapDown,
              onTapUp: widget.onTapUp,
              onTapCancel: widget.onTapCancel,
              child: constrained,
            ),
          )
        : GestureDetector(
            excludeFromSemantics: enabled,
            behavior: widget.behavior,
            onTap: widget.onTap,
            onDoubleTap: widget.onDoubleTap,
            onLongPress: widget.onLongPress,
            onTapDown: widget.onTapDown,
            onTapUp: widget.onTapUp,
            onTapCancel: widget.onTapCancel,
            child: constrained,
          );

    final autoExclude =
        widget.excludeSemantics ||
        (widget.semanticLabel != null &&
            widget.semanticLabel!.trim().isNotEmpty);
    final groupScope = CyraSelectorGroupScope.of(context);
    final inferFromGroup =
        groupScope != null && widget.selected != null && widget.toggled == null;
    final effectiveRole =
        widget.semanticRole ??
        (inferFromGroup && groupScope.role == SemanticsRole.tabBar
            ? SemanticsRole.tab
            : null);
    final effectiveExclusive =
        widget.inMutuallyExclusiveGroup ||
        (inferFromGroup &&
            (groupScope.role == SemanticsRole.radioGroup ||
                groupScope.role == SemanticsRole.tabBar));
    final isNamedRole =
        effectiveRole != null && effectiveRole != SemanticsRole.none;
    final isRadioItem = effectiveExclusive && !isNamedRole;

    Widget wrapWithLiveStatus(Widget control) {
      final liveStatus = widget.liveStatusLabel?.trim() ?? '';
      if (liveStatus.isEmpty) return control;
      return Stack(
        fit: StackFit.passthrough,
        children: [
          control,
          Positioned(
            left: 0,
            top: 0,
            width: 0,
            height: 0,
            child: Semantics(
              liveRegion: true,
              container: true,
              label: liveStatus,
              child: const SizedBox.shrink(),
            ),
          ),
        ],
      );
    }

    if (!enabled) {
      if (!widget.exposeDisabledSemantics) {
        return wrapWithLiveStatus(body);
      }
      return wrapWithLiveStatus(
        Semantics(
          role: effectiveRole ?? SemanticsRole.none,
          button: !isNamedRole && !isRadioItem,
          container: true,
          enabled: false,
          selected: widget.selected,
          checked: widget.checked ?? (isRadioItem ? widget.selected : null),
          toggled: widget.toggled,
          expanded: widget.expanded,
          inMutuallyExclusiveGroup: effectiveExclusive,
          label: widget.semanticLabel,
          child: ExcludeSemantics(excluding: autoExclude, child: body),
        ),
      );
    }

    assert(() {
      if (CyraInteractiveAncestorScope.hasAncestor(context)) {
        throw FlutterError(
          'Nested interactive Cyra control detected inside an ancestor '
          'CyraFocusableTap, interactive CyraCard, or TopLitSurface(onTap:). '
          'Use sibling layout (Row/Column + Expanded) instead.',
        );
      }
      return true;
    }());

    final interactive = Semantics(
      role: effectiveRole ?? SemanticsRole.none,
      button: !isNamedRole && !isRadioItem,
      container: true,
      enabled: true,
      selected: widget.selected,
      checked: widget.checked ?? (isRadioItem ? widget.selected : null),
      toggled: widget.toggled,
      expanded: widget.expanded,
      inMutuallyExclusiveGroup: effectiveExclusive,
      label: widget.semanticLabel,
      onTap: _handleActivate,
      onLongPress: widget.onLongPress,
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
          SingleActivator(LogicalKeyboardKey.contextMenu):
              SecondaryActionIntent(),
          SingleActivator(LogicalKeyboardKey.f10, shift: true):
              SecondaryActionIntent(),
          SingleActivator(LogicalKeyboardKey.enter, alt: true):
              SecondaryActionIntent(),
        },
        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              _handleActivate();
              return null;
            },
          ),
          SecondaryActionIntent: CallbackAction<SecondaryActionIntent>(
            onInvoke: (_) {
              widget.onLongPress?.call();
              return null;
            },
          ),
        },
        child: ExcludeSemantics(excluding: autoExclude, child: body),
      ),
    );
    final wrapped = wrapWithLiveStatus(interactive);
    if (kDebugMode) {
      return CyraInteractiveAncestorScope(child: wrapped);
    }
    return wrapped;
  }
}

/// Debug-only InheritedWidget detecting nested Cyra interactive tap surfaces.
///
/// Does not intercept raw Material widgets (Slider, PopupMenuButton,
/// IconButton, TextButton); pair with semantics-tree tests for full coverage.
class CyraInteractiveAncestorScope extends InheritedWidget {
  const CyraInteractiveAncestorScope({super.key, required super.child});

  static bool hasAncestor(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<CyraInteractiveAncestorScope>() !=
      null;

  @override
  bool updateShouldNotify(covariant InheritedWidget oldWidget) => false;
}
