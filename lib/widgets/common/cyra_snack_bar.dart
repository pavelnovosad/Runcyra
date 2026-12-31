import 'package:flutter/material.dart';

import '../../services/feedback/feedback_history_service.dart';
import '../../theme/app_theme.dart';

/// Contrast-safe [SnackBar] helper guaranteeing WCAG 2.2 SC 1.4.3 (>= 4.5:1)
/// foreground text, icon, and action colors against any background fill, and
/// recording messages into [FeedbackHistoryService] (WCAG 2.2 SC 2.2.1).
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
    FeedbackSource source = FeedbackSource.system,
    bool isError = false,
    bool recordToHistory = true,
    double minRatio = 4.5,
  }) {
    final bg = backgroundColor ?? AppTheme.shellText;
    final fg = AppTheme.onSurfaceForBackground(bg, minRatio: minRatio);
    final effectiveShowCloseIcon = showCloseIcon ?? true;
    final effectiveStyle =
        (textStyle ??
                const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5))
            .copyWith(color: fg);

    if (recordToHistory) {
      final resolvedIsError =
          isError || (bg.r > 0.7 && bg.g < 0.35 && bg.b < 0.35);
      FeedbackHistoryService.instance.record(
        message,
        source: resolvedIsError ? FeedbackSource.error : source,
        isError: resolvedIsError,
      );
    }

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
      duration:
          duration ??
          (action != null
              ? const Duration(days: 1)
              : const Duration(seconds: 5)),
      behavior: behavior,
      shape: shape,
      margin: margin,
      padding: padding,
      showCloseIcon: effectiveShowCloseIcon,
      closeIconColor: effectiveShowCloseIcon ? fg : null,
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
    bool? showCloseIcon,
    bool clearExisting = false,
    FeedbackSource source = FeedbackSource.system,
    bool isError = false,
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
        showCloseIcon: showCloseIcon,
        source: source,
        isError: isError,
        minRatio: minRatio,
      ),
    );
  }
}
