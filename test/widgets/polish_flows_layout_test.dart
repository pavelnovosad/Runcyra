import 'package:athletics_app/localization/app_locale_controller.dart';
import 'package:athletics_app/models/game_mode_athlete.dart';
import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/models/user_profile.dart';
import 'package:athletics_app/models/user_zones.dart';
import 'package:athletics_app/screens/game_world_safe_screen.dart';
import 'package:athletics_app/screens/profile_screen.dart';
import 'package:athletics_app/screens/training/training_session_detail_screen.dart';
import 'package:athletics_app/screens/training/training_shell.dart';
import 'package:athletics_app/services/haptic_service.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';
import 'package:athletics_app/widgets/common/error_boundary.dart';
import 'package:athletics_app/widgets/cyra/cyra.dart';
import 'package:athletics_app/widgets/nutrition/nutrition_summary_card.dart';
import 'package:athletics_app/widgets/premium/pro_paywall_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const iphone15ProSize = Size(393, 852);

  setUpAll(() async {
    await initializeDateFormatting('en', null);
    await initializeDateFormatting('cs', null);
  });

  setUp(() async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

    const pathProviderChannel = MethodChannel(
      'plugins.flutter.io/path_provider',
    );
    messenger.setMockMethodCallHandler(pathProviderChannel, (call) async {
      if (call.method == 'getApplicationDocumentsDirectory') {
        throw PlatformException(
          code: 'UNAVAILABLE',
          message: 'Mock path provider unavailable for widget test',
        );
      }
      return null;
    });

    final Map<String, String> secureStorageData = {};
    const secureStorageChannel = MethodChannel(
      'plugins.it_nomads.com/flutter_secure_storage',
    );
    messenger.setMockMethodCallHandler(secureStorageChannel, (call) async {
      final args = call.arguments as Map<dynamic, dynamic>?;
      switch (call.method) {
        case 'read':
          return secureStorageData[args?['key'] as String? ?? ''];
        case 'write':
          final key = args?['key'] as String?;
          final value = args?['value'] as String?;
          if (key != null && value != null) {
            secureStorageData[key] = value;
          }
          return null;
        case 'containsKey':
          return secureStorageData.containsKey(args?['key'] as String? ?? '');
        case 'deleteAll':
          secureStorageData.clear();
          return null;
        default:
          return null;
      }
    });

    const nativeSurfacesChannel = MethodChannel('runcyra/native_surfaces');
    messenger.setMockMethodCallHandler(nativeSurfacesChannel, (call) async {
      if (call.method == 'readSurfaceStatus') {
        return <Object?, Object?>{
          'isAvailable': true,
          'storageMode': 'shared_memory',
          'lastExportedAt': null,
          'exportedSurfaceCount': 0,
          'summary': 'Ready',
        };
      }
      return null;
    });

    const healthChannel = MethodChannel('flutter_health');
    messenger.setMockMethodCallHandler(healthChannel, (call) async {
      if (call.method == 'configure') return true;
      if (call.method == 'isHealthConnectAvailable') return false;
      return null;
    });

    UserProfileService.clearCache();
    SharedPreferences.setMockInitialValues({'app_locale_code': 'en'});
    await SecureStorageService.instance.clear();
    await UserProfileService().saveProfile(
      UserProfile(
        name: 'Athlete Pavel',
        createdAt: DateTime(2026, 1, 1),
        zoneConfig: UserZoneConfig.withDefaults(maxHR: 190),
      ),
    );
    await AppLocaleController.instance.load();
    await HapticService.init();
  });

  void configureViewport(WidgetTester tester) {
    tester.view.physicalSize = iphone15ProSize;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  }

  group('Obsidian Polish Multi-Flow 393x852 Smoke Tests', () {
    testWidgets(
      'CyraTextField, CyraMetricPill, and DegradedStateWidget fit cleanly',
      (WidgetTester tester) async {
        configureViewport(tester);

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.dark(useMaterial3: true),
            home: Scaffold(
              backgroundColor: const Color(0xFF000000),
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const CyraTextField(
                      labelText: 'Search workout',
                      hintText: 'Tempo 5x1000m',
                      prefixIcon: Icons.search_rounded,
                    ),
                    const SizedBox(height: 16),
                    const Row(
                      children: [
                        Expanded(
                          child: CyraMetricPill(
                            value: '4:12',
                            unit: '/km',
                            label: 'Tempo',
                            icon: Icons.speed_rounded,
                          ),
                        ),
                        SizedBox(width: 8),
                        Expanded(
                          child: CyraMetricPill(
                            value: '162',
                            unit: 'bpm',
                            label: 'HR',
                            icon: Icons.favorite_rounded,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    DegradedStateWidget(
                      message: 'Synchronizace čeká na obnovení připojení.',
                      errorDetail: 'Network timeout',
                      screenName: 'TestScreen',
                      onRetry: () {},
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        await tester.pump(const Duration(milliseconds: 200));

        expect(find.byType(CyraTextField), findsOneWidget);
        expect(find.byType(CyraMetricPill), findsNWidgets(2));
        expect(find.byType(DegradedStateWidget), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'ProPaywallSheet renders all tiers at 393x852 without overflow',
      (WidgetTester tester) async {
        configureViewport(tester);

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.dark(useMaterial3: true),
            home: Scaffold(
              backgroundColor: const Color(0xFF000000),
              body: ProPaywallSheet(onPurchaseCompleted: () {}),
            ),
          ),
        );

        await tester.pump(const Duration(milliseconds: 250));
        expect(find.byType(ProPaywallSheet), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'TrainingSessionDetailScreen renders hero metrics at 393x852 cleanly',
      (WidgetTester tester) async {
        configureViewport(tester);

        final sampleSession = TrainingSession(
          id: 'polish-smoke-1',
          dateTime: DateTime(2026, 11, 20, 7, 30),
          distance: 12.45,
          duration: const Duration(minutes: 56, seconds: 18),
          heartRateZone: 3,
          paceZone: 3,
          perceivedExertion: 7,
          averageHeartRate: 158,
          maxHeartRate: 176,
          averagePace: 4.52,
          averageGapPace: 4.41,
          elevationGain: 142,
          notes: 'Ranní progresivní běh na ovále i v kopcích.',
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.dark(useMaterial3: true),
            home: TrainingSessionDetailScreen(session: sampleSession),
          ),
        );

        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.byType(TrainingSessionDetailScreen), findsOneWidget);
        expect(find.byType(DimmedFractionMetric), findsWidgets);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'TrainingShell renders English default and Czech localized tabs at 393x852 without overflow',
      (WidgetTester tester) async {
        configureViewport(tester);

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.dark(useMaterial3: true),
            home: const TrainingShell(),
          ),
        );

        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.byType(TrainingShell), findsOneWidget);
        expect(find.text('Journal'), findsOneWidget);
        expect(find.text('Calendar'), findsOneWidget);
        expect(find.text('Plan'), findsOneWidget);
        expect(find.text('Strength'), findsOneWidget);
        expect(find.text('Routes'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await AppLocaleController.instance.setLocaleCode('cs');
        addTearDown(
          () async => AppLocaleController.instance.setLocaleCode('en'),
        );

        await tester.pumpWidget(
          MaterialApp(
            key: const ValueKey('cs'),
            locale: const Locale('cs'),
            supportedLocales: AppLocaleController.supportedLocales,
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            theme: ThemeData.dark(useMaterial3: true),
            home: const TrainingShell(),
          ),
        );

        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.text('Deník'), findsOneWidget);
        expect(find.text('Kalendář'), findsOneWidget);
        expect(find.text('Plán'), findsOneWidget);
        expect(find.text('Síla'), findsOneWidget);
        expect(find.text('Trasy'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'NutritionSummaryCard renders Czech macro labels at 393x852 without overflow',
      (WidgetTester tester) async {
        configureViewport(tester);
        await AppLocaleController.instance.setLocaleCode('cs');
        addTearDown(
          () async => AppLocaleController.instance.setLocaleCode('en'),
        );

        await tester.pumpWidget(
          const MaterialApp(
            locale: Locale('cs'),
            supportedLocales: AppLocaleController.supportedLocales,
            localizationsDelegates: [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: Scaffold(
              backgroundColor: Colors.black,
              body: SingleChildScrollView(
                padding: EdgeInsets.all(20),
                child: NutritionSummaryCard(
                  currentCalories: 1240,
                  targetCalories: 2500,
                  currentProtein: 92,
                  targetProtein: 150,
                  currentCarbs: 185,
                  targetCarbs: 300,
                  currentFat: 42,
                  targetFat: 80,
                ),
              ),
            ),
          ),
        );

        await tester.pump(const Duration(milliseconds: 200));

        expect(find.text('Bílkoviny'), findsOneWidget);
        expect(find.text('Sacharidy'), findsOneWidget);
        expect(find.text('Tuky'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'GameWorldSafeScreen builds without Container assertion crash at 393x852',
      (WidgetTester tester) async {
        configureViewport(tester);

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.dark(useMaterial3: true),
            home: GameWorldSafeScreen(
              athlete: GameModeAthlete.defaultFor('Athlete'),
              initialAtmosphereKey: 'track',
              isTab: true,
            ),
          ),
        );

        await tester.pump(const Duration(milliseconds: 250));

        expect(find.byType(GameWorldSafeScreen), findsOneWidget);
        expect(find.text('Game World'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'ProfileScreen Czech header wraps cleanly at 393x852 without overflow',
      (WidgetTester tester) async {
        configureViewport(tester);
        await AppLocaleController.instance.setLocaleCode('cs');
        addTearDown(
          () async => AppLocaleController.instance.setLocaleCode('en'),
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.dark(useMaterial3: true),
            home: const ProfileScreen(),
          ),
        );

        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        expect(find.byType(ProfileScreen), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 4));
      },
    );
  });
}
