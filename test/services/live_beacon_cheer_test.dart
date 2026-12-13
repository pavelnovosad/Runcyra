import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:athletics_app/services/audio/ai_pace_audio_coach_service.dart';
import 'package:athletics_app/services/live/live_beacon_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const MethodChannel ttsChannel = MethodChannel('flutter_tts');

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(ttsChannel, (MethodCall call) async {
          return 1;
        });
  });

  tearDown(() {
    LiveBeaconService.instance.stopBeacon();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(ttsChannel, null);
  });

  group('LiveBeaconService spectator cheers & Audio Coach', () {
    test(
      'ingestCheersJson parses, deduplicates, and emits new cheers',
      () async {
        final emitted = <BeaconCheer>[];
        final sub = LiveBeaconService.instance.cheerStream.listen(emitted.add);

        LiveBeaconService.instance.startBeacon(
          athleteName: 'Pavel',
          activityType: 'running',
        );

        final batch1 = LiveBeaconService.instance.ingestCheersJson([
          {
            'id': 'cheer_1',
            'sender_name': 'Trenér',
            'message': 'Drž tempo!',
            'created_at': '2026-12-11T16:00:00.000Z',
          },
          {
            'id': 'cheer_2',
            'sender_name': 'Jana',
            'message': 'Cíl je blízko!',
            'created_at': '2026-12-11T16:00:10.000Z',
          },
        ], speakNewCheers: false);

        expect(batch1.length, equals(2));
        expect(
          LiveBeaconService.instance.receivedCheers.value.length,
          equals(2),
        );

        // Duplicate batch must be deduplicated
        final batchDuplicate = LiveBeaconService.instance.ingestCheersJson([
          {
            'id': 'cheer_1',
            'sender_name': 'Trenér',
            'message': 'Drž tempo!',
            'created_at': '2026-12-11T16:00:00.000Z',
          },
        ], speakNewCheers: false);

        expect(batchDuplicate, isEmpty);
        expect(
          LiveBeaconService.instance.receivedCheers.value.length,
          equals(2),
        );

        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(emitted.length, equals(2));
        expect(emitted.first.senderName, equals('Trenér'));
        expect(emitted.last.message, equals('Cíl je blízko!'));

        await sub.cancel();
      },
    );

    test(
      'AiPaceAudioCoachService.speakSpectatorCheer emits spectatorCheer event',
      () async {
        final events = <AudioCoachEvent>[];
        final sub = AiPaceAudioCoachService.instance.events.listen(events.add);

        AiPaceAudioCoachService.instance.setLanguage('cs');

        // Fire and let timeout/fallback complete cleanly even without native callback
        unawaited(
          AiPaceAudioCoachService.instance.speakSpectatorCheer(
            senderName: 'Mamka',
            message: 'Fandíme ti!',
          ),
        );

        await Future<void>.delayed(const Duration(milliseconds: 50));

        final cheerEvents = events
            .where((e) => e.type == AudioCoachEventType.spectatorCheer)
            .toList();
        expect(cheerEvents, isNotEmpty);
        expect(cheerEvents.first.text, contains('Mamka'));
        expect(cheerEvents.first.text, contains('Fandíme ti!'));

        await sub.cancel();
      },
    );
  });
}
