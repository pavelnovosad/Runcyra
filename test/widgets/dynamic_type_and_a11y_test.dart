import 'package:athletics_app/localization/app_locale_controller.dart';
import 'package:athletics_app/models/game_mode_athlete.dart';
import 'package:athletics_app/models/user_profile.dart';
import 'package:athletics_app/models/user_zones.dart';
import 'package:athletics_app/screens/game_world_safe_screen.dart';
import 'package:athletics_app/screens/onboarding/apple_runner_onboarding_screen.dart';
import 'package:athletics_app/screens/profile/data_privacy_screen.dart';
import 'package:athletics_app/screens/profile/settings_screen.dart';
import 'package:athletics_app/screens/profile_screen.dart';
import 'package:athletics_app/screens/today/apple_today_screen.dart';
import 'package:athletics_app/screens/training/training_log_screen.dart';
import 'package:athletics_app/services/haptic_service.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';
import 'package:athletics_app/widgets/app_shell_navigation.dart';
import 'package:athletics_app/widgets/cyra/cyra.dart';
import 'package:athletics_app/widgets/nutrition/nutrition_summary_card.dart';
import 'package:athletics_app/widgets/nutrition/premium_hydration_card.dart';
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

    messenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async {
        if (call.method == 'getApplicationDocumentsDirectory') {
          throw PlatformException(
            code: 'UNAVAILABLE',
            message: 'Mock path provider unavailable for widget test',
          );
        }
        return null;
      },
    );

    final Map<String, String> secureStorageData = {};
    messenger.setMockMethodCallHandler(
      const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
      (call) async {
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
      },
    );

    messenger.setMockMethodCallHandler(
      const MethodChannel('runcyra/native_surfaces'),
      (call) async {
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
      },
    );

    messenger.setMockMethodCallHandler(const MethodChannel('flutter_health'), (
      call,
    ) async {
      if (call.method == 'configure') return true;
      if (call.method == 'isHealthConnectAvailable') return false;
      if (call.method == 'hasPermissions') return false;
      return null;
    });

    messenger.setMockMethodCallHandler(
      const MethodChannel('purchases_flutter'),
      (call) async => null,
    );

    UserProfileService.clearCache();
    SharedPreferences.setMockInitialValues({'app_locale_code': 'cs'});
    await SecureStorageService.instance.clear();
    await UserProfileService().saveProfile(
      UserProfile(
        name: 'Athlete Pavel',
        createdAt: DateTime(2026, 1, 1),
        zoneConfig: UserZoneConfig.withDefaults(maxHR: 190),
      ),
    );
    await AppLocaleController.instance.load();
    await AppLocaleController.instance.setLocaleCode('cs');
    await HapticService.init();
  });

  tearDown(() async {
    await AppLocaleController.instance.setLocaleCode('en');
  });

  Widget wrapWithDynamicType(Widget child) {
    return MediaQuery(
      data: const MediaQueryData(
        size: iphone15ProSize,
        textScaler: TextScaler.linear(1.35),
      ),
      child: MaterialApp(
        theme: ThemeData.dark(useMaterial3: true),
        locale: const Locale('cs'),
        supportedLocales: const [Locale('en'), Locale('cs')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: child,
      ),
    );
  }

  void configureViewport(WidgetTester tester) {
    tester.view.physicalSize = iphone15ProSize;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  }

  Future<void> flushPendingTimers(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 4));
  }

  group('Dynamic Type 1.35x & VoiceOver Semantics Tests', () {
    testWidgets('AppleTodayScreen fits cleanly at 1.35x', (tester) async {
      configureViewport(tester);
      await tester.pumpWidget(wrapWithDynamicType(const AppleTodayScreen()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.byType(AppleTodayScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
      await flushPendingTimers(tester);
    });

    testWidgets('TrainingLogScreen fits cleanly at 1.35x', (tester) async {
      configureViewport(tester);
      await tester.pumpWidget(wrapWithDynamicType(const TrainingLogScreen()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.byType(TrainingLogScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
      await flushPendingTimers(tester);
    });

    testWidgets('NutritionSummaryCard & PremiumHydrationCard fit at 1.35x', (
      tester,
    ) async {
      configureViewport(tester);
      await tester.pumpWidget(
        wrapWithDynamicType(
          Scaffold(
            backgroundColor: Colors.black,
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  const NutritionSummaryCard(
                    currentCalories: 1620,
                    targetCalories: 2500,
                    currentProtein: 112,
                    targetProtein: 150,
                    currentCarbs: 205,
                    targetCarbs: 300,
                    currentFat: 52,
                    targetFat: 80,
                  ),
                  const SizedBox(height: 16),
                  PremiumHydrationCard(
                    currentMl: 1500,
                    targetMl: 3000,
                    onAddWater: (_) {},
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));

      expect(find.text('Bílkoviny'), findsOneWidget);
      expect(find.byType(PremiumHydrationCard), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'GameWorldSafeScreen fits at 1.35x and exposes VoiceOver semantics',
      (tester) async {
        configureViewport(tester);
        final handle = tester.ensureSemantics();

        await tester.pumpWidget(
          wrapWithDynamicType(
            GameWorldSafeScreen(
              athlete: GameModeAthlete.defaultFor('Project Velocity'),
              initialAtmosphereKey: 'day',
              isTab: true,
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 250));

        expect(find.text('DEN'), findsOneWidget);
        expect(
          find.bySemanticsLabel(
            RegExp(r'Spustit závod v aréně', caseSensitive: false),
          ),
          findsOneWidget,
        );
        expect(
          find.bySemanticsLabel(RegExp(r'^Olympijský stadion\b')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
        handle.dispose();
      },
    );

    testWidgets('ProfileScreen fits at 1.35x and exposes VoiceOver semantics', (
      tester,
    ) async {
      configureViewport(tester);
      final handle = tester.ensureSemantics();

      await tester.pumpWidget(wrapWithDynamicType(const ProfileScreen()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.byType(ProfileScreen), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp(r'Apple Health: ')), findsOneWidget);
      expect(tester.takeException(), isNull);
      handle.dispose();
      await flushPendingTimers(tester);
    });

    testWidgets('ProPaywallSheet fits at 1.35x and exposes CTA semantics', (
      tester,
    ) async {
      configureViewport(tester);
      final handle = tester.ensureSemantics();

      await tester.pumpWidget(
        wrapWithDynamicType(
          Scaffold(
            body: Center(child: ProPaywallSheet(onPurchaseCompleted: () {})),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));

      await tester.scrollUntilVisible(
        find.text('AKTIVOVAT RUNCYRA PRO'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump();
      expect(find.bySemanticsLabel('AKTIVOVAT RUNCYRA PRO'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Obnovit nákupy'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Obnovit nákupy'), findsOneWidget);
      expect(tester.takeException(), isNull);
      handle.dispose();
    });

    testWidgets('SettingsScreen fits cleanly at 1.35x', (tester) async {
      configureViewport(tester);
      await tester.pumpWidget(wrapWithDynamicType(const SettingsScreen()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.byType(SettingsScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
      await flushPendingTimers(tester);
    });

    testWidgets('DataPrivacyScreen fits cleanly at 1.35x', (tester) async {
      configureViewport(tester);
      await tester.pumpWidget(wrapWithDynamicType(const DataPrivacyScreen()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      await tester.scrollUntilVisible(
        find.text('Smazat účet a všechna data'),
        200,
      );
      expect(find.text('Smazat účet a všechna data'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await flushPendingTimers(tester);
    });

    testWidgets('AppleRunnerOnboardingScreen fits cleanly at 1.35x', (
      tester,
    ) async {
      configureViewport(tester);
      await tester.pumpWidget(
        wrapWithDynamicType(AppleRunnerOnboardingScreen(onFinish: () {})),
      );
      await tester.pump(const Duration(milliseconds: 250));

      expect(find.byType(AppleRunnerOnboardingScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'AppShellNavigationBar fits at 1.35x and announces Czech tabs',
      (tester) async {
        configureViewport(tester);
        final handle = tester.ensureSemantics();

        await tester.pumpWidget(
          wrapWithDynamicType(
            Scaffold(
              body: const SizedBox.expand(),
              bottomNavigationBar: AppShellNavigationBar(
                currentIndex: 2,
                onTap: (_) {},
                destinations: const [
                  AppShellDestination(
                    label: 'Dnes',
                    icon: Icons.bolt_outlined,
                    activeIcon: Icons.bolt_rounded,
                    iconlyGlyph: IconlyGlyph.home,
                    accent: Color(0xFFFF5E3A),
                    background: Color(0xFF1C1C1E),
                  ),
                  AppShellDestination(
                    label: 'Trénink',
                    icon: Icons.directions_run_outlined,
                    activeIcon: Icons.directions_run_rounded,
                    iconlyGlyph: IconlyGlyph.activity,
                    accent: Color(0xFF0A84FF),
                    background: Color(0xFF1C1C1E),
                  ),
                  AppShellDestination(
                    label: 'Výživa',
                    icon: Icons.local_fire_department_outlined,
                    activeIcon: Icons.local_fire_department_rounded,
                    iconlyGlyph: IconlyGlyph.flame,
                    accent: Color(0xFF30D158),
                    background: Color(0xFF1C1C1E),
                  ),
                  AppShellDestination(
                    label: 'Hra',
                    icon: Icons.sports_esports_outlined,
                    activeIcon: Icons.sports_esports_rounded,
                    iconlyGlyph: IconlyGlyph.trophy,
                    accent: Color(0xFFFF9F0A),
                    background: Color(0xFF1C1C1E),
                  ),
                  AppShellDestination(
                    label: 'Profil',
                    icon: Icons.person_outline_rounded,
                    activeIcon: Icons.person_rounded,
                    iconlyGlyph: IconlyGlyph.user,
                    accent: Color(0xFFBF5AF2),
                    background: Color(0xFF1C1C1E),
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.bySemanticsLabel('Dnes'), findsOneWidget);
        expect(find.bySemanticsLabel('Výživa'), findsOneWidget);
        expect(find.bySemanticsLabel('Profil'), findsOneWidget);
        expect(tester.takeException(), isNull);
        handle.dispose();
      },
    );
  });
}
