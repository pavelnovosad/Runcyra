import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:athletics_app/models/game_mode_athlete.dart';
import 'package:athletics_app/models/user_profile.dart' show SubscriptionTier;
import 'package:athletics_app/services/game_mode/unity_bridge.dart';
import 'package:athletics_app/services/game_mode/unity_sync_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';

String _verifyUsingUnityContract(String rawJson, String key) {
  final trimmed = rawJson.trim();
  late final String signedPart;
  if (trimmed.startsWith('{"signature":"')) {
    signedPart = '{}';
  } else {
    final sigIndex = trimmed.lastIndexOf(',"signature":"');
    expect(sigIndex, greaterThan(0));
    signedPart = '${trimmed.substring(0, sigIndex)}}';
  }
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
      ).copyWith(rnaShards: 42);

      final payload = await UnitySyncManager.instance.buildSyncPayload(
        athlete,
        subscriptionTier: SubscriptionTier.pro,
      );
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

  test(
    'UnityBridge.send and postToGameObject sign WorldBridge/FlutterBridge envelopes',
    () async {
      UnityBridge.instance.clearPendingMessages();
      await UnityBridge.instance.send('shop_purchase', <String, dynamic>{
        'itemId': 'spikes_01',
        'category': 'Spikes',
      });

      final key = UnitySyncManager.instance.activeBridgeKey;
      final sentRaw = UnityBridge
          .instance
          .lastSentPayloadByMethod['FlutterBridge.OnFlutterMessage'];
      expect(sentRaw, isNotNull);
      final sentMap = jsonDecode(sentRaw!) as Map<String, dynamic>;
      expect(sentMap['type'], equals('shop_purchase'));
      expect(
        sentMap['signature'],
        equals(_verifyUsingUnityContract(sentRaw, key)),
      );

      // Verify empty JSON object '{}' envelope signing via postToGameObject.
      await UnityBridge.instance.postToGameObject(
        'WorldBridge',
        'FinishRelayRace',
        '{}',
      );
      final finishRaw = UnityBridge
          .instance
          .lastSentPayloadByMethod['WorldBridge.FinishRelayRace'];
      expect(finishRaw, isNotNull);
      final finishMap = jsonDecode(finishRaw!) as Map<String, dynamic>;
      expect(
        finishMap['signature'],
        equals(_verifyUsingUnityContract(finishRaw, key)),
      );

      // Verify non-empty WorldBridge JSON command signing.
      await UnityBridge.instance.postToGameObject(
        'WorldBridge',
        'StartRelayRace',
        jsonEncode(<String, dynamic>{'seed': 123, 'rivalTeams': 3}),
      );
      final relayRaw = UnityBridge
          .instance
          .lastSentPayloadByMethod['WorldBridge.StartRelayRace'];
      expect(relayRaw, isNotNull);
      final relayMap = jsonDecode(relayRaw!) as Map<String, dynamic>;
      expect(
        relayMap['signature'],
        equals(_verifyUsingUnityContract(relayRaw, key)),
      );
    },
  );

  test('Unity bridge C# and save store enforce message/save integrity contracts', () {
    final unityBridgeCs = File(
      'unity/Assets/Scripts/Bridge/FlutterUnityBridge.cs',
    ).readAsStringSync();
    final gameBootstrapCs = File(
      'unity/Assets/Scripts/Runtime/GameBootstrap.cs',
    ).readAsStringSync();
    final bridgeControllerCs = File(
      'unity/Assets/Scripts/Runtime/FlutterBridgeController.cs',
    ).readAsStringSync();
    final careerControllerCs = File(
      'unity/Assets/Scripts/Runtime/CareerController.cs',
    ).readAsStringSync();
    final worldSaveStoreCs = File(
      'unity/Assets/Scripts/Runtime/WorldGameStateStore.cs',
    ).readAsStringSync();
    final unityScreenDart = File(
      'lib/screens/unity_world_screen.dart',
    ).readAsStringSync();

    // Untrusted message-channel HMAC key provisioning is removed.
    expect(unityBridgeCs.contains('ConfigureBridgeHmacKey'), isFalse);
    expect(gameBootstrapCs.contains('ConfigureBridgeHmacKey'), isFalse);
    expect(unityScreenDart.contains('ConfigureBridgeHmacKey'), isFalse);

    // Non-bootstrap handlers verify signatures before dispatching.
    expect(
      bridgeControllerCs.contains('VerifySignedPayload(jsonPayload)'),
      isTrue,
    );
    expect(gameBootstrapCs.contains('VerifySignedPayload(json)'), isTrue);
    for (final handler in const [
      'StartCombinedEvent',
      'SubmitCombinedTrackResult',
      'SubmitCombinedFieldResult',
      'FinishCombinedEvent',
      'StartRelayRace',
      'SubmitRelayExchange',
      'FinishRelayRace',
    ]) {
      expect(
        RegExp(
          '$handler\\([^)]*\\)\\s*\\{\\s*if \\(!VerifySignedPayload\\(jsonPayload\\)\\)',
          multiLine: true,
        ).hasMatch(unityBridgeCs),
        isTrue,
        reason: '$handler must verify HMAC payload before mutating state',
      );
    }

    // CareerController economy, equip, challenge replay, and genetics validation.
    expect(
      careerControllerCs.contains('EquipmentStatService.FindById'),
      isTrue,
    );
    expect(careerControllerCs.contains('Item not owned'), isTrue);
    expect(careerControllerCs.contains('TryGetChallengeRewards'), isTrue);
    expect(careerControllerCs.contains('challenge_claimed_seed_'), isTrue);
    expect(careerControllerCs.contains('MaxGeneLevel'), isTrue);

    // WorldGameStateStore uses per-install CSPRNG HMAC-SHA256 and fails closed.
    expect(worldSaveStoreCs.contains('IntegritySalt'), isFalse);
    expect(worldSaveStoreCs.contains('HMACSHA256'), isTrue);
    expect(worldSaveStoreCs.contains('RandomNumberGenerator'), isTrue);
    expect(
      RegExp(
        r'if\s*\(newline\s*<=\s*0\)\s*\{\s*return\s+false;',
      ).hasMatch(worldSaveStoreCs),
      isTrue,
    );
  });
}
