import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:athletics_app/models/split_data.dart';
import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/models/wellness_snapshot.dart';
import 'package:athletics_app/models/zone_data.dart';
import 'package:athletics_app/services/aws/aws_backup_service.dart';
import 'package:athletics_app/services/live/live_beacon_service.dart';
import 'package:athletics_app/services/offline/offline_mode_service.dart';
import 'package:athletics_app/services/offline/offline_mutation_queue.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';
import 'package:athletics_app/services/sync/aws_sync_service.dart';
import 'package:athletics_app/services/wellness/whoop_biometrics_engine_service.dart';
import 'package:athletics_app/utils/formatters.dart';
import 'package:athletics_app/widgets/premium/pro_paywall_sheet.dart';
import 'package:athletics_app/widgets/today/whoop_strain_recovery_card.dart';
import 'package:athletics_app/widgets/training_graphs.dart';
import 'package:athletics_app/widgets/wellness/simulated_lab_banner.dart';

WellnessSnapshot _emptyWellnessSnapshot() {
  return WellnessSnapshot(
    readinessTitle: 'No data',
    readinessScore: 0,
    recoverySummary: '',
    morningBrief: '',
    refreshedAt: DateTime(2026, 12, 12),
    metrics: const <WellnessMetric>[],
    insights: const <WellnessInsight>[],
    highlights: const <WellnessHighlight>[],
    breakdown: const <WellnessScoreBreakdown>[],
    dailySummaries: const <WellnessDailySummary>[],
    actionPlan: const WellnessActionPlan(
      label: '',
      title: '',
      body: '',
      trainingContext: '',
    ),
    confidence: const WellnessConfidence(
      score: 0,
      label: '',
      summary: '',
      missingSignals: <String>[],
    ),
    alerts: const <WellnessAlert>[],
    scoreDrivers: const <WellnessScoreDriver>[],
    weeklyReview: const WellnessWeeklyReview(
      averageReadiness: 0,
      bestDayLabel: '-',
      bestDayScore: 0,
      worstDayLabel: '-',
      worstDayScore: 0,
      limitingFactor: '',
    ),
    sleepCoach: const WellnessSleepCoach(
      title: '',
      body: '',
      targetBedtime: '22:30',
      regularityGapMinutes: 0,
    ),
    sleepNeed: const WellnessSleepNeed(
      recommendedMinutes: 480,
      baselineMinutes: 480,
      strainAdjustmentMinutes: 0,
      debtAdjustmentMinutes: 0,
      label: '',
      summary: '',
    ),
    strainTarget: const WellnessStrainTarget(
      target: 0,
      minimum: 0,
      optimalLow: 0,
      optimalHigh: 0,
      cap: 0,
      label: '',
      summary: '',
    ),
    isLive: false,
    recoveryDebt: 0.0,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    LiveBeaconService.instance.clearHomeGeofence();
    LiveBeaconService.instance.stopBeacon();
  });

  group('Batch 20 Stitch P1 Fixes', () {
    test(
      'TrainingSession.copyWith preserves recorded telemetry, splits, and zones while supporting nullable clears (fd564c47)',
      () {
        const splits = SplitsData(
          splits: [],
          unit: SplitUnit.km,
          totalTime: Duration(minutes: 42),
          totalActiveTime: Duration(minutes: 41),
          totalDistance: 10.0,
        );
        const zones = ZoneBreakdown(
          blocks: [],
          totalTime: Duration(minutes: 41),
        );
        final original = TrainingSession(
          id: 'run_telemetry_1',
          dateTime: DateTime(2026, 12, 12, 7, 30),
          distance: 10.0,
          duration: const Duration(minutes: 42),
          movingTime: const Duration(minutes: 41),
          heartRateZone: 3,
          paceZone: 3,
          perceivedExertion: 6,
          notes: 'Original title',
          trainingTag: 'Tempo',
          equipmentId: 'shoe_1',
          route: [
            LatLng(latitude: 50.08, longitude: 14.43),
            LatLng(latitude: 50.09, longitude: 14.44),
          ],
          splitsData: splits,
          zoneBreakdown: zones,
          heartRateBySecond: const [150.0, 155.0],
          paceBySecond: const [250.0, 248.0],
          speedBySecond: const [4.0, 4.03],
          powerBySecond: const [280.0, 285.0],
          elevationBySecond: const [210.0, 212.0],
          distanceBySecond: const [4.0, 8.0],
          bestPace: 235.0,
          averageGapPace: 245.0,
          avgPower: 282,
          maxPower: 310,
        );

        final edited = original.copyWith(
          notes: 'Evening Tempo',
          perceivedExertion: 7,
          clearTrainingTag: true,
        );

        expect(edited.notes, 'Evening Tempo');
        expect(edited.perceivedExertion, 7);
        expect(edited.trainingTag, isNull);
        expect(edited.equipmentId, 'shoe_1');
        expect(edited.movingTime, const Duration(minutes: 41));
        expect(edited.splitsData, same(splits));
        expect(edited.zoneBreakdown, same(zones));
        expect(edited.heartRateBySecond, const [150.0, 155.0]);
        expect(edited.paceBySecond, const [250.0, 248.0]);
        expect(edited.speedBySecond, const [4.0, 4.03]);
        expect(edited.powerBySecond, const [280.0, 285.0]);
        expect(edited.elevationBySecond, const [210.0, 212.0]);
        expect(edited.distanceBySecond, const [4.0, 8.0]);
        expect(edited.bestPace, 235.0);
        expect(edited.averageGapPace, 245.0);
        expect(edited.avgPower, 282);
        expect(edited.maxPower, 310);
      },
    );

    test(
      'LiveBeaconService tracks offline syncState, resets to idle on stopBeacon, and applies home geofence (a1393869)',
      () {
        final beacon = LiveBeaconService.instance;
        beacon.setHomeGeofence(lat: 50.0755, lng: 14.4378, radiusMeters: 300.0);

        expect(beacon.isInsideHomeGeofence(50.0756, 14.4379), isTrue);
        expect(beacon.isInsideHomeGeofence(50.0855, 14.4500), isFalse);

        beacon.startBeacon(athleteName: 'Tester', activityType: 'run');
        expect(beacon.activeBeacon.value, isNotNull);
        expect(beacon.syncState.value, LiveBeaconSyncState.offline);

        beacon.stopBeacon();
        expect(beacon.activeBeacon.value, isNull);
        expect(beacon.syncState.value, LiveBeaconSyncState.idle);
      },
    );

    testWidgets(
      'WhoopBiometricsEngineService and WhoopStrainRecoveryCard do not fabricate recovery/strain when sensor data is missing and localize per locale (72b0a7e7, 473e61d9)',
      (tester) async {
        final emptyBio = await WhoopBiometricsEngineService.instance
            .buildLiveSnapshot(
              existingWellnessSnapshot: _emptyWellnessSnapshot(),
            );

        expect(emptyBio.hasSufficientData, isFalse);
        expect(emptyBio.recoveryScore, 0);
        expect(emptyBio.dayStrain, 0.0);

        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('en'),
            supportedLocales: const [Locale('en'), Locale('cs')],
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: Scaffold(body: WhoopStrainRecoveryCard(biometrics: emptyBio)),
          ),
        );

        expect(find.text('WAITING FOR SENSOR DATA'), findsOneWidget);
        expect(find.text('READY TO PERFORM'), findsNothing);
        expect(find.text('ČEKÁ NA DATA ZE SENZORU'), findsNothing);
        expect(find.text('75% REC'), findsNothing);

        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('cs'),
            supportedLocales: const [Locale('en'), Locale('cs')],
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: Scaffold(body: WhoopStrainRecoveryCard(biometrics: emptyBio)),
          ),
        );

        expect(find.text('ČEKÁ NA DATA ZE SENZORU'), findsOneWidget);
        expect(find.text('PŘIPRAVEN NA ZÁTĚŽ'), findsNothing);
      },
    );

    test(
      'AwsBackupService excludes device-only secrets from export and blocks secret/excluded key injection on restore (200ccf01)',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        SecureStorageService.instance.setMockInitialized();
        AwsBackupService.instance.disableSyncForTesting = true;
        addTearDown(() => AwsBackupService.instance.cancelTimers());

        await SecureStorageService.instance.put(
          'auth_credentials',
          '{"refresh":"secret-refresh"}',
        );
        await SecureStorageService.instance.put(
          'strava_tokens',
          '{"access":"secret-strava"}',
        );
        await SecureStorageService.instance.put(
          'garmin_tokens',
          '{"access":"secret-garmin"}',
        );
        await SecureStorageService.instance.put(
          'biometric_profile',
          '{"hrv":70}',
        );
        await SecureStorageService.instance.put('medical_notes', 'private');
        await SecureStorageService.instance.put(
          'emergency_contacts',
          '[{"phone":"123"}]',
        );
        await SecureStorageService.instance.put(
          'glucose_readings_v1',
          '[{"mgDl":95}]',
        );
        await SecureStorageService.instance.put('training_sessions', [
          '{"id":"s-1","distance":5.0}',
        ]);
        await SecureStorageService.instance.put(
          'coach_daily_checkins_v1',
          '{"fatigue":3}',
        );
        await SecureStorageService.instance.put(
          'nutrition_meals',
          '[{"kcal":500}]',
        );
        await SecureStorageService.instance.put(
          'hydration_entries',
          '[{"ml":600}]',
        );
        await SecureStorageService.instance.put(
          'supplement_entries',
          '[{"name":"creatine"}]',
        );
        final prefsBefore = await SharedPreferences.getInstance();
        await prefsBefore.setStringList('gps_routes', [
          '{"id":"r-1","points":[[50.0,14.0]]}',
        ]);
        await prefsBefore.setString('cycle_command_settings_v1', '{"len":28}');
        await prefsBefore.setString('cycle_command_logs_v1', '[{"day":1}]');
        await prefsBefore.setString('glucose_checkpoints_v1', '[{"mg":90}]');
        await prefsBefore.setString('glucose_cgm_connection_v1', '{"id":"c1"}');
        await prefsBefore.setString('hrv_readiness_history_v1', '[{"rr":850}]');
        await prefsBefore.setString(
          'wellness_day_annotation_2026-12-15',
          '{"note":"sick"}',
        );
        await prefsBefore.setString('recovery_checkins_v1', '[{"score":7}]');
        await prefsBefore.setString('runcyra_saved_routes_v1', '[{"id":"sr"}]');
        await prefsBefore.setString(
          'active_recording_checkpoint_v1',
          '{"lat":50.1}',
        );
        await prefsBefore.setString(
          'runcyra_matched_route_clusters_v1',
          '[{"c":1}]',
        );
        await prefsBefore.setString(
          'unclassified_health_note_v1',
          'sensitive-note',
        );
        await SecureStorageService.instance.put(
          'user_profile',
          '{"name":"Pavel"}',
        );

        final captured = await AwsBackupService.instance
            .captureLocalStateForTesting();

        expect(captured.containsKey('auth_credentials'), isFalse);
        expect(captured.containsKey('strava_tokens'), isFalse);
        expect(captured.containsKey('garmin_tokens'), isFalse);
        expect(captured.containsKey('biometric_profile'), isFalse);
        expect(captured.containsKey('medical_notes'), isFalse);
        expect(captured.containsKey('emergency_contacts'), isFalse);
        expect(captured.containsKey('glucose_readings_v1'), isFalse);
        expect(captured.containsKey('training_sessions'), isFalse);
        expect(captured.containsKey('coach_daily_checkins_v1'), isFalse);
        expect(captured.containsKey('nutrition_meals'), isFalse);
        expect(captured.containsKey('hydration_entries'), isFalse);
        expect(captured.containsKey('supplement_entries'), isFalse);
        expect(captured.containsKey('gps_routes'), isFalse);
        expect(captured.containsKey('cycle_command_settings_v1'), isFalse);
        expect(captured.containsKey('cycle_command_logs_v1'), isFalse);
        expect(captured.containsKey('glucose_checkpoints_v1'), isFalse);
        expect(captured.containsKey('glucose_cgm_connection_v1'), isFalse);
        expect(captured.containsKey('hrv_readiness_history_v1'), isFalse);
        expect(
          captured.containsKey('wellness_day_annotation_2026-12-15'),
          isFalse,
        );
        expect(captured.containsKey('recovery_checkins_v1'), isFalse);
        expect(captured.containsKey('runcyra_saved_routes_v1'), isFalse);
        expect(captured.containsKey('active_recording_checkpoint_v1'), isFalse);
        expect(
          captured.containsKey('runcyra_matched_route_clusters_v1'),
          isFalse,
        );
        expect(captured.containsKey('unclassified_health_note_v1'), isFalse);
        expect(captured['user_profile'], '{"name":"Pavel"}');

        await AwsBackupService.instance.restoreLocalStateForTesting({
          'user_profile': '{"name":"Pavel Updated"}',
          'auth_credentials': '{"refresh":"hijacked"}',
          'strava_tokens': '{"access":"hijacked"}',
          'glucose_readings_v1': '[{"mgDl":999}]',
          'training_sessions': ['{"id":"injected"}'],
          'gps_routes': ['{"id":"injected-route"}'],
          'coach_daily_checkins_v1': '{"fatigue":10}',
          'nutrition_meals': '[{"kcal":9999}]',
          'hydration_entries': '[{"ml":9999}]',
          'supplement_entries': '[{"name":"injected"}]',
          'cycle_command_settings_v1': '{"len":99}',
          'hrv_readiness_history_v1': '[{"rr":0}]',
          'wellness_day_annotation_2026-12-15': '{"note":"injected"}',
          'auth_token': 'injected-bearer',
          'app_offline_mode_enabled': true,
          'athlete_wealth_diamond_gems': 99999,
          'arbitrary_injected_key': 'evil',
        });

        expect(
          SecureStorageService.instance.get('auth_credentials'),
          '{"refresh":"secret-refresh"}',
        );
        expect(
          SecureStorageService.instance.get('strava_tokens'),
          '{"access":"secret-strava"}',
        );
        expect(
          SecureStorageService.instance.get('glucose_readings_v1'),
          '[{"mgDl":95}]',
        );
        expect(SecureStorageService.instance.get('training_sessions'), [
          '{"id":"s-1","distance":5.0}',
        ]);
        expect(
          SecureStorageService.instance.get('coach_daily_checkins_v1'),
          '{"fatigue":3}',
        );
        expect(
          SecureStorageService.instance.get('nutrition_meals'),
          '[{"kcal":500}]',
        );
        expect(
          SecureStorageService.instance.get('hydration_entries'),
          '[{"ml":600}]',
        );
        expect(
          SecureStorageService.instance.get('supplement_entries'),
          '[{"name":"creatine"}]',
        );
        expect(
          SecureStorageService.instance.get('user_profile'),
          '{"name":"Pavel Updated"}',
        );
        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getStringList('gps_routes'), [
          '{"id":"r-1","points":[[50.0,14.0]]}',
        ]);
        expect(prefs.getString('cycle_command_settings_v1'), '{"len":28}');
        expect(prefs.getString('hrv_readiness_history_v1'), '[{"rr":850}]');
        expect(
          prefs.getString('wellness_day_annotation_2026-12-15'),
          '{"note":"sick"}',
        );
        expect(
          prefs.getString('unclassified_health_note_v1'),
          'sensitive-note',
        );
        expect(prefs.get('auth_token'), isNull);
        expect(prefs.get('app_offline_mode_enabled'), isNull);
        expect(prefs.get('athlete_wealth_diamond_gems'), isNull);
        expect(prefs.get('arbitrary_injected_key'), isNull);
      },
    );

    test(
      'RunCyraFormatters handles 60s rollover, invalid paces, hours duration, and distance consistently (932200ec)',
      () {
        expect(RunCyraFormatters.formatPaceSeconds(299.8), '5:00');
        expect(
          RunCyraFormatters.formatPaceSeconds(270, includeUnit: true),
          '4:30 /km',
        );
        expect(RunCyraFormatters.formatPaceSeconds(null), '--:--');
        expect(RunCyraFormatters.formatPaceSeconds(0), '--:--');
        expect(RunCyraFormatters.formatPaceSeconds(double.nan), '--:--');

        expect(
          RunCyraFormatters.formatDuration(
            const Duration(minutes: 42, seconds: 5),
          ),
          '42:05',
        );
        expect(
          RunCyraFormatters.formatDuration(
            const Duration(hours: 1, minutes: 5, seconds: 9),
          ),
          '1:05:09',
        );
        expect(
          RunCyraFormatters.formatDuration(
            const Duration(minutes: 8, seconds: 3),
            alwaysShowHours: true,
          ),
          '0:08:03',
        );

        expect(RunCyraFormatters.formatDistanceKm(10.5), '10.50 km');
        expect(
          RunCyraFormatters.formatDistanceKm(21.0975, decimals: 1),
          '21.1 km',
        );
      },
    );

    test(
      'AwsSyncService returns false and enqueues mutation when offline (28747802)',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        await OfflineMutationQueue.instance.clear();
        await OfflineModeService.instance.setOfflineMode(true);
        AwsSyncService.instance.allowUnconfiguredForTesting = true;
        addTearDown(() async {
          AwsSyncService.instance.allowUnconfiguredForTesting = false;
          await OfflineModeService.instance.setOfflineMode(false);
          await OfflineMutationQueue.instance.clear();
        });

        final ok = await AwsSyncService.instance.backupCloudData(const {
          'user_profile': '{}',
        });
        expect(ok, isFalse);

        final queued = OfflineMutationQueue.instance.peek();
        expect(queued, isNotNull);
        expect(queued?.id, 'backup_cloud_data');
        expect(queued?.action, 'backup_cloud_data');
        expect(queued?.priority, MutationPriority.critical);
      },
    );

    testWidgets(
      'ProPaywallSheet renders English copy without hardcoded CZK fallback prices when offerings are unavailable (473e61d9, d8535892)',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(430, 932));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('en'),
            supportedLocales: const [Locale('en'), Locale('cs')],
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: Scaffold(body: ProPaywallSheet(onPurchaseCompleted: () {})),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('ACTIVATE RUNCYRA PRO'), findsOneWidget);
        expect(find.textContaining('Kč'), findsNothing);
        expect(find.text('Měsíčně'), findsNothing);
        expect(find.text('Ročně'), findsNothing);
        expect(find.text('Obnovit'), findsNothing);

        await tester.scrollUntilVisible(
          find.text('See store price'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('See store price'), findsOneWidget);
        expect(find.textContaining('Kč'), findsNothing);
      },
    );

    test(
      'AwsSyncService.sendTelemetry enqueues telemetry when offline and drainOfflineQueue flushes it once online (28747802)',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        SecureStorageService.instance.setMockInitialized();
        await OfflineMutationQueue.instance.clear();
        await OfflineModeService.instance.setOfflineMode(true);
        var postedTelemetryCount = 0;
        AwsSyncService.instance.allowUnconfiguredForTesting = true;
        AwsSyncService.instance.setClientForTesting(
          MockClient((request) async {
            if (request.url.path.endsWith('/telemetry')) {
              postedTelemetryCount++;
              return http.Response('{"isValid": true}', 200);
            }
            return http.Response('{}', 200);
          }),
        );
        addTearDown(() async {
          AwsSyncService.instance.allowUnconfiguredForTesting = false;
          await OfflineModeService.instance.setOfflineMode(false);
          await OfflineMutationQueue.instance.clear();
        });

        final res = await AwsSyncService.instance.sendTelemetry(
          sessionId: 'sess_offline_1',
          maxSpeed: 15.2,
          avgHr: 148.0,
          distance: 8.5,
          durationSeconds: 2400,
          activityType: 'running',
        );
        expect(res['success'], isFalse);
        expect(res['isValid'], isTrue);
        expect(
          OfflineMutationQueue.instance.peek()?.id,
          'telemetry_sess_offline_1',
        );

        // Still offline: drainOfflineQueue must skip safely.
        final skippedSummary = await AwsSyncService.instance
            .drainOfflineQueue();
        expect(skippedSummary.processedCount, 0);
        expect(postedTelemetryCount, 0);

        // Come back online and drain queue.
        await OfflineModeService.instance.setOfflineMode(false);
        final drainedSummary = await AwsSyncService.instance
            .drainOfflineQueue();
        expect(drainedSummary.processedCount, 1);
        expect(drainedSummary.succeededCount, 1);
        expect(postedTelemetryCount, 1);
        expect(OfflineMutationQueue.instance.peek(), isNull);
      },
    );

    test(
      'AwsSyncService.restoreCloudDataDetailed parses numeric updated_at into UTC DateTime (f9364cc6)',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        SecureStorageService.instance.setMockInitialized();
        AwsSyncService.instance.allowUnconfiguredForTesting = true;
        addTearDown(
          () => AwsSyncService.instance.allowUnconfiguredForTesting = false,
        );
        AwsSyncService.instance.setClientForTesting(
          MockClient((request) async {
            return http.Response(
              '{"status":"restore_success","updated_at":1797000000,"payload":{"user_profile":"{}"}}',
              200,
            );
          }),
        );

        final res = await AwsSyncService.instance.restoreCloudDataDetailed();
        expect(res.fetchFailed, isFalse);
        expect(res.payload, {'user_profile': '{}'});
        expect(
          res.updatedAt,
          DateTime.fromMillisecondsSinceEpoch(1797000000 * 1000, isUtc: true),
        );
      },
    );

    testWidgets(
      'SimulatedLabBanner renders SIMULATION MODE in English and REŽIM SIMULACE in Czech (1e81ef31)',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('en'),
            supportedLocales: const [Locale('en'), Locale('cs')],
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: const Scaffold(body: SimulatedLabBanner()),
          ),
        );
        expect(find.text('SIMULATION MODE'), findsOneWidget);
        expect(find.text('REŽIM SIMULACE'), findsNothing);

        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('cs'),
            supportedLocales: const [Locale('en'), Locale('cs')],
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: const Scaffold(body: SimulatedLabBanner()),
          ),
        );
        expect(find.text('REŽIM SIMULACE'), findsOneWidget);
      },
    );

    testWidgets(
      'TrainingGraph synchronizes scrub tooltips across sibling charts via ValueNotifier (69e3a74e)',
      (tester) async {
        final scrubNotifier = ValueNotifier<double?>(null);
        addTearDown(scrubNotifier.dispose);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: Column(
                  children: [
                    ValueListenableBuilder<double?>(
                      valueListenable: scrubNotifier,
                      builder: (context, scrub, _) => TrainingGraph(
                        data: const [
                          GraphDataPoint(x: 0.0, y: 140),
                          GraphDataPoint(x: 1.0, y: 160),
                          GraphDataPoint(x: 2.0, y: 175),
                        ],
                        type: 'hr',
                        syncedScrubProgress: scrub,
                        onScrubProgressChanged: (v) => scrubNotifier.value = v,
                      ),
                    ),
                    ValueListenableBuilder<double?>(
                      valueListenable: scrubNotifier,
                      builder: (context, scrub, _) => TrainingGraph(
                        data: const [
                          GraphDataPoint(x: 0.0, y: 200),
                          GraphDataPoint(x: 1.0, y: 260),
                          GraphDataPoint(x: 2.0, y: 310),
                        ],
                        type: 'power',
                        useTimeXAxis: false,
                        syncedScrubProgress: scrub,
                        onScrubProgressChanged: (v) => scrubNotifier.value = v,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        expect(find.text('160 bpm'), findsNothing);
        expect(find.text('260 W'), findsNothing);

        scrubNotifier.value = 0.5;
        await tester.pump();

        expect(find.text('160 bpm'), findsOneWidget);
        expect(find.text('260 W'), findsOneWidget);

        scrubNotifier.value = null;
        await tester.pump();

        expect(find.text('160 bpm'), findsNothing);
        expect(find.text('260 W'), findsNothing);
      },
    );
  });
}
