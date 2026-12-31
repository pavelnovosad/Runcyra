import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';

import '../../localization/app_strings.dart';
import '../../services/accessibility_announcer.dart';
import '../../theme/app_theme.dart';

/// Accessible tap alternative for pull-to-refresh surfaces
/// (WCAG 2.2 SC 2.5.7 Dragging Movements, Level AA; SC 2.1.1 Keyboard, Level A).
///
/// Renders a circular 44×44 minimum touch-target button with a clear localized
/// label/tooltip, keyboard focus support, and polite screen-reader status
/// announcements while refreshing.
class CyraRefreshButton extends StatefulWidget {
  const CyraRefreshButton({
    super.key,
    required this.onRefresh,
    this.tooltip,
    this.iconColor,
    this.backgroundColor,
    this.visualSize = 36,
    this.isRefreshing,
    this.compact = false,
  });

  final Future<void> Function() onRefresh;
  final String? tooltip;
  final Color? iconColor;
  final Color? backgroundColor;
  final double visualSize;
  final bool? isRefreshing;
  final bool compact;

  @override
  State<CyraRefreshButton> createState() => _CyraRefreshButtonState();
}

class _CyraRefreshButtonState extends State<CyraRefreshButton> {
  bool _inFlight = false;

  bool get _refreshing => widget.isRefreshing ?? _inFlight;

  Future<void> _handlePressed() async {
    if (_refreshing) return;
    setState(() {
      _inFlight = true;
    });
    unawaited(
      AccessibilityAnnouncer.announce(
        context,
        'Refreshing...'.tr(context),
        assertiveness: Assertiveness.polite,
      ),
    );
    var succeeded = false;
    try {
      await widget.onRefresh();
      succeeded = true;
    } finally {
      if (mounted) {
        setState(() {
          _inFlight = false;
        });
        if (succeeded) {
          unawaited(
            AccessibilityAnnouncer.announce(
              context,
              'Refreshed'.tr(context),
              assertiveness: Assertiveness.polite,
            ),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final refreshing = _refreshing;
    final label = widget.tooltip ?? 'Refresh'.tr(context);
    final iconColor = widget.iconColor ?? AppTheme.shellText;
    final bgColor = widget.backgroundColor ?? Colors.white;

    return IconButton(
      onPressed: refreshing ? null : _handlePressed,
      tooltip: label,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
      style: IconButton.styleFrom(
        backgroundColor: widget.compact ? Colors.transparent : bgColor,
        disabledBackgroundColor: widget.compact
            ? Colors.transparent
            : bgColor.withValues(alpha: 0.7),
        side: widget.compact
            ? BorderSide.none
            : BorderSide(
                color: Colors.black.withValues(alpha: 0.07),
                width: 0.8,
              ),
        shape: const CircleBorder(),
        fixedSize: Size.square(widget.visualSize),
        tapTargetSize: MaterialTapTargetSize.padded,
      ).withFocusRingSide(focusedWidth: 2.0),
      icon: refreshing
          ? SizedBox(
              width: 16,
              height: 16,
              child: Semantics(
                liveRegion: true,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  semanticsLabel: 'Refreshing...'.tr(context),
                  color: iconColor,
                ),
              ),
            )
          : Icon(Icons.refresh_rounded, size: 19, color: iconColor),
    );
  }
}

/// Binds standard refresh keyboard shortcuts (`Cmd+R`, `Ctrl+R`, and `F5`) to
/// an async [onRefresh] callback without requiring a pull-to-refresh drag
/// gesture (WCAG 2.2 SC 2.1.1 Keyboard & SC 2.5.7 Dragging Movements).
class CyraRefreshScope extends StatefulWidget {
  const CyraRefreshScope({
    super.key,
    required this.onRefresh,
    required this.child,
  });

  final Future<void> Function()? onRefresh;
  final Widget child;

  @override
  State<CyraRefreshScope> createState() => _CyraRefreshScopeState();
}

class _CyraRefreshScopeState extends State<CyraRefreshScope> {
  bool _inFlight = false;

  void _triggerRefresh() {
    final callback = widget.onRefresh;
    if (callback == null || _inFlight) return;
    _inFlight = true;
    unawaited(
      Future<void>.sync(callback).whenComplete(() {
        _inFlight = false;
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.onRefresh == null) {
      return widget.child;
    }

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.keyR, meta: true):
            _triggerRefresh,
        const SingleActivator(LogicalKeyboardKey.keyR, control: true):
            _triggerRefresh,
        const SingleActivator(LogicalKeyboardKey.f5): _triggerRefresh,
      },
      child: widget.child,
    );
  }
}
