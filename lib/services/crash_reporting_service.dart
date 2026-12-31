import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'api/api_client.dart';
import 'api/api_config.dart';
import 'privacy/privacy_consent_service.dart';
import 'security/spki_pinning_service.dart';

/// Severity level of a logged error or event.
enum ErrorSeverity { info, warning, error, fatal }

/// A structured entry representing an error or crash report.
class CrashReportEntry {
  CrashReportEntry({
    required this.id,
    required this.message,
    required this.timestamp,
    this.stackTrace,
    this.reason,
    this.severity = ErrorSeverity.error,
    this.deviceContext = const {},
    this.customContext = const {},
    this.breadcrumbs = const [],
    this.suppressedCount = 0,
  });

  final String id;
  final String message;
  final DateTime timestamp;
  final String? stackTrace;
  final String? reason;
  final ErrorSeverity severity;
  final Map<String, dynamic> deviceContext;
  final Map<String, dynamic> customContext;
  final List<String> breadcrumbs;
  final int suppressedCount;

  bool get isFatal => severity == ErrorSeverity.fatal;

  CrashReportEntry copyWith({
    String? id,
    String? message,
    DateTime? timestamp,
    String? stackTrace,
    String? reason,
    ErrorSeverity? severity,
    Map<String, dynamic>? deviceContext,
    Map<String, dynamic>? customContext,
    List<String>? breadcrumbs,
    int? suppressedCount,
  }) {
    return CrashReportEntry(
      id: id ?? this.id,
      message: message ?? this.message,
      timestamp: timestamp ?? this.timestamp,
      stackTrace: stackTrace ?? this.stackTrace,
      reason: reason ?? this.reason,
      severity: severity ?? this.severity,
      deviceContext: deviceContext ?? this.deviceContext,
      customContext: customContext ?? this.customContext,
      breadcrumbs: breadcrumbs ?? this.breadcrumbs,
      suppressedCount: suppressedCount ?? this.suppressedCount,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'message': message,
    'timestamp': timestamp.toIso8601String(),
    'stackTrace': stackTrace,
    'reason': reason,
    'severity': severity.name,
    'deviceContext': deviceContext,
    'customContext': customContext,
    'breadcrumbs': breadcrumbs,
    'suppressedCount': suppressedCount,
  };

  factory CrashReportEntry.fromJson(Map<String, dynamic> json) =>
      CrashReportEntry(
        id: json['id'] as String,
        message: json['message'] as String,
        timestamp: DateTime.parse(json['timestamp'] as String),
        stackTrace: json['stackTrace'] as String?,
        reason: json['reason'] as String?,
        severity: ErrorSeverity.values.firstWhere(
          (e) => e.name == json['severity'],
          orElse: () => ErrorSeverity.error,
        ),
        deviceContext: Map<String, dynamic>.from(
          json['deviceContext'] as Map? ?? {},
        ),
        customContext: Map<String, dynamic>.from(
          json['customContext'] as Map? ?? {},
        ),
        breadcrumbs: List<String>.from(json['breadcrumbs'] as List? ?? []),
        suppressedCount: (json['suppressedCount'] as num?)?.toInt() ?? 0,
      );

  @override
  String toString() =>
      'CrashReportEntry(id: $id, severity: ${severity.name}, reason: $reason, message: $message, suppressed: $suppressedCount)';
}

typedef CrashReportTransport = Future<bool> Function(CrashReportEntry report);

/// Centralized crash reporting and error telemetry service.
///
/// Features:
/// - Captures synchronous, asynchronous, and Flutter framework errors.
/// - Rich device and operating system context metadata.
/// - Throttling & deduplication to prevent flooding logs on repeated errors.
/// - Lightweight breadcrumbs ring buffer for diagnostic context.
/// - Safe persistent storage in SharedPreferences to survive app crashes.
/// - Pluggable transport hook for remote dispatch.
class CrashReportingService {
  CrashReportingService._();
  static final CrashReportingService instance = CrashReportingService._();

  static const String kStorageKey = 'runcyra_crash_reports_v1';
  static const int kMaxReportsInMemory = 50;
  static const int kMaxBreadcrumbs = 40;
  static const Duration kDefaultThrottleWindow = Duration(seconds: 5);

  final List<CrashReportEntry> _reports = [];
  final List<String> _breadcrumbs = [];
  final Map<String, ({DateTime lastSeen, int count})> _throttleCache = {};

  Duration throttleWindow = kDefaultThrottleWindow;
  CrashReportTransport? _transport;

  bool _isInitialized = false;

  static const String _defaultEndpoint = String.fromEnvironment(
    'CRASH_REPORT_ENDPOINT',
  );

  @visibleForTesting
  String? resolvedApiBaseUrlOverride;

  @visibleForTesting
  Future<bool> Function()? analyticsConsentCheckerOverride;

  Future<bool> _hasAnalyticsConsent() {
    final override = analyticsConsentCheckerOverride;
    if (override != null) return override();
    return PrivacyConsentService.instance.canSendAnalytics;
  }

  bool get isInitialized => _isInitialized;
  bool get hasTransport => _transport != null;
  List<CrashReportEntry> get reports => List.unmodifiable(_reports);
  List<String> get breadcrumbs => List.unmodifiable(_breadcrumbs);
  int get reportCount => _reports.length;

  static int _effectivePort(Uri uri) {
    if (uri.hasPort) return uri.port;
    return uri.scheme.toLowerCase() == 'https' ? 443 : 80;
  }

  static http.Client _getSharedPinnedClient() {
    if (kIsWeb) return http.Client();
    try {
      return SpkiPinningService.instance.sharedClient;
    } catch (_) {
      if (kReleaseMode) rethrow;
      return http.Client();
    }
  }

  /// Configures an HTTPS JSON transport for dispatching crash reports.
  ///
  /// Uses `--dart-define=CRASH_REPORT_ENDPOINT=...` and enforces HTTPS
  /// (allowing plain HTTP only for local debug loopback). Same-origin API
  /// reports route through [ApiClient.shared]; external HTTPS endpoints reuse
  /// [SpkiPinningService.instance.sharedClient].
  void configureHttpTransport({
    String? endpointUrl,
    String? apiKey,
    http.Client? client,
  }) {
    _transport = null;
    final resolvedUrl = (endpointUrl ?? _defaultEndpoint).trim();
    if (resolvedUrl.isEmpty) return;

    final uri = Uri.tryParse(resolvedUrl);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) return;

    final scheme = uri.scheme.toLowerCase();
    final isLocalDebugLoopback =
        kDebugMode &&
        scheme == 'http' &&
        (uri.host == 'localhost' || uri.host == '127.0.0.1');
    if (scheme != 'https' && !isLocalDebugLoopback) {
      debugPrint(
        '[CrashReportingService] Rejected insecure crash endpoint scheme: $scheme',
      );
      return;
    }

    final apiBase =
        (resolvedApiBaseUrlOverride ?? ApiConfig.resolvedBaseUrl ?? '').trim();
    final apiUri = apiBase.isNotEmpty ? Uri.tryParse(apiBase) : null;
    final isSameOriginApi =
        apiUri != null &&
        apiUri.hasScheme &&
        apiUri.host.isNotEmpty &&
        scheme == apiUri.scheme.toLowerCase() &&
        uri.host.toLowerCase() == apiUri.host.toLowerCase() &&
        _effectivePort(uri) == _effectivePort(apiUri);

    final resolvedKey = (apiKey ?? '').trim();
    final useApiClient =
        client == null && isSameOriginApi && resolvedApiBaseUrlOverride == null;
    final http.Client httpClient = client ?? _getSharedPinnedClient();

    _transport = (CrashReportEntry entry) async {
      try {
        if (ApiConfig.isOfflineMode) {
          return false;
        }
        if (!(await _hasAnalyticsConsent())) {
          return false;
        }
        if (useApiClient) {
          final endpointPath = uri.hasQuery
              ? '${uri.path}?${uri.query}'
              : uri.path;
          await ApiClient.shared.post(
            endpointPath,
            body: entry.toJson(),
            requiresAuth: resolvedKey.isEmpty,
            timeout: const Duration(seconds: 5),
            extraHeaders: resolvedKey.isNotEmpty
                ? {'x-api-key': resolvedKey}
                : null,
          );
          return true;
        }
        final bearer = ApiClient.globalAuthToken?.trim() ?? '';
        final headers = <String, String>{
          'Content-Type': 'application/json',
          if (resolvedKey.isNotEmpty) 'x-api-key': resolvedKey,
          if (isSameOriginApi && resolvedKey.isEmpty && bearer.isNotEmpty)
            'Authorization': 'Bearer $bearer',
        };
        final response = await httpClient
            .post(uri, headers: headers, body: json.encode(entry.toJson()))
            .timeout(const Duration(seconds: 5));
        return response.statusCode >= 200 && response.statusCode < 300;
      } catch (e) {
        debugPrint('[CrashReportingService] HTTP transport error: $e');
        return false;
      }
    };
  }

  /// Initializes the service and restores recent crash reports from storage.
  Future<void> init() async {
    if (_isInitialized) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(kStorageKey);
      if (raw != null && raw.isNotEmpty) {
        final List<dynamic> list = json.decode(raw) as List<dynamic>;
        _reports.clear();
        for (final item in list) {
          try {
            _reports.add(
              CrashReportEntry.fromJson(item as Map<String, dynamic>),
            );
          } catch (e) {
            debugPrint(
              '[CrashReportingService] Skipping malformed stored report: $e',
            );
          }
        }
      }
    } catch (e) {
      debugPrint('[CrashReportingService] Storage init error: $e');
    }
    _isInitialized = true;
  }

  static final RegExp _bearerRegex = RegExp(
    r'Bearer\s+[^\s]+',
    caseSensitive: false,
  );
  static final RegExp _jwtRegex = RegExp(
    r'eyJ[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+',
  );
  static final RegExp _authHeaderRegex = RegExp(
    r'Authorization:\s*[^\r\n]+',
    caseSensitive: false,
  );
  static final RegExp _emailRegex = RegExp(
    r'[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}',
  );
  static final RegExp _creditCardRegex = RegExp(r'\b(?:\d[ -]*?){13,16}\b');
  static final RegExp _sensitiveKeyValueRegex = RegExp(
    r'(password|passwd|pwd|secret|api_key|apikey|access_token|refresh_token|private_key|auth_token|token)["\x27]?\s*[:=]\s*["\x27]?([^"\x27,\s}\]]+)["\x27]?',
    caseSensitive: false,
  );
  static final RegExp _gpsCoordsRegex = RegExp(
    r'(latitude|longitude|lat|lng)["\x27]?\s*[:=]\s*(-?\d+\.\d{3,})',
    caseSensitive: false,
  );

  /// Strips Personal Identifiable Information (PII), tokens, credentials, and GPS coordinates
  /// to prevent sensitive user data leakage in crash reports, logs, and storage.
  static String scrubSensitiveData(String text) {
    if (text.isEmpty) return text;
    var scrubbed = text;
    scrubbed = scrubbed.replaceAllMapped(
      _authHeaderRegex,
      (m) => 'Authorization: [REDACTED]',
    );
    scrubbed = scrubbed.replaceAllMapped(
      _bearerRegex,
      (m) => 'Bearer [REDACTED_TOKEN]',
    );
    scrubbed = scrubbed.replaceAllMapped(_jwtRegex, (m) => '[REDACTED_JWT]');
    scrubbed = scrubbed.replaceAllMapped(
      _sensitiveKeyValueRegex,
      (m) => '${m.group(1)}: [REDACTED]',
    );
    scrubbed = scrubbed.replaceAllMapped(
      _emailRegex,
      (m) => '[REDACTED_EMAIL]',
    );
    scrubbed = scrubbed.replaceAllMapped(
      _creditCardRegex,
      (m) => '[REDACTED_CARD]',
    );
    scrubbed = scrubbed.replaceAllMapped(
      _gpsCoordsRegex,
      (m) => '${m.group(1)}: [REDACTED_COORDS]',
    );
    return scrubbed;
  }

  /// Recursively scrubs a context dictionary.
  static Map<String, dynamic> scrubContext(Map<String, dynamic> context) {
    final Map<String, dynamic> result = {};
    const sensitiveKeys = {
      'password',
      'passwd',
      'pwd',
      'token',
      'secret',
      'apikey',
      'api_key',
      'authorization',
      'auth',
      'access_token',
      'refresh_token',
      'private_key',
      'credit_card',
      'pan',
      'cvv',
      'ssn',
      'email',
      'lat',
      'latitude',
      'lon',
      'lng',
      'longitude',
    };

    for (final entry in context.entries) {
      final keyLower = entry.key.toLowerCase();
      if (sensitiveKeys.any((s) => keyLower.contains(s))) {
        result[entry.key] = '[REDACTED]';
      } else if (entry.value is String) {
        result[entry.key] = scrubSensitiveData(entry.value as String);
      } else if (entry.value is Map<String, dynamic>) {
        result[entry.key] = scrubContext(entry.value as Map<String, dynamic>);
      } else if (entry.value is List) {
        result[entry.key] = (entry.value as List).map((item) {
          if (item is String) return scrubSensitiveData(item);
          if (item is Map<String, dynamic>) return scrubContext(item);
          return item;
        }).toList();
      } else {
        result[entry.key] = entry.value;
      }
    }
    return result;
  }

  /// Appends a diagnostic breadcrumb to trace user journeys prior to a failure.
  void addBreadcrumb(String message, {String category = 'action'}) {
    final cleanMessage = scrubSensitiveData(message);
    final timestamp = DateTime.now().toIso8601String().substring(11, 19);
    final breadcrumb = '[$timestamp][$category] $cleanMessage';
    _breadcrumbs.add(breadcrumb);
    if (_breadcrumbs.length > kMaxBreadcrumbs) {
      _breadcrumbs.removeAt(0);
    }
  }

  /// Extracts comprehensive operating system and runtime environment context.
  Map<String, dynamic> getDeviceContext() {
    final Map<String, dynamic> context = {
      'isWeb': kIsWeb,
      'buildMode': kDebugMode
          ? 'debug'
          : (kProfileMode ? 'profile' : 'release'),
      'timestamp': DateTime.now().toIso8601String(),
    };

    if (!kIsWeb) {
      try {
        context['os'] = Platform.operatingSystem;
        context['osVersion'] = Platform.operatingSystemVersion;
        context['locale'] = Platform.localeName;
        context['numberOfProcessors'] = Platform.numberOfProcessors;
      } catch (_) {
        context['os'] = 'unknown';
      }
    } else {
      context['os'] = 'web';
    }

    return context;
  }

  /// Calculates a deterministic fingerprint for deduplication & throttling.
  String _computeFingerprint(String message, String? reason) {
    final cleanMsg = message.trim();
    final cleanReason = reason?.trim() ?? '';
    return '${cleanReason.hashCode}:${cleanMsg.hashCode}';
  }

  /// Records an unhandled or handled error with stack trace and context.
  /// Returns the created [CrashReportEntry], or null if throttled.
  Future<CrashReportEntry?> recordError(
    dynamic error,
    StackTrace? stack, {
    String? reason,
    bool fatal = false,
    ErrorSeverity? severity,
    Map<String, dynamic>? customContext,
    DateTime? now,
  }) async {
    final currentTime = now ?? DateTime.now();
    final rawMessage = error?.toString() ?? 'Unknown error';
    final message = scrubSensitiveData(rawMessage);
    final cleanReason = reason != null ? scrubSensitiveData(reason) : null;
    final fingerprint = _computeFingerprint(message, cleanReason);

    // Check throttling
    final cached = _throttleCache[fingerprint];
    if (cached != null) {
      final elapsed = currentTime.difference(cached.lastSeen);
      if (elapsed < throttleWindow) {
        // Throttled: increment count on cache without creating new report
        _throttleCache[fingerprint] = (
          lastSeen: cached.lastSeen,
          count: cached.count + 1,
        );
        debugPrint(
          '[CrashReportingService] Throttled duplicate error ($fingerprint): suppressed ${cached.count + 1} times',
        );
        return null;
      }
    }

    final suppressedCount = cached?.count ?? 0;
    _throttleCache[fingerprint] = (lastSeen: currentTime, count: 0);

    final resolvedSeverity =
        severity ?? (fatal ? ErrorSeverity.fatal : ErrorSeverity.error);

    final entry = CrashReportEntry(
      id: 'crash_${currentTime.microsecondsSinceEpoch}',
      message: message,
      timestamp: currentTime,
      stackTrace: stack != null ? scrubSensitiveData(stack.toString()) : null,
      reason: cleanReason,
      severity: resolvedSeverity,
      deviceContext: getDeviceContext(),
      customContext: scrubContext(customContext ?? {}),
      breadcrumbs: List<String>.from(_breadcrumbs),
      suppressedCount: suppressedCount,
    );

    _reports.add(entry);
    if (_reports.length > kMaxReportsInMemory) {
      _reports.removeAt(0);
    }

    debugPrint(
      '[CrashReportingService] ${resolvedSeverity.name.toUpperCase()}: $cleanReason - $message (suppressed: $suppressedCount)',
    );

    await _persist();

    // Trigger transport if configured
    if (_transport != null) {
      try {
        await _transport!(entry);
      } catch (e) {
        debugPrint('[CrashReportingService] Transport dispatch error: $e');
      }
    }

    return entry;
  }

  /// Records a framework error coming from FlutterError.onError.
  Future<CrashReportEntry?> recordFlutterError(
    FlutterErrorDetails details, {
    bool fatal = false,
    DateTime? now,
  }) {
    return recordError(
      details.exception,
      details.stack,
      reason: details.context?.toString() ?? 'Flutter framework error',
      fatal: fatal,
      customContext: {
        'library': details.library ?? 'flutter',
        'summary': details.summary.toString(),
      },
      now: now,
    );
  }

  /// Dispatches all pending reports or clears them.
  Future<void> clearReports() async {
    _reports.clear();
    _throttleCache.clear();
    await _persist();
  }

  /// Clears in-memory crash reports, breadcrumbs, and throttle state on sign-out.
  void clearInMemoryReports() {
    _reports.clear();
    _breadcrumbs.clear();
    _throttleCache.clear();
    _isInitialized = false;
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = _reports.map((r) => r.toJson()).toList();
      await prefs.setString(kStorageKey, json.encode(list));
    } catch (e) {
      debugPrint('[CrashReportingService] Failed to persist reports: $e');
    }
  }

  @visibleForTesting
  void setTransportForTesting(CrashReportTransport? transport) {
    _transport = transport;
  }

  @visibleForTesting
  void resetForTesting() {
    _reports.clear();
    _breadcrumbs.clear();
    _throttleCache.clear();
    _transport = null;
    throttleWindow = kDefaultThrottleWindow;
    _isInitialized = false;
  }
}
