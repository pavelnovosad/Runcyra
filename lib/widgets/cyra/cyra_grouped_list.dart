import 'package:flutter/material.dart';

import '../../services/haptic_service.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_theme.dart';
import 'cyra_focusable_tap.dart';

/// Apple Settings-style icon container with squircle radius.
class CyraGroupedIcon extends StatelessWidget {
  const CyraGroupedIcon({
    super.key,
    required this.icon,
    required this.backgroundColor,
    this.iconColor = Colors.white,
    this.size = 30.0,
    this.iconSize = 18.0,
    this.borderRadius = 8.0,
  });

  final IconData icon;
  final Color backgroundColor;
  final Color iconColor;
  final double size;
  final double iconSize;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    final effectiveIconColor = AppTheme.ensureContrast(
      iconColor,
      backgroundColor,
      minRatio: 4.5,
    );
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(borderRadius),
      ),
      alignment: Alignment.center,
      child: Icon(icon, size: iconSize, color: effectiveIconColor),
    );
  }
}

/// An Apple iOS Inset Grouped Section that wraps tiles inside a single rounded
/// container with indented hairlines between items.
class CyraGroupedSection extends StatelessWidget {
  const CyraGroupedSection({
    super.key,
    this.header,
    this.headerTrailing,
    this.footer,
    required this.children,
    this.margin = const EdgeInsets.only(bottom: 24.0),
    this.backgroundColor,
    this.borderRadius = const BorderRadius.all(Radius.circular(16.0)),
    this.dividerIndent = 58.0,
    this.headingLevel = 2,
  }) : assert(
         headingLevel >= 1 && headingLevel <= 6,
         'headingLevel must be between 1 and 6',
       );

  /// Uppercase header label (or custom widget) placed above the grouped card.
  final dynamic header;

  /// Optional widget displayed on the right side of the section header.
  final Widget? headerTrailing;

  /// Explanatory footnote text (or custom widget) placed below the grouped card.
  final dynamic footer;

  /// The rows contained within this section.
  final List<Widget> children;

  /// External margin around the section.
  final EdgeInsetsGeometry margin;

  /// Card background color (defaults to pure Apple Light surface).
  final Color? backgroundColor;

  /// Outer border radius of the grouped card.
  final BorderRadius borderRadius;

  /// Indent of hairlines between rows.
  final double dividerIndent;

  /// Semantic heading level (1..6) for [header]. Defaults to 2.
  final int headingLevel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    // Build header widget if present
    Widget? headerWidget;
    if (header != null) {
      if (header is Widget) {
        headerWidget = Semantics(
          header: true,
          headingLevel: headingLevel,
          child: header as Widget,
        );
      } else if (header is String) {
        headerWidget = Padding(
          padding: const EdgeInsets.only(left: 16.0, right: 16.0, bottom: 8.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Expanded(
                child: Semantics(
                  header: true,
                  headingLevel: headingLevel,
                  child: Text(
                    (header as String).toUpperCase(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontSize: 13.0,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.4,
                      color: const Color(0xFF6C6C70),
                    ),
                  ),
                ),
              ),
              if (headerTrailing != null) const SizedBox(width: 8),
              ?headerTrailing,
            ],
          ),
        );
      }
    }

    // Build footer widget if present
    Widget? footerWidget;
    if (footer != null) {
      if (footer is Widget) {
        footerWidget = footer as Widget;
      } else if (footer is String) {
        footerWidget = Padding(
          padding: const EdgeInsets.only(left: 16.0, right: 16.0, top: 8.0),
          child: Text(
            footer as String,
            style: theme.textTheme.bodySmall?.copyWith(
              fontSize: 12.5,
              color: const Color(0xFF6C6C70),
              height: 1.35,
            ),
          ),
        );
      }
    }

    // Interleave rows with indented hairlines
    final rowItems = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      rowItems.add(children[i]);
      if (i < children.length - 1) {
        // Hairline separator
        final item = children[i];
        final effectiveIndent = item is CyraGroupedTile && item.leading == null
            ? 16.0
            : dividerIndent;
        rowItems.add(
          Padding(
            padding: EdgeInsets.only(left: effectiveIndent),
            child: Container(
              height: 0.5,
              color: Colors.black.withValues(alpha: 0.08),
            ),
          ),
        );
      }
    }

    return Padding(
      padding: margin,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          ?headerWidget,
          ClipRRect(
            borderRadius: borderRadius,
            child: Container(
              decoration: BoxDecoration(
                color: backgroundColor ?? Colors.white,
                borderRadius: borderRadius,
                border: Border.all(
                  color: Colors.black.withValues(alpha: 0.06),
                  width: 0.6,
                ),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(mainAxisSize: MainAxisSize.min, children: rowItems),
            ),
          ),
          ?footerWidget,
        ],
      ),
    );
  }
}

/// A single row within an Apple Inset Grouped Section.
class CyraGroupedTile extends StatefulWidget {
  const CyraGroupedTile({
    super.key,
    this.leading,
    required this.title,
    this.subtitle,
    this.trailing,
    this.valueText,
    this.onTap,
    this.isDestructive = false,
    this.exposeDisabledSemantics = false,
    this.minHeight = 48.0,
    this.contentPadding = const EdgeInsets.symmetric(
      horizontal: 16.0,
      vertical: 12.0,
    ),
  });

  /// Optional leading icon or widget (e.g. [CyraGroupedIcon]).
  final Widget? leading;

  /// Primary label (String or custom Widget).
  final dynamic title;

  /// Secondary description (String or custom Widget).
  final dynamic subtitle;

  /// Trailing accessory (e.g. switch, value badge). Defaults to disclosure chevron if onTap is set.
  final Widget? trailing;

  /// Optional secondary value text displayed before disclosure chevron (e.g. "Čeština", "v2.0").
  final String? valueText;

  /// Tap callback.
  final VoidCallback? onTap;

  /// Whether this tile represents a destructive action (e.g. Logout, Delete).
  final bool isDestructive;

  /// When true, disabled tiles (`onTap == null`) still expose button role and
  /// `enabled: false` semantics instead of falling back to plain text.
  final bool exposeDisabledSemantics;

  /// Minimum height to ensure Apple HIG >= 44pt touch targets.
  final double minHeight;

  /// Inner padding.
  final EdgeInsetsGeometry contentPadding;

  @override
  State<CyraGroupedTile> createState() => _CyraGroupedTileState();
}

class _CyraGroupedTileState extends State<CyraGroupedTile> {
  bool _pressed = false;

  void _handleTapDown(TapDownDetails _) {
    if (widget.onTap == null) return;
    HapticService.selection();
    setState(() => _pressed = true);
  }

  void _handleTapUp(TapUpDetails _) {
    if (widget.onTap == null) return;
    setState(() => _pressed = false);
  }

  void _handleTapCancel() {
    if (widget.onTap == null) return;
    setState(() => _pressed = false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final destructiveColor = const Color(0xFFFF3B30);

    Widget titleWidget;
    if (widget.title is Widget) {
      titleWidget = widget.title as Widget;
    } else {
      titleWidget = Text(
        widget.title as String,
        style: theme.textTheme.bodyMedium?.copyWith(
          fontSize: 16.0,
          fontWeight: FontWeight.w400,
          color: widget.isDestructive
              ? destructiveColor
              : const Color(0xFF1C1C1E),
          letterSpacing: -0.2,
        ),
      );
    }

    Widget? subtitleWidget;
    if (widget.subtitle != null) {
      if (widget.subtitle is Widget) {
        subtitleWidget = widget.subtitle as Widget;
      } else {
        subtitleWidget = Padding(
          padding: const EdgeInsets.only(top: 2.0),
          child: Text(
            widget.subtitle as String,
            style: theme.textTheme.bodySmall?.copyWith(
              fontSize: 13.0,
              color: const Color(0xFF6C6C70),
              height: 1.25,
            ),
          ),
        );
      }
    }

    Widget? trailingWidget = widget.trailing;
    if (trailingWidget == null) {
      if (widget.valueText != null && widget.onTap != null) {
        trailingWidget = Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              widget.valueText!,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontSize: 15.0,
                color: const Color(0xFF6C6C70),
              ),
            ),
            const SizedBox(width: 6.0),
            const Icon(
              Icons.chevron_right_rounded,
              size: 20.0,
              color: AppTheme.shellMuted,
            ),
          ],
        );
      } else if (widget.valueText != null) {
        trailingWidget = Text(
          widget.valueText!,
          style: theme.textTheme.bodyMedium?.copyWith(
            fontSize: 15.0,
            color: const Color(0xFF6C6C70),
          ),
        );
      } else if (widget.onTap != null) {
        trailingWidget = const Icon(
          Icons.chevron_right_rounded,
          size: 20.0,
          color: AppTheme.shellMuted,
        );
      }
    }

    return CyraFocusableTap(
      behavior: HitTestBehavior.opaque,
      exposeDisabledSemantics: widget.exposeDisabledSemantics,
      onTapDown: widget.onTap != null ? _handleTapDown : null,
      onTapUp: widget.onTap != null ? _handleTapUp : null,
      onTapCancel: widget.onTap != null ? _handleTapCancel : null,
      onTap: widget.onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 100),
        curve: AppMotion.applePress,
        color: _pressed
            ? Colors.black.withValues(alpha: 0.04)
            : Colors.transparent,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: widget.minHeight),
          child: Padding(
            padding: widget.contentPadding,
            child: Row(
              children: <Widget>[
                if (widget.leading != null) ...<Widget>[
                  widget.leading!,
                  const SizedBox(width: 14.0),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[titleWidget, ?subtitleWidget],
                  ),
                ),
                if (trailingWidget != null) ...<Widget>[
                  const SizedBox(width: 10.0),
                  trailingWidget,
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
