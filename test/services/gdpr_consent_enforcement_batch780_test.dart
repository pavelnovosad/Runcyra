import 'dart:convert';

import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/services/ai/ai_chat_service.dart';
import 'package:athletics_app/services/api/api_client.dart';
import 'package:athletics_app/services/crash_reporting_service.dart';
import 'package:athletics_app/services/native/metrickit_telemetry_service.dart';
import 'package:athletics_app/services/offline/offline_mode_service.dart';
import 'package:athletics_app/services/offline/offline_mutation_queue.dart';
import 'package:athletics_app/services/privacy/privacy_consent_service.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';
import 'package:athletics_app/services/sync/aws_sync_service.dart';
import 'package:athletics_app/services/wellness/platform_health_reader.dart';
import 'package:athletics_app/services/wellness/wellness_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health/health.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _RecordingApiClient extends ApiClient {
  _RecordingApiClient({this.postResponse, this.getResponse}) : super();

  int getCalls = 0;
  int postCalls = 0;
  Object? postResponse;
  Object? getResponse;

  @override
  Future<dynamic> get(
    String path, {
    Map<String, dynamic>? queryParams,
    bool requiresAuth = true,
    Duration? timeout,
    String? authTokenOverride,
    Map<String, String>? extraHeaders,
    bool skipOfflineCheck = false,
  }) async {
    getCalls++;
    return getResponse;
  }

  @override
  Future<dynamic> post(
    String path, {
    Map<String, dynamic>? body,
    bool requiresAuth = true,
    Duration? timeout,
    String? authTokenOverride,
    Map<String, String>? extraHeaders,
    bool skipOfflineCheck = false,
  }) async {
    postCalls++;
    return postResponse;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final session = TrainingSession(
    id: 'gdpr-run-1',
    dateTime: DateTime(2026, 6, 1, 8, 0),
    distance: 5.0,
    duration: const Duration(minutes: 25),
    movingTime: const Duration(minutes: 24),
    heartRateZone: 3,
    paceZone: 3,
    perceivedExertion: 6,
    activityType: ActivityType.running,
  );

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      PlatformHealthReader.autoWriteWorkoutsKey: true,
    });
    SecureStorageService.instance.setMockInitialized();
    await SecureStorageService.instance.clear();
    PrivacyConsentService.instance.clearTestConsentOverrides();
    AiChatService.clearCache();
    WellnessService.instance.clearCache();
    await CrashReportingService.instance.clearReports();
    await OfflineMutationQueue.instance.clear();
  });

  tearDown(() {
    PrivacyConsentService.instance.clearTestConsentOverrides();
    PlatformHealthReader.instance.workoutWriterOverride = null;
    PlatformHealthReader.instance.healthConsentCheckerOverride = null;
    WellnessService.instance.healthConsentCheckerOverride = null;
    AwsSyncService.instance.analyticsConsentCheckerOverride = null;
    AwsSyncService.instance.allowUnconfiguredForTesting = false;
    CrashReportingService.instance.analyticsConsentCheckerOverride = null;
    CrashReportingService.instance.configureHttpTransport(endpointUrl: '');
  });

  group('AiChatService GDPR consent gate', () {
    test(
      'blocks all remote methods and never returns offline fallback when revoked',
      () async {
        final client = _RecordingApiClient(
          getResponse: <dynamic>[],
          postResponse: <String, dynamic>{'sessionId': 's1', 'response': 'ok'},
        );
        final service = AiChatService(
          apiClient: client,
          hasAiConsent: () async => false,
        );

        await expectLater(
          () => service.sendMessage('u1', 'Plan my week'),
          throwsA(isA<AiConsentRequiredException>()),
        );
        await expectLater(
          () => service.getAthleteStory('u1'),
          throwsA(isA<AiConsentRequiredException>()),
        );
        await expectLater(
          () => service.getSessions('u1'),
          throwsA(isA<AiConsentRequiredException>()),
        );
        await expectLater(
          () => service.getMessages('s1'),
          throwsA(isA<AiConsentRequiredException>()),
        );

        expect(client.getCalls, 0);
        expect(client.postCalls, 0);
      },
    );

    test('allows remote calls when consent is granted', () async {
      final client = _RecordingApiClient(
        getResponse: <dynamic>[],
        postResponse: <String, dynamic>{
          'sessionId': 's1',
          'response': 'Ready to run.',
          'story': 'Solid week.',
          'stats': <String, dynamic>{},
        },
      );
      final service = AiChatService(
        apiClient: client,
        hasAiConsent: () async => true,
      );

      final reply = await service.sendMessage('u1', 'Hello');
      expect(reply['response'], 'Ready to run.');
      expect(reply['isOffline'], isFalse);

      final story = await service.getAthleteStory('u1');
      expect(story.story, 'Solid week.');

      final sessions = await service.getSessions('u1');
      expect(sessions, isEmpty);

      final messages = await service.getMessages('s1');
      expect(messages, isEmpty);

      expect(client.postCalls, 2);
      expect(client.getCalls, 2);
    });
  });

  group('Health metrics GDPR consent gate', () {
    test('PlatformHealthReader blocks reads and writes when revoked', () async {
      var writerCalls = 0;
      final reader = PlatformHealthReader.instance;
      reader.healthConsentCheckerOverride = () async => false;
      reader.workoutWriterOverride =
          ({
            required activityType,
            required start,
            required end,
            totalEnergyBurned,
            totalEnergyBurnedUnit = HealthDataUnit.KILOCALORIE,
            totalDistance,
            totalDistanceUnit = HealthDataUnit.METER,
            title,
            recordingMethod = RecordingMethod.automatic,
          }) async {
            writerCalls++;
            return true;
          };

      final now = DateTime(2026, 6, 1, 10, 0);
      expect(
        await reader.readHealthPoints(
          start: now.subtract(const Duration(days: 1)),
          end: now,
        ),
        isEmpty,
      );
      expect(
        await reader.readHeartRatePoints(
          start: now.subtract(const Duration(hours: 1)),
          end: now,
        ),
        isEmpty,
      );
      expect(
        await reader.writeWorkoutSession(
          session,
          platformSupportedOverride: true,
          isIosOverride: true,
          hasAccessOverride: true,
        ),
        isFalse,
      );
      expect(writerCalls, 0);
    });

    test('PlatformHealthReader allows workout write when granted', () async {
      var writerCalls = 0;
      final reader = PlatformHealthReader.instance;
      reader.healthConsentCheckerOverride = () async => true;
      reader.workoutWriterOverride =
          ({
            required activityType,
            required start,
            required end,
            totalEnergyBurned,
            totalEnergyBurnedUnit = HealthDataUnit.KILOCALORIE,
            totalDistance,
            totalDistanceUnit = HealthDataUnit.METER,
            title,
            recordingMethod = RecordingMethod.automatic,
          }) async {
            writerCalls++;
            return true;
          };

      expect(
        await reader.writeWorkoutSession(
          session,
          platformSupportedOverride: true,
          isIosOverride: true,
          hasAccessOverride: true,
        ),
        isTrue,
      );
      expect(writerCalls, 1);
    });

    test(
      'WellnessService returns consent-disabled snapshot and sources when revoked',
      () async {
        WellnessService.instance.healthConsentCheckerOverride = () async =>
            false;

        final snapshot = await WellnessService.instance.getSnapshot();
        expect(snapshot.isLive, isFalse);
        expect(snapshot.readinessTitle.toLowerCase(), contains('disabled'));

        final sources = await WellnessService.instance.getSources();
        expect(sources, isNotEmpty);
        final appleHealth = sources.firstWhere((s) => s.name == 'Apple Health');
        expect(appleHealth.isConnected, isFalse);
      },
    );
  });

  group('Analytics GDPR consent gate', () {
    test(
      'AwsSyncService.sendTelemetry skips HTTP and offline queue when revoked',
      () async {
        var httpCalls = 0;
        AwsSyncService.instance.setClientForTesting(
          MockClient((request) async {
            httpCalls++;
            return http.Response('{"isValid":true}', 200);
          }),
        );
        AwsSyncService.instance.allowUnconfiguredForTesting = true;
        AwsSyncService.instance.analyticsConsentCheckerOverride = () async =>
            false;

        final result = await AwsSyncService.instance.sendTelemetry(
          sessionId: 'sess-revoked',
          maxSpeed: 16.0,
          avgHr: 155.0,
          distance: 5.0,
          durationSeconds: 1500,
          activityType: 'running',
        );

        expect(result['skipped'], isTrue);
        expect(result['success'], isFalse);
        expect(httpCalls, 0);
        expect(OfflineMutationQueue.instance.mutations, isEmpty);
      },
    );

    test(
      'CrashReportingService HTTP transport blocks outbound POST when revoked and sends when granted',
      () async {
        await OfflineModeService.instance.setOfflineMode(false);
        addTearDown(() => OfflineModeService.instance.resetForTesting());
        final sentBodies = <String>[];
        final mockClient = MockClient((request) async {
          sentBodies.add(request.body);
          return http.Response('{"ok":true}', 200);
        });

        final service = CrashReportingService.instance;
        service.throttleWindow = Duration.zero;
        service.configureHttpTransport(
          endpointUrl: 'https://crash.example.com/report',
          client: mockClient,
        );

        service.analyticsConsentCheckerOverride = () async => false;
        final localEntry = await service.recordError(
          StateError('revoked error'),
          null,
          reason: 'unit_test_revoked',
        );
        expect(localEntry, isNotNull);
        expect(sentBodies, isEmpty);

        service.analyticsConsentCheckerOverride = () async => true;
        final sentEntry = await service.recordError(
          StateError('granted error'),
          null,
          reason: 'unit_test_granted',
        );
        expect(sentEntry, isNotNull);
        expect(sentBodies, hasLength(1));
        final decoded = jsonDecode(sentBodies.first) as Map<String, dynamic>;
        expect(decoded['reason'], 'unit_test_granted');
      },
    );

    test(
      'MetricKitTelemetryService does not forward or advance watermark when revoked',
      () async {
        await OfflineModeService.instance.setOfflineMode(false);
        addTearDown(() => OfflineModeService.instance.resetForTesting());
        const channel = MethodChannel('runcyra/metrickit_gdpr_test');
        var channelCalls = 0;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, (call) async {
              channelCalls++;
              return <String, Object?>{
                'isSupported': true,
                'metricReportCount': 1,
                'diagnosticReportCount': 1,
                'crashDiagnosticCount': 1,
                'hangDiagnosticCount': 0,
                'cpuExceptionCount': 0,
                'diskWriteExceptionCount': 0,
                'lastReceivedAt': '2026-06-01T10:00:00.000Z',
              };
            });
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(channel, null);
        });

        final service = MetricKitTelemetryService.createForTesting(channel);
        final prefs = await SharedPreferences.getInstance();

        final revoked = await service.forwardDiagnosticsToCrashReporting(
          prefs: prefs,
          hasAnalyticsConsent: () async => false,
        );
        expect(revoked, isFalse);
        expect(channelCalls, 0);
        expect(
          prefs.getString(MetricKitTelemetryService.lastReportedWatermarkKey),
          isNull,
        );

        final granted = await service.forwardDiagnosticsToCrashReporting(
          prefs: prefs,
          hasAnalyticsConsent: () async => true,
        );
        expect(granted, isTrue);
        expect(channelCalls, 1);
        expect(
          prefs.getString(MetricKitTelemetryService.lastReportedWatermarkKey),
          isNotNull,
        );
      },
    );
  });
}
