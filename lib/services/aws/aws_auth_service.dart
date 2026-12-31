import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

import '../../models/user_profile.dart';
import '../crash_reporting_service.dart';
import '../security/app_security_service.dart';
import '../security/secure_storage_service.dart';
import '../security/spki_pinning_service.dart';
import '../api/api_client.dart';
import '../api/api_config.dart';
import 'aws_backup_service.dart';
import 'aws_config.dart';
import 'aws_request_signer.dart';
import '../monetization/monetization_service.dart';
import '../privacy/privacy_consent_service.dart';
import '../sync/aws_sync_service.dart';
import '../training/training_service.dart';

/// Thrown when a user explicitly cancels a sign-in or authentication prompt.
class AuthCanceledException implements Exception {
  final String message;
  const AuthCanceledException([
    this.message = 'Authentication canceled by user.',
  ]);

  @override
  String toString() => message;
}

class AwsAuthService {
  AwsAuthService._();

  static final AwsAuthService instance = AwsAuthService._();
  static const String oauthRedirectUri =
      'https://runcyra.com/auth/aws/callback';
  static String get _awsEndpoint => AwsConfig.awsEndpoint;
  static String get _secretKey => AwsConfig.hmacSecretKey;
  static const _secureStorage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
    ),
  );

  final StreamController<AuthState> _authEventController =
      StreamController<AuthState>.broadcast();

  Stream<AuthState> get onAuthStateChange => _authEventController.stream;

  bool _initialized = false;
  bool _isSignedIn = false;
  String? _authProvider; // 'google' | 'apple'
  String? _userId;
  String? _email;
  static const String _backendUuidKey = 'backend_user_uuid';
  static final RegExp _uuidRegex = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  );

  String? _displayName;
  String? _photoUrl;
  String? _accessToken;
  String? _backendUserId;
  String? _lastDeleteFailureReason;
  bool _lastSignOutBackupFailed = false;
  int _authEpoch = 0;

  bool get isConfigured => true;
  bool get isReady => _initialized;
  bool get isSignedIn => _isSignedIn;
  String? get authProvider => _authProvider;
  String? get currentAccessToken => _accessToken;
  String? get backendUserId => _backendUserId;
  String? get lastDeleteFailureReason => _lastDeleteFailureReason;
  bool get lastSignOutBackupFailed => _lastSignOutBackupFailed;
  bool get isAppleAuth => _authProvider == 'apple';
  bool get isGoogleAuth =>
      _authProvider == 'google' || (_isSignedIn && _authProvider != 'apple');

  String _generateRequestNonce() => AwsRequestSigner.generateNonce();

  /// Securely hashes a payload using HMAC-SHA256.
  String _generateHMACSignature(String payload) =>
      AwsRequestSigner.signPayload(key: _secretKey, payload: payload);

  User? get currentUser {
    if (!_isSignedIn || _userId == null) return null;
    return User(
      id: _userId!,
      appMetadata: const {},
      userMetadata: {
        'full_name': _displayName ?? 'Google Athlete',
        'name': _displayName ?? 'Google Athlete',
        'avatar_url': _photoUrl ?? '',
      },
      aud: 'authenticated',
      email: _email,
      createdAt: DateTime.now().toIso8601String(),
    );
  }

  String get displayName {
    if (!_isSignedIn) return 'Not signed in';
    return _displayName ?? _email ?? 'Google account';
  }

  String? get email => _email;

  Future<void> init() async {
    if (_initialized) return;

    // Load credentials from SecureStorageService (AES-encrypted storage)
    final secureStorage = SecureStorageService.instance;
    final storedSignedIn = secureStorage.get('aws_auth_signed_in');

    if (storedSignedIn is bool) {
      _isSignedIn = storedSignedIn;
      _authProvider = secureStorage.getString('aws_auth_provider') ?? 'google';
      _userId = secureStorage.getString('aws_auth_user_id');
      _email = secureStorage.getString('aws_auth_email');
      _displayName = secureStorage.getString('aws_auth_display_name');
      _photoUrl = secureStorage.getString('aws_auth_photo_url');
      _backendUserId = secureStorage.getString(_backendUuidKey);
      _accessToken =
          secureStorage.getString('auth_token') ??
          secureStorage.getString('aws_oidc_id_token');
      if (_isSignedIn &&
          _accessToken != null &&
          _accessToken!.isNotEmpty &&
          _isHs256Jwt(_accessToken!)) {
        ApiClient.setGlobalAuthToken(_accessToken);
      }
    } else {
      // Migrate legacy credentials from plaintext SharedPreferences if present
      try {
        final prefs = await SharedPreferences.getInstance();
        if (prefs.containsKey('aws_auth_signed_in')) {
          _isSignedIn = prefs.getBool('aws_auth_signed_in') ?? false;
          _userId = prefs.getString('aws_auth_user_id');
          _email = prefs.getString('aws_auth_email');
          _displayName = prefs.getString('aws_auth_display_name');
          _photoUrl = prefs.getString('aws_auth_photo_url');

          // Securely write to AES-encrypted storage in a single batch
          await secureStorage.putAll({
            'aws_auth_signed_in': _isSignedIn,
            if (_userId != null) 'aws_auth_user_id': _userId,
            if (_email != null) 'aws_auth_email': _email,
            if (_displayName != null) 'aws_auth_display_name': _displayName,
            if (_photoUrl != null) 'aws_auth_photo_url': _photoUrl,
          });

          // Purge cleartext credentials from SharedPreferences concurrently
          await Future.wait([
            prefs.remove('aws_auth_signed_in'),
            prefs.remove('aws_auth_user_id'),
            prefs.remove('aws_auth_email'),
            prefs.remove('aws_auth_display_name'),
            prefs.remove('aws_auth_photo_url'),
          ]);
          debugPrint(
            "Legacy AWS session credentials securely migrated from SharedPreferences to SecureStorageService.",
          );
        }
      } catch (e) {
        debugPrint("AWS Session migration failed: $e");
      }
    }

    _initialized = true;
    final revenueCatUuid = _resolveCanonicalUuid(_backendUserId, _userId);
    if (_isSignedIn && revenueCatUuid != null) {
      unawaited(
        MonetizationService.instance.identifyUser(
          userId: revenueCatUuid,
          email: _email,
        ),
      );
    } else if (_isSignedIn) {
      unawaited(ensureBackendUserUuid());
    }
    debugPrint(
      "AWS Authentication Engine initialized. Signed In: $_isSignedIn",
    );
  }

  GoogleSignIn _buildGoogleSignIn() {
    final useIosClient =
        defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS;

    return GoogleSignIn(
      clientId: useIosClient && AwsConfig.googleIosClientId.isNotEmpty
          ? AwsConfig.googleIosClientId
          : null,
      serverClientId: AwsConfig.googleWebClientId.isNotEmpty
          ? AwsConfig.googleWebClientId
          : null,
      scopes: const <String>['email', 'profile'],
    );
  }

  Future<AuthResponse> signInWithGoogle() async {
    final googleSignIn = _buildGoogleSignIn();
    final GoogleSignInAccount? googleUser;
    try {
      googleUser = await googleSignIn.signIn();
    } catch (e) {
      debugPrint("Google Sign-In exception: $e");
      rethrow;
    }

    if (googleUser == null) {
      throw const AuthCanceledException('Google sign-in was canceled.');
    }

    String? idToken;
    try {
      final googleAuth = await googleUser.authentication;
      idToken = googleAuth.idToken;
    } catch (e) {
      debugPrint("Google authentication token retrieval failed: $e");
    }

    String googleUid = googleUser.id;
    String verifiedEmail = googleUser.email;
    String verifiedName = googleUser.displayName ?? 'Google Athlete';
    String verifiedPhoto = googleUser.photoUrl ?? '';
    String? sessionKey;

    // If AWS Serverless endpoint is actively configured, verify with AWS backend
    if (AwsConfig.isConfigured && idToken != null && idToken.isNotEmpty) {
      try {
        final requestBody = json.encode({"idToken": idToken});
        final timestamp = (DateTime.now().millisecondsSinceEpoch ~/ 1000)
            .toString();
        final nonce = _generateRequestNonce();
        final headers = <String, String>{
          "Content-Type": "application/json",
          "X-Timestamp": timestamp,
          "X-Nonce": nonce,
          if (AwsConfig.hmacSecretKey.isNotEmpty)
            "X-Signature": _generateHMACSignature(
              'POST:/login:$requestBody:$timestamp:$nonce',
            ),
        };

        final client = SpkiPinningService.instance.sharedClient;
        final response = await client
            .post(
              Uri.parse("$_awsEndpoint/login"),
              headers: headers,
              body: requestBody,
            )
            .timeout(const Duration(seconds: 8));

        if (response.statusCode == 200) {
          final decoded = json.decode(response.body) as Map<String, dynamic>;
          googleUid = (decoded['user_id'] as String?) ?? googleUid;
          verifiedEmail = (decoded['email'] as String?) ?? verifiedEmail;
          verifiedName = (decoded['display_name'] as String?) ?? verifiedName;
          verifiedPhoto = (decoded['photo_url'] as String?) ?? verifiedPhoto;
          sessionKey = decoded['session_key'] as String?;
        } else {
          debugPrint(
            'AWS Serverless Google login exchange returned HTTP ${response.statusCode}.',
          );
          unawaited(
            CrashReportingService.instance.recordError(
              StateError(
                'AWS /login Google returned HTTP ${response.statusCode}',
              ),
              StackTrace.current,
              reason: 'aws_auth_google_login_http_error',
            ),
          );
        }
      } catch (e) {
        debugPrint(
          "AWS Serverless login exchange failed (proceeding with verified Google session): $e",
        );
      }
    }

    // Cache the credentials inside AES-encrypted SecureStorageService in one batch
    final secureStorage = SecureStorageService.instance;
    final hasIdToken = idToken != null && idToken.isNotEmpty;
    final hasHs256 = hasIdToken && _isHs256Jwt(idToken);
    if (hasIdToken) {
      _accessToken = idToken;
      if (hasHs256) {
        ApiClient.setGlobalAuthToken(idToken);
      }
    }
    final previousUserId = _userId;
    // Update in-memory state before running independent I/O in parallel
    _authEpoch++;
    _isSignedIn = true;
    _authProvider = 'google';
    _userId = googleUid;
    _email = verifiedEmail;
    _displayName = verifiedName;
    _photoUrl = verifiedPhoto;

    String? canonicalUuid;
    await Future.wait<void>([
      secureStorage.putAll({
        'aws_auth_signed_in': true,
        'aws_auth_provider': 'google',
        'aws_auth_user_id': googleUid,
        'aws_auth_email': verifiedEmail,
        'aws_auth_display_name': verifiedName,
        'aws_auth_photo_url': verifiedPhoto,
        if (hasIdToken) 'aws_oidc_id_token': idToken,
        if (hasHs256) 'auth_token': idToken,
      }),
      () async {
        // Save or clear ephemeral dynamic HMAC key in secure storage
        if (sessionKey != null && sessionKey.isNotEmpty) {
          await _secureStorage.write(
            key: 'runcyra_dynamic_hmac_key',
            value: sessionKey,
          );
          AwsSyncService.setCachedDynamicHmacKey(sessionKey);
        } else {
          if (previousUserId != null && previousUserId.isNotEmpty) {
            try {
              await AwsSyncService.instance.logoutCloudSession(previousUserId);
            } catch (e) {
              debugPrint('[AwsAuthService] Cloud logout failed: $e');
            }
          }
          await _secureStorage.delete(key: 'runcyra_dynamic_hmac_key');
          AwsSyncService.setCachedDynamicHmacKey(null);
        }
      }(),
      () async {
        // Automatically synchronize athlete profile name if default
        try {
          final profileService = UserProfileService();
          final profile = await profileService.getProfile();
          if (verifiedName.isNotEmpty &&
              (profile.name == 'Athlete' || profile.name.isEmpty)) {
            await profileService.saveProfile(
              profile.copyWith(
                name: verifiedName,
                photoUrl: verifiedPhoto.isNotEmpty
                    ? verifiedPhoto
                    : profile.photoUrl,
              ),
            );
          }
        } catch (e, st) {
          unawaited(
            CrashReportingService.instance.recordError(
              e,
              st,
              reason: 'aws_auth_google_profile_sync_failed',
            ),
          );
        }
      }(),
      () async {
        canonicalUuid = await _syncBackendIdentity(
          provider: 'google',
          idToken: idToken,
        );
      }(),
    ]);

    if (kDebugMode) {
      debugPrint("AWS / Google Authentication Success.");
    }

    final user = currentUser!;
    final revenueCatUuid = _resolveCanonicalUuid(canonicalUuid, user.id);
    if (revenueCatUuid != null) {
      unawaited(
        MonetizationService.instance.identifyUser(
          userId: revenueCatUuid,
          email: user.email,
        ),
      );
    }
    final session = Session(
      accessToken: idToken ?? '',
      tokenType: 'bearer',
      user: user,
    );

    _authEventController.add(AuthState(AuthChangeEvent.signedIn, session));
    return AuthResponse(session: session, user: user);
  }

  /// Sign in with Apple (Mandatory per Apple App Store Review Guideline 4.8)
  Future<AuthResponse> signInWithApple() async {
    try {
      final credential = await SignInWithApple.getAppleIDCredential(
        scopes: [
          AppleIDAuthorizationScopes.email,
          AppleIDAuthorizationScopes.fullName,
        ],
      );

      String appleUid =
          credential.userIdentifier ??
          'apple_${DateTime.now().millisecondsSinceEpoch}';

      String displayName = '';
      if (credential.givenName != null || credential.familyName != null) {
        displayName =
            '${credential.givenName ?? ''} ${credential.familyName ?? ''}'
                .trim();
      }
      if (displayName.isEmpty) {
        displayName = _displayName ?? 'Apple Athlete';
      }

      String email = credential.email ?? _email ?? '';
      final identityToken = credential.identityToken;
      String? sessionKey;

      // Exchange Apple identity token with AWS /login to obtain a verified dynamic session key
      if (AwsConfig.isConfigured &&
          identityToken != null &&
          identityToken.isNotEmpty) {
        try {
          final requestBody = json.encode({
            'provider': 'apple',
            'identityToken': identityToken,
            'displayName': displayName,
          });
          final timestamp = (DateTime.now().millisecondsSinceEpoch ~/ 1000)
              .toString();
          final nonce = _generateRequestNonce();
          final headers = <String, String>{
            'Content-Type': 'application/json',
            'X-Timestamp': timestamp,
            'X-Nonce': nonce,
            if (AwsConfig.hmacSecretKey.isNotEmpty)
              'X-Signature': _generateHMACSignature(
                'POST:/login:$requestBody:$timestamp:$nonce',
              ),
          };

          final client = SpkiPinningService.instance.sharedClient;
          final response = await client
              .post(
                Uri.parse('$_awsEndpoint/login'),
                headers: headers,
                body: requestBody,
              )
              .timeout(const Duration(seconds: 8));

          if (response.statusCode == 200) {
            final decoded = json.decode(response.body) as Map<String, dynamic>;
            appleUid = (decoded['user_id'] as String?) ?? appleUid;
            final verifiedEmail = decoded['email'] as String?;
            if (verifiedEmail != null && verifiedEmail.isNotEmpty) {
              email = verifiedEmail;
            }
            displayName = (decoded['display_name'] as String?) ?? displayName;
            sessionKey = decoded['session_key'] as String?;
          } else {
            debugPrint(
              'AWS Serverless Apple login exchange returned HTTP ${response.statusCode}.',
            );
            unawaited(
              CrashReportingService.instance.recordError(
                StateError(
                  'AWS /login Apple returned HTTP ${response.statusCode}',
                ),
                StackTrace.current,
                reason: 'aws_auth_apple_login_http_error',
              ),
            );
          }
        } catch (e) {
          debugPrint(
            'AWS Apple login exchange failed (proceeding with local Apple session): $e',
          );
        }
      }

      // Cache credentials inside AES-encrypted SecureStorageService in one batch
      final secureStorage = SecureStorageService.instance;
      final hasIdentityToken =
          identityToken != null && identityToken.isNotEmpty;
      final hasHs256 = hasIdentityToken && _isHs256Jwt(identityToken);
      if (hasIdentityToken) {
        _accessToken = identityToken;
        if (hasHs256) {
          ApiClient.setGlobalAuthToken(identityToken);
        }
      }
      final previousUserId = _userId;
      // Update in-memory state before running independent I/O in parallel
      _authEpoch++;
      _isSignedIn = true;
      _authProvider = 'apple';
      _userId = appleUid;
      _email = email.isNotEmpty ? email : null;
      _displayName = displayName;
      _photoUrl = null;

      String? canonicalUuid;
      await Future.wait<void>([
        secureStorage.putAll({
          'aws_auth_signed_in': true,
          'aws_auth_provider': 'apple',
          'aws_auth_user_id': appleUid,
          if (email.isNotEmpty) 'aws_auth_email': email,
          'aws_auth_display_name': displayName,
          'aws_auth_photo_url': '',
          if (hasIdentityToken) 'aws_oidc_id_token': identityToken,
          if (hasHs256) 'auth_token': identityToken,
        }),
        () async {
          if (sessionKey != null && sessionKey.isNotEmpty) {
            await _secureStorage.write(
              key: 'runcyra_dynamic_hmac_key',
              value: sessionKey,
            );
            AwsSyncService.setCachedDynamicHmacKey(sessionKey);
          } else {
            if (previousUserId != null && previousUserId.isNotEmpty) {
              try {
                await AwsSyncService.instance.logoutCloudSession(
                  previousUserId,
                );
              } catch (e) {
                debugPrint('[AwsAuthService] Cloud logout failed: $e');
              }
            }
            await _secureStorage.delete(key: 'runcyra_dynamic_hmac_key');
            AwsSyncService.setCachedDynamicHmacKey(null);
          }
        }(),
        () async {
          // Automatically sync athlete name if default
          try {
            final profileService = UserProfileService();
            final profile = await profileService.getProfile();
            if (displayName.isNotEmpty &&
                displayName != 'Apple Athlete' &&
                (profile.name == 'Athlete' || profile.name.isEmpty)) {
              await profileService.saveProfile(
                profile.copyWith(name: displayName),
              );
            }
          } catch (e, st) {
            unawaited(
              CrashReportingService.instance.recordError(
                e,
                st,
                reason: 'aws_auth_apple_profile_sync_failed',
              ),
            );
          }
        }(),
        () async {
          canonicalUuid = await _syncBackendIdentity(
            provider: 'apple',
            idToken: identityToken,
          );
        }(),
      ]);

      if (kDebugMode) {
        debugPrint("Apple Authentication Success.");
      }

      final user = currentUser!;
      final revenueCatUuid = _resolveCanonicalUuid(canonicalUuid, user.id);
      if (revenueCatUuid != null) {
        unawaited(
          MonetizationService.instance.identifyUser(
            userId: revenueCatUuid,
            email: user.email,
          ),
        );
      }
      final session = Session(
        accessToken: credential.identityToken ?? '',
        tokenType: 'bearer',
        user: user,
      );

      _authEventController.add(AuthState(AuthChangeEvent.signedIn, session));
      return AuthResponse(session: session, user: user);
    } on SignInWithAppleAuthorizationException catch (e) {
      if (e.code == AuthorizationErrorCode.canceled) {
        throw const AuthCanceledException('Apple sign-in was canceled.');
      }
      rethrow;
    }
  }

  Future<bool> signInWithGoogleOAuth({String? redirectTo}) async {
    await signInWithGoogle();
    return _isSignedIn;
  }

  Future<bool> handleOAuthCallback(Uri uri) async {
    return _isSignedIn;
  }

  /// Fetches the authenticated user's server-side GDPR Article 20 privacy
  /// export (`GET /api/v1/privacy/me`) using a verified HS256 backend JWT.
  ///
  /// Never throws: offline/auth failures return a non-null `unavailableReason`
  /// so local-device exports always succeed.
  Future<({Map<String, dynamic>? data, String? unavailableReason})>
  fetchPrivacyExport({Duration timeout = const Duration(seconds: 10)}) async {
    final backendUrl = ApiConfig.resolvedBaseUrl;
    if (backendUrl == null) {
      return (data: null, unavailableReason: 'server_not_configured');
    }
    if (!_isSignedIn) {
      return (data: null, unavailableReason: 'not_signed_in');
    }
    if (ApiConfig.isOfflineMode) {
      return (data: null, unavailableReason: 'offline_mode');
    }

    String? storedStravaJwt;
    try {
      storedStravaJwt = await _secureStorage.read(key: 'strava_access_token');
    } catch (e, st) {
      unawaited(
        CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'aws_auth_privacy_export_read_strava_token',
        ),
      );
    }

    String? backendToken =
        ApiClient.globalAuthToken ??
        SecureStorageService.instance.getString('auth_token') ??
        SecureStorageService.instance.getString('strava_access_token') ??
        storedStravaJwt ??
        _accessToken;
    if (backendToken == null ||
        backendToken.isEmpty ||
        !_isHs256Jwt(backendToken)) {
      await ensureBackendUserUuid(allowOfflineOverride: false);
      backendToken =
          ApiClient.globalAuthToken ??
          SecureStorageService.instance.getString('auth_token') ??
          _accessToken;
    }
    if (backendToken == null ||
        backendToken.isEmpty ||
        !_isHs256Jwt(backendToken)) {
      return (data: null, unavailableReason: 'missing_backend_jwt');
    }

    try {
      final response = await ApiClient.shared.get(
        '/api/v1/privacy/me',
        authTokenOverride: backendToken,
        timeout: timeout,
      );
      if (response is Map) {
        return (
          data: Map<String, dynamic>.from(response),
          unavailableReason: null,
        );
      }
      return (data: null, unavailableReason: 'unexpected_response');
    } on ApiException catch (e, st) {
      unawaited(
        CrashReportingService.instance.recordError(
          e,
          st,
          reason: e.statusCode != null
              ? 'aws_auth_privacy_export_http_error'
              : 'aws_auth_privacy_export_network_error',
        ),
      );
      return (
        data: null,
        unavailableReason: e.statusCode != null
            ? 'http_${e.statusCode}'
            : 'network_error',
      );
    } catch (e, st) {
      unawaited(
        CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'aws_auth_privacy_export_failed',
        ),
      );
      return (data: null, unavailableReason: 'network_error');
    }
  }

  Future<bool> signOut({bool forceWipeWithoutBackup = false}) async {
    _lastSignOutBackupFailed = false;

    // 1. Flush latest local state to AWS DynamoDB backup before wiping device state
    final backupResult = await AwsBackupService.instance.syncNowDetailed(
      reason: 'sign_out',
      force: true,
    );
    if (_isSignedIn && !backupResult.success && !forceWipeWithoutBackup) {
      _lastSignOutBackupFailed = true;
      if (kDebugMode) {
        debugPrint(
          '[AwsAuthService] Sign-out paused: cloud backup did not succeed and forceWipeWithoutBackup is false.',
        );
      }
      return false;
    }

    // Invalidate any in-flight OIDC refresh or backend exchange before wiping.
    _authEpoch++;

    // 2. Sign out of Google Client and RevenueCat SDK in parallel
    await Future.wait([
      () async {
        try {
          await _buildGoogleSignIn().signOut();
        } catch (e, st) {
          unawaited(
            CrashReportingService.instance.recordError(
              e,
              st,
              reason: 'aws_auth_google_signout_failed',
            ),
          );
        }
      }(),
      () async {
        try {
          await MonetizationService.instance.logOutUser();
        } catch (e, st) {
          unawaited(
            CrashReportingService.instance.recordError(
              e,
              st,
              reason: 'aws_auth_revenuecat_logout_failed',
            ),
          );
        }
      }(),
    ]);

    // 3. Revoke cloud session BEFORE deleting the dynamic HMAC signing key.
    final secureStorage = SecureStorageService.instance;
    final logoutUid = _userId;
    if (logoutUid != null && logoutUid.isNotEmpty) {
      try {
        await AwsSyncService.instance.logoutCloudSession(logoutUid);
      } catch (e) {
        debugPrint('[AwsAuthService] Cloud logout failed: $e');
      }
    }
    await Future.wait([
      secureStorage.removeAll([
        'aws_auth_signed_in',
        'aws_auth_provider',
        'aws_auth_user_id',
        'aws_auth_email',
        'aws_auth_display_name',
        'aws_auth_photo_url',
        'aws_oidc_id_token',
        'auth_token',
        _backendUuidKey,
      ]),
      _secureStorage.delete(key: 'runcyra_dynamic_hmac_key'),
      _secureStorage.delete(key: 'strava_access_token'),
      () async {
        try {
          final prefs = await SharedPreferences.getInstance();
          await Future.wait([
            prefs.remove('aws_auth_signed_in'),
            prefs.remove('aws_auth_provider'),
            prefs.remove('aws_auth_user_id'),
            prefs.remove('aws_auth_email'),
            prefs.remove('aws_auth_display_name'),
            prefs.remove('aws_auth_photo_url'),
          ]);
        } catch (e, st) {
          unawaited(
            CrashReportingService.instance.recordError(
              e,
              st,
              reason: 'aws_auth_legacy_prefs_purge_failed',
            ),
          );
        }
      }(),
    ]);
    _accessToken = null;
    _backendUserId = null;
    ApiClient.setGlobalAuthToken(null);
    AwsSyncService.setCachedDynamicHmacKey(null);

    // 4. Update in-memory state
    _isSignedIn = false;
    _authProvider = null;
    _userId = null;
    _email = null;
    _displayName = null;
    _photoUrl = null;

    _authEventController.add(AuthState(AuthChangeEvent.signedOut, null));

    // Always wipe local excluded/sensitive data on sign-out after backup succeeds or user confirms.
    await Future.wait([
      PrivacyConsentService.instance.clearConsents(),
      AppSecurityService.instance.clearSession(),
      AwsBackupService.instance.clearLocalData(),
      TrainingService().clearSessions(),
    ]);
    if (backupResult.success) {
      await AwsBackupService.instance.markRestorePendingAfterSignOut();
    }

    if (kDebugMode) {
      debugPrint("AWS Session signed out successfully.");
    }
    return true;
  }

  /// Permanent Account Deletion (Mandatory per Apple App Store Review Guideline 5.1.1(v))
  Future<bool> deleteAccount() async {
    _lastDeleteFailureReason = null;
    final currentUid = _userId;
    final List<String> remoteFailures = <String>[];
    final client = SpkiPinningService.instance.sharedClient;
    // 1. Delete remote AWS backup data and backend privacy profile concurrently (both fail-closed)
    final backendUrl = ApiConfig.resolvedBaseUrl;
    await Future.wait([
      () async {
        if (currentUid != null &&
            currentUid.isNotEmpty &&
            AwsConfig.isConfigured &&
            !AwsConfig.awsEndpoint.contains('REDACTED')) {
          if (await AwsSyncService.instance.hasDynamicSessionKey()) {
            try {
              final res = await AwsSyncService.instance.deleteCloudBackup(
                currentUid,
                client: client,
              );
              if (res.statusCode < 200 || res.statusCode >= 300) {
                remoteFailures.add('AWS záloha (HTTP ${res.statusCode})');
                unawaited(
                  CrashReportingService.instance.recordError(
                    StateError('AWS backup delete HTTP ${res.statusCode}'),
                    StackTrace.current,
                    reason: 'aws_auth_delete_account_aws_http_error',
                  ),
                );
              }
            } catch (e, st) {
              remoteFailures.add('AWS záloha');
              unawaited(
                CrashReportingService.instance.recordError(
                  e,
                  st,
                  reason: 'aws_auth_delete_account_aws_failed',
                ),
              );
            }
          } else {
            remoteFailures.add(
              'AWS záloha (chybí ověřená relace – přihlaste se znovu)',
            );
            unawaited(
              CrashReportingService.instance.recordError(
                StateError(
                  'Missing dynamic session key during AWS backup deletion',
                ),
                StackTrace.current,
                reason: 'aws_auth_delete_account_missing_session_key',
              ),
            );
          }
        }
      }(),
      () async {
        // Delete backend privacy profile fail-closed (exchange OIDC token even in offline mode)
        // (never send RS256 Google/Apple OIDC or opaque Strava tokens to /privacy/me).
        String? storedStravaJwt;
        try {
          storedStravaJwt = await _secureStorage.read(
            key: 'strava_access_token',
          );
        } catch (e, st) {
          unawaited(
            CrashReportingService.instance.recordError(
              e,
              st,
              reason: 'aws_auth_read_strava_token',
            ),
          );
        }
        String? backendToken =
            ApiClient.globalAuthToken ??
            SecureStorageService.instance.getString('auth_token') ??
            SecureStorageService.instance.getString('strava_access_token') ??
            storedStravaJwt ??
            _accessToken;
        if (backendUrl != null &&
            _isSignedIn &&
            (backendToken == null ||
                backendToken.isEmpty ||
                !_isHs256Jwt(backendToken))) {
          await ensureBackendUserUuid(allowOfflineOverride: false);
          backendToken =
              ApiClient.globalAuthToken ??
              SecureStorageService.instance.getString('auth_token') ??
              _accessToken;
        }
        if (backendUrl != null && _isSignedIn) {
          if (backendToken == null ||
              backendToken.isEmpty ||
              !_isHs256Jwt(backendToken)) {
            remoteFailures.add(
              'serverový profil (chybí ověřená backend relace – přihlaste se znovu)',
            );
            unawaited(
              CrashReportingService.instance.recordError(
                StateError('Missing HS256 JWT during backend GDPR deletion'),
                StackTrace.current,
                reason: 'aws_auth_delete_account_missing_backend_jwt',
              ),
            );
          } else {
            try {
              await ApiClient.shared.delete(
                '/api/v1/privacy/me',
                authTokenOverride: backendToken,
                timeout: const Duration(seconds: 6),
                skipOfflineCheck: true,
              );
            } on ApiException catch (e) {
              remoteFailures.add(
                e.statusCode != null
                    ? 'serverový profil (HTTP ${e.statusCode})'
                    : 'serverový profil',
              );
              unawaited(
                CrashReportingService.instance.recordError(
                  StateError(
                    'Backend privacy delete HTTP ${e.statusCode ?? e.message}',
                  ),
                  StackTrace.current,
                  reason: e.statusCode != null
                      ? 'aws_auth_delete_account_backend_http_error'
                      : 'aws_auth_delete_account_backend_failed',
                ),
              );
            } catch (e, st) {
              remoteFailures.add('serverový profil');
              unawaited(
                CrashReportingService.instance.recordError(
                  e,
                  st,
                  reason: 'aws_auth_delete_account_backend_failed',
                ),
              );
            }
          }
        }
      }(),
    ]);
    // Fail-visible: abort BEFORE erasing local keys/data if cloud deletion failed.
    if (remoteFailures.isNotEmpty) {
      _lastDeleteFailureReason = remoteFailures.join(', ');
      if (kDebugMode) {
        debugPrint(
          '[AwsAuthService] Aborting local erasure due to remote deletion failures: $_lastDeleteFailureReason',
        );
      }
      return false;
    }

    // Invalidate any in-flight OIDC refresh or backend exchange before wiping.
    _authEpoch++;

    // 3. Sign out of Google Client and RevenueCat SDK in parallel
    await Future.wait([
      () async {
        try {
          await _buildGoogleSignIn().signOut();
        } catch (e, st) {
          unawaited(
            CrashReportingService.instance.recordError(
              e,
              st,
              reason: 'aws_auth_google_signout_failed',
            ),
          );
        }
      }(),
      () async {
        try {
          await MonetizationService.instance.logOutUser();
        } catch (e, st) {
          unawaited(
            CrashReportingService.instance.recordError(
              e,
              st,
              reason: 'aws_auth_revenuecat_logout_failed',
            ),
          );
        }
      }(),
    ]);

    // 4. Revoke cloud session BEFORE deleting the dynamic HMAC signing key.
    final secureStorage = SecureStorageService.instance;
    final logoutUid = _userId;
    if (logoutUid != null && logoutUid.isNotEmpty) {
      try {
        await AwsSyncService.instance.logoutCloudSession(logoutUid);
      } catch (e) {
        debugPrint('[AwsAuthService] Cloud logout failed: $e');
      }
    }
    await Future.wait([
      secureStorage.removeAll([
        'aws_auth_signed_in',
        'aws_auth_provider',
        'aws_auth_user_id',
        'aws_auth_email',
        'aws_auth_display_name',
        'aws_auth_photo_url',
        'aws_oidc_id_token',
        'auth_token',
        _backendUuidKey,
      ]),
      _secureStorage.delete(key: 'runcyra_dynamic_hmac_key'),
      _secureStorage.delete(key: 'strava_access_token'),
    ]);
    _accessToken = null;
    _backendUserId = null;
    ApiClient.setGlobalAuthToken(null);
    AwsSyncService.setCachedDynamicHmacKey(null);

    // 5. Wipe local consent records, security session, backup data, and sessions in parallel
    await Future.wait([
      PrivacyConsentService.instance.eraseAllLocalData(),
      AppSecurityService.instance.clearSession(),
      AwsBackupService.instance.clearLocalData(),
      AwsBackupService.instance.clearPendingRestoreAfterSignOut(),
      TrainingService().clearSessions(),
    ]);

    // 6. Update state
    _isSignedIn = false;
    _authProvider = null;
    _userId = null;
    _email = null;
    _displayName = null;
    _photoUrl = null;

    _authEventController.add(AuthState(AuthChangeEvent.signedOut, null));
    return true;
  }

  static String? _resolveCanonicalUuid(String? primary, String? fallback) {
    final p = primary?.trim();
    if (p != null && _uuidRegex.hasMatch(p)) return p;
    final f = fallback?.trim();
    if (f != null && _uuidRegex.hasMatch(f)) return f;
    return null;
  }

  /// Ensures an authenticated session holds a canonical PostgreSQL `users.id` UUID,
  /// silently refreshing an expired Google OIDC token before exchanging with Express
  /// and aligning RevenueCat subscriber identity.
  ///
  /// When [allowOfflineOverride] is true (e.g. user-initiated subscription purchases
  /// or restores), the offline mode gate is bypassed so `/auth/oidc/exchange` can run.
  Future<String?> ensureBackendUserUuid({
    bool allowOfflineOverride = false,
  }) async {
    final existingUuid = _resolveCanonicalUuid(_backendUserId, _userId);
    if (existingUuid != null) {
      return existingUuid;
    }
    if (!_isSignedIn) {
      return null;
    }
    if (!allowOfflineOverride && ApiConfig.isOfflineMode) {
      return null;
    }

    final epoch = _authEpoch;
    final secureStorage = SecureStorageService.instance;
    final provider = _authProvider ?? 'google';
    String? idToken = secureStorage.getString('aws_oidc_id_token');

    if (provider == 'google') {
      try {
        final googleUser = await _buildGoogleSignIn().signInSilently();
        final refreshedAuth = await googleUser?.authentication;
        if (!_isSignedIn || _authEpoch != epoch) {
          return null;
        }
        final refreshedIdToken = refreshedAuth?.idToken;
        if (refreshedIdToken != null && refreshedIdToken.isNotEmpty) {
          idToken = refreshedIdToken;
          await secureStorage.put('aws_oidc_id_token', refreshedIdToken);
        }
      } catch (e, st) {
        unawaited(
          CrashReportingService.instance.recordError(
            e,
            st,
            reason: 'aws_auth_persist_refreshed_token',
          ),
        );
      }
    }

    if (!_isSignedIn || _authEpoch != epoch) {
      return null;
    }
    if (idToken == null || idToken.trim().isEmpty) {
      return null;
    }

    final canonicalUuid = await _syncBackendIdentity(
      provider: provider,
      idToken: idToken,
      allowOfflineOverride: allowOfflineOverride,
      expectedEpoch: epoch,
    );
    if (_isSignedIn && _authEpoch == epoch && canonicalUuid != null) {
      await MonetizationService.instance.identifyUser(
        userId: canonicalUuid,
        email: _email,
      );
    }
    return (_isSignedIn && _authEpoch == epoch) ? canonicalUuid : null;
  }

  /// Exchanges a verified Google or Apple OIDC token with the Express backend
  /// to obtain a canonical PostgreSQL `users.id` UUID + HS256 JWT.
  Future<String?> _syncBackendIdentity({
    required String provider,
    required String? idToken,
    bool allowOfflineOverride = false,
    int? expectedEpoch,
  }) async {
    final epoch = expectedEpoch ?? _authEpoch;
    final backendUrl = ApiConfig.resolvedBaseUrl;
    if (backendUrl == null ||
        (!allowOfflineOverride && ApiConfig.isOfflineMode) ||
        idToken == null ||
        idToken.trim().isEmpty) {
      return _resolveCanonicalUuid(_backendUserId, null);
    }

    try {
      final decoded = await ApiClient.shared.post(
        '/api/v1/auth/oidc/exchange',
        body: {'provider': provider, 'idToken': idToken.trim()},
        requiresAuth: false,
        timeout: const Duration(seconds: 6),
        skipOfflineCheck: allowOfflineOverride,
      );
      if (!_isSignedIn || _authEpoch != epoch) {
        return null;
      }
      if (decoded is Map<String, dynamic>) {
        final uuid = _resolveCanonicalUuid(decoded['userId']?.toString(), null);
        final backendJwt = decoded['token']?.toString().trim();
        final secureStorage = SecureStorageService.instance;
        if (uuid != null) {
          _backendUserId = uuid;
          await secureStorage.put(_backendUuidKey, uuid);
        }
        if (!_isSignedIn || _authEpoch != epoch) {
          return null;
        }
        if (backendJwt != null &&
            backendJwt.isNotEmpty &&
            _isHs256Jwt(backendJwt)) {
          _accessToken = backendJwt;
          await secureStorage.put('auth_token', backendJwt);
          ApiClient.setGlobalAuthToken(backendJwt);
        }
        return uuid;
      }
    } catch (e, st) {
      unawaited(
        CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'aws_auth_backend_oidc_exchange_failed',
        ),
      );
    }
    return (_isSignedIn && _authEpoch == epoch)
        ? _resolveCanonicalUuid(_backendUserId, null)
        : null;
  }

  static bool _isHs256Jwt(String token) {
    final parts = token.split('.');
    if (parts.length != 3) return false;
    try {
      final decodedHeader = utf8.decode(
        base64Url.decode(base64Url.normalize(parts[0])),
      );
      final header = jsonDecode(decodedHeader);
      return header is Map && header['alg'] == 'HS256';
    } on FormatException {
      return false;
    }
  }
}

enum AuthChangeEvent {
  signedIn,
  signedOut,
  initialSession,
  tokenRefreshed,
  userUpdated,
}

class AuthState {
  final AuthChangeEvent event;
  final Session? session;
  AuthState(this.event, this.session);
}

class User {
  final String id;
  final Map<String, dynamic> appMetadata;
  final Map<String, dynamic> userMetadata;
  final String aud;
  final String? email;
  final String? phone;
  final String createdAt;

  User({
    required this.id,
    required this.appMetadata,
    required this.userMetadata,
    required this.aud,
    this.email,
    this.phone,
    required this.createdAt,
  });
}

class Session {
  final String accessToken;
  final String tokenType;
  final User user;

  Session({
    required this.accessToken,
    required this.tokenType,
    required this.user,
  });
}

class AuthResponse {
  final Session? session;
  final User? user;

  AuthResponse({this.session, this.user});
}
