import 'package:flutter_test/flutter_test.dart';

import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/services/native/app_intent_bridge_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(AppIntentBridgeService.channel, null);
  });

  group('AppIntentBridgeService', () {
    test('parses valid start_recording and open_today maps safely', () {
      final startTrail = AppIntentAction.tryFromMap(const <Object?, Object?>{
        'action': 'start_recording',
        'sport': 'trailRunning',
      });
      expect(startTrail, isNotNull);
      expect(startTrail!.type, AppIntentActionType.startRecording);
      expect(startTrail.sport, ActivityType.trailRunning);

      final startCycling = AppIntentAction.tryFromMap(const <Object?, Object?>{
        'action': 'start_recording',
        'sport': 'cycling',
      });
      expect(startCycling, isNotNull);
      expect(startCycling!.type, AppIntentActionType.startRecording);
      expect(startCycling.sport, ActivityType.cycling);

      final openToday = AppIntentAction.tryFromMap(const <Object?, Object?>{
        'action': 'open_today',
      });
      expect(openToday, isNotNull);
      expect(openToday!.type, AppIntentActionType.openToday);
      expect(openToday.sport, isNull);

      expect(AppIntentAction.tryFromMap(null), isNull);
      expect(
        AppIntentAction.tryFromMap(const <Object?, Object?>{
          'action': 'unknown',
        }),
        isNull,
      );
    });

    test(
      'consumes pending MethodChannel intent and delivers warm action events',
      () async {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(AppIntentBridgeService.channel, (
              call,
            ) async {
              if (call.method == 'consumePendingIntent') {
                return <String, String>{
                  'action': 'start_recording',
                  'sport': 'running',
                };
              }
              return null;
            });

        final pending = await AppIntentBridgeService.instance
            .consumePendingAction();
        expect(pending, isNotNull);
        expect(pending!.type, AppIntentActionType.startRecording);
        expect(pending.sport, ActivityType.running);

        final received = <AppIntentAction>[];
        final sub = AppIntentBridgeService.instance.actions.listen(
          received.add,
        );
        addTearDown(sub.cancel);

        AppIntentBridgeService.instance.handleIncomingMapForTesting(
          const <Object?, Object?>{'action': 'open_today'},
        );
        await Future<void>.delayed(Duration.zero);

        expect(received.length, 1);
        expect(received.single.type, AppIntentActionType.openToday);
      },
    );
  });
}
