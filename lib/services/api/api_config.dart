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

  // Strava OAuth Configuration (client_secret stays strictly server-side;
  // only client_id and verified HTTPS App/Universal Link redirect live on client).
  static const String stravaClientId = String.fromEnvironment(
    'STRAVA_CLIENT_ID',
    defaultValue: '',
  );
  static const String stravaClientSecret = '';
  static bool get isStravaDirectOAuthConfigured => false;
  static const String stravaRedirectUrl = String.fromEnvironment(
    'STRAVA_REDIRECT_URL',
    defaultValue: 'https://runcyra.com/auth/strava/callback',
  );

  // Strava OAuth URLs
  static const String stravaAuthUrl = 'https://www.strava.com/oauth/authorize';
  static const String stravaTokenUrl = 'https://www.strava.com/oauth/token';
  static const String stravaApiUrl = 'https://www.strava.com/api/v3';

  // Endpoints (canonical /api/v1 contract)
  static const String healthEndpoint = '/health';
  static const String stravaConnectEndpoint = '/api/v1/auth/strava/connect';
  static const String stravaCallbackEndpoint = '/api/v1/auth/strava/callback';
  static const String stravaExchangeEndpoint = '/api/v1/auth/strava/exchange';
  static const String stravaStatusEndpoint = '/api/v1/auth/strava/status';
  static const String disconnectEndpoint = '/api/v1/auth/strava/disconnect';
  static const String activitiesEndpoint = '/api/v1/activities';
  static const String statsEndpoint = '/api/v1/stats';
  static const String syncEndpoint = '/api/v1/activities/sync';
}
