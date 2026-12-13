import 'package:flutter/foundation.dart';
import '../monetization/release_config_guard.dart';
import '../offline/offline_mode_service.dart';

/// API configuration for the backend server
class ApiConfig {
  /// Whether the app is currently configured in pure offline mode.
  static bool get isOfflineMode => OfflineModeService.instance.isOfflineMode;

  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://localhost:3000',
  );

  static String? get resolvedBaseUrl => ReleaseConfigGuard.resolveApiBaseUrl(
    baseUrl: baseUrl,
    isReleaseMode: kReleaseMode,
  );

  static bool get isBackendConfigured => resolvedBaseUrl != null;

  // Timeouts
  static const Duration connectTimeout = Duration(seconds: 30);
  static const Duration receiveTimeout = Duration(seconds: 30);

  // Strava OAuth Configuration
  // Inject via --dart-define=STRAVA_CLIENT_ID=... --dart-define=STRAVA_CLIENT_SECRET=...
  static const String stravaClientId = String.fromEnvironment(
    'STRAVA_CLIENT_ID',
    defaultValue: '',
  );
  static const String stravaClientSecret = String.fromEnvironment(
    'STRAVA_CLIENT_SECRET',
    defaultValue: '',
  );
  static bool get isStravaDirectOAuthConfigured =>
      stravaClientId.trim().isNotEmpty && stravaClientSecret.trim().isNotEmpty;
  static const String stravaRedirectUrl = String.fromEnvironment(
    'STRAVA_REDIRECT_URL',
    defaultValue: 'https://athletics-ivory.vercel.app',
  );

  // Strava OAuth URLs
  static const String stravaAuthUrl = 'https://www.strava.com/oauth/authorize';
  static const String stravaTokenUrl = 'https://www.strava.com/oauth/token';
  static const String stravaApiUrl = 'https://www.strava.com/api/v3';

  // Endpoints
  static const String healthEndpoint = '/health';
  static const String stravaConnectEndpoint = '/auth/strava/connect';
  static const String stravaCallbackEndpoint = '/auth/strava/callback';
  static const String stravaExchangeEndpoint = '/auth/strava/exchange';
  static const String stravaStatusEndpoint = '/auth/strava/status';
  static const String disconnectEndpoint = '/disconnect/strava';
  static const String activitiesEndpoint = '/activities';
  static const String statsEndpoint = '/stats';
  static const String syncEndpoint = '/activities/sync';
}
