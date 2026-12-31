import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../api/api_client.dart';
import '../offline/offline_mode_service.dart';
import 'garmin_service.dart';

class GarminAuthService {
  static final GarminAuthService instance = GarminAuthService._internal();

  static const String _tokenKey = 'garmin_access_token';
  static const String _userIdKey = 'garmin_user_id';
  static const String _userKey = 'garmin_user_data';
  static const String _refreshTokenKey = 'garmin_refresh_token';
  static const String _stateKey = 'garmin_auth_state';
  static const String _codeKey = 'garmin_auth_code';
  static const String _expiresAtKey = 'garmin_token_expires_at';
  static const String _codeVerifierKey = 'garmin_pkce_code_verifier';
  static const String oauthRedirectUri =
      'https://runcyra.com/auth/garmin/callback';

  static const String _clientId = String.fromEnvironment(
    'GARMIN_CLIENT_ID',
    defaultValue: '',
  );

  // Garmin client_secret stays strictly server-side; never bundle secrets in the client binary.
  static bool get isDirectOAuthConfigured => false;

  @visibleForTesting
  String? clientIdOverride;

  final ApiClient _apiClient;

  static final http.Client _oauthHttpClient = http.Client();

  String? _currentUserId;
  bool _isConnected = false;
  Map<String, dynamic>? _userInfo;
  bool _initialized = false;
  Future<void>? _initFuture;
  String? _cachedAccessToken;
  DateTime? _cachedExpiresAt;
  String? _cachedRefreshToken;
  bool _tokenCacheLoaded = false;
  int _authEpoch = 0;
  Future<String?>? _inFlightRefresh;

  GarminAuthService._internal({ApiClient? apiClient})
    : _apiClient = apiClient ?? ApiClient.shared;

  factory GarminAuthService({ApiClient? apiClient}) {
    if (apiClient != null) {
      return GarminAuthService._internal(apiClient: apiClient);
    }
    return instance;
  }

  bool get isConnected => _isConnected;
  String? get currentUserId => _currentUserId;
  Map<String, dynamic>? get userInfo => _userInfo;
  ApiClient get apiClient => _apiClient;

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
      final userDataStr = prefs[_userKey];
      final expiresAtStr = prefs[_expiresAtKey];

      if (token != null && userId != null) {
        if (expiresAtStr != null) {
          final expiresAt = DateTime.tryParse(expiresAtStr);
          if (expiresAt != null && DateTime.now().isAfter(expiresAt)) {
            final refreshToken = prefs[_refreshTokenKey];
            if (refreshToken == null || refreshToken.isEmpty) {
              await _clearCredentials();
              return;
            }
          }
        }

        _currentUserId = userId;
        _isConnected = true;

        if (userDataStr != null) {
          try {
            _userInfo = jsonDecode(userDataStr) as Map<String, dynamic>;
          } catch (_) {
            _userInfo = null;
          }
        }
      }
    } catch (e) {
      debugPrint('[GarminAuth] Failed to load stored Garmin credentials: $e');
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
        _userKey,
        _refreshTokenKey,
        _stateKey,
        _codeKey,
        _expiresAtKey,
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
      debugPrint('[GarminAuth] Error reading secure storage: $e');
      return {};
    }
  }

  Future<void> _saveCredentials(
    String token,
    String userId,
    Map<String, dynamic>? user,
    DateTime? expiresAt,
    String? refreshToken,
  ) async {
    _authEpoch++;
    _cachedAccessToken = token;
    _cachedExpiresAt = expiresAt;
    _cachedRefreshToken = refreshToken != null && refreshToken.isNotEmpty
        ? refreshToken
        : null;
    _tokenCacheLoaded = true;
    await Future.wait([
      _secureStorage.write(key: _tokenKey, value: token),
      _secureStorage.write(key: _userIdKey, value: userId),
      user != null
          ? _secureStorage.write(key: _userKey, value: jsonEncode(user))
          : _secureStorage.delete(key: _userKey),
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

  Future<void> _clearCredentials() async {
    _authEpoch++;
    _cachedAccessToken = null;
    _cachedExpiresAt = null;
    _cachedRefreshToken = null;
    _tokenCacheLoaded = false;
    _inFlightRefresh = null;
    _initialized = false;
    await Future.wait([
      _secureStorage.delete(key: _tokenKey),
      _secureStorage.delete(key: _userIdKey),
      _secureStorage.delete(key: _userKey),
      _secureStorage.delete(key: _refreshTokenKey),
      _secureStorage.delete(key: _stateKey),
      _secureStorage.delete(key: _codeKey),
      _secureStorage.delete(key: _expiresAtKey),
      _secureStorage.delete(key: _codeVerifierKey),
    ]);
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

  Future<String> getConnectUrl() async {
    final effectiveClientId = (clientIdOverride ?? _clientId).trim();
    if (effectiveClientId.isEmpty) {
      throw StateError(
        'Garmin OAuth není nakonfigurován (chybí GARMIN_CLIENT_ID).',
      );
    }

    final random = Random.secure();
    final stateBytes = List<int>.generate(32, (_) => random.nextInt(256));
    final state = base64UrlEncode(stateBytes).replaceAll('=', '');
    final codeVerifier = _generatePkceVerifier();
    final codeChallenge = _computePkceChallenge(codeVerifier);
    await _secureStorage.write(key: _stateKey, value: state);
    await _secureStorage.write(key: _codeVerifierKey, value: codeVerifier);

    // Official Garmin OAuth 2.0 + PKCE (S256) Authorize URL with verified App/Universal Link
    return Uri.parse(
      'https://connect.garmin.com/oauth-service/oauth/authorize'
      '?client_id=${Uri.encodeComponent(effectiveClientId)}'
      '&redirect_uri=${Uri.encodeComponent(oauthRedirectUri)}'
      '&response_type=code'
      '&scope=activity,sleep,hrv'
      '&code_challenge=${Uri.encodeComponent(codeChallenge)}'
      '&code_challenge_method=S256'
      '&state=$state',
    ).toString();
  }

  Future<bool> handleDeepLink(Uri uri) async {
    try {
      if (OfflineModeService.instance.isOfflineMode) {
        debugPrint(
          '[GarminAuth] Offline Mode active — ignoring Garmin callback without consuming state.',
        );
        return false;
      }
      final params = uri.queryParameters;
      final code =
          params['code'] ?? params['oauth_verifier'] ?? params['token'];
      final state = params['state'];

      if (code == null) {
        debugPrint('[GarminAuth] No code/verifier in Garmin deep link');
        return false;
      }

      final storedState = await _secureStorage.read(key: _stateKey);
      if (storedState == null ||
          storedState.isEmpty ||
          state == null ||
          state.isEmpty ||
          state != storedState) {
        debugPrint('[GarminAuth] Missing or mismatched OAuth state parameter');
        return false;
      }

      return await exchangeCode(code);
    } catch (e) {
      debugPrint('[GarminAuth] Failed to handle Garmin deep link: $e');
      return false;
    }
  }

  Future<bool> exchangeCode(String code) async {
    // Attempt real direct OAuth exchange first, with a seamless sandbox fallback
    final success = await exchangeCodeDirect(code);
    if (success) {
      await _secureStorage.delete(key: _stateKey);
      await _secureStorage.delete(key: _codeKey);
      return true;
    }

    // Sandbox/Mock Fallback Mode if real OAuth server is offline or in development.
    //
    // Gated behind the same flag as the mock data it unlocks. Without the gate
    // a failed handshake still reported "Garmin Connect připojen" and every
    // downstream surface treated the fixture data as a live device feed.
    if (!GarminService.enableMockFallback) {
      debugPrint(
        '[GarminAuth] Garmin handshake failed and mock fallback is disabled.',
      );
      return false;
    }

    try {
      debugPrint(
        '[GarminAuth] Real Garmin handshake failed or in sandbox mode. Falling back to secure simulated sandbox.',
      );
      final mockAccessToken =
          'mock_garmin_access_token_${DateTime.now().millisecondsSinceEpoch}';
      final mockRefreshToken = 'mock_garmin_refresh_token_2026';
      final mockUserId = 'garmin_athlete_123';
      final mockExpiresAt = DateTime.now().add(const Duration(days: 30));
      final mockUserData = {
        'id': mockUserId,
        'name': 'Garmin Runner ⚡',
        'avatar':
            'https://static.garmincdn.com/com.garmin/connect/connect-logo.png',
      };

      await _saveCredentials(
        mockAccessToken,
        mockUserId,
        mockUserData,
        mockExpiresAt,
        mockRefreshToken,
      );

      _currentUserId = mockUserId;
      _userInfo = mockUserData;
      _isConnected = true;

      await _secureStorage.delete(key: _stateKey);
      await _secureStorage.delete(key: _codeKey);

      return true;
    } catch (e) {
      debugPrint(
        '[GarminAuth] Failed to exchange Garmin code in sandbox mode: $e',
      );
      return false;
    }
  }

  Future<bool> exchangeCodeDirect(String code) async {
    if (OfflineModeService.instance.isOfflineMode) {
      debugPrint(
        '[GarminAuth] Offline Mode active — skipping direct Garmin token exchange.',
      );
      return false;
    }
    if (!isDirectOAuthConfigured) {
      debugPrint(
        '[GarminAuth] Direct client-side Garmin token exchange is disabled; server-side OAuth exchange required.',
      );
      return false;
    }

    try {
      final codeVerifier = await _secureStorage.read(key: _codeVerifierKey);
      await _secureStorage.delete(key: _codeVerifierKey);
      final response = await _oauthHttpClient
          .post(
            Uri.parse('https://connect.garmin.com/oauth-service/oauth/token'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'client_id': _clientId,
              'code': code,
              'grant_type': 'authorization_code',
              'redirect_uri': oauthRedirectUri,
              if (codeVerifier != null && codeVerifier.isNotEmpty)
                'code_verifier': codeVerifier,
            }),
          )
          .timeout(const Duration(seconds: 4));

      if (response.statusCode < 200 || response.statusCode >= 300) {
        return false;
      }

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final accessToken = data['access_token'] as String;
      final refreshToken = data['refresh_token'] as String?;
      final userId = data['userId']?.toString() ?? 'garmin_user';
      final expiresSeconds = (data['expires_in'] as num?)?.toInt() ?? 3600;
      final expiresAt = DateTime.now().add(Duration(seconds: expiresSeconds));

      final userData = {
        'id': userId,
        'name': data['displayName'] ?? 'Garmin Athlete',
        'avatar':
            data['avatarUrl'] ??
            'https://static.garmincdn.com/com.garmin/connect/connect-logo.png',
      };

      await _saveCredentials(
        accessToken,
        userId,
        userData,
        expiresAt,
        refreshToken,
      );

      _currentUserId = userId;
      _userInfo = userData;
      _isConnected = true;
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<String?> getValidAuthToken() async {
    if (!_tokenCacheLoaded) {
      final epoch = _authEpoch;
      final prefs = await _getSecureStorage();
      if (epoch != _authEpoch) return null;
      _cachedAccessToken = prefs[_tokenKey];
      _cachedExpiresAt = prefs[_expiresAtKey] != null
          ? DateTime.tryParse(prefs[_expiresAtKey]!)
          : null;
      _cachedRefreshToken = prefs[_refreshTokenKey];
      _tokenCacheLoaded = true;
    }

    final token = _cachedAccessToken;
    final expiresAt = _cachedExpiresAt;
    final refreshToken = _cachedRefreshToken;

    if (token == null) return null;

    if (expiresAt != null &&
        DateTime.now().isBefore(
          expiresAt.subtract(const Duration(minutes: 5)),
        )) {
      return token;
    }

    // Expired or close to expiring, try refreshing (deduplicated across concurrent callers)
    if (refreshToken != null &&
        refreshToken.isNotEmpty &&
        !refreshToken.startsWith('mock_') &&
        isDirectOAuthConfigured) {
      final inFlight = _inFlightRefresh;
      if (inFlight != null) return inFlight;

      final epoch = _authEpoch;
      final future =
          _performTokenRefresh(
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

    return token;
  }

  Future<String?> _performTokenRefresh({
    required String currentToken,
    required String refreshToken,
    required int epoch,
  }) async {
    if (OfflineModeService.instance.isOfflineMode) {
      return currentToken;
    }
    try {
      final response = await _oauthHttpClient
          .post(
            Uri.parse('https://connect.garmin.com/oauth-service/oauth/token'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'client_id': _clientId,
              'grant_type': 'refresh_token',
              'refresh_token': refreshToken,
            }),
          )
          .timeout(const Duration(seconds: 4));

      if (epoch != _authEpoch) return null;

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final newToken = data['access_token'] as String;
        final newRefreshToken =
            data['refresh_token'] as String? ?? refreshToken;
        final expiresSeconds = (data['expires_in'] as num?)?.toInt() ?? 3600;
        final expiresAt = DateTime.now().add(Duration(seconds: expiresSeconds));

        await _saveCredentials(
          newToken,
          _currentUserId ?? 'garmin_user',
          _userInfo,
          expiresAt,
          newRefreshToken,
        );
        return newToken;
      }
    } catch (_) {
      // Fallback to existing token on refresh failure
    }
    return epoch == _authEpoch ? currentToken : null;
  }

  Future<bool> disconnect() async {
    try {
      await _clearCredentials();
      _currentUserId = null;
      _userInfo = null;
      _isConnected = false;
      return true;
    } catch (e) {
      debugPrint('[GarminAuth] Failed to disconnect Garmin: $e');
      return false;
    }
  }

  Future<void> clearAll() async {
    await _clearCredentials();
    _currentUserId = null;
    _userInfo = null;
    _isConnected = false;
  }
}
