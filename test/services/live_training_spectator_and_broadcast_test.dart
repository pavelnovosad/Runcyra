import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:athletics_app/models/live/live_models.dart';
import 'package:athletics_app/services/live/live_broadcast_service.dart';
import 'package:athletics_app/services/live/live_spectator_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('LiveRunnerState & LiveCheerEvent Models', () {
    test(
      'LiveRunnerState correctly formats pace, distance and elapsed time',
      () {
        final state = LiveRunnerState(
          userId: 'runner_1',
          userName: 'Petr Svoboda',
          latitude: 50.0792,
          longitude: 14.3888,
          paceSecondsPerKm: 232.0, // 3:52/km
          heartRate: 168,
          cadence: 184,
          currentStepName: '4. úsek 6×1km',
          currentStepIndex: 3,
          totalSteps: 7,
          stepRemainingMeters: 420.0,
          totalDistanceMeters: 4580.0,
          elapsedSeconds: 1140, // 19:00
          batteryLevel: 84,
          isFastInterval: true,
          workoutName: 'Intervaly 6×1000m',
          timestamp: DateTime(2026, 10, 27, 21, 30),
        );

        expect(state.formattedPace, '3:52');
        expect(state.formattedDistanceKm, '4.58');
        expect(state.formattedElapsed, '19:00');
        expect(state.formattedStepRemaining, 'zbývá 420 m');
      },
    );

    test('LiveRunnerState JSON round-trip serialization', () {
      final original = LiveRunnerState(
        userId: 'runner_42',
        userName: 'Tereza',
        latitude: 50.1054,
        longitude: 14.4178,
        paceSecondsPerKm: 258.0,
        heartRate: 156,
        currentStepName: 'Tempový běh',
        stepRemainingMeters: 1200.0,
        totalDistanceMeters: 6200.0,
        elapsedSeconds: 1600,
        batteryLevel: 92,
        isFastInterval: false,
        timestamp: DateTime(2026, 10, 27, 20, 0),
      );

      final json = original.toJson();
      final reconstituted = LiveRunnerState.fromJson(json);

      expect(reconstituted.userId, original.userId);
      expect(reconstituted.userName, original.userName);
      expect(reconstituted.latitude, original.latitude);
      expect(reconstituted.paceSecondsPerKm, original.paceSecondsPerKm);
      expect(reconstituted.heartRate, original.heartRate);
      expect(reconstituted.batteryLevel, original.batteryLevel);
      expect(reconstituted.formattedStepRemaining, 'zbývá 1.20 km');
    });

    test('LiveCheerEvent supports clap, fire, and lightning cheers', () {
      final cheerClap = LiveCheerEvent(
        id: 'c1',
        type: LiveCheerType.clap,
        senderId: 'friend_1',
        senderName: 'Martin',
        recipientId: 'runner_1',
        timestamp: DateTime.now(),
      );

      final cheerFire = LiveCheerEvent(
        id: 'c2',
        type: LiveCheerType.fire,
        senderId: 'friend_2',
        senderName: 'Karel',
        recipientId: 'runner_1',
        timestamp: DateTime.now(),
      );

      final cheerLightning = LiveCheerEvent(
        id: 'c3',
        type: LiveCheerType.lightning,
        senderId: 'friend_3',
        senderName: 'Alena',
        recipientId: 'runner_1',
        timestamp: DateTime.now(),
      );

      expect(cheerClap.type.emoji, '👏');
      expect(cheerFire.type.emoji, '🔥');
      expect(cheerLightning.type.emoji, '⚡');

      final parsed = LiveCheerEvent.fromJson(cheerFire.toJson());
      expect(parsed.type, LiveCheerType.fire);
      expect(parsed.senderName, 'Karel');
    });
  });

  group('LiveBroadcastService', () {
    test(
      'Respects privacy settings and suppresses broadcast when OFF',
      () async {
        final service = LiveBroadcastService.instance;
        await service.init();

        await service.setPrivacy(LiveSharingPrivacy.off);
        expect(service.privacy, LiveSharingPrivacy.off);

        final started = await service.startBroadcast(
          userId: 'usr_private',
          userName: 'Tajný Běžec',
        );
        expect(started, isFalse);
        expect(service.isBroadcasting, isFalse);

        // Re-enable to friends
        await service.setPrivacy(LiveSharingPrivacy.friends);
        expect(service.privacy, LiveSharingPrivacy.friends);
      },
    );

    test(
      'Broadcast updates telemetry and terminates cleanly on stopBroadcast',
      () async {
        final service = LiveBroadcastService.instance;
        await service.setPrivacy(LiveSharingPrivacy.friends);

        final started = await service.startBroadcast(
          userId: 'usr_test_broadcast',
          userName: 'Honza Test',
          workoutName: 'Sprint 200m',
        );
        expect(started, isTrue);
        expect(service.isBroadcasting, isTrue);

        service.updateTelemetry(
          latitude: 50.08,
          longitude: 14.41,
          paceSecondsPerKm: 210.0,
          heartRate: 172,
          currentStepName: '1. úsek',
          totalDistanceMeters: 500.0,
          elapsedSeconds: 105,
          isFastInterval: true,
        );

        expect(service.latestState, isNotNull);
        expect(service.latestState!.formattedPace, '3:30');
        expect(service.latestState!.heartRate, 172);

        // Stop broadcast immediately
        await service.stopBroadcast();
        expect(service.isBroadcasting, isFalse);
        expect(service.latestState, isNull);
      },
    );
  });

  group('LiveSpectatorService', () {
    test('Provides active runners presence list with demo fallback', () {
      final spectator = LiveSpectatorService.instance;
      spectator.seedDemoRunnersForTesting();

      final runners = spectator.activeRunners;
      expect(runners, isNotEmpty);
      expect(spectator.activeRunnerCount, runners.length);

      final petr = runners.firstWhere((r) => r.userId == 'demo_petr');
      expect(petr.userName, 'Petr Svoboda');
      expect(petr.paceFormatted, '3:52/km');
      expect(petr.planPhase, '4. úsek 6×1km');
    });

    test(
      'Subscriber receives simulated runner packets on 400m stadium oval',
      () async {
        final spectator = LiveSpectatorService.instance;
        final feed = spectator.subscribeToRunner('demo_petr');

        final firstPacket = await feed.first;
        expect(firstPacket, isNotNull);
        expect(firstPacket.userId, 'demo_petr');
        expect(firstPacket.workoutName, 'Intervaly 6×1000m');
        expect(firstPacket.planSteps, isNotEmpty);
        expect(firstPacket.recentBreadcrumbs, isNotEmpty);
        expect(firstPacket.latitude, closeTo(50.0792, 0.05));
        expect(firstPacket.longitude, closeTo(14.3888, 0.05));
      },
    );

    test('Can send cheers to an active demo runner', () async {
      final spectator = LiveSpectatorService.instance;
      final success = await spectator.sendCheer(
        runnerId: 'demo_petr',
        type: LiveCheerType.fire,
        senderId: 'fan_1',
        senderName: 'Martin',
      );
      expect(success, isTrue);
    });

    test('Rejects cheers for non-demo runners without live backend', () async {
      final spectator = LiveSpectatorService.instance;
      final success = await spectator.sendCheer(
        runnerId: 'real_user_123',
        type: LiveCheerType.fire,
        senderId: 'fan_1',
        senderName: 'Martin',
      );
      expect(success, isFalse);
    });
  });
}
