import 'dart:async';
import 'package:flutter/material.dart';

import '../../localization/app_strings.dart';
import '../../services/crash_reporting_service.dart';
import '../../theme/app_theme.dart';
import '../cyra/cyra_focusable_tap.dart';

/// An Error Boundary widget that wraps screen subtrees, catches reported
/// async or imperative exceptions via `ErrorBoundary.of(context)?.catchError`
/// (while global `ErrorWidget.builder` handles synchronous build errors), and
/// displays a calm fallback screen adhering to the RunCyra design system.
///
/// Features:
/// - Branded graceful dark theme error screen with athletic neon accents.
/// - "Retry" button that resets error state and re-executes screen rendering.
/// - "Send Report" button that dispatches diagnostics to [CrashReportingService]
///   and provides immediate tactile/visual user feedback.
class ErrorBoundary extends StatefulWidget {
  const ErrorBoundary({
    super.key,
    required this.child,
    this.screenName,
    this.fallback,
    this.onRetry,
    this.onError,
  });

  final Widget child;
  final String? screenName;
  final Widget? fallback;
  final FutureOr<void> Function()? onRetry;
  final void Function(Object error, StackTrace? stack)? onError;

  /// Retrieves the closest [ErrorBoundaryState] in the widget tree to manually
  /// capture errors from nested async workflows.
  static ErrorBoundaryState? of(BuildContext context) {
    return context.findAncestorStateOfType<ErrorBoundaryState>();
  }

  @override
  State<ErrorBoundary> createState() => ErrorBoundaryState();
}

class ErrorBoundaryState extends State<ErrorBoundary> {
  Object? _error;
  StackTrace? _stackTrace;
  bool _isReported = false;

  Object? get currentError => _error;
  bool get hasError => _error != null;

  /// Manually reports an error from a nested async callback into this boundary.
  void catchError(Object error, [StackTrace? stack]) {
    if (!mounted) return;
    setState(() {
      _error = error;
      _stackTrace = stack;
      _isReported = false;
    });

    widget.onError?.call(error, stack);

    CrashReportingService.instance.recordError(
      error,
      stack,
      reason: 'ErrorBoundary caught error in ${widget.screenName ?? "screen"}',
      customContext: {'screenName': widget.screenName ?? 'unspecified'},
    );
  }

  /// Resets the error state and triggers a re-render with the [onRetry] callback.
  Future<void> retry() async {
    if (widget.onRetry != null) {
      try {
        await widget.onRetry!();
      } catch (e, st) {
        catchError(e, st);
        return;
      }
    }

    if (mounted) {
      setState(() {
        _error = null;
        _stackTrace = null;
        _isReported = false;
      });
    }
  }

  /// Sends a user-initiated report through [CrashReportingService].
  Future<void> report() async {
    if (_error == null || _isReported) return;

    await CrashReportingService.instance.recordError(
      _error!,
      _stackTrace,
      reason:
          'User submitted error report from ${widget.screenName ?? "screen"}',
      customContext: {
        'screenName': widget.screenName ?? 'unspecified',
        'reportedByUser': true,
      },
    );

    if (mounted) {
      setState(() {
        _isReported = true;
      });

      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(
                Icons.check_circle_rounded,
                color: Color(0xFF30D158),
                size: 18,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Report submitted successfully. Thank you!'.tr(context),
                ),
              ),
            ],
          ),
          backgroundColor: const Color(0xFF1A1A1E),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 5),
          showCloseIcon: true,
        ),
      );
    }
  }

  @override
  void didUpdateWidget(covariant ErrorBoundary oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_error != null && !identical(oldWidget.child, widget.child)) {
      _error = null;
      _stackTrace = null;
      _isReported = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      return widget.fallback ??
          DegradedStateWidget(
            message: 'This section encountered an unexpected issue.'.tr(
              context,
            ),
            errorDetail: _error.toString(),
            screenName: widget.screenName,
            isReported: _isReported,
            onRetry: retry,
            onReport: report,
          );
    }

    return widget.child;
  }
}

/// Calm branded athletic error widget matching RunCyra design system.
class DegradedStateWidget extends StatefulWidget {
  const DegradedStateWidget({
    super.key,
    required this.message,
    this.errorDetail,
    this.screenName,
    this.isReported = false,
    this.onRetry,
    this.onReport,
  });

  final String message;
  final String? errorDetail;
  final String? screenName;
  final bool isReported;
  final VoidCallback? onRetry;
  final VoidCallback? onReport;

  @override
  State<DegradedStateWidget> createState() => _DegradedStateWidgetState();
}

class _DegradedStateWidgetState extends State<DegradedStateWidget> {
  bool _showDetails = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Semantics(
      liveRegion: true,
      container: true,
      child: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 480),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
          margin: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppTheme.shellSurface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: AppTheme.shellBorder, width: 0.9),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.06),
                blurRadius: 20,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Athletic warning shield
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: const Color(0xFFC62828).withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: const Color(0xFFC62828).withValues(alpha: 0.45),
                    width: 1.5,
                  ),
                ),
                child: const Icon(
                  Icons.warning_amber_rounded,
                  size: 32,
                  color: Color(0xFFC62828),
                ),
              ),
              const SizedBox(height: 18),

              // Title
              Text(
                'Section temporarily unavailable'.tr(),
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: AppTheme.shellText,
                  letterSpacing: 0.3,
                  fontSize: 18,
                ),
              ),
              const SizedBox(height: 8),

              // Descriptive message
              Text(
                widget.message,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: AppTheme.shellMuted,
                  height: 1.45,
                  fontSize: 14,
                ),
              ),

              if (widget.screenName != null) ...[
                const SizedBox(height: 6),
                Text(
                  '${'Screen'.tr()}: ${widget.screenName}',
                  style: const TextStyle(
                    color: AppTheme.shellMuted,
                    fontSize: 12,
                    fontFamily: 'monospace',
                  ),
                ),
              ],

              // Technical details toggle
              if (widget.errorDetail != null &&
                  widget.errorDetail!.isNotEmpty) ...[
                const SizedBox(height: 14),
                CyraFocusableTap(
                  expanded: _showDetails,
                  onTap: () {
                    setState(() {
                      _showDetails = !_showDetails;
                    });
                  },
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          _showDetails
                              ? 'Hide technical details'.tr()
                              : 'Show technical details'.tr(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFF005FC6),
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Icon(
                        _showDetails ? Icons.expand_less : Icons.expand_more,
                        size: 16,
                        color: const Color(0xFF005FC6),
                      ),
                    ],
                  ),
                ),
                if (_showDetails) ...[
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    constraints: const BoxConstraints(maxHeight: 120),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppTheme.shellBackground,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppTheme.shellBorder),
                    ),
                    child: SingleChildScrollView(
                      child: Text(
                        widget.errorDetail!,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          color: Color(0xFFB91C1C),
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ),
                ],
              ],

              const SizedBox(height: 24),

              // Actions: Retry and Send Report
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (widget.onRetry != null) ...[
                    ElevatedButton.icon(
                      onPressed: widget.onRetry,
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      label: Text('Retry'.tr()),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.shellText,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 12,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        textStyle: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ).withDualContrastFocus(),
                    ),
                  ],
                  if (widget.onReport != null) ...[
                    const SizedBox(width: 12),
                    OutlinedButton.icon(
                      onPressed: widget.isReported ? null : widget.onReport,
                      icon: Icon(
                        widget.isReported
                            ? Icons.check_circle_rounded
                            : Icons.bug_report_rounded,
                        size: 18,
                        color: widget.isReported
                            ? const Color(0xFF15803D)
                            : AppTheme.shellMuted,
                      ),
                      label: Text(
                        widget.isReported ? 'Sent'.tr() : 'Report issue'.tr(),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.shellText,
                        side: BorderSide(
                          color: widget.isReported
                              ? const Color(0xFF15803D)
                              : const Color(0xFF64748B),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        textStyle: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ).withFocusRingSide(),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
