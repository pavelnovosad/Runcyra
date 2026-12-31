import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../api/api_client.dart';
import '../api/api_config.dart';
import '../api/endpoints.dart';
import '../aws/aws_auth_service.dart';
import '../crash_reporting_service.dart';
import '../monetization/monetization_service.dart';
import '../offline/offline_mode_service.dart';

/// Service for handling Strava authentication with automatic deep link handling
class StravaAuthService {
  static final StravaAuthService instance = StravaAuthService._internal();

  static const String _tokenKey = 'strava_access_token';
  static const String _userIdKey = 'strava_user_id';
  static const String _athleteKey = 'strava_athlete_data';
  static const String _refreshTokenKey = 'strava_refresh_token';
  static const String _stateKey = 'strava_auth_state';
  static const String _codeKey = 'strava_auth_code';
  static const String _expiresAtKey = 'strava_token_expires_at';
  static const String _modeKey = 'strava_auth_mode';
  static const String _customSecretKey = 'strava_custom_client_secret';
  static const String _codeVerifierKey = 'strava_pkce_code_verifier';
  static const String oauthCallbackUrl =
      'https://runcyra.com/auth/strava/callback';

  static const String _backendMode = 'backend';
  static const String _directMode = 'direct';

  final ApiClient _apiClient;

  String? _currentUserId;
  bool _isConnected = false;
  Map<String, dynamic>? _athleteInfo;
  String _authMode = _backendMode;
  String? _lastError;
  String? _memoryState;
  String? _memoryCodeVerifier;
  Future<bool>? _inFlightDeepLink;
  String? _lastHandledCode;
  bool _initialized = false;
  Future<void>? _initFuture;
  DateTime? _cachedExpiresAt;
  String? _cachedRefreshToken;
  bool _tokenMetaCached = false;
  int _authEpoch = 0;
  Future<String?>? _inFlightRefresh;

  int? _rateLimit15Min;
  int? _rateLimitUsage15Min;
  int? _rateLimitDaily;
  int? _rateLimitUsageDaily;
  DateTime? _rateLimitResetTime;

  static final http.Client _oauthHttpClient = http.Client();
  static const Duration _oauthTimeout = Duration(seconds: 10);

  StravaAuthService._internal({ApiClient? apiClient})
    : _apiClient = apiClient ?? ApiClient.shared;

  factory StravaAuthService({ApiClient? apiClient}) {
    if (apiClient != null) {
      return StravaAuthService._internal(apiClient: apiClient);
    }
    return instance;
  }

  static const bool _allowMockSandboxEnv = bool.fromEnvironment(
    'ALLOW_MOCK_STRAVA',
    defaultValue: false,
  );

  @visibleForTesting
  bool? allowMockSandboxOverride;

  @visibleForTesting
  String? clientIdOverride;

  bool get isMockSandboxAllowed =>
      allowMockSandboxOverride ?? (kDebugMode || _allowMockSandboxEnv);

  static bool isPlaceholderSecret(String? value) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) return true;
    return trimmed == 'REDACTED_STRAVA_CLIENT_SECRET' ||
        trimmed.toLowerCase().contains('placeholder');
  }

  bool get isConnected => _isConnected;
  String? get currentUserId => _currentUserId;
  Map<String, dynamic>? get athleteInfo => _athleteInfo;
  ApiClient get apiClient => _apiClient;
  String? get authToken => _apiClient.authToken;
  bool get usesDirectStravaToken => _authMode == _directMode;
  String? get lastError => _lastError;

  int? get rateLimit15Min => _rateLimit15Min;
  int? get rateLimitUsage15Min => _rateLimitUsage15Min;
  int? get rateLimitDaily => _rateLimitDaily;
  int? get rateLimitUsageDaily => _rateLimitUsageDaily;
  bool get isRateLimited =>
      _rateLimitResetTime != null &&
      DateTime.now().isBefore(_rateLimitResetTime!);

  void updateRateLimitsFromHeaders(Map<String, String> headers) {
    try {
      final limitHeader =
          headers['x-ratelimit-limit'] ?? headers['X-RateLimit-Limit'];
      final usageHeader =
          headers['x-ratelimit-usage'] ?? headers['X-RateLimit-Usage'];
      if (limitHeader != null) {
        final parts = limitHeader.split(',');
        if (parts.isNotEmpty) _rateLimit15Min = int.tryParse(parts[0].trim());
        if (parts.length > 1) _rateLimitDaily = int.tryParse(parts[1].trim());
      }
      if (usageHeader != null) {
        final parts = usageHeader.split(',');
        if (parts.isNotEmpty) {
          _rateLimitUsage15Min = int.tryParse(parts[0].trim());
        }
        if (parts.length > 1) {
          _rateLimitUsageDaily = int.tryParse(parts[1].trim());
        }
      }
    } catch (e, st) {
      unawaited(
        CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'strava_rate_limit_header_parse_failed',
        ),
      );
    }
  }

  void markRateLimited({Duration resetIn = const Duration(minutes: 15)}) {
    _rateLimitResetTime = DateTime.now().add(resetIn);
    _lastError =
        'Byl dosažen limit Strava API (100 požadavků / 15 min). Zkuste to prosím za chvíli.';
  }

  Future<String> getClientSecret() async {
    try {
      final prefs = await _getSecureStorage();
      final custom = prefs[_customSecretKey];
      if (custom != null && custom.trim().isNotEmpty) {
        if (isPlaceholderSecret(custom)) {
          await _secureStorage.delete(key: _customSecretKey);
        } else {
          return custom.trim();
        }
      }
    } catch (e, st) {
      unawaited(
        CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'strava_get_client_secret_failed',
        ),
      );
    }
    if (!isPlaceholderSecret(ApiConfig.stravaClientSecret)) {
      return ApiConfig.stravaClientSecret.trim();
    }
    return '';
  }

  Future<void> setCustomClientSecret(String secret) async {
    await _secureStorage.write(key: _customSecretKey, value: secret.trim());
  }

  /// Get current auth token, reading from secure storage if needed
  Future<String?> getAuthToken() async {
    if (_apiClient.authToken != null && _apiClient.authToken!.isNotEmpty) {
      return _apiClient.authToken;
    }
    final prefs = await _getSecureStorage();
    return prefs[_tokenKey];
  }

  Map<String, String> _extractAuthParams(Uri uri) {
    final params = <String, String>{...uri.queryParameters};
    if (uri.fragment.isEmpty) {
      return params;
    }

    try {
      final fragmentParams = Uri.splitQueryString(uri.fragment);
      params.addAll(fragmentParams);
    } catch (e, st) {
      // Ignore non-query fragments.
      unawaited(
        CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'strava_extract_auth_fragment_failed',
        ),
      );
    }
    return params;
  }

  /// Initialize the service and load stored token (guarded against duplicate init calls).
  Future<void> init({bool force = false}) {
    if (!force && _initialized) return Future.value();
    if (!force && _initFuture != null) return _initFuture!;
    final future = _performInit().whenComplete(() {
      _initFuture = null;
      _initialized = true;
    });
    _initFuture = future;
    return future;
  }

  Future<void> _performInit() async {
    try {
      final prefs = await _getSecureStorage();
      final token = prefs[_tokenKey];
      final userId = prefs[_userIdKey];
      final athleteDataStr = prefs[_athleteKey];
      final expiresAtStr = prefs[_expiresAtKey];
      _authMode = prefs[_modeKey] ?? _backendMode;

      if (token != null && userId != null) {
        // Check if token is expired
        if (expiresAtStr != null) {
          final expiresAt = DateTime.tryParse(expiresAtStr);
          if (expiresAt != null &&
              DateTime.now().isAfter(expiresAt) &&
              !usesDirectStravaToken) {
            // Token expired, clear credentials
            await _clearCredentials();
            return;
          }
        }

        _apiClient.setAuthToken(token);
        if (!usesDirectStravaToken) {
          ApiClient.setGlobalAuthToken(token);
        }
        _currentUserId = userId;
        _isConnected = true;

        if (athleteDataStr != null) {
          try {
            _athleteInfo = jsonDecode(athleteDataStr) as Map<String, dynamic>;
          } catch (_) {
            _athleteInfo = null;
          }
        }

        await checkConnectionStatus();
      }
    } catch (e) {
      debugPrint('[StravaAuth] Failed to load stored credentials: $e');
    }
  }

  static const _secureStorage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
    ),
  );

  Future<Map<String, String>> _getSecureStorage() async {
    try {
      const keys = <String>[
        _tokenKey,
        _userIdKey,
        _athleteKey,
        _refreshTokenKey,
        _stateKey,
        _codeKey,
        _expiresAtKey,
        _modeKey,
        _customSecretKey,
        _codeVerifierKey,
      ];
      final values = await Future.wait(
        keys.map((key) => _secureStorage.read(key: key)),
      );
      final map = <String, String>{};
      for (var i = 0; i < keys.length; i++) {
        final value = values[i];
        if (value != null) {
          map[keys[i]] = value;
        }
      }
      return map;
    } catch (e) {
      debugPrint('[StravaAuth] Error reading secure storage: $e');
      return {};
    }
  }

  Future<void> _saveCredentials(
    String token,
    String userId,
    Map<String, dynamic>? athlete,
    DateTime? expiresAt,
    String? refreshToken,
  ) async {
    _authEpoch++;
    _cachedExpiresAt = expiresAt;
    _cachedRefreshToken = refreshToken != null && refreshToken.isNotEmpty
        ? refreshToken
        : null;
    _tokenMetaCached = true;
    await Future.wait([
      _secureStorage.write(key: _tokenKey, value: token),
      _secureStorage.write(key: _userIdKey, value: userId),
      athlete != null
          ? _secureStorage.write(key: _athleteKey, value: jsonEncode(athlete))
          : _secureStorage.delete(key: _athleteKey),
      expiresAt != null
          ? _secureStorage.write(
              key: _expiresAtKey,
              value: expiresAt.toIso8601String(),
            )
          : _secureStorage.delete(key: _expiresAtKey),
      refreshToken != null && refreshToken.isNotEmpty
          ? _secureStorage.write(key: _refreshTokenKey, value: refreshToken)
          : _secureStorage.delete(key: _refreshTokenKey),
    ]);
  }

  Future<void> _setAuthMode(String mode) async {
    _authMode = mode;
    await _secureStorage.write(key: _modeKey, value: mode);
  }

  Future<void> _clearCredentials() async {
    _authEpoch++;
    _cachedExpiresAt = null;
    _cachedRefreshToken = null;
    _tokenMetaCached = false;
    _inFlightRefresh = null;
    await _secureStorage.delete(key: _tokenKey);
    await _secureStorage.delete(key: _userIdKey);
    _initialized = false;
    await Future.wait([
      _secureStorage.delete(key: _tokenKey),
      _secureStorage.delete(key: _userIdKey),
      _secureStorage.delete(key: _athleteKey),
      _secureStorage.delete(key: _refreshTokenKey),
      _secureStorage.delete(key: _stateKey),
      _secureStorage.delete(key: _codeKey),
      _secureStorage.delete(key: _expiresAtKey),
      _secureStorage.delete(key: _modeKey),
      _secureStorage.delete(key: _customSecretKey),
      _secureStorage.delete(key: _codeVerifierKey),
    ]);
    _memoryCodeVerifier = null;
  }

  String _generatePkceVerifier() {
    final random = Random.secure();
    final bytes = List<int>.generate(32, (_) => random.nextInt(256));
    return base64UrlEncode(bytes).replaceAll('=', '');
  }

  String _computePkceChallenge(String verifier) {
    final digest = sha256.convert(utf8.encode(verifier));
    return base64UrlEncode(digest.bytes).replaceAll('=', '');
  }

  /// Get the OAuth URL with PKCE (S256) challenge and HTTPS App/Universal Link redirect
  Future<String> getConnectUrl({bool forceApproval = false}) async {
    final clientId = (clientIdOverride ?? ApiConfig.stravaClientId).trim();
    if (clientId.isEmpty) {
      throw StateError(
        'Strava OAuth není nakonfigurován (chybí STRAVA_CLIENT_ID).',
      );
    }
    // The state parameter is the only thing binding the callback to this
    // device. A millisecond timestamp is guessable — an hour of candidates is
    // a few million values — so it is drawn from a cryptographic source.
    final random = Random.secure();
    final state = List<int>.generate(
      24,
      (_) => random.nextInt(256),
    ).map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
    final codeVerifier = _generatePkceVerifier();
    final codeChallenge = _computePkceChallenge(codeVerifier);
    _memoryState = state;
    _memoryCodeVerifier = codeVerifier;
    await _secureStorage.write(key: _stateKey, value: state);
    await _secureStorage.write(key: _codeVerifierKey, value: codeVerifier);

    final configuredRedirect = Uri.tryParse(ApiConfig.stravaRedirectUrl);
    final effectiveRedirectUrl =
        (configuredRedirect != null &&
            configuredRedirect.scheme == 'https' &&
            configuredRedirect.host == 'runcyra.com' &&
            configuredRedirect.path.startsWith('/auth/'))
        ? configuredRedirect.toString()
        : oauthCallbackUrl;
    final approvalPrompt = forceApproval ? 'force' : 'auto';
    return Uri.parse(
      '${ApiConfig.stravaAuthUrl}'
      '?client_id=$clientId'
      '&redirect_uri=${Uri.encodeComponent(effectiveRedirectUrl)}'
      '&response_type=code'
      '&scope=read,profile:read_all,activity:read_all'
      '&approval_prompt=$approvalPrompt'
      '&code_challenge=${Uri.encodeComponent(codeChallenge)}'
      '&code_challenge_method=S256'
      '&state=$state',
    ).toString();
  }

  /// Handle callback from domain-verified HTTPS Universal/App Link or debug custom scheme
  Future<bool> handleDeepLink(Uri uri) async {
    final params = _extractAuthParams(uri);
    final code = params['code'];

    if (code != null && code == _lastHandledCode && _isConnected) {
      if (kDebugMode) {
        debugPrint('[StravaAuth] Deep link already handled and connected.');
      }
      return true;
    }

    if (_inFlightDeepLink != null) {
      debugPrint(
        '[StravaAuth] Deep link exchange already in flight. Waiting for completion.',
      );
      return await _inFlightDeepLink!;
    }

    final future = _processDeepLink(uri, params, code);
    _inFlightDeepLink = future;
    try {
      final success = await future;
      if (success && code != null) {
        _lastHandledCode = code;
      }
      return success;
    } finally {
      if (identical(_inFlightDeepLink, future)) {
        _inFlightDeepLink = null;
      }
    }
  }

  Future<bool> _processDeepLink(
    Uri uri,
    Map<String, String> params,
    String? code,
  ) async {
    try {
      if (OfflineModeService.instance.isOfflineMode) {
        _lastError = 'Offline Mode is active. Connect online to link Strava.';
        return false;
      }
      final state = params['state'];
      final error = params['error'];
      final exchangeCodeValue = params['exchangeCode'];

      // Check for error from Strava
      if (error != null) {
        _lastError = 'Strava vrátila chybu: $error';
        debugPrint('[StravaAuth] Strava auth error: $error');
        return false;
      }

      // Cryptographic state verification: protects against OAuth CSRF and deep-link injection
      final storedState =
          (await _secureStorage.read(key: _stateKey)) ?? _memoryState;
      if (storedState == null ||
          storedState.isEmpty ||
          state == null ||
          state.isEmpty ||
          state != storedState) {
        _lastError =
            'Chyba zabezpečení: Chybějící nebo neplatný state parametr.';
        if (kDebugMode) {
          debugPrint(
            '[StravaAuth] Missing or mismatched OAuth state parameter.',
          );
        }
        return false;
      }

      // Exchange one-time opaque code over TLS-pinned POST instead of reading raw tokens from deep-link params.
      if (exchangeCodeValue != null && exchangeCodeValue.isNotEmpty) {
        final redeemed = await redeemExchangeCode(exchangeCodeValue);
        if (redeemed) {
          _lastError = null;
          await _secureStorage.delete(key: _stateKey);
          await _secureStorage.delete(key: _codeKey);
          _memoryState = null;
        }
        return redeemed;
      }

      if (code == null) {
        _lastError = 'V přesměrování chybí autorizační kód (code).';
        debugPrint('[StravaAuth] No code in deep link');
        return false;
      }

      // Store code for later exchange
      await _secureStorage.write(key: _codeKey, value: code);

      // Exchange code for backend JWT and Strava connection data
      var success = false;
      final isLocalhost =
          ApiConfig.baseUrl.contains('localhost') ||
          ApiConfig.baseUrl.contains('127.0.0.1');
      final isMobileDevice =
          !kIsWeb &&
          (defaultTargetPlatform == TargetPlatform.iOS ||
              defaultTargetPlatform == TargetPlatform.android);

      if (!isLocalhost || !isMobileDevice) {
        success = await exchangeCode(code);
      }
      if (!success) {
        success = await exchangeCodeDirect(code);
      }
      if (success) {
        _lastError = null;
        await _secureStorage.delete(key: _stateKey);
        await _secureStorage.delete(key: _codeKey);
        _memoryState = null;
      }
      return success;
    } catch (e) {
      _lastError = 'Chyba při zpracování: $e';
      debugPrint('[StravaAuth] Failed to handle deep link: $e');
      return false;
    }
  }

  /// Connect to Strava - opens browser
  Future<bool> connect() async {
    try {
      await getConnectUrl();
      // Use app_links or flutter_web_auth to open browser
      // For now, return the URL so the UI can launch it
      return true;
    } catch (e) {
      debugPrint('[StravaAuth] Connect failed: $e');
      return false;
    }
  }

  /// Exchange authorization code for JWT token
  Future<bool> exchangeCode(String code) async {
    if (code == 'mock_code_sandbox') {
      if (!isMockSandboxAllowed) {
        _lastError = 'Sandbox režim Strava není v produkčním buildu povolen.';
        return false;
      }
      final mockAccessToken =
          'mock_strava_access_token_${DateTime.now().millisecondsSinceEpoch}';
      final mockRefreshToken = 'mock_strava_refresh_token_2026';
      final mockUserId = 'strava_sandbox_athlete';
      final mockExpiresAt = DateTime.now().add(const Duration(days: 30));
      final mockUserData = {
        'id': mockUserId,
        'name': 'Strava Athlete 🏃',
        'avatar':
            'https://dgalywyr8gx36.cloudfront.net/pictures/athletes/placeholder.png',
      };

      await _saveCredentials(
        mockAccessToken,
        mockUserId,
        mockUserData,
        mockExpiresAt,
        mockRefreshToken,
      );
      await _setAuthMode(_directMode);

      _apiClient.setAuthToken(mockAccessToken);
      _currentUserId = mockUserId;
      _athleteInfo = mockUserData;
      _isConnected = true;

      await _secureStorage.delete(key: _stateKey);
      await _secureStorage.delete(key: _codeKey);
      return true;
    }

    try {
      final googleUser = AwsAuthService.instance.currentUser;
      final response = await _apiClient
          .post(
            Endpoints.stravaExchange,
            body: {
              'code': code,
              if (googleUser != null) 'userId': googleUser.id,
              if ((googleUser?.email ?? '').trim().isNotEmpty)
                'email': googleUser!.email!.trim(),
            },
            requiresAuth: false,
          )
          .timeout(const Duration(seconds: 3));

      return await _applyBackendExchangeResponse(response);
    } catch (e) {
      debugPrint('[StravaAuth] Failed to exchange code: $e');
      return false;
    }
  }

  /// Redeems a short-lived single-use OAuth exchange code returned by backend callback.
  Future<bool> redeemExchangeCode(String exchangeCode) async {
    try {
      final codeVerifier =
          (await _secureStorage.read(key: _codeVerifierKey)) ??
          _memoryCodeVerifier;
      await _secureStorage.delete(key: _codeVerifierKey);
      _memoryCodeVerifier = null;
      final response = await _apiClient
          .post(
            Endpoints.stravaExchange,
            body: {
              'exchangeCode': exchangeCode,
              if (codeVerifier != null && codeVerifier.isNotEmpty)
                'code_verifier': codeVerifier,
            },
            requiresAuth: false,
          )
          .timeout(const Duration(seconds: 5));

      return await _applyBackendExchangeResponse(response);
    } catch (e) {
      debugPrint('[StravaAuth] Failed to redeem exchange code: $e');
      return false;
    }
  }

  Future<bool> _applyBackendExchangeResponse(
    Map<String, dynamic> response,
  ) async {
    final token = response['token'] as String;
    final userData = response['user'] as Map<String, dynamic>;
    final userId = userData['id']?.toString() ?? 'strava_user';
    final stravaData = response['strava'] as Map<String, dynamic>?;

    if (stravaData != null &&
        (stravaData['accessToken'] as String?)?.isNotEmpty == true) {
      final athleteId = stravaData['athleteId']?.toString() ?? userId;
      final athlete = <String, dynamic>{
        'id': athleteId,
        'name': userData['athleteName'],
        'avatar': userData['athleteAvatar'],
      };

      await _saveCredentials(
        stravaData['accessToken'] as String,
        athleteId,
        athlete,
        stravaData['expiresAt'] != null
            ? DateTime.tryParse(stravaData['expiresAt'].toString())
            : null,
        stravaData['refreshToken']?.toString(),
      );
      await _setAuthMode(_directMode);

      _apiClient.setAuthToken(stravaData['accessToken'] as String);
      _currentUserId = athleteId;
      _athleteInfo = athlete;
      _isConnected = true;
      await _secureStorage.delete(key: _stateKey);
      await _secureStorage.delete(key: _codeKey);
      return true;
    }

    await _saveCredentials(token, userId, userData, null, null);
    await _setAuthMode(_backendMode);

    _apiClient.setAuthToken(token);
    ApiClient.setGlobalAuthToken(token);
    _currentUserId = userId;
    _athleteInfo = userData;
    _isConnected = true;
    final uuidPattern = RegExp(
      r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
    );
    if (uuidPattern.hasMatch(userId)) {
      unawaited(MonetizationService.instance.identifyUser(userId: userId));
    }
    await _secureStorage.delete(key: _stateKey);
    await _secureStorage.delete(key: _codeKey);

    return true;
  }

  /// Check the current connection status
  Future<bool> checkConnectionStatus() async {
    if (!_isConnected || _currentUserId == null) {
      _isConnected = false;
      return false;
    }

    if (usesDirectStravaToken) {
      final token = await getValidAuthToken();
      _isConnected = token != null && token.isNotEmpty;
      return _isConnected;
    }

    try {
      final response = await _apiClient.get(Endpoints.stravaStatus);
      _isConnected = response['connected'] as bool? ?? false;

      if (_isConnected && response['athlete'] != null) {
        _athleteInfo = response['athlete'] as Map<String, dynamic>;
        // Update stored athlete data
        await _secureStorage.write(
          key: _athleteKey,
          value: jsonEncode(_athleteInfo),
        );
      }

      return _isConnected;
    } catch (e) {
      _isConnected = false;
      return false;
    }
  }

  /// Disconnect from Strava
  Future<bool> disconnect() async {
    if (!_isConnected) return true;

    try {
      if (!usesDirectStravaToken) {
        await _apiClient.post(Endpoints.disconnectStrava);
      }

      final wasBackendMode = !usesDirectStravaToken;
      await _clearCredentials();
      _apiClient.setAuthToken(null);
      if (wasBackendMode) {
        ApiClient.setGlobalAuthToken(null);
      }
      _currentUserId = null;
      _isConnected = false;
      _athleteInfo = null;
      _authMode = _backendMode;

      return true;
    } catch (e) {
      debugPrint('[StravaAuth] Failed to disconnect: $e');
      return false;
    }
  }

  /// Clear all stored data (for logout)
  Future<void> clearAll() async {
    await _clearCredentials();
    _apiClient.setAuthToken(null);
    ApiClient.setGlobalAuthToken(null);
    _currentUserId = null;
    _isConnected = false;
    _athleteInfo = null;
    _authMode = _backendMode;
  }

  Future<bool> exchangeCodeDirect(String code) async {
    if (OfflineModeService.instance.isOfflineMode) {
      _lastError = 'Offline Mode is active. Connect online to link Strava.';
      return false;
    }
    final secret = await getClientSecret();
    if (isPlaceholderSecret(secret)) {
      _lastError =
          'Chybí platný Strava Client Secret. Nastavte jej v aplikaci nebo přejděte na strava.com/settings/api.';
      debugPrint(
        '[StravaAuth] Direct token exchange failed: Strava client_secret is missing or redacted. '
        'Please provide STRAVA_CLIENT_SECRET via --dart-define or in app settings.',
      );
      return false;
    }

    try {
      final response = await _oauthHttpClient
          .post(
            Uri.parse(ApiConfig.stravaTokenUrl),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'client_id': ApiConfig.stravaClientId,
              'client_secret': secret,
              'code': code,
              'grant_type': 'authorization_code',
            }),
          )
          .timeout(const Duration(seconds: 10));

      if (response.headers.isNotEmpty) {
        updateRateLimitsFromHeaders(response.headers);
      }

      if (response.statusCode < 200 || response.statusCode >= 300) {
        debugPrint(
          '[StravaAuth] Direct token exchange failed: ${response.statusCode} - ${response.body}',
        );
        try {
          final errorBody = jsonDecode(response.body);
          if (errorBody is Map &&
              errorBody['message'] == 'Authorization Error') {
            _lastError =
                'Strava zamítla ověření aplikace (Client Secret je neplatný nebo byl na strava.com přegenerován).';
          } else if (errorBody is Map && errorBody['message'] != null) {
            _lastError = 'Strava API: ${errorBody['message']}';
          } else {
            _lastError = 'Chyba Strava API (HTTP ${response.statusCode})';
          }
        } catch (_) {
          _lastError = 'Chyba Strava API (HTTP ${response.statusCode})';
        }
        return false;
      }

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final athleteData = data['athlete'] is Map<String, dynamic>
          ? data['athlete'] as Map<String, dynamic>
          : data['athlete'] is Map
          ? Map<String, dynamic>.from(data['athlete'] as Map)
          : null;
      final athleteId = athleteData?['id']?.toString() ?? 'strava_user';
      final athlete = athleteData == null
          ? null
          : {
              'id': athleteId,
              'name':
                  '${athleteData['firstname'] ?? ''} ${athleteData['lastname'] ?? ''}'
                      .trim(),
              'avatar': athleteData['profile'],
            };
      final expiresAt = data['expires_at'] is num
          ? DateTime.fromMillisecondsSinceEpoch(
              (data['expires_at'] as num).toInt() * 1000,
            )
          : null;

      await _saveCredentials(
        data['access_token'] as String,
        athleteId,
        athlete,
        expiresAt,
        data['refresh_token']?.toString(),
      );
      await _setAuthMode(_directMode);

      _apiClient.setAuthToken(data['access_token'] as String);
      _currentUserId = athleteId;
      _athleteInfo = athlete;
      _isConnected = true;
      _lastError = null;

      return true;
    } catch (e) {
      _lastError = 'Chyba při komunikaci se Stravou: $e';
      debugPrint('[StravaAuth] Direct exchange failed: $e');
      return false;
    }
  }

  Future<String?> getValidAuthToken() async {
    final token = _apiClient.authToken;
    if (token != null && token.startsWith('mock_')) {
      return token;
    }
    if (!usesDirectStravaToken) {
      return token;
    }

    if (!_tokenMetaCached) {
      final epoch = _authEpoch;
      final results = await Future.wait<String?>([
        _secureStorage.read(key: _expiresAtKey),
        _secureStorage.read(key: _refreshTokenKey),
      ]);
      if (epoch != _authEpoch) {
        return _apiClient.authToken;
      }
      _cachedExpiresAt = results[0] != null
          ? DateTime.tryParse(results[0]!)
          : null;
      _cachedRefreshToken = results[1];
      _tokenMetaCached = true;
    }

    final expiresAt = _cachedExpiresAt;
    final refreshToken = _cachedRefreshToken;

    if (token != null &&
        token.isNotEmpty &&
        (expiresAt == null ||
            DateTime.now().isBefore(
              expiresAt.subtract(const Duration(minutes: 2)),
            ))) {
      return token;
    }

    if (refreshToken == null || refreshToken.isEmpty) {
      return token;
    }

    final inFlight = _inFlightRefresh;
    if (inFlight != null) {
      return inFlight;
    }

    final epoch = _authEpoch;
    final future =
        _refreshDirectToken(
          currentToken: token,
          refreshToken: refreshToken,
          epoch: epoch,
        ).whenComplete(() {
          if (_authEpoch == epoch) {
            _inFlightRefresh = null;
          }
        });
    _inFlightRefresh = future;
    return future;
  }

  Future<String?> _refreshDirectToken({
    required String? currentToken,
    required String refreshToken,
    required int epoch,
  }) async {
    if (OfflineModeService.instance.isOfflineMode) {
      return currentToken;
    }
    final secret = await getClientSecret();
    if (epoch != _authEpoch) return null;
    if (isPlaceholderSecret(secret)) {
      debugPrint(
        '[StravaAuth] Direct token refresh skipped: Strava client_secret is unconfigured/redacted.',
      );
      return currentToken;
    }

    try {
      final response = await _oauthHttpClient
          .post(
            Uri.parse(ApiConfig.stravaTokenUrl),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'client_id': ApiConfig.stravaClientId,
              'client_secret': secret,
              'grant_type': 'refresh_token',
              'refresh_token': refreshToken,
            }),
          )
          .timeout(_oauthTimeout);

      if (epoch != _authEpoch) return null;

      if (response.headers.isNotEmpty) {
        updateRateLimitsFromHeaders(response.headers);
      }

      if (response.statusCode < 200 || response.statusCode >= 300) {
        debugPrint(
          '[StravaAuth] Direct token refresh failed: ${response.statusCode}',
        );
        return currentToken;
      }

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final newToken = data['access_token'] as String?;
      if (newToken == null || newToken.isEmpty) {
        return currentToken;
      }

      final newExpiresAt = data['expires_at'] is num
          ? DateTime.fromMillisecondsSinceEpoch(
              (data['expires_at'] as num).toInt() * 1000,
            )
          : null;

      await _saveCredentials(
        newToken,
        _currentUserId ?? 'strava_user',
        _athleteInfo,
        newExpiresAt,
        data['refresh_token']?.toString() ?? refreshToken,
      );
      await _setAuthMode(_directMode);
      _apiClient.setAuthToken(newToken);
      return newToken;
    } catch (e) {
      debugPrint('[StravaAuth] Direct token refresh failed: $e');
      if (epoch != _authEpoch) return null;
      return currentToken;
    }
  }
}
