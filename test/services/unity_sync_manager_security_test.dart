import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:athletics_app/models/game_mode_athlete.dart';
import 'package:athletics_app/services/game_mode/unity_sync_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';

String _verifyUsingUnityContract(String rawJson, String key) {
  final sigIndex = rawJson.lastIndexOf(',"signature":');
  expect(sigIndex, greaterThan(0));
  final signedPart = '${rawJson.substring(0, sigIndex)}}';
  final hmac = Hmac(sha256, utf8.encode(key));
  return hmac.convert(utf8.encode(signedPart)).toString();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('activeBridgeKey is non-empty 256-bit hex and stable across calls', () {
    final first = UnitySyncManager.instance.activeBridgeKey;
    final second = UnitySyncManager.instance.activeBridgeKey;
    expect(first, isNotEmpty);
    expect(first.length, greaterThanOrEqualTo(64));
    expect(second, equals(first));
  });

  test(
    'buildSyncPayload includes isPro and matches Unity HMAC verification',
    () async {
      final athlete = GameModeAthlete.defaultFor(
        'Test',
      ).copyWith(isPro: true, rnaShards: 42);

      final payload = await UnitySyncManager.instance.buildSyncPayload(athlete);
      expect(payload['isPro'], isTrue);
      expect(payload['signature'], isA<String>());
      expect(payload.keys.last, equals('signature'));

      final rawJson = jsonEncode(payload);
      final key = UnitySyncManager.instance.activeBridgeKey;
      final expectedSig = _verifyUsingUnityContract(rawJson, key);
      expect(payload['signature'], equals(expectedSig));
      expect(
        UnitySyncManager.instance.signPayload(
          '${rawJson.substring(0, rawJson.lastIndexOf(',"signature":'))}}',
        ),
        equals(payload['signature']),
      );

      // Mutating isPro or rnaShards invalidates the Unity-reconstructed HMAC.
      final tamperedIsPro = Map<String, dynamic>.from(payload)
        ..['isPro'] = false;
      final tamperedShards = Map<String, dynamic>.from(payload)
        ..['rnaShards'] = 9999;
      expect(
        _verifyUsingUnityContract(jsonEncode(tamperedIsPro), key),
        isNot(equals(payload['signature'])),
      );
      expect(
        _verifyUsingUnityContract(jsonEncode(tamperedShards), key),
        isNot(equals(payload['signature'])),
      );
    },
  );
}
