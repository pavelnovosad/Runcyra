/// Release-mode guard preventing unconfigured placeholder payment keys or
/// Google test AdMob unit IDs from reaching store builds.
class ReleaseConfigGuard {
  ReleaseConfigGuard._();

  static const String _googleTestAdPrefix = 'ca-app-pub-3940256099942544/';

  /// Returns `true` when [key] is empty or still matches a placeholder token.
  static bool isPlaceholderRevenueCatKey(String key) {
    final normalized = key.trim();
    if (normalized.isEmpty) return true;
    final lower = normalized.toLowerCase();
    return lower.contains('your_revenuecat') ||
        lower.contains('placeholder') ||
        normalized.contains('REDACTED');
  }

  /// Returns `true` when [unitId] is empty or uses Google's sample AdMob unit IDs.
  static bool isGoogleTestAdUnit(String unitId) {
    final normalized = unitId.trim();
    if (normalized.isEmpty) return true;
    return normalized.startsWith(_googleTestAdPrefix);
  }

  /// Resolves the active RevenueCat SDK key or `null` when unsafe for release.
  static String? resolveRevenueCatKey({
    required String key,
    required bool isReleaseMode,
  }) {
    final normalized = key.trim();
    if (normalized.isEmpty) return null;
    if (isReleaseMode && isPlaceholderRevenueCatKey(normalized)) {
      return null;
    }
    return normalized;
  }

  /// Resolves the AdMob unit ID or `null` when a release build falls back to a test ID.
  static String? resolveAdUnitId({
    required String unitId,
    required bool isReleaseMode,
  }) {
    final normalized = unitId.trim();
    if (normalized.isEmpty) return null;
    if (isReleaseMode && isGoogleTestAdUnit(normalized)) {
      return null;
    }
    return normalized;
  }

  /// Returns `true` when [url] targets a local dev host, non-HTTPS origin, or redacted token.
  static bool isLocalOrUnsafeApiUrl(String url) {
    final normalized = url.trim();
    if (normalized.isEmpty || normalized.contains('REDACTED')) return true;
    final uri = Uri.tryParse(normalized);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) return true;
    final host = uri.host.toLowerCase();
    if (host == 'localhost' ||
        host == '127.0.0.1' ||
        host == '10.0.2.2' ||
        host == '0.0.0.0') {
      return true;
    }
    return uri.scheme.toLowerCase() != 'https';
  }

  /// Resolves the backend API base URL or `null` when unsafe for release builds.
  static String? resolveApiBaseUrl({
    required String baseUrl,
    required bool isReleaseMode,
  }) {
    final normalized = baseUrl.trim();
    if (normalized.isEmpty) return null;
    if (isReleaseMode && isLocalOrUnsafeApiUrl(normalized)) {
      return null;
    }
    return normalized;
  }
}
