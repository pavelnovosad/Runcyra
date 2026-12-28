import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

/// Contrast-safe [SnackBar] helper guaranteeing WCAG 2.2 SC 1.4.3 (>= 4.5:1)
/// foreground text, icon, and action colors against any background fill.
class CyraSnackBar {
  const CyraSnackBar._();

  /// Builds a [SnackBar] whose text, optional leading [icon], and optional
  /// [action] label automatically resolve via [AppTheme.onSurfaceForBackground].
  static SnackBar build({
    required String message,
    Color? backgroundColor,
    IconData? icon,
    SnackBarAction? action,
    Duration? duration,
    SnackBarBehavior? behavior,
    ShapeBorder? shape,
    EdgeInsetsGeometry? margin,
    EdgeInsetsGeometry? padding,
    TextStyle? textStyle,
    bool? showCloseIcon,
    double minRatio = 4.5,
  }) {
    final bg = backgroundColor ?? AppTheme.shellText;
    final fg = AppTheme.onSurfaceForBackground(bg, minRatio: minRatio);
    final effectiveStyle =
        (textStyle ??
                const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5))
            .copyWith(color: fg);

    final Widget content = icon == null
        ? Text(message, style: effectiveStyle)
        : Row(
            children: [
              Icon(icon, color: fg, size: 20),
              const SizedBox(width: 10),
              Expanded(child: Text(message, style: effectiveStyle)),
            ],
          );

    final resolvedAction = action == null
        ? null
        : SnackBarAction(
            label: action.label,
            onPressed: action.onPressed,
            textColor: fg,
            backgroundColor: action.backgroundColor,
            disabledTextColor: action.disabledTextColor,
            disabledBackgroundColor: action.disabledBackgroundColor,
          );

    return SnackBar(
      content: content,
      backgroundColor: bg,
      action: resolvedAction,
      duration: duration ?? const Duration(seconds: 4),
      behavior: behavior,
      shape: shape,
      margin: margin,
      padding: padding,
      showCloseIcon: showCloseIcon,
      closeIconColor: showCloseIcon == true ? fg : null,
    );
  }

  /// Convenience wrapper around [ScaffoldMessenger.showSnackBar] using [build].
  static ScaffoldFeatureController<SnackBar, SnackBarClosedReason> show(
    BuildContext context, {
    required String message,
    Color? backgroundColor,
    IconData? icon,
    SnackBarAction? action,
    Duration? duration,
    SnackBarBehavior? behavior,
    ShapeBorder? shape,
    EdgeInsetsGeometry? margin,
    EdgeInsetsGeometry? padding,
    TextStyle? textStyle,
    bool clearExisting = false,
    double minRatio = 4.5,
  }) {
    final messenger = ScaffoldMessenger.of(context);
    if (clearExisting) {
      messenger.hideCurrentSnackBar();
    }
    return messenger.showSnackBar(
      build(
        message: message,
        backgroundColor: backgroundColor,
        icon: icon,
        action: action,
        duration: duration,
        behavior: behavior,
        shape: shape,
        margin: margin,
        padding: padding,
        textStyle: textStyle,
        minRatio: minRatio,
      ),
    );
  }
}
