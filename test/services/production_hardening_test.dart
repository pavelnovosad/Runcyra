import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:athletics_app/models/neuro_biometrics.dart';
import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/models/user_profile.dart';
import 'package:athletics_app/localization/app_strings.dart';
import 'package:athletics_app/screens/wellness/scientific_labs_screen.dart';
import 'package:athletics_app/services/ai/ai_coach_intelligence_service.dart';
import 'package:athletics_app/services/ai/ai_recovery_coach_service.dart';
import 'package:athletics_app/services/api/api_config.dart';
import 'package:athletics_app/services/crash_reporting_service.dart';
import 'package:athletics_app/services/garmin/garmin_auth_service.dart';
import 'package:athletics_app/services/map/map_config.dart';
import 'package:athletics_app/services/native/metrickit_telemetry_service.dart';
import 'package:athletics_app/services/native/watch_connectivity_service.dart';
import 'package:athletics_app/services/offline/offline_mode_service.dart';
import 'package:athletics_app/services/security/app_security_service.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';
import 'package:athletics_app/services/strava/strava_auth_service.dart';
import 'package:athletics_app/services/aws/aws_backup_service.dart';
import 'package:athletics_app/services/training/training_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    SecureStorageService.instance.setMockInitialized();
    UserProfileService.clearCache();
    AwsBackupService.instance.disableSyncForTesting = true;
    await OfflineModeService.instance.setOfflineMode(false);
  });

  tearDown(() {
    AwsBackupService.instance.cancelTimers();
  });

  group('Production API key hardening', () {
    test(
      'MapConfig embeds no default Mapy.com API key and falls back to public tile layers',
      () {
        expect(MapConfig.mapyApiKey, isEmpty);
        expect(MapConfig.hasMapyApiKey, isFalse);

        expect(MapConfig.mapyTileUrl('outdoor'), MapConfig.openStreetMapUrl);
        expect(MapConfig.mapyTileUrl('aerial'), MapConfig.satelliteUrl);
        expect(MapConfig.mapyTileUrl('winter'), MapConfig.terrainUrl);
      },
    );

    test(
      'AI coaching services use local Czech fallback cleanly when GEMINI_API_KEY is unset',
      () async {
        final recovery = await AiRecoveryCoachService.instance
            .analyzeMorningReadiness(
              athleteName: 'Jan',
              sleepScore: 84,
              hrvStatus: 68,
              yesterdayStrain: 11.5,
              subjectiveFeeling: 'Nohy jsou čerstvé',
              neuroData: NeuroBiometrics.initial(),
            );

        expect(recovery['strain_multiplier'], isA<num>());
        expect((recovery['coach_advice'] as String).trim(), isNotEmpty);

        final feedback = await AiCoachIntelligenceService.instance
            .generateWorkoutFeedback(
              athleteName: 'Jan',
              activityType: 'Běh',
              distanceKm: 10.0,
              duration: const Duration(minutes: 48),
              perceivedExertion: 6,
              athleteFeedback: 'Plynulé tempo',
            );
        expect(feedback.trim(), isNotEmpty);
      },
    );

    test(
      'TrainingService setUserId and deleteTrainingSessionWithCoachSync execute cleanly',
      () async {
        final service = TrainingService();
        await service.setUserId('athlete_cloud_1');
        expect(await service.getUserId(), 'athlete_cloud_1');

        final session = TrainingSession(
          id: 'cloud_sync_test_1',
          dateTime: DateTime(2026, 11, 24, 7, 0),
          activityType: ActivityType.running,
          distance: 6.2,
          duration: const Duration(minutes: 31),
          averagePace: 300,
          heartRateZone: 3,
          paceZone: 3,
          perceivedExertion: 5,
        );
        await service.saveTrainingSession(session);
        await service.deleteTrainingSessionWithCoachSync(
          'cloud_sync_test_1',
          refreshCoach: false,
        );
        expect(await service.getTrainingSession('cloud_sync_test_1'), isNull);
      },
    );

    test(
      'GarminAuthService rejects direct OAuth when client keys are unconfigured',
      () async {
        expect(GarminAuthService.isDirectOAuthConfigured, isFalse);
        await expectLater(
          () => GarminAuthService.instance.getConnectUrl(),
          throwsStateError,
        );
        expect(
          await GarminAuthService.instance.exchangeCodeDirect('sample_code'),
          isFalse,
        );
      },
    );

    testWidgets(
      'ScientificLabsScreen renders without hardcoded demo metrics or overflow at 1.35x',
      (tester) async {
        tester.view.physicalSize = const Size(393, 852);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        const healthChannel = MethodChannel('flutter_health');
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(healthChannel, (call) async {
              if (call.method == 'configure') return true;
              if (call.method == 'isHealthConnectAvailable') return false;
              if (call.method == 'hasPermissions') return false;
              return null;
            });
        addTearDown(
          () => TestDefaultBinaryMessengerBinding
              .instance
              .defaultBinaryMessenger
              .setMockMethodCallHandler(healthChannel, null),
        );

        final errors = <FlutterErrorDetails>[];
        final prevOnError = FlutterError.onError;
        FlutterError.onError = (details) {
          errors.add(details);
          prevOnError?.call(details);
        };
        addTearDown(() => FlutterError.onError = prevOnError);

        await tester.pumpWidget(
          const MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(
                size: Size(393, 852),
                textScaler: TextScaler.linear(1.35),
              ),
              child: ScientificLabsScreen(),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.byType(ScientificLabsScreen), findsOneWidget);
        expect(find.text('54.2 ml/kg'), findsNothing);
        expect(find.text('840 mg/L'), findsNothing);
        expect(find.text('—'), findsWidgets);

        final overflowErrors = errors.where(
          (e) => e.exceptionAsString().contains('overflowed'),
        );
        expect(overflowErrors, isEmpty);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 4));
        await tester.pump(const Duration(seconds: 4));
      },
    );

    test(
      'iOS Widget Extension and App Groups configuration are wired on disk',
      () {
        final runnerEntitlements = File(
          'ios/Runner/Runner.entitlements',
        ).readAsStringSync();
        expect(
          runnerEntitlements,
          contains('com.apple.security.application-groups'),
        );
        expect(runnerEntitlements, contains('group.runcyra.surfaces'));

        final extensionEntitlements = File(
          'ios/RunCyraWidgets/RunCyraWidgetsExtension.entitlements',
        ).readAsStringSync();
        expect(
          extensionEntitlements,
          contains('com.apple.security.application-groups'),
        );
        expect(extensionEntitlements, contains('group.runcyra.surfaces'));

        final extensionInfoPlist = File(
          'ios/RunCyraWidgets/Info.plist',
        ).readAsStringSync();
        expect(extensionInfoPlist, contains('com.apple.widgetkit-extension'));
        expect(extensionInfoPlist, contains(r'$(FLUTTER_BUILD_NAME)'));
        expect(extensionInfoPlist, contains(r'$(FLUTTER_BUILD_NUMBER)'));

        final extensionPrivacy = File(
          'ios/RunCyraWidgets/PrivacyInfo.xcprivacy',
        ).readAsStringSync();
        expect(
          extensionPrivacy,
          contains('NSPrivacyAccessedAPICategoryUserDefaults'),
        );
        expect(extensionPrivacy, contains('1C8F.1'));

        final sharedSwift = File(
          'ios/Shared/RunCyraWidgetShared.swift',
        ).readAsStringSync();
        expect(sharedSwift, contains('RunningActivityAttributes'));
        expect(sharedSwift, contains('group.runcyra.surfaces'));

        final pbxproj = File(
          'ios/Runner.xcodeproj/project.pbxproj',
        ).readAsStringSync();
        expect(pbxproj, contains('RunCyraWidgetsExtension'));
        expect(pbxproj, contains('com.athletics.athleticsApp.RunCyraWidgets'));
        expect(pbxproj, contains('Embed Foundation Extensions'));
      },
    );

    test(
      'Strava OAuth secrets are unconfigured by default and sandbox is gated in release',
      () async {
        expect(ApiConfig.stravaClientId, isEmpty);
        expect(ApiConfig.stravaClientSecret, isEmpty);
        expect(ApiConfig.isStravaDirectOAuthConfigured, isFalse);

        await expectLater(
          () => StravaAuthService.instance.getConnectUrl(),
          throwsStateError,
        );

        final stravaAuth = StravaAuthService.instance;
        addTearDown(() => stravaAuth.allowMockSandboxOverride = null);
        stravaAuth.allowMockSandboxOverride = false;
        expect(await stravaAuth.exchangeCode('mock_code_sandbox'), isFalse);
      },
    );

    test(
      'OfflineModeService copy, AppSecurityService package check, and map User-Agents are production clean',
      () async {
        await OfflineModeService.instance.setOfflineMode(false);
        expect(
          OfflineModeService.instance.statusTitle,
          isNot(contains('Vývojový server')),
        );
        expect(
          OfflineModeService.instance.statusDescription,
          isNot(contains('localhost')),
        );

        final security = AppSecurityService.instance;
        expect(
          security.isPackageTampered(
            currentPackageId: 'com.athletics.athleticsApp',
          ),
          isFalse,
        );
        expect(
          security.isPackageTampered(
            currentPackageId: 'com.athletics.athletics_app',
          ),
          isFalse,
        );
        expect(
          security.isPackageTampered(currentPackageId: 'com.example.tampered'),
          isTrue,
        );

        final mapScreenSrc = File(
          'lib/screens/map/map_screen.dart',
        ).readAsStringSync();
        expect(mapScreenSrc, isNot(contains('com.example.athletics_app')));
        expect(mapScreenSrc, contains('MapConfig.userAgentPackageName'));
      },
    );

    test(
      'Native MetricKit, Control Center, AppIntents, and Apple Watch configuration exist and degrade safely',
      () async {
        expect(
          File('ios/Runner/RunCyraMetricKitCollector.swift').readAsStringSync(),
          contains('MXMetricManagerSubscriber'),
        );
        expect(
          File(
            'ios/RunCyraWidgets/RunCyraControlWidgets.swift',
          ).readAsStringSync(),
          contains('RunCyraQuickRunControlWidget'),
        );
        expect(
          File('ios/Shared/RunCyraAppIntents.swift').readAsStringSync(),
          contains('StartRunCyraActivityIntent'),
        );
        expect(
          File('ios/RunCyraWatch/RunCyraWatchApp.swift').readAsStringSync(),
          contains('WatchSessionController'),
        );
        expect(
          File('ios/Runner/RunCyraWatchBridge.swift').readAsStringSync(),
          contains('WCSessionDelegate'),
        );
        final watchPlist = File(
          'ios/RunCyraWatch/Info.plist',
        ).readAsStringSync();
        expect(watchPlist, contains('com.athletics.athleticsApp'));
        final pbxproj = File(
          'ios/Runner.xcodeproj/project.pbxproj',
        ).readAsStringSync();
        expect(pbxproj, contains('RunCyraWatchApp'));
        expect(pbxproj, contains('com.athletics.athleticsApp.watchkitapp'));

        final metricSummary = await MetricKitTelemetryService.instance
            .getSummary();
        expect(metricSummary.isSupported, isFalse);
        expect(metricSummary.totalDiagnostics, 0);

        final watchStatus = await WatchConnectivityService.instance.getStatus();
        expect(watchStatus.isSupported, isFalse);
        expect(watchStatus.isPaired, isFalse);

        final cmd = WatchIncomingCommand.tryFromMap(<Object?, Object?>{
          'command': 'completed_workout',
          'distanceKm': 5.25,
          'durationSeconds': 1500,
          'heartRate': 152,
        });
        expect(cmd?.type, WatchCommandType.completedWorkout);
        expect(cmd?.distanceKm, 5.25);
        expect(cmd?.durationSeconds, 1500);
        expect(cmd?.heartRate, 152);
      },
    );

    test(
      'WatchConnectivityService builds deterministic TrainingSession and ignores non-workouts',
      () {
        final fixedNow = DateTime.utc(2026, 11, 24, 18, 30, 12);
        const completed = WatchIncomingCommand(
          type: WatchCommandType.completedWorkout,
          distanceKm: 6.4,
          durationSeconds: 1800,
          heartRate: 158,
        );
        final session = WatchConnectivityService.buildStandaloneSession(
          completed,
          now: fixedNow,
        );
        final duplicate = WatchConnectivityService.buildStandaloneSession(
          completed,
          now: fixedNow,
        );
        expect(session, isNotNull);
        expect(session!.id, equals(duplicate!.id));
        expect(session.distance, closeTo(6.4, 0.001));
        expect(session.duration.inSeconds, 1800);
        expect(session.averageHeartRate, 158.0);
        expect(session.heartRateZone, 4);

        expect(
          WatchConnectivityService.buildStandaloneSession(
            const WatchIncomingCommand(type: WatchCommandType.pause),
            now: fixedNow,
          ),
          isNull,
        );
        expect(
          WatchConnectivityService.buildStandaloneSession(
            const WatchIncomingCommand(
              type: WatchCommandType.completedWorkout,
              distanceKm: 0,
              durationSeconds: 0,
            ),
            now: fixedNow,
          ),
          isNull,
        );
      },
    );

    test(
      'MetricKitTelemetryService forwards diagnostics once per watermark',
      () async {
        const channel = MethodChannel('runcyra/metrickit_test_channel');
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, (MethodCall call) async {
              if (call.method == 'getSummary') {
                return <String, Object?>{
                  'isSupported': true,
                  'metricReportCount': 2,
                  'diagnosticReportCount': 1,
                  'crashDiagnosticCount': 1,
                  'hangDiagnosticCount': 0,
                  'cpuExceptionCount': 0,
                  'diskWriteExceptionCount': 0,
                  'lastReceivedAt': '2026-11-24T18:00:00Z',
                };
              }
              return null;
            });
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(channel, null);
        });

        final crashReporter = CrashReportingService.instance;
        crashReporter.resetForTesting();
        final forwarded = <CrashReportEntry>[];
        crashReporter.setTransportForTesting((entry) async {
          forwarded.add(entry);
          return true;
        });

        final service = MetricKitTelemetryService.createForTesting(channel);
        final first = await service.forwardDiagnosticsToCrashReporting(
          crashReporting: crashReporter,
        );
        final second = await service.forwardDiagnosticsToCrashReporting(
          crashReporting: crashReporter,
        );

        expect(first, isTrue);
        expect(second, isFalse);
        expect(forwarded.length, 1);
        expect(forwarded.first.reason, 'metrickit_diagnostics');
        expect(forwarded.first.severity, ErrorSeverity.error);
        crashReporter.resetForTesting();
      },
    );

    test(
      'iOS and watchOS InfoPlist localizations, Watch AppIcon, and dead-screen cleanup are verified on disk',
      () {
        for (final locale in const ['en', 'cs', 'de', 'es']) {
          expect(
            File('ios/Runner/$locale.lproj/InfoPlist.strings').existsSync(),
            isTrue,
          );
          expect(
            File(
              'ios/RunCyraWatch/$locale.lproj/InfoPlist.strings',
            ).existsSync(),
            isTrue,
          );
        }
        expect(
          File(
            'ios/RunCyraWatch/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png',
          ).existsSync(),
          isTrue,
        );
        final pbxproj = File(
          'ios/Runner.xcodeproj/project.pbxproj',
        ).readAsStringSync();
        expect(pbxproj, contains('InfoPlist.strings'));
        expect(pbxproj, contains('E3C000012B8F4E0000000001'));
        expect(pbxproj, contains('Embed Watch Content'));
        expect(pbxproj, contains('E3C000112B8F4E0000000011'));
        expect(
          File(
            'lib/screens/game_mode/athletic_boutique_shop_screen.dart',
          ).existsSync(),
          isFalse,
        );
      },
    );

    test(
      'DE and ES localizations achieve 100% key parity with CS baseline',
      () {
        final csKeys = AppStrings.debugTranslatedSources('cs').toSet();
        final deKeys = AppStrings.debugTranslatedSources('de').toSet();
        final esKeys = AppStrings.debugTranslatedSources('es').toSet();

        expect(csKeys, isNotEmpty);
        expect(csKeys.difference(deKeys), isEmpty);
        expect(csKeys.difference(esKeys), isEmpty);
      },
    );

    test(
      'CI workflow, Android widget/shortcuts/signing, StoreKit, and Watch Complications are wired on disk',
      () {
        final ciYml = File('.github/workflows/ci.yml').readAsStringSync();
        expect(ciYml, contains('flutter analyze'));
        expect(ciYml, contains('flutter test'));
        expect(ciYml, contains('plutil -lint'));
        expect(ciYml, contains('compileDebugKotlin'));

        expect(
          File(
            'android/app/src/main/kotlin/com/athletics/athletics_app/RunCyraReadinessWidgetProvider.kt',
          ).existsSync(),
          isTrue,
        );
        expect(
          File('android/app/src/main/res/xml/shortcuts.xml').existsSync(),
          isTrue,
        );
        expect(
          File(
            'android/app/src/main/res/layout/runcyra_readiness_widget.xml',
          ).existsSync(),
          isTrue,
        );
        expect(File('android/key.properties.example').existsSync(), isTrue);

        final androidManifest = File(
          'android/app/src/main/AndroidManifest.xml',
        ).readAsStringSync();
        expect(androidManifest, contains('RunCyraReadinessWidgetProvider'));
        expect(androidManifest, contains('android.app.shortcuts'));

        final mainActivity = File(
          'android/app/src/main/kotlin/com/athletics/athletics_app/MainActivity.kt',
        ).readAsStringSync();
        expect(mainActivity, contains('runcyra/native_surfaces'));

        for (final locale in const ['en', 'cs', 'de', 'es']) {
          expect(
            File(
              'ios/RunCyraWatch/$locale.lproj/Localizable.strings',
            ).existsSync(),
            isTrue,
          );
        }
        expect(
          File(
            'ios/RunCyraWatchWidgets/RunCyraWatchComplications.swift',
          ).existsSync(),
          isTrue,
        );
        final storeKit = File('ios/Runner/RunCyra.storekit').readAsStringSync();
        expect(storeKit, contains('plus_monthly'));
        expect(storeKit, contains('pro_yearly'));
        expect(storeKit, contains('elite_yearly'));

        final scheme = File(
          'ios/Runner.xcodeproj/xcshareddata/xcschemes/Runner.xcscheme',
        ).readAsStringSync();
        expect(scheme, contains('RunCyra.storekit'));

        final pbxproj = File(
          'ios/Runner.xcodeproj/project.pbxproj',
        ).readAsStringSync();
        expect(pbxproj, contains('RunCyraWatchWidgetsExtension'));
        expect(pbxproj, contains('Localizable.strings'));
      },
    );

    test(
      'Native Android FLAG_SECURE and iOS PrivacySnapshotGuard protect snapshots',
      () {
        final mainActivity = File(
          'android/app/src/main/kotlin/com/athletics/athletics_app/MainActivity.kt',
        ).readAsStringSync();
        expect(
          mainActivity,
          contains('WindowManager.LayoutParams.FLAG_SECURE'),
        );

        final appDelegate = File(
          'ios/Runner/AppDelegate.swift',
        ).readAsStringSync();
        expect(appDelegate, contains('enum PrivacySnapshotGuard'));
        expect(appDelegate, contains('UIVisualEffectView'));
        expect(appDelegate, contains('PrivacySnapshotGuard.startObserving()'));
        expect(appDelegate, contains('UIScene.willDeactivateNotification'));
        expect(appDelegate, contains('UIScreen.capturedDidChangeNotification'));
        expect(appDelegate, contains('applicationWillResignActive'));
        expect(appDelegate, contains('PrivacySnapshotGuard.show'));
        expect(appDelegate, contains('PrivacySnapshotGuard.hide'));

        final sceneDelegate = File(
          'ios/Runner/SceneDelegate.swift',
        ).readAsStringSync();
        expect(sceneDelegate, contains('sceneWillResignActive'));
        expect(sceneDelegate, contains('PrivacySnapshotGuard.show'));
      },
    );
  });
}
