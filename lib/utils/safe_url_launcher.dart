import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

/// Safe URL launcher that validates the scheme before opening.
///
/// Prevents `javascript:`, `data:`, `file://`, and other dangerous scheme
/// injections that could arrive via RSS feeds, API responses, or deep links.
abstract final class SafeUrlLauncher {
  static const _allowedSchemes = {'https', 'http', 'mailto', 'tel'};

  /// Opens [url] in an external application.
  ///
  /// Returns false if the URL is rejected (bad scheme, malformed, or
  /// system says it cannot be launched).
  static Future<bool> launch(String url) async {
    final uri = Uri.tryParse(url.trim());
    if (uri == null) {
      if (kDebugMode) {
        debugPrint('[SafeUrlLauncher] Rejected malformed URL: $url');
      }
      return false;
    }

    if (!_allowedSchemes.contains(uri.scheme.toLowerCase())) {
      if (kDebugMode) {
        debugPrint('[SafeUrlLauncher] Rejected unsafe scheme: ${uri.scheme}');
      }
      return false;
    }

    // Additionally block cleartext HTTP on non-local hosts in release
    if (!kDebugMode && uri.scheme == 'http') {
      final host = uri.host.toLowerCase();
      final isLocal =
          host == 'localhost' || host == '127.0.0.1' || host == '10.0.2.2';
      if (!isLocal) {
        if (kDebugMode) {
          debugPrint('[SafeUrlLauncher] Blocked HTTP URL in release: $url');
        }
        return false;
      }
    }

    try {
      if (!await canLaunchUrl(uri)) return false;
      return launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (e) {
      if (kDebugMode) debugPrint('[SafeUrlLauncher] Launch failed: $e');
      return false;
    }
  }
}
