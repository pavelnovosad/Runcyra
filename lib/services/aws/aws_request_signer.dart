import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

/// Shared HMAC-SHA256 request signing and CSPRNG nonce helper for AWS Lambda
/// endpoints.
class AwsRequestSigner {
  const AwsRequestSigner._();

  /// Generates a 128-bit cryptographically secure lowercase hex nonce.
  static String generateNonce() {
    final rng = Random.secure();
    final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  /// Current Unix timestamp in whole seconds as a decimal string.
  static String currentTimestampSeconds() =>
      (DateTime.now().millisecondsSinceEpoch ~/ 1000).toString();

  /// Derives a user-scoped HMAC key matching the AWS Lambda derivation scheme.
  static String deriveUserKey({
    required String masterKey,
    required String userId,
  }) {
    final masterKeyBytes = utf8.encode(masterKey);
    final userIdBytes = utf8.encode(userId);
    return Hmac(sha256, masterKeyBytes).convert(userIdBytes).toString();
  }

  /// Computes a lowercase hex HMAC-SHA256 digest of [payload] using [key].
  static String signPayload({required String key, required String payload}) {
    final keyBytes = utf8.encode(key);
    final payloadBytes = utf8.encode(payload);
    return Hmac(sha256, keyBytes).convert(payloadBytes).toString();
  }
}
