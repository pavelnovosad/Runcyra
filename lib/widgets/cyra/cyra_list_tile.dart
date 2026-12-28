import 'package:flutter/material.dart';

import '../../services/haptic_service.dart';
import '../../theme/app_elevation.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_theme.dart';

/// Glass list row with a glowing leading icon chip and tap-scale feedback.
/// Replaces raw `Card(child: ListTile(...))` patterns.
class CyraListTile extends StatefulWidget {
  const CyraListTile({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.leading,
    this.trailing,
    this.accent,
    this.onTap,
    this.margin = const EdgeInsets.only(bottom: 10),
  });

  final String title;
  final String? subtitle;
  final IconData? icon;
  final Widget? leading;
  final Widget? trailing;
  final Color? accent;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry margin;

  @override
  State<CyraListTile> createState() => _CyraListTileState();
}

class _CyraListTileState extends State<CyraListTile> {
  bool _pressed = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final accent = widget.accent ?? AppElevation.defaultGlow;
    final theme = Theme.of(context);

    Widget? leading = widget.leading;
    leading ??= widget.icon != null
        ? Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: accent.withValues(alpha: 0.22)),
            ),
            child: Icon(widget.icon, color: accent, size: 21),
          )
        : null;

    final content = Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      margin: widget.margin,
      decoration: _focused && widget.onTap != null
          ? BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFF007AFF), width: 2.0),
            )
          : BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: Colors.black.withValues(alpha: 0.06),
                width: 0.8,
              ),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
      child: Row(
        children: <Widget>[
          if (leading != null) ...<Widget>[leading, const SizedBox(width: 14)],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  widget.title,
                  style: theme.textTheme.titleSmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (widget.subtitle != null) ...<Widget>[
                  const SizedBox(height: 3),
                  Text(
                    widget.subtitle!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: AppTheme.shellMuted,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),
          if (widget.trailing != null) ...<Widget>[
            const SizedBox(width: 10),
            widget.trailing!,
          ] else if (widget.onTap != null) ...<Widget>[
            const SizedBox(width: 6),
            Icon(
              Icons.chevron_right_rounded,
              color: AppTheme.shellMuted,
              size: 22,
            ),
          ],
        ],
      ),
    );

    if (widget.onTap == null) return content;

    final semanticLabel =
        widget.subtitle != null && widget.subtitle!.trim().isNotEmpty
        ? '${widget.title}, ${widget.subtitle}'
        : widget.title;

    return Semantics(
      button: true,
      enabled: true,
      label: semanticLabel,
      onTap: widget.onTap,
      child: FocusableActionDetector(
        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              widget.onTap?.call();
              return null;
            },
          ),
        },
        onShowFocusHighlight: (focused) {
          if (_focused != focused) {
            setState(() => _focused = focused);
          }
        },
        child: ExcludeSemantics(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (_) {
              HapticService.light();
              setState(() => _pressed = true);
            },
            onTapUp: (_) => setState(() => _pressed = false),
            onTapCancel: () => setState(() => _pressed = false),
            onTap: widget.onTap,
            child: AnimatedScale(
              scale: _pressed ? 0.98 : 1.0,
              duration: AppMotion.adapt(context, AppMotion.micro),
              curve: AppMotion.applePress,
              child: content,
            ),
          ),
        ),
      ),
    );
  }
}
