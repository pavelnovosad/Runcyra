import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:athletics_app/services/security/spki_pinning_service.dart';

/// Builds a minimal ASN.1 DER TLV element.
Uint8List _derTlv(int tag, List<int> content) {
  final len = content.length;
  final out = BytesBuilder();
  out.addByte(tag);
  if (len < 128) {
    out.addByte(len);
  } else if (len <= 0xFF) {
    out.addByte(0x81);
    out.addByte(len);
  } else {
    out.addByte(0x82);
    out.addByte((len >> 8) & 0xFF);
    out.addByte(len & 0xFF);
  }
  out.add(content);
  return out.toBytes();
}

Uint8List _derSeq(List<int> content) => _derTlv(0x30, content);
Uint8List _derSet(List<int> content) => _derTlv(0x31, content);
Uint8List _derOid(List<int> encoded) => _derTlv(0x06, encoded);

/// Builds a synthetic v3 X.509 certificate DER containing Subject CN,
/// SubjectPublicKeyInfo bytes, and optional SubjectAltName dNSName entries.
Uint8List _buildSyntheticX509Der({
  required String commonName,
  required List<int> spkiKeyPayload,
  List<String> sanDnsNames = const [],
}) {
  final version = _derTlv(0xA0, [0x02, 0x01, 0x02]); // v3
  final serial = _derTlv(0x02, [0x01]);
  final sigAlg = _derSeq([
    ..._derOid([0x2A, 0x86, 0x48, 0xCE, 0x3D, 0x04, 0x03, 0x02]),
  ]);
  final cnAtv = _derSeq([
    ..._derOid([0x55, 0x04, 0x03]),
    ..._derTlv(0x0C, utf8.encode(commonName)),
  ]);
  final nameSeq = _derSeq(_derSet(cnAtv));
  final validity = _derSeq([
    ..._derTlv(0x17, utf8.encode('260101000000Z')),
    ..._derTlv(0x17, utf8.encode('280101000000Z')),
  ]);
  final spki = _derSeq([
    ..._derSeq([
      ..._derOid([0x2A, 0x86, 0x48, 0xCE, 0x3D, 0x02, 0x01]),
    ]),
    ..._derTlv(0x03, [0x00, ...spkiKeyPayload]),
  ]);

  final tbsBuilder = BytesBuilder()
    ..add(version)
    ..add(serial)
    ..add(sigAlg)
    ..add(nameSeq) // issuer
    ..add(validity)
    ..add(nameSeq) // subject
    ..add(spki);

  if (sanDnsNames.isNotEmpty) {
    final gnBuilder = BytesBuilder();
    for (final dns in sanDnsNames) {
      gnBuilder.add(_derTlv(0x82, ascii.encode(dns)));
    }
    final sanOctet = _derTlv(0x04, _derSeq(gnBuilder.toBytes()));
    final sanExt = _derSeq([
      ..._derOid([0x55, 0x1D, 0x11]),
      ...sanOctet,
    ]);
    final extsWrapper = _derTlv(0xA3, _derSeq(sanExt));
    tbsBuilder.add(extsWrapper);
  }

  final tbs = _derSeq(tbsBuilder.toBytes());
  final sigValue = _derTlv(0x03, [0x00, 0xAA, 0xBB]);
  return _derSeq([...tbs, ...sigAlg, ...sigValue]);
}

class _FakeX509Certificate implements X509Certificate {
  @override
  final Uint8List der;
  @override
  final DateTime startValidity;
  @override
  final DateTime endValidity;
  _FakeX509Certificate({
    required this.der,
    required this.startValidity,
    required this.endValidity,
  });

  @override
  String get subject => 'CN=api.runcyra.com';

  @override
  String get issuer => 'CN=Runcyra Test CA';

  @override
  Uint8List get sha1 => Uint8List(20);

  @override
  String get pem => '';
}

void main() {
  final service = SpkiPinningService.instance;

  setUp(() {
    service.resetPins();
  });

  tearDown(() {
    service.resetPins();
  });

  test(
    'defaultProductionPins assigns distinct non-empty SPKI pins per host',
    () {
      final apiPins = service.getPinsForHost('api.runcyra.com');
      final authPins = service.getPinsForHost('auth.runcyra.com');
      final syncPins = service.getPinsForHost('sync.runcyra.com');

      expect(apiPins.length, 2);
      expect(authPins.length, 2);
      expect(syncPins.length, 2);

      expect(apiPins.intersection(authPins), isEmpty);
      expect(apiPins.intersection(syncPins), isEmpty);
      expect(authPins.intersection(syncPins), isEmpty);

      for (final pin in [...apiPins, ...authPins, ...syncPins]) {
        expect(base64.decode(pin).length, 32);
      }
    },
  );

  test(
    'verifyCertificate enforces SAN and CN RFC 6125 hostname matching even when SPKI pin matches',
    () {
      final matchingCertDer = _buildSyntheticX509Der(
        commonName: 'api.runcyra.com',
        spkiKeyPayload: [1, 2, 3, 4, 5],
        sanDnsNames: ['api.runcyra.com'],
      );
      final pin = SpkiPinningService.computeSpkiSha256(matchingCertDer);
      service.registerPin('api.runcyra.com', pin);
      service.registerPin('evil.runcyra.com', pin);

      final validCert = _FakeX509Certificate(
        der: matchingCertDer,
        startValidity: DateTime.now().subtract(const Duration(days: 1)),
        endValidity: DateTime.now().add(const Duration(days: 30)),
      );

      expect(
        service.verifyCertificate(
          validCert,
          'api.runcyra.com',
          443,
          isDebug: false,
        ),
        isTrue,
      );
      expect(
        service.verifyCertificate(
          validCert,
          'evil.runcyra.com',
          443,
          isDebug: false,
        ),
        isFalse,
        reason: 'Matching SPKI pin for wrong SAN host must be rejected',
      );

      // Wildcard SAN tests
      final wildcardDer = _buildSyntheticX509Der(
        commonName: 'other.example.com',
        spkiKeyPayload: [9, 8, 7, 6],
        sanDnsNames: ['*.runcyra.com'],
      );
      final wildcardPin = base64.encode(
        sha256.convert(SpkiPinningService.extractSpkiDer(wildcardDer)).bytes,
      );
      service.registerPin('v2.runcyra.com', wildcardPin);
      service.registerPin('runcyra.com', wildcardPin);
      service.registerPin('nested.v2.runcyra.com', wildcardPin);

      final wildcardCert = _FakeX509Certificate(
        der: wildcardDer,
        startValidity: DateTime.now().subtract(const Duration(days: 1)),
        endValidity: DateTime.now().add(const Duration(days: 30)),
      );
      expect(
        service.verifyCertificate(
          wildcardCert,
          'v2.runcyra.com',
          443,
          isDebug: false,
        ),
        isTrue,
      );
      expect(
        service.verifyCertificate(
          wildcardCert,
          'runcyra.com',
          443,
          isDebug: false,
        ),
        isFalse,
      );
      expect(
        service.verifyCertificate(
          wildcardCert,
          'nested.v2.runcyra.com',
          443,
          isDebug: false,
        ),
        isFalse,
      );

      // When SAN is present for another host, CN match alone must not bypass SAN check
      final sanOverridesCnDer = _buildSyntheticX509Der(
        commonName: 'api.runcyra.com',
        spkiKeyPayload: [4, 4, 4, 4],
        sanDnsNames: ['attacker.example.com'],
      );
      expect(
        SpkiPinningService.matchesHostnameDer(
          sanOverridesCnDer,
          'api.runcyra.com',
        ),
        isFalse,
      );

      // When SAN is absent, CN fallback works
      final cnOnlyDer = _buildSyntheticX509Der(
        commonName: 'sync.runcyra.com',
        spkiKeyPayload: [5, 5, 5, 5],
      );
      expect(
        SpkiPinningService.matchesHostnameDer(cnOnlyDer, 'sync.runcyra.com'),
        isTrue,
      );
      expect(
        SpkiPinningService.matchesHostnameDer(cnOnlyDer, 'api.runcyra.com'),
        isFalse,
      );
    },
  );

  test(
    'PinnedHttpClient fails closed for first-party and configured hosts even if unpinned or cleared',
    () {
      service.registerConfiguredEndpointHostForTesting(
        'custom-backend.example.com',
      );
      final client =
          service.createHttpOverrides(isDebug: false).createHttpClient(null)
              as PinnedHttpClient;
      try {
        expect(client.usesPinnedClientForHost('api.runcyra.com'), isTrue);
        expect(client.usesPinnedClientForHost('staging.runcyra.com'), isTrue);
        expect(
          client.usesPinnedClientForHost('custom-backend.example.com'),
          isTrue,
        );
        expect(client.usesPinnedClientForHost('api.strava.com'), isFalse);

        // Even if pins are cleared, first-party & configured hosts still route to _pinnedClient
        service.clearAllPins();
        expect(client.usesPinnedClientForHost('api.runcyra.com'), isTrue);
        expect(
          client.usesPinnedClientForHost('custom-backend.example.com'),
          isTrue,
        );

        final cert = _FakeX509Certificate(
          der: _buildSyntheticX509Der(
            commonName: 'staging.runcyra.com',
            spkiKeyPayload: [7, 7, 7],
            sanDnsNames: ['staging.runcyra.com'],
          ),
          startValidity: DateTime.now().subtract(const Duration(days: 1)),
          endValidity: DateTime.now().add(const Duration(days: 30)),
        );
        expect(
          service.verifyCertificate(
            cert,
            'staging.runcyra.com',
            443,
            isDebug: false,
          ),
          isFalse,
        );
        expect(
          service.verifyCertificate(
            cert,
            'api.runcyra.com',
            443,
            isDebug: false,
          ),
          isFalse,
        );
      } finally {
        client.close(force: true);
      }
    },
  );
}
