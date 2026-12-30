import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:athletics_app/services/api/api_client.dart';
import 'package:athletics_app/services/live/live_beacon_service.dart';
import 'package:athletics_app/services/offline/offline_mode_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await OfflineModeService.instance.setOfflineMode(false);
    ApiClient.setGlobalAuthToken(null);
  });

  tearDown(() async {
    ApiClient.setGlobalAuthToken(null);
    await OfflineModeService.instance.setOfflineMode(false);
  });

  group('LiveBeaconService authentication', () {
    test(
      'attaches Bearer token from ApiClient.setGlobalAuthToken on POST /api/v1/social/beacon and clears on reset',
      () async {
        final capturedAuthHeaders = <String?>[];
        final mockHttp = MockClient((http.Request request) async {
          if (request.url.path == '/api/v1/social/beacon' &&
              request.method == 'POST') {
            capturedAuthHeaders.add(request.headers['Authorization']);
            return http.Response(jsonEncode({'ok': true}), 200);
          }
          return http.Response(jsonEncode({'cheers': []}), 200);
        });

        ApiClient.setGlobalAuthToken('test-beacon-jwt');
        final authedService = LiveBeaconService.forTesting(
          apiClient: ApiClient(client: mockHttp),
        );

        authedService.startBeacon(
          athleteName: 'Pavel',
          activityType: 'running',
        );
        await Future<void>.delayed(const Duration(milliseconds: 30));

        expect(capturedAuthHeaders, isNotEmpty);
        expect(capturedAuthHeaders.first, equals('Bearer test-beacon-jwt'));
        expect(
          authedService.syncState.value,
          equals(LiveBeaconSyncState.synced),
        );

        authedService.stopBeacon();
        await Future<void>.delayed(const Duration(milliseconds: 20));

        // After clearing global auth token, new ApiClient omits Authorization
        ApiClient.setGlobalAuthToken(null);
        final unauthedHeaders = <String?>[];
        final unauthedMock = MockClient((http.Request request) async {
          if (request.url.path == '/api/v1/social/beacon' &&
              request.method == 'POST') {
            unauthedHeaders.add(request.headers['Authorization']);
            return http.Response(jsonEncode({'ok': true}), 200);
          }
          return http.Response(jsonEncode({'cheers': []}), 200);
        });

        final unauthedService = LiveBeaconService.forTesting(
          apiClient: ApiClient(client: unauthedMock),
        );
        unauthedService.startBeacon(
          athleteName: 'Pavel',
          activityType: 'running',
        );
        await Future<void>.delayed(const Duration(milliseconds: 30));

        expect(unauthedHeaders, isNotEmpty);
        expect(unauthedHeaders.first, isNull);
        unauthedService.stopBeacon();
      },
    );

    test(
      'shareBeaconLink refuses to share when backend publish fails (401/error) or offline (a1393869)',
      () async {
        final failMock = MockClient((http.Request request) async {
          if (request.url.path == '/api/v1/social/beacon' &&
              request.method == 'POST') {
            return http.Response(jsonEncode({'error': 'Unauthorized'}), 401);
          }
          return http.Response(jsonEncode({'cheers': []}), 200);
        });

        final failingService = LiveBeaconService.forTesting(
          apiClient: ApiClient(client: failMock),
        );
        failingService.startBeacon(
          athleteName: 'Pavel',
          activityType: 'running',
        );

        final shared = await failingService.shareBeaconLink();
        expect(shared, isFalse);
        expect(
          failingService.syncState.value,
          equals(LiveBeaconSyncState.error),
        );
        expect(failingService.lastSyncError.value, isNotNull);
        failingService.stopBeacon();
      },
    );

    test(
      'omits token on initial create and adopts server-minted token for updates and stop (a8cc3e0c)',
      () async {
        const serverToken = 'srvToken_12345678901234567890123';
        final bodies = <Map<String, dynamic>>[];
        final mockHttp = MockClient((http.Request request) async {
          if (request.url.path == '/api/v1/social/beacon' &&
              request.method == 'POST') {
            bodies.add(jsonDecode(request.body) as Map<String, dynamic>);
            return http.Response(
              jsonEncode({'success': true, 'token': serverToken}),
              200,
            );
          }
          return http.Response(jsonEncode({'cheers': []}), 200);
        });

        final service = LiveBeaconService.forTesting(
          apiClient: ApiClient(client: mockHttp),
        );
        service.startBeacon(athleteName: 'Pavel', activityType: 'running');
        await Future<void>.delayed(const Duration(milliseconds: 30));

        expect(bodies, hasLength(1));
        expect(bodies.first.containsKey('token'), isFalse);
        expect(service.activeBeacon.value?.token, equals(serverToken));
        expect(
          service.activeBeacon.value?.shareUrl,
          equals('https://runcyra.app/live/$serverToken'),
        );

        service.updatePosition(
          lat: 50.08,
          lng: 14.42,
          distanceKm: 1.2,
          elapsed: const Duration(minutes: 5),
          force: true,
        );
        await Future<void>.delayed(const Duration(milliseconds: 30));

        expect(bodies, hasLength(2));
        expect(bodies[1]['token'], equals(serverToken));

        service.stopBeacon();
        await Future<void>.delayed(const Duration(milliseconds: 30));

        expect(bodies, hasLength(3));
        expect(bodies[2]['token'], equals(serverToken));
        expect(bodies[2]['isActive'], isFalse);
      },
    );

    test(
      'shareBeaconLink awaits initial create POST and shares server-minted shareUrl (230e7d04)',
      () async {
        const serverToken = 'srvMinted_ShareUrl_123456789012';
        final createGate = Completer<void>();
        String? sharedText;
        final mockHttp = MockClient((http.Request request) async {
          if (request.url.path == '/api/v1/social/beacon' &&
              request.method == 'POST') {
            await createGate.future;
            return http.Response(
              jsonEncode({'success': true, 'token': serverToken}),
              200,
            );
          }
          return http.Response(jsonEncode({'cheers': []}), 200);
        });

        final service = LiveBeaconService.forTesting(
          apiClient: ApiClient(client: mockHttp),
          shareCallback: (text, {subject}) async {
            sharedText = text;
          },
        );

        final initialSession = service.startBeacon(
          athleteName: 'Pavel',
          activityType: 'running',
        );
        expect(initialSession.serverMinted, isFalse);

        // Call shareBeaconLink immediately while create POST is still pending.
        final shareFuture = service.shareBeaconLink();
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(sharedText, isNull);

        // Release server response with minted token.
        createGate.complete();
        final shared = await shareFuture;

        expect(shared, isTrue);
        expect(sharedText, isNotNull);
        expect(sharedText, contains('https://runcyra.app/live/$serverToken'));
        expect(sharedText, isNot(contains(initialSession.token)));
        service.stopBeacon();
      },
    );

    test(
      'updatePosition while initial create is in flight queues one follow-up with minted token (230e7d04)',
      () async {
        const serverToken = 'srvMinted_Queue_1234567890123';
        final createGate = Completer<void>();
        final bodies = <Map<String, dynamic>>[];
        final mockHttp = MockClient((http.Request request) async {
          if (request.url.path == '/api/v1/social/beacon' &&
              request.method == 'POST') {
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            bodies.add(body);
            if (!body.containsKey('token')) {
              await createGate.future;
              return http.Response(
                jsonEncode({'success': true, 'token': serverToken}),
                200,
              );
            }
            return http.Response(jsonEncode({'success': true}), 200);
          }
          return http.Response(jsonEncode({'cheers': []}), 200);
        });

        final service = LiveBeaconService.forTesting(
          apiClient: ApiClient(client: mockHttp),
        );

        service.startBeacon(athleteName: 'Pavel', activityType: 'running');
        await Future<void>.delayed(const Duration(milliseconds: 10));

        // Simulate rapid initial GPS fix before create POST completes.
        service.updatePosition(
          lat: 50.081,
          lng: 14.421,
          distanceKm: 0.4,
          elapsed: const Duration(minutes: 2),
          force: true,
        );
        await Future<void>.delayed(const Duration(milliseconds: 15));

        // Only the initial create POST should have been sent so far (zero duplicate creates).
        expect(bodies, hasLength(1));
        expect(bodies.first.containsKey('token'), isFalse);

        // Complete initial create -> queued position update must flush WITH serverToken.
        createGate.complete();
        await Future<void>.delayed(const Duration(milliseconds: 40));

        expect(bodies, hasLength(2));
        expect(bodies[1]['token'], equals(serverToken));
        expect(bodies[1]['distanceKm'], equals(0.4));
        service.stopBeacon();
      },
    );

    test(
      'ActivityRecordingScreen, AppleTodayScreen, and TrainingPlanScreen preserve recording and workout targets (230e7d04)',
      () {
        final recordingScreenSrc = File(
          'lib/screens/training/activity_recording_screen.dart',
        ).readAsStringSync();
        final todayScreenSrc = File(
          'lib/screens/today/apple_today_screen.dart',
        ).readAsStringSync();
        final planScreenSrc = File(
          'lib/screens/training/training_plan_screen.dart',
        ).readAsStringSync();

        expect(
          recordingScreenSrc.contains('ActivityRecordingService.shared'),
          isTrue,
        );
        expect(
          recordingScreenSrc.contains('_recordingService.dispose()'),
          isFalse,
        );
        expect(
          recordingScreenSrc.contains('Geolocator.openLocationSettings()'),
          isTrue,
        );
        expect(
          recordingScreenSrc.contains('Geolocator.openAppSettings()'),
          isTrue,
        );
        expect(recordingScreenSrc.contains("if (isPaused) ...["), isTrue);

        expect(todayScreenSrc.contains('_startPlannedWorkout('), isTrue);
        expect(todayScreenSrc.contains('initialTargetPace:'), isTrue);
        expect(todayScreenSrc.contains('openIntervalPickerOnStart:'), isTrue);

        expect(
          planScreenSrc.contains("import 'activity_recording_screen.dart';"),
          isTrue,
        );
        expect(planScreenSrc.contains('ActivityRecordingScreen('), isTrue);
        expect(planScreenSrc.contains('initialTargetPace:'), isTrue);
        expect(planScreenSrc.contains('openIntervalPickerOnStart:'), isTrue);
      },
    );
  });
}
