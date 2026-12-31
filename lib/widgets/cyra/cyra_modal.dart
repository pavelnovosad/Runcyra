import 'package:flutter/material.dart';

import 'modal_semantics_scope.dart';

import '../../services/haptic_service.dart';
import '../../theme/app_theme.dart';
import 'cyra_button.dart';
import 'cyra_focusable_tap.dart';

class CyraActionSheetItem<T> {
  const CyraActionSheetItem({
    required this.label,
    required this.value,
    this.icon,
    this.isDestructive = false,
  });

  final String label;
  final T value;
  final IconData? icon;
  final bool isDestructive;
}

/// Modal dialog and bottom sheet utilities styled with the Cyra cyber-glass look
/// and Apple Human Interface Guidelines.
class CyraModal {
  CyraModal._();

  /// Shows an Apple iOS-style action sheet with frosted glass and haptic feedback.
  static Future<T?> showActionSheet<T>({
    required BuildContext context,
    required List<CyraActionSheetItem<T>> actions,
    String? title,
    String? semanticLabel,
    String? message,
    String cancelLabel = 'Cancel',
  }) {
    final resolvedLabel = (semanticLabel ?? title ?? '').trim();
    assert(
      resolvedLabel.isNotEmpty,
      'CyraModal.showActionSheet requires a non-empty title or semanticLabel.',
    );
    HapticService.selection();

    return showModalBottomSheet<T>(
      context: context,
      isDismissible: true,
      enableDrag: true,
      isScrollControlled: true,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      backgroundColor: Colors.transparent,
      elevation: 0,
      builder: (context) {
        final mediaQuery = MediaQuery.of(context);
        final bottomInset = mediaQuery.viewPadding.bottom;
        final topInset = mediaQuery.viewPadding.top;
        final maxHeight = mediaQuery.size.height - topInset - 20;

        return ModalSemanticsScope(
          label: resolvedLabel.isNotEmpty
              ? resolvedLabel
              : MaterialLocalizations.of(context).dialogLabel,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: maxHeight),
            child: Padding(
              padding: EdgeInsets.fromLTRB(12, 0, 12, bottomInset + 10),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  // Grouped actions container
                  Flexible(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(18),
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.96),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: Colors.black.withValues(alpha: 0.08),
                            width: 0.6,
                          ),
                        ),
                        child: SingleChildScrollView(
                          physics: const BouncingScrollPhysics(
                            parent: AlwaysScrollableScrollPhysics(),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              if (title != null || message != null)
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 20,
                                    vertical: 16,
                                  ),
                                  child: Column(
                                    children: <Widget>[
                                      if (title != null)
                                        Semantics(
                                          header: true,
                                          headingLevel: 1,
                                          child: Text(
                                            title,
                                            style: const TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                              color: AppTheme.shellText,
                                              letterSpacing: -0.1,
                                            ),
                                            textAlign: TextAlign.center,
                                          ),
                                        ),
                                      if (message != null) ...<Widget>[
                                        const SizedBox(height: 4),
                                        Text(
                                          message,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: AppTheme.shellMuted,
                                          ),
                                          textAlign: TextAlign.center,
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              if (title != null || message != null)
                                Divider(
                                  height: 0.5,
                                  thickness: 0.5,
                                  color: Colors.black.withValues(alpha: 0.08),
                                ),
                              for (
                                int i = 0;
                                i < actions.length;
                                i++
                              ) ...<Widget>[
                                if (i > 0)
                                  Divider(
                                    height: 0.5,
                                    thickness: 0.5,
                                    color: Colors.black.withValues(alpha: 0.08),
                                  ),
                                CyraFocusableTap(
                                  useMaterialInk: true,
                                  expand: true,
                                  borderRadius: BorderRadius.zero,
                                  onTap: () {
                                    HapticService.selection();
                                    Navigator.of(context).pop(actions[i].value);
                                  },
                                  child: Container(
                                    constraints: const BoxConstraints(
                                      minHeight: 54,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 20,
                                      vertical: 14,
                                    ),
                                    child: Row(
                                      children: <Widget>[
                                        if (actions[i].icon !=
                                            null) ...<Widget>[
                                          Icon(
                                            actions[i].icon,
                                            size: 20,
                                            color: actions[i].isDestructive
                                                ? const Color(0xFFFF3B30)
                                                : AppTheme.shellText,
                                          ),
                                          const SizedBox(width: 14),
                                        ],
                                        Expanded(
                                          child: Text(
                                            actions[i].label,
                                            style: TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.w500,
                                              color: actions[i].isDestructive
                                                  ? const Color(0xFFFF3B30)
                                                  : AppTheme.shellText,
                                              letterSpacing: -0.2,
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                            maxLines: 2,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  // Cancel button
                  ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: CyraFocusableTap(
                      useMaterialInk: true,
                      expand: true,
                      borderRadius: BorderRadius.circular(18),
                      onTap: () => Navigator.of(context).pop(),
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 54),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.96),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: Colors.black.withValues(alpha: 0.08),
                            width: 0.6,
                          ),
                        ),
                        child: Text(
                          cancelLabel,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.blueAccent,
                            letterSpacing: -0.2,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  /// Shows a standardized frosted glass bottom sheet.
  static Future<T?> showBottomSheet<T>({
    required BuildContext context,
    required Widget child,
    String? title,
    String? semanticLabel,
    String? subtitle,
    Color? accent,
    bool isDismissible = true,
    bool enableDrag = true,
  }) {
    final resolvedLabel = (semanticLabel ?? title ?? '').trim();
    assert(
      resolvedLabel.isNotEmpty,
      'CyraModal.showBottomSheet requires a non-empty title or semanticLabel.',
    );
    HapticService.selection();

    return showModalBottomSheet<T>(
      context: context,
      isDismissible: isDismissible,
      enableDrag: enableDrag,
      isScrollControlled: true,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      backgroundColor: Colors.transparent,
      elevation: 0,
      builder: (context) => _CyraBottomSheetContainer(
        title: title,
        semanticLabel: resolvedLabel,
        subtitle: subtitle,
        accent: accent,
        child: child,
      ),
    );
  }

  /// Shows a standardized cyber-glass confirmation/action dialog.
  static Future<bool?> showConfirmationDialog({
    required BuildContext context,
    required String title,
    required String message,
    String confirmLabel = 'Confirm',
    String cancelLabel = 'Cancel',
    Color? accent,
    bool isDanger = false,
  }) {
    HapticService.selection();

    return showDialog<bool>(
      context: context,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      builder: (context) => _CyraDialog(
        title: title,
        message: message,
        confirmLabel: confirmLabel,
        cancelLabel: cancelLabel,
        accent:
            accent ?? (isDanger ? AppTheme.primaryRed : AppTheme.cyanAccent),
        isDanger: isDanger,
      ),
    );
  }
}

class _CyraBottomSheetContainer extends StatelessWidget {
  const _CyraBottomSheetContainer({
    required this.child,
    this.title,
    this.semanticLabel,
    this.subtitle,
    this.accent,
  });

  final Widget child;
  final String? title;
  final String? semanticLabel;
  final String? subtitle;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final resolvedLabel = (semanticLabel ?? title ?? '').trim();

    return ModalSemanticsScope(
      label: resolvedLabel.isNotEmpty
          ? resolvedLabel
          : MaterialLocalizations.of(context).dialogLabel,
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
        child: Container(
          padding: EdgeInsets.fromLTRB(24, 12, 24, bottomInset + 20),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.96),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
            border: Border(
              top: BorderSide(
                color: Colors.black.withValues(alpha: 0.08),
                width: 0.8,
              ),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.12),
                blurRadius: 28,
                offset: const Offset(0, -6),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              // Apple HIG Grabber pill
              Center(
                child: Container(
                  width: 36,
                  height: 5,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(2.5),
                  ),
                ),
              ),
              if (title != null) ...<Widget>[
                Semantics(
                  header: true,
                  headingLevel: 1,
                  child: Text(
                    title!,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (subtitle != null) ...<Widget>[
                  const SizedBox(height: 4),
                  Text(
                    subtitle!,
                    style: TextStyle(fontSize: 13, color: AppTheme.shellMuted),
                  ),
                ],
                const SizedBox(height: 20),
              ],
              child,
            ],
          ),
        ),
      ),
    );
  }
}

class _CyraDialog extends StatelessWidget {
  const _CyraDialog({
    required this.title,
    required this.message,
    required this.confirmLabel,
    required this.cancelLabel,
    required this.accent,
    required this.isDanger,
  });

  final String title;
  final String message;
  final String confirmLabel;
  final String cancelLabel;
  final Color accent;
  final bool isDanger;

  @override
  Widget build(BuildContext context) {
    return ModalSemanticsScope(
      label: title,
      child: Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(28),
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.96),
              borderRadius: BorderRadius.circular(28),
              border: Border.all(
                color: Colors.black.withValues(alpha: 0.08),
                width: 0.8,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.14),
                  blurRadius: 28,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Semantics(
                    header: true,
                    headingLevel: 1,
                    child: Text(
                      title,
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.shellText,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    message,
                    style: TextStyle(
                      fontSize: 14,
                      color: AppTheme.shellMuted,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 24),
                  Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 12,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      TextButton(
                        onPressed: () => Navigator.of(context).pop(false),
                        child: Text(
                          cancelLabel,
                          style: const TextStyle(
                            color: AppTheme.shellMuted,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      CyraButton(
                        label: confirmLabel,
                        variant: isDanger
                            ? CyraButtonVariant.danger
                            : CyraButtonVariant.primary,
                        accent: accent,
                        onPressed: () => Navigator.of(context).pop(true),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
