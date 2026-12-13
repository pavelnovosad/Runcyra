import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:athletics_app/models/user_profile.dart';
import 'package:athletics_app/models/user_zones.dart';
import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';
import 'package:athletics_app/widgets/profile/profile_zones_section.dart';
import 'package:athletics_app/localization/app_locale_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initializeDateFormatting('en', null);
    await initializeDateFormatting('cs', null);
    await initializeDateFormatting('de', null);
  });

  final mockProfile = UserProfile(
    name: 'Athlete Pavel',
    createdAt: DateTime(2026, 1, 1),
    zoneConfig: UserZoneConfig.withDefaults(maxHR: 190),
  );

  final mockSessions = <TrainingSession>[];

  setUp(() async {
    // Mock path provider to throw exception and force in-memory storage fallback
    const pathProviderChannel = MethodChannel(
      'plugins.flutter.io/path_provider',
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, (
          MethodCall methodCall,
        ) async {
          if (methodCall.method == 'getApplicationDocumentsDirectory') {
            throw PlatformException(
              code: 'UNAVAILABLE',
              message: 'Mock path provider unavailable for widget test',
            );
          }
          return null;
        });

    // Mock secure storage
    final Map<String, String> secureStorageData = {};
    const secureStorageChannel = MethodChannel(
      'plugins.it_nomads.com/flutter_secure_storage',
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(secureStorageChannel, (
          MethodCall methodCall,
        ) async {
          final Map<dynamic, dynamic>? args =
              methodCall.arguments as Map<dynamic, dynamic>?;
          if (methodCall.method == 'read') {
            final key = args?['key'] as String?;
            return secureStorageData[key ?? ''];
          }
          if (methodCall.method == 'write') {
            final key = args?['key'] as String?;
            final value = args?['value'] as String?;
            if (key != null && value != null) {
              secureStorageData[key] = value;
            }
            return null;
          }
          if (methodCall.method == 'containsKey') {
            final key = args?['key'] as String?;
            return secureStorageData.containsKey(key ?? '');
          }
          return null;
        });

    // Mock runcyra/native_surfaces
    const nativeSurfacesChannel = MethodChannel('runcyra/native_surfaces');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(nativeSurfacesChannel, (
          MethodCall methodCall,
        ) async {
          if (methodCall.method == 'readSurfaceStatus') {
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

    // Mock flutter_health
    const healthChannel = MethodChannel('flutter_health');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(healthChannel, (MethodCall methodCall) async {
          if (methodCall.method == 'configure') {
            return true;
          }
          if (methodCall.method == 'getHealthConnectSdkStatus') {
            return 'sdk_unavailable';
          }
          if (methodCall.method == 'isHealthConnectAvailable') {
            return false;
          }
          return null;
        });

    UserProfileService.clearCache();
    SharedPreferences.setMockInitialValues({'app_locale_code': 'en'});
    await SecureStorageService.instance.clear();
    await UserProfileService().saveProfile(mockProfile);
    await AppLocaleController.instance.load();
  });

  group('ProfileZonesSection Widget Tests', () {
    testWidgets('renders HR Zones, Pace Zones, Power Zones, and VO2Max cards', (
      WidgetTester tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(800, 1600));

      bool reloadCalled = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: ProfileZonesSection(
                profile: mockProfile,
                sessions: mockSessions,
                isActivityDataLoading: false,
                onReloadProfile: () {
                  reloadCalled = true;
                },
              ),
            ),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // Verify that the title of cards are shown
      expect(find.text('Heart Rate Zones'), findsOneWidget);
      expect(find.text('Pace Zones'), findsOneWidget);
      expect(find.text('Running Power Zones'), findsOneWidget);
      expect(find.text('Cycling Power Zones'), findsOneWidget);
      expect(find.text('VO2 Max Estimate'), findsOneWidget);

      // Verify standard metrics in HR zones card
      expect(find.text('MAX HR'), findsOneWidget);
      expect(find.text('190 bpm'), findsOneWidget);

      // Tap 'Edit heart rate parameters' button
      final editHRButton = find.text('Edit heart rate parameters');
      expect(editHRButton, findsOneWidget);
      await tester.tap(editHRButton);
      await tester.pumpAndSettle();

      // Find the dialog and input fields
      expect(find.text('Edit Heart Rate Settings'), findsOneWidget);
      final maxHRInputFinder = find.byKey(const Key('max_hr_input'));
      final restHRInputFinder = find.byKey(const Key('rest_hr_input'));
      expect(maxHRInputFinder, findsOneWidget);
      expect(restHRInputFinder, findsOneWidget);

      // Enter new HR values
      await tester.enterText(maxHRInputFinder, '195');
      await tester.enterText(restHRInputFinder, '55');
      await tester.pump();

      // Tap Save button
      final saveButton = find.text('Save');
      expect(saveButton, findsOneWidget);

      await tester.runAsync(() async {
        await tester.tap(saveButton);
        // Wait a bit to let the save action execute and timer schedule in real async zone
        await Future.delayed(const Duration(milliseconds: 50));
      });
      await tester.pumpAndSettle();

      // Verify that reload was triggered
      expect(reloadCalled, true);
    });

    testWidgets('shows loading state when isActivityDataLoading is true', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ProfileZonesSection(
              profile: mockProfile,
              sessions: mockSessions,
              isActivityDataLoading: true,
              onReloadProfile: () {},
            ),
          ),
        ),
      );

      await tester.pump();

      expect(find.text('Training zones'), findsOneWidget);
      expect(find.text('Recent activity data is loading...'), findsOneWidget);
    });
  });
}
