import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/haptic_service.dart';
import '../../theme/app_elevation.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_theme.dart';
import 'cyra_focusable_tap.dart';

/// Surface tone mode for [CyraCard].
enum CyraCardTone {
  /// Adapts automatically to `Theme.of(context).brightness`.
  auto,

  /// Always renders the light Apple grouped surface (`#FFFFFF`).
  light,

  /// Always renders the elevated dark command surface (`#1C1C1E`) and
  /// propagates [AppTheme.darkCommandTheme] to descendants.
  dark,
}

/// Premium glass card — the default container for grouped content.
///
/// Replaces hand-rolled `Container(decoration: BoxDecoration(...))` and raw
/// `Card` usages. Adds an overhead-lit `1px` specular hairline, elevation
/// shadows, optional accent glow and tap-scale press feedback when [onTap]
/// is provided.
class CyraCard extends StatefulWidget {
  const CyraCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.margin,
    this.elevation = CyraElevation.e1,
    this.glow,
    this.glowStrength = 1,
    this.radius = 24,
    this.tone = CyraCardTone.auto,
    this.backgroundColor,
    this.onTap,
    this.onLongPress,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final CyraElevation elevation;
  final Color? glow;
  final double glowStrength;
  final double radius;
  final CyraCardTone tone;
  final Color? backgroundColor;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  State<CyraCard> createState() => _CyraCardState();
}

class _CyraCardState extends State<CyraCard> {
  bool _pressed = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final outerRadius = BorderRadius.circular(widget.radius);
    final bool isInteractive =
        widget.onTap != null || widget.onLongPress != null;
    final bool isDark = switch (widget.tone) {
      CyraCardTone.dark => true,
      CyraCardTone.light => false,
      CyraCardTone.auto =>
        widget.backgroundColor != null
            ? widget.backgroundColor!.computeLuminance() < 0.2
            : Theme.of(context).brightness == Brightness.dark,
    };
    final Color surfaceColor =
        widget.backgroundColor ??
        (isDark ? AppTheme.cardElevated : Colors.white);
    final Color borderColor = _focused && isInteractive
        ? (isDark ? AppTheme.focusRingColor : AppTheme.accessibleBlue)
        : (isInteractive
              ? (isDark ? AppTheme.controlBorder : const Color(0xFF8A8A8E))
              : (isDark
                    ? AppTheme.hairlineBorder
                    : Colors.black.withValues(alpha: 0.08)));

    final Widget content = isDark
        ? Theme(
            data: AppTheme.darkCommandTheme(context),
            child: DefaultTextStyle.merge(
              style: const TextStyle(color: AppTheme.textPrimary),
              child: widget.child,
            ),
          )
        : widget.child;

    Widget surface = Container(
      padding: widget.padding,
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: outerRadius,
        border: Border.all(
          color: borderColor,
          width: _focused && isInteractive ? 2.0 : (isInteractive ? 1.0 : 0.8),
        ),
        boxShadow: widget.elevation == CyraElevation.e0
            ? const <BoxShadow>[]
            : <BoxShadow>[
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.28 : 0.05),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
      ),
      child: content,
    );

    if (widget.margin != null) {
      surface = Padding(padding: widget.margin!, child: surface);
    }

    final card = AnimatedScale(
      scale: _pressed ? 0.97 : 1.0,
      duration: AppMotion.adapt(context, AppMotion.micro),
      curve: AppMotion.applePress,
      child: surface,
    );

    if (!isInteractive) return card;

    assert(() {
      if (CyraInteractiveAncestorScope.hasAncestor(context)) {
        throw FlutterError(
          'Nested interactive CyraCard detected inside an ancestor '
          'CyraFocusableTap, interactive CyraCard, or TopLitSurface(onTap:). '
          'Use sibling layout (Row/Column + Expanded) instead.',
        );
      }
      return true;
    }());

    final interactive = Semantics(
      button: true,
      container: true,
      enabled: true,
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      child: FocusableActionDetector(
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
              if (widget.onTap != null) {
                widget.onTap!();
              } else if (widget.onLongPress != null) {
                HapticService.heavy();
                widget.onLongPress!();
              }
              return null;
            },
          ),
          SecondaryActionIntent: CallbackAction<SecondaryActionIntent>(
            onInvoke: (_) {
              if (widget.onLongPress != null) {
                HapticService.heavy();
                widget.onLongPress!();
              }
              return null;
            },
          ),
        },
        onShowFocusHighlight: (focused) {
          if (_focused != focused) {
            setState(() => _focused = focused);
          }
        },
        child: GestureDetector(
          excludeFromSemantics: true,
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) {
            HapticService.light();
            setState(() => _pressed = true);
          },
          onTapUp: (_) => setState(() => _pressed = false),
          onTapCancel: () => setState(() => _pressed = false),
          onTap: widget.onTap,
          onLongPress: widget.onLongPress != null
              ? () {
                  HapticService.heavy();
                  widget.onLongPress!();
                }
              : null,
          child: card,
        ),
      ),
    );
    if (kDebugMode) {
      return CyraInteractiveAncestorScope(child: interactive);
    }
    return interactive;
  }
}
