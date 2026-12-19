import 'dart:async';
import '../crash_reporting_service.dart';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../../localization/app_locale_controller.dart';
import '../security/spki_pinning_service.dart';
import 'api_config.dart';

class ApiException implements Exception {
  final int? statusCode;
  final String message;

  ApiException(this.message, {this.statusCode});

  @override
  String toString() => 'ApiException: $message (status: $statusCode)';
}

dynamic _decodeApiJsonIsolate(String body) => jsonDecode(body);

class ApiClient {
  static String? _globalAuthToken;
  static http.Client? _sharedSecureClient;
  static ApiClient? _shared;

  static ApiClient get shared => _shared ??= ApiClient._sharedInstance();

  static void setGlobalAuthToken(String? token) {
    final normalized = token?.trim();
    _globalAuthToken = (normalized != null && normalized.isNotEmpty)
        ? normalized
        : null;
  }

  static String? get globalAuthToken => _globalAuthToken;

  final http.Client _client;
  final bool _ownsClient;
  String? _authToken;

  ApiClient._sharedInstance()
    : _client = _getSharedSecureClient(),
      _ownsClient = false;

  ApiClient({http.Client? client})
    : _client = client ?? _getSharedSecureClient(),
      _ownsClient = client != null;

  static http.Client _getSharedSecureClient() {
    if (_sharedSecureClient != null) return _sharedSecureClient!;
    if (kIsWeb) return _sharedSecureClient = http.Client();
    try {
      return _sharedSecureClient = SpkiPinningService.instance.sharedClient;
    } catch (_) {
      if (kReleaseMode) rethrow;
      return _sharedSecureClient = http.Client();
    }
  }

  Uri _buildUri(String endpoint, {Map<String, String>? queryParams}) {
    final resolved = ApiConfig.resolvedBaseUrl;
    if (resolved == null) {
      throw ApiException(
        'Cloud backend URL is not configured for release builds.',
      );
    }
    var baseUri = Uri.parse(resolved);

    // Android emulators cannot reach the host machine via localhost.
    if (!kIsWeb &&
        Platform.isAndroid &&
        (baseUri.host == 'localhost' || baseUri.host == '127.0.0.1')) {
      baseUri = baseUri.replace(host: '10.0.2.2');
    }

    var uri = baseUri.resolve(endpoint);
    if (queryParams != null && queryParams.isNotEmpty) {
      uri = uri.replace(queryParameters: queryParams);
    }
    return uri;
  }

  /// Set the authentication token
  void setAuthToken(String? token) {
    _authToken = token;
  }

  /// Get the current auth token
  String? get authToken => _authToken ?? _globalAuthToken;

  /// Build headers for requests
  Map<String, String> _buildHeaders({bool requiresAuth = true}) {
    final headers = {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      'Accept-Language': AppLocaleController.instance.currentCode,
    };

    final token = _authToken ?? _globalAuthToken;
    if (requiresAuth && token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }

    return headers;
  }

  /// Handle response and check for errors
  Future<dynamic> _handleResponse(http.Response response) async {
    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (response.body.isEmpty) return null;
      if (response.body.length >= 8192) {
        return compute(_decodeApiJsonIsolate, response.body);
      }
      return jsonDecode(response.body);
    }

    String errorMessage = 'Request failed';
    try {
      final body = jsonDecode(response.body);
      errorMessage = body['error'] ?? errorMessage;
    } catch (e, st) {
      unawaited(
        CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'api_client_error',
        ),
      );
    }

    throw ApiException(errorMessage, statusCode: response.statusCode);
  }

  /// GET request
  Future<dynamic> get(
    String endpoint, {
    Map<String, String>? queryParams,
    bool requiresAuth = true,
  }) async {
    if (ApiConfig.isOfflineMode) {
      throw ApiException(
        'Offline mode active. Utilizing local on-device cache.',
      );
    }
    try {
      final uri = _buildUri(endpoint, queryParams: queryParams);

      final response = await _client
          .get(uri, headers: _buildHeaders(requiresAuth: requiresAuth))
          .timeout(ApiConfig.connectTimeout);

      return _handleResponse(response);
    } on HandshakeException {
      rethrow;
    } on SocketException {
      throw ApiException('No internet connection');
    } on http.ClientException catch (e) {
      if (e.message.contains('HandshakeException') ||
          e.message.contains('Certificate verification failed')) {
        throw HandshakeException(e.message);
      }
      throw ApiException('Network error: ${e.message}');
    }
  }

  /// POST request
  Future<dynamic> post(
    String endpoint, {
    Map<String, dynamic>? body,
    bool requiresAuth = true,
  }) async {
    if (ApiConfig.isOfflineMode) {
      throw ApiException(
        'Offline mode active. Utilizing local on-device cache.',
      );
    }
    try {
      final uri = _buildUri(endpoint);

      final response = await _client
          .post(
            uri,
            headers: _buildHeaders(requiresAuth: requiresAuth),
            body: body != null ? jsonEncode(body) : null,
          )
          .timeout(ApiConfig.connectTimeout);

      return _handleResponse(response);
    } on HandshakeException {
      rethrow;
    } on SocketException {
      throw ApiException('No internet connection');
    } on http.ClientException catch (e) {
      if (e.message.contains('HandshakeException') ||
          e.message.contains('Certificate verification failed')) {
        throw HandshakeException(e.message);
      }
      throw ApiException('Network error: ${e.message}');
    }
  }

  /// PUT request
  Future<dynamic> put(
    String endpoint, {
    Map<String, dynamic>? body,
    bool requiresAuth = true,
  }) async {
    if (ApiConfig.isOfflineMode) {
      throw ApiException(
        'Offline mode active. Utilizing local on-device cache.',
      );
    }
    try {
      final uri = _buildUri(endpoint);

      final response = await _client
          .put(
            uri,
            headers: _buildHeaders(requiresAuth: requiresAuth),
            body: body != null ? jsonEncode(body) : null,
          )
          .timeout(ApiConfig.connectTimeout);

      return _handleResponse(response);
    } on HandshakeException {
      rethrow;
    } on SocketException {
      throw ApiException('No internet connection');
    } on http.ClientException catch (e) {
      if (e.message.contains('HandshakeException') ||
          e.message.contains('Certificate verification failed')) {
        throw HandshakeException(e.message);
      }
      throw ApiException('Network error: ${e.message}');
    }
  }

  /// DELETE request
  Future<dynamic> delete(String endpoint, {bool requiresAuth = true}) async {
    if (ApiConfig.isOfflineMode) {
      throw ApiException(
        'Offline mode active. Utilizing local on-device cache.',
      );
    }
    try {
      final uri = _buildUri(endpoint);

      final response = await _client
          .delete(uri, headers: _buildHeaders(requiresAuth: requiresAuth))
          .timeout(ApiConfig.connectTimeout);

      return _handleResponse(response);
    } on HandshakeException {
      rethrow;
    } on SocketException {
      throw ApiException('No internet connection');
    } on http.ClientException catch (e) {
      if (e.message.contains('HandshakeException') ||
          e.message.contains('Certificate verification failed')) {
        throw HandshakeException(e.message);
      }
      throw ApiException('Network error: ${e.message}');
    }
  }

  /// Check if backend is healthy
  Future<bool> checkHealth() async {
    try {
      await get(ApiConfig.healthEndpoint, requiresAuth: false);
      return true;
    } catch (_) {
      return false;
    }
  }

  void dispose() {
    if (_ownsClient) {
      _client.close();
    }
  }
}
