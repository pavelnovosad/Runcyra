import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../../localization/app_strings.dart';
import '../../services/accessibility_announcer.dart';
import '../cyra/semantic_heading.dart';

/// Shared, WCAG 2.2-compliant fallback view rendered when the Unity 3D Arena
/// runtime is unavailable or a minigame bridge handshake times out.
class UnityUnavailableFallbackView extends StatefulWidget {
  const UnityUnavailableFallbackView({
    super.key,
    required this.message,
    required this.onBack,
    required this.onRetry,
    this.icon = Icons.wifi_off_rounded,
    this.iconSize = 40,
    this.iconColor = const Color(0xFF6C6C70),
    this.title,
    this.titleColor = const Color(0xFF1C1C1E),
    this.titleFontSize = 18,
    this.messageColor = const Color(0xFF6C6C70),
    this.messageHeight,
    this.headingLevel = 2,
    this.spacingAfterIcon = 12,
    this.spacingBeforeActions = 16,
    this.cardDecoration,
    this.cardPadding,
    this.outerPadding = const EdgeInsets.all(24),
    this.announceOnMount = true,
  });

  final IconData icon;
  final double iconSize;
  final Color iconColor;
  final String? title;
  final Color titleColor;
  final double titleFontSize;
  final String message;
  final Color messageColor;
  final double? messageHeight;
  final int headingLevel;
  final double spacingAfterIcon;
  final double spacingBeforeActions;
  final BoxDecoration? cardDecoration;
  final EdgeInsetsGeometry? cardPadding;
  final EdgeInsetsGeometry outerPadding;
  final VoidCallback onBack;
  final VoidCallback onRetry;
  final bool announceOnMount;

  @override
  State<UnityUnavailableFallbackView> createState() =>
      _UnityUnavailableFallbackViewState();
}

class _UnityUnavailableFallbackViewState
    extends State<UnityUnavailableFallbackView> {
  String? _lastAnnouncedMessage;

  @override
  void initState() {
    super.initState();
    if (widget.announceOnMount) {
      _scheduleAnnouncement(widget.message);
    }
  }

  @override
  void didUpdateWidget(covariant UnityUnavailableFallbackView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.announceOnMount && widget.message != oldWidget.message) {
      _scheduleAnnouncement(widget.message);
    }
  }

  void _scheduleAnnouncement(String message) {
    if (message.trim().isEmpty || _lastAnnouncedMessage == message) return;
    _lastAnnouncedMessage = message;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final resolvedTitle = (widget.title ?? '3D Arena unavailable').tr(
        context,
      );
      AccessibilityAnnouncer.announce(
        context,
        '$resolvedTitle. $message',
        assertiveness: Assertiveness.assertive,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final resolvedTitle = (widget.title ?? '3D Arena unavailable').tr(context);

    final innerColumn = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ExcludeSemantics(
          child: Icon(
            widget.icon,
            size: widget.iconSize,
            color: widget.iconColor,
          ),
        ),
        SizedBox(height: widget.spacingAfterIcon),
        SemanticHeading(
          level: widget.headingLevel,
          child: Text(
            resolvedTitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: widget.titleColor,
              fontSize: widget.titleFontSize,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          widget.message,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: widget.messageColor,
            fontSize: 14,
            height: widget.messageHeight,
          ),
        ),
        SizedBox(height: widget.spacingBeforeActions),
        Wrap(
          alignment: WrapAlignment.center,
          runAlignment: WrapAlignment.center,
          spacing: 12,
          runSpacing: 12,
          children: [
            OutlinedButton(
              onPressed: widget.onBack,
              child: Text('Back'.tr(context)),
            ),
            FilledButton(
              onPressed: widget.onRetry,
              child: Text('Retry'.tr(context)),
            ),
          ],
        ),
      ],
    );

    final content =
        (widget.cardDecoration != null || widget.cardPadding != null)
        ? Container(
            padding: widget.cardPadding ?? const EdgeInsets.all(20),
            decoration: widget.cardDecoration,
            child: innerColumn,
          )
        : innerColumn;

    return Semantics(
      liveRegion: true,
      container: true,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final hasBoundedHeight = constraints.maxHeight.isFinite;
          final body = Padding(
            padding: widget.outerPadding,
            child: Center(child: content),
          );
          if (!hasBoundedHeight) {
            return body;
          }
          return SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: body,
            ),
          );
        },
      ),
    );
  }
}
