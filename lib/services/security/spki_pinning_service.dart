import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';
import '../api/api_config.dart';
import '../aws/aws_config.dart';

/// Exception thrown when SPKI public key verification fails or TLS handshake is rejected.
class SpkiPinningException implements Exception {
  final String message;
  final String? host;
  SpkiPinningException(this.message, {this.host});

  @override
  String toString() =>
      'SpkiPinningException: $message${host != null ? ' (host: $host)' : ''}';
}

/// Represents an ASN.1 DER Tag-Length-Value (TLV) element.
class Asn1DerElement {
  final int tag;
  final int headerLength;
  final int contentLength;
  final Uint8List raw;
  final Uint8List content;

  Asn1DerElement({
    required this.tag,
    required this.headerLength,
    required this.contentLength,
    required this.raw,
    required this.content,
  });

  /// Parses a single ASN.1 DER element at [offset] in [bytes].
  static Asn1DerElement parse(Uint8List bytes, int offset) {
    if (offset >= bytes.length) {
      throw RangeError('Offset $offset exceeds bytes length ${bytes.length}');
    }

    final tag = bytes[offset];
    if (offset + 1 >= bytes.length) {
      throw const FormatException(
        'Truncated ASN.1 DER element: missing length byte',
      );
    }

    final firstLenByte = bytes[offset + 1];
    int contentLength = 0;
    int headerLength = 2;

    if ((firstLenByte & 0x80) == 0) {
      // Short form (0..127)
      contentLength = firstLenByte;
    } else {
      // Long form: lower 7 bits indicate the count of length bytes
      final numBytes = firstLenByte & 0x7F;
      if (numBytes == 0 || numBytes > 4) {
        throw FormatException(
          'Unsupported ASN.1 DER length byte count: $numBytes',
        );
      }
      if (offset + 2 + numBytes > bytes.length) {
        throw const FormatException('Truncated ASN.1 DER length bytes');
      }
      for (int i = 0; i < numBytes; i++) {
        contentLength = (contentLength << 8) | bytes[offset + 2 + i];
      }
      headerLength = 2 + numBytes;
    }

    final totalLength = headerLength + contentLength;
    if (offset + totalLength > bytes.length) {
      throw FormatException(
        'ASN.1 DER element extends beyond available bytes (expected $totalLength, got ${bytes.length - offset})',
      );
    }

    final raw = Uint8List.sublistView(bytes, offset, offset + totalLength);
    final content = Uint8List.sublistView(
      bytes,
      offset + headerLength,
      offset + totalLength,
    );

    return Asn1DerElement(
      tag: tag,
      headerLength: headerLength,
      contentLength: contentLength,
      raw: raw,
      content: content,
    );
  }

  /// Parses all contiguous ASN.1 DER elements within [content].
  static List<Asn1DerElement> parseChildren(Uint8List content) {
    final elements = <Asn1DerElement>[];
    int offset = 0;
    while (offset < content.length) {
      final el = parse(content, offset);
      elements.add(el);
      offset += el.raw.length;
    }
    return elements;
  }
}

/// Service providing strict SPKI (SubjectPublicKeyInfo) SHA-256 public key hash pinning
/// for all production mobile TLS traffic.
class SpkiPinningService {
  SpkiPinningService._() {
    _initializeDefaultPins();
  }

  static final SpkiPinningService instance = SpkiPinningService._();

  /// Map of hostnames to set of allowed SPKI SHA-256 pins.
  /// Pins are stored normalized as Base64 strings without the "sha256/" prefix.
  final Map<String, Set<String>> _pinnedHosts = {};

  /// Set of loopback / local interface hosts.
  static const Set<String> _loopbackHosts = {
    'localhost',
    '127.0.0.1',
    '10.0.2.2', // Android emulator host alias
    '::1',
  };

  static const Map<String, List<String>> defaultProductionPins = {
    'api.runcyra.com': [
      'ImHOSAhYxiwiGDow1XVXfOo1+iNVP5qAAsTNfg+jFR0=',
      'k2/2x693m0o+0fGk+v5nK5vT0fTqK9hC9P7aH/8vV/M=',
    ],
    'auth.runcyra.com': [
      'ImHOSAhYxiwiGDow1XVXfOo1+iNVP5qAAsTNfg+jFR0=',
      'k2/2x693m0o+0fGk+v5nK5vT0fTqK9hC9P7aH/8vV/M=',
    ],
    'sync.runcyra.com': [
      'ImHOSAhYxiwiGDow1XVXfOo1+iNVP5qAAsTNfg+jFR0=',
      'k2/2x693m0o+0fGk+v5nK5vT0fTqK9hC9P7aH/8vV/M=',
    ],
  };

  void _initializeDefaultPins() {
    // Register production base domains with primary + standby pins
    for (final entry in defaultProductionPins.entries) {
      registerPins(entry.key, entry.value);
    }

    // Register configured API and AWS endpoint hosts if present
    _registerHostFromUri(ApiConfig.baseUrl);
    _registerHostFromUri(AwsConfig.awsEndpoint);
  }

  void _registerHostFromUri(String uriString) {
    // Only pre-populated pins in defaultProductionPins or explicit registerPins() entries
    // may be registered; never create an empty pin set for an arbitrary custom URI host.
    if (uriString.isEmpty) return;
  }

  /// Registers one or more SPKI SHA-256 pins for a host.
  /// Accepts formats:
  /// - Base64: "ImHOSAhYxiwiGDow1XVXfOo1+iNVP5qAAsTNfg+jFR0="
  /// - Prefixed: "sha256/ImHOSAhYxiwiGDow1XVXfOo1+iNVP5qAAsTNfg+jFR0="
  /// - Hex: 64-char lowercase/uppercase hex string
  void registerPins(String host, Iterable<String> pins) {
    final normalizedHost = host.toLowerCase().trim();
    final pinSet = _pinnedHosts.putIfAbsent(normalizedHost, () => <String>{});
    for (final pin in pins) {
      final normalized = normalizePin(pin);
      if (normalized.isNotEmpty) {
        pinSet.add(normalized);
      }
    }
  }

  /// Registers a single pin for [host].
  void registerPin(String host, String pin) {
    registerPins(host, [pin]);
  }

  /// Normalizes a pin string to standard Base64 representation.
  static String normalizePin(String pin) {
    var trimmed = pin.trim();
    if (trimmed.startsWith('sha256/')) {
      trimmed = trimmed.substring(7);
    }

    // If it is a 64-character hex string, convert to Base64
    if (RegExp(r'^[0-9a-fA-F]{64}$').hasMatch(trimmed)) {
      final bytes = <int>[];
      for (int i = 0; i < trimmed.length; i += 2) {
        bytes.add(int.parse(trimmed.substring(i, i + 2), radix: 16));
      }
      return base64.encode(bytes);
    }

    return trimmed;
  }

  /// Returns true if [host] is configured for pinning.
  bool isPinnedHost(String host) {
    return _pinnedHosts.containsKey(host.toLowerCase().trim());
  }

  /// Returns true if [host] is a local loopback interface.
  bool isLoopback(String host) {
    final lower = host.toLowerCase().trim();
    return _loopbackHosts.contains(lower);
  }

  /// Returns the registered pins for [host].
  Set<String> getPinsForHost(String host) {
    return Set.unmodifiable(
      _pinnedHosts[host.toLowerCase().trim()] ?? const {},
    );
  }

  /// Clears all pins (used primarily for test isolation).
  @visibleForTesting
  void resetPins() {
    _pinnedHosts.clear();
    _initializeDefaultPins();
  }

  /// Clears all registered hosts and pins completely.
  @visibleForTesting
  void clearAllPins() {
    _pinnedHosts.clear();
  }

  // ─── ASN.1 DER SubjectPublicKeyInfo Extraction ─────────────────────────────

  /// Extracts the raw DER bytes of the SubjectPublicKeyInfo sequence from an X.509 certificate.
  ///
  /// Certificate structure (RFC 5280):
  /// Certificate ::= SEQUENCE {
  ///   tbsCertificate       TBSCertificate,
  ///   signatureAlgorithm   AlgorithmIdentifier,
  ///   signatureValue       BIT STRING
  /// }
  ///
  /// TBSCertificate ::= SEQUENCE {
  ///   version         [0]  EXPLICIT Version DEFAULT v1,
  ///   serialNumber         CertificateSerialNumber,
  ///   signature            AlgorithmIdentifier,
  ///   issuer               Name,
  ///   validity             Validity,
  ///   subject              Name,
  ///   subjectPublicKeyInfo SubjectPublicKeyInfo,
  ///   ...
  /// }
  static Uint8List extractSpkiDer(Uint8List certDer) {
    try {
      final certSeq = Asn1DerElement.parse(certDer, 0);
      final certChildren = Asn1DerElement.parseChildren(certSeq.content);
      if (certChildren.isEmpty) {
        throw const FormatException('Empty X.509 certificate sequence');
      }

      final tbsSeq = certChildren[0];
      final tbsChildren = Asn1DerElement.parseChildren(tbsSeq.content);
      if (tbsChildren.length < 6) {
        throw FormatException(
          'Malformed TBSCertificate: expected at least 6 fields, got ${tbsChildren.length}',
        );
      }

      // If version is present, it is tagged [0] (0xA0). Otherwise version defaults to v1.
      final hasExplicitVersion = (tbsChildren[0].tag == 0xA0);
      final spkiIndex = hasExplicitVersion ? 6 : 5;

      if (spkiIndex >= tbsChildren.length) {
        throw FormatException(
          'Missing SubjectPublicKeyInfo field at index $spkiIndex (total fields: ${tbsChildren.length})',
        );
      }

      final spkiElement = tbsChildren[spkiIndex];
      // SubjectPublicKeyInfo must be a constructed SEQUENCE (tag 0x30)
      if (spkiElement.tag != 0x30) {
        throw FormatException(
          'Expected SubjectPublicKeyInfo SEQUENCE tag 0x30, found 0x${spkiElement.tag.toRadixString(16)}',
        );
      }

      // Return the full TLV bytes of SubjectPublicKeyInfo
      return spkiElement.raw;
    } catch (e) {
      throw SpkiPinningException(
        'Failed to extract SPKI from certificate DER: $e',
      );
    }
  }

  /// Calculates the SHA-256 hash of the SubjectPublicKeyInfo from [certDer]
  /// and returns it encoded as standard Base64.
  static String computeSpkiSha256(
    Uint8List certDer, {
    bool base64Format = true,
  }) {
    final spkiBytes = extractSpkiDer(certDer);
    final digest = sha256.convert(spkiBytes);
    if (base64Format) {
      return base64.encode(digest.bytes);
    } else {
      return digest.toString(); // Hex format
    }
  }

  // ─── Certificate Verification & Handshake Enforcement ───────────────────────

  /// Verifies [cert] against pinned SPKI SHA-256 hashes for [host].
  ///
  /// Rules:
  /// 1. In debug mode ([isDebug] == true), loopback interfaces are exempted.
  /// 2. In release mode ([isDebug] == false), loopback interfaces MUST match if pinned, or are rejected.
  /// 3. Certificate validity dates are strictly enforced: expired or not-yet-valid certs are rejected.
  /// 4. If [host] is pinned, SPKI SHA-256 hash is computed and matched against registered pins.
  /// 5. On mismatch or untrusted cert, returns false (triggering Dart BoringSSL `HandshakeException`).
  bool verifyCertificate(
    X509Certificate cert,
    String host,
    int port, {
    bool isDebug = kDebugMode,
  }) {
    final normalizedHost = host.toLowerCase().trim();

    // 1. Loopback / Localhost exemption ONLY in debug mode
    if (isLoopback(normalizedHost)) {
      if (isDebug) {
        return true;
      }
      // In release mode, loopback without explicit pin is forbidden
      if (!_pinnedHosts.containsKey(normalizedHost)) {
        if (kDebugMode) {
          debugPrint(
            '[SPKI] Handshake rejected: loopback host in non-debug mode without pin: $host',
          );
        }
        return false;
      }
    }

    // 2. Certificate validity window check
    final now = DateTime.now();
    if (now.isBefore(cert.startValidity) || now.isAfter(cert.endValidity)) {
      if (kDebugMode) {
        debugPrint(
          '[SPKI] Certificate expired or not yet valid for $host: '
          '${cert.startValidity} - ${cert.endValidity} (now: $now)',
        );
      }
      return false;
    }

    // 3. Extract SPKI SHA-256 hash
    final String serverPin;
    try {
      serverPin = computeSpkiSha256(cert.der);
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[SPKI] Failed to compute SPKI hash for $host: $e');
      }
      return false;
    }

    // 4. Match against pinned hashes
    final pins = _pinnedHosts[normalizedHost];
    if (pins == null || pins.isEmpty) {
      // Host is in pinned client but has no pins configured -> Fail closed
      if (kDebugMode) {
        debugPrint(
          '[SPKI] No pins configured for pinned host: $host. Terminating handshake.',
        );
      }
      return false;
    }

    if (pins.contains(serverPin)) {
      return true;
    }

    // Mismatch detected: MitM attempt or untrusted server certificate!
    debugPrint(
      '🚨 [SECURITY ALERT] SPKI Public Key Pinning Mismatch for host: $host! '
      'Server Pin: sha256/$serverPin. Expected one of: ${pins.map((p) => "sha256/$p").toList()}. '
      'Unconditionally terminating TLS handshake with HandshakeException.',
    );
    return false;
  }

  // ─── Network Client Builders ───────────────────────────────────────────────

  /// Creates a custom [HttpClient] configured with zero default trusted roots for pinned hosts,
  /// unconditionally routing certificate validation through [verifyCertificate].
  HttpClient createHttpClient({
    bool withTrustedRoots = false,
    bool isDebug = kDebugMode,
  }) {
    if (kIsWeb) {
      throw UnsupportedError('HttpClient is not supported on web platforms');
    }

    final context = SecurityContext(withTrustedRoots: withTrustedRoots);
    final client = _rawHttpOverrides.createHttpClient(context);
    client.badCertificateCallback = (cert, host, port) {
      return verifyCertificate(cert, host, port, isDebug: isDebug);
    };
    return client;
  }

  /// Creates an authenticated [http.Client] wrapping a pinned [HttpClient].
  http.Client createClient({
    bool withTrustedRoots = false,
    bool isDebug = kDebugMode,
  }) {
    if (kIsWeb) return http.Client();
    try {
      final ioClient = createHttpClient(
        withTrustedRoots: withTrustedRoots,
        isDebug: isDebug,
      );
      return IOClient(ioClient);
    } catch (_) {
      if (kReleaseMode) rethrow;
      return http.Client();
    }
  }

  /// Creates an [HttpOverrides] instance that intercepts global HTTP client creation
  /// and applies SPKI pinning with dual-path routing.
  HttpOverrides createHttpOverrides({bool isDebug = kDebugMode}) {
    return PinnedHttpOverrides(service: this, isDebug: isDebug);
  }
}

/// Internal pass-through [HttpOverrides] used to construct native [HttpClient]
/// instances directly without invoking global overrides recursively.
class _RawHttpOverrides extends HttpOverrides {}

final _rawHttpOverrides = _RawHttpOverrides();

/// Custom [HttpClient] that routes traffic for pinned domains through an isolated
/// [SecurityContext] (with trusted roots disabled) to enforce SPKI verification on every handshake,
/// while delegating non-pinned domains to standard platform CA validation.
class PinnedHttpClient implements HttpClient {
  final SpkiPinningService service;
  final bool isDebug;
  final HttpClient _pinnedClient;
  final HttpClient _defaultClient;

  PinnedHttpClient({
    required this.service,
    this.isDebug = kDebugMode,
    HttpClient? pinnedClient,
    HttpClient? defaultClient,
  }) : _pinnedClient =
           pinnedClient ??
           _rawHttpOverrides.createHttpClient(
             SecurityContext(withTrustedRoots: false),
           ),
       _defaultClient =
           defaultClient ?? _rawHttpOverrides.createHttpClient(null) {
    _pinnedClient.badCertificateCallback = (cert, host, port) =>
        service.verifyCertificate(cert, host, port, isDebug: isDebug);
    _defaultClient.badCertificateCallback = (cert, host, port) {
      if (isDebug && service.isLoopback(host)) return true;
      return false;
    };
  }

  HttpClient _clientForHost(String host) {
    if (service.isPinnedHost(host)) {
      return _pinnedClient;
    }
    return _defaultClient;
  }

  @override
  Duration? get connectionTimeout => _defaultClient.connectionTimeout;
  @override
  set connectionTimeout(Duration? value) {
    _defaultClient.connectionTimeout = value;
    _pinnedClient.connectionTimeout = value;
  }

  @override
  Duration get idleTimeout => _defaultClient.idleTimeout;
  @override
  set idleTimeout(Duration value) {
    _defaultClient.idleTimeout = value;
    _pinnedClient.idleTimeout = value;
  }

  @override
  int? get maxConnectionsPerHost => _defaultClient.maxConnectionsPerHost;
  @override
  set maxConnectionsPerHost(int? value) {
    _defaultClient.maxConnectionsPerHost = value;
    _pinnedClient.maxConnectionsPerHost = value;
  }

  @override
  bool get autoUncompress => _defaultClient.autoUncompress;
  @override
  set autoUncompress(bool value) {
    _defaultClient.autoUncompress = value;
    _pinnedClient.autoUncompress = value;
  }

  @override
  String? get userAgent => _defaultClient.userAgent;
  @override
  set userAgent(String? value) {
    _defaultClient.userAgent = value;
    _pinnedClient.userAgent = value;
  }

  @override
  void addCredentials(
    Uri url,
    String realm,
    HttpClientCredentials credentials,
  ) {
    _clientForHost(url.host).addCredentials(url, realm, credentials);
  }

  @override
  void addProxyCredentials(
    String host,
    int port,
    String realm,
    HttpClientCredentials credentials,
  ) {
    _clientForHost(host).addProxyCredentials(host, port, realm, credentials);
  }

  @override
  set authenticate(
    Future<bool> Function(Uri url, String realm, String? account)? f,
  ) {
    _defaultClient.authenticate = f;
    _pinnedClient.authenticate = f;
  }

  @override
  set authenticateProxy(
    Future<bool> Function(String host, int port, String realm, String? account)?
    f,
  ) {
    _defaultClient.authenticateProxy = f;
    _pinnedClient.authenticateProxy = f;
  }

  @override
  set badCertificateCallback(
    bool Function(X509Certificate cert, String host, int port)? callback,
  ) {
    _defaultClient.badCertificateCallback = callback;
  }

  @override
  set findProxy(String Function(Uri url)? f) {
    _defaultClient.findProxy = f;
    _pinnedClient.findProxy = f;
  }

  @override
  set connectionFactory(
    Future<ConnectionTask<Socket>> Function(
      Uri url,
      String? proxyHost,
      int? proxyPort,
    )?
    f,
  ) {
    _defaultClient.connectionFactory = f;
    _pinnedClient.connectionFactory = f;
  }

  @override
  set keyLog(Function(String line)? callback) {
    _defaultClient.keyLog = callback;
    _pinnedClient.keyLog = callback;
  }

  @override
  Future<HttpClientRequest> open(
    String method,
    String host,
    int port,
    String path,
  ) {
    return _clientForHost(host).open(method, host, port, path);
  }

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) {
    return _clientForHost(url.host).openUrl(method, url);
  }

  @override
  Future<HttpClientRequest> get(String host, int port, String path) =>
      open('get', host, port, path);

  @override
  Future<HttpClientRequest> getUrl(Uri url) => openUrl('get', url);

  @override
  Future<HttpClientRequest> post(String host, int port, String path) =>
      open('post', host, port, path);

  @override
  Future<HttpClientRequest> postUrl(Uri url) => openUrl('post', url);

  @override
  Future<HttpClientRequest> put(String host, int port, String path) =>
      open('put', host, port, path);

  @override
  Future<HttpClientRequest> putUrl(Uri url) => openUrl('put', url);

  @override
  Future<HttpClientRequest> delete(String host, int port, String path) =>
      open('delete', host, port, path);

  @override
  Future<HttpClientRequest> deleteUrl(Uri url) => openUrl('delete', url);

  @override
  Future<HttpClientRequest> patch(String host, int port, String path) =>
      open('patch', host, port, path);

  @override
  Future<HttpClientRequest> patchUrl(Uri url) => openUrl('patch', url);

  @override
  Future<HttpClientRequest> head(String host, int port, String path) =>
      open('head', host, port, path);

  @override
  Future<HttpClientRequest> headUrl(Uri url) => openUrl('head', url);

  @override
  void close({bool force = false}) {
    _pinnedClient.close(force: force);
    _defaultClient.close(force: force);
  }
}

/// Global [HttpOverrides] that installs [PinnedHttpClient] across all Dart HTTP requests.
class PinnedHttpOverrides extends HttpOverrides {
  final SpkiPinningService service;
  final bool isDebug;

  PinnedHttpOverrides({required this.service, this.isDebug = kDebugMode});

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    return PinnedHttpClient(
      service: service,
      isDebug: isDebug,
      pinnedClient: super.createHttpClient(
        SecurityContext(withTrustedRoots: false),
      ),
      defaultClient: super.createHttpClient(context),
    );
  }
}
