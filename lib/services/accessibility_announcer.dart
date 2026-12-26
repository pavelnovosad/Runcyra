import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

/// Announces transient status messages to screen readers without moving focus
/// (WCAG 2.2 SC 4.1.3 Status Messages, Level AA) using the non-deprecated
/// multi-window-safe [SemanticsService.sendAnnouncement] API.
class AccessibilityAnnouncer {
  AccessibilityAnnouncer._();

  static Future<void> announce(
    BuildContext context,
    String message, {
    Assertiveness assertiveness = Assertiveness.polite,
  }) async {
    final trimmed = message.trim();
    if (trimmed.isEmpty) return;
    try {
      final view = View.maybeOf(context);
      if (view == null) return;
      final direction = Directionality.maybeOf(context) ?? TextDirection.ltr;
      await SemanticsService.sendAnnouncement(
        view,
        trimmed,
        direction,
        assertiveness: assertiveness,
      );
    } catch (_) {
      // Safe no-op in headless widget tests without a platform semantics channel.
    }
  }
}
