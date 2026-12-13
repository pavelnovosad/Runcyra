import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:athletics_app/models/user_profile.dart';
import 'package:athletics_app/models/widget_studio_models.dart';
import 'package:athletics_app/screens/widget_studio_screen.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';
import 'package:athletics_app/localization/app_locale_controller.dart';
import 'package:athletics_app/services/aws/aws_backup_service.dart';
import 'package:athletics_app/services/sync/aws_sync_service.dart';
import 'package:athletics_app/services/game_mode_service.dart';
import 'package:athletics_app/services/game_leaderboard_service.dart';
import 'package:athletics_app/services/setup/athlete_identity_service.dart';
import 'package:athletics_app/services/map_service.dart';
import 'package:athletics_app/services/news_service.dart';
import 'package:athletics_app/services/training/training_service.dart';

class _OfflineHttpClient extends http.BaseClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    return http.StreamedResponse(const Stream.empty(), 503);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    AwsSyncService.instance.setClientForTesting(_OfflineHttpClient());
    SharedPreferences.setMockInitialValues({'app_locale_code': 'en'});
    await initializeDateFormatting('en', null);
    await initializeDateFormatting('cs', null);
    await initializeDateFormatting('de', null);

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
          if (methodCall.method == 'exportSurfacePayload') {
            return <Object?, Object?>{
              'isAvailable': true,
              'storageMode': 'shared_memory',
              'lastExportedAt': DateTime.now().toIso8601String(),
              'exportedSurfaceCount': 1,
              'summary': 'Exported successfully',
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
          if (methodCall.method == 'hasPermissions') {
            return false;
          }
          if (methodCall.method == 'hasPermission') {
            return false;
          }
          return null;
        });

    // Bypass Hive storage initialization
    SecureStorageService.instance.setMockInitialized();

    // Disable backup sync for testing
    AwsBackupService.instance.disableSyncForTesting = true;
  });

  final mockProfile = UserProfile(
    name: 'Athlete Pavel',
    createdAt: DateTime(2026, 1, 1),
    equipment: [
      EquipmentItem(
        id: 'shoe_1',
        name: 'Nike Vaporfly 3',
        category: EquipmentCategory.runningShoes,
        brand: EquipmentBrand.nike,
        addedAt: DateTime(2026, 1, 1),
        totalDistance: 150.0,
      ),
    ],
  );

  setUp(() async {
    UserProfileService.clearCache();
    GameModeService.clearCache();
    GameLeaderboardService.clearCache();
    AthleteIdentityService.clearCache();
    MapService.clearCache();
    NewsService.clearCache();
    TrainingService.clearCache();

    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    await prefs.setString('app_locale_code', 'en');

    await SecureStorageService.instance.clear();

    await UserProfileService().saveProfile(mockProfile);

    await AppLocaleController.instance.load();
  });

  tearDown(() {
    AwsBackupService.instance.cancelTimers();
  });

  group('WidgetStudioScreen Creator Mode Customizer Tests', () {
    testWidgets(
      'renders screen, opens customizer sheet, changes text, and saves changes',
      (WidgetTester tester) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.fuchsia;
        await tester.binding.setSurfaceSize(const Size(800, 1600));

        try {
          await tester.pumpWidget(
            MaterialApp(home: WidgetStudioScreen(profile: mockProfile)),
          );

          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));
          for (int i = 0; i < 5; i++) {
            await tester.pump(const Duration(seconds: 1));
          }

          // Scroll down to bring Creator Mode into view
          await tester.drag(
            find.byType(CustomScrollView),
            const Offset(0, -1200),
          );
          await tester.pump(const Duration(seconds: 2));

          // Find "Customize" button
          final customizeButtonFinder = find.text('Customize');
          expect(customizeButtonFinder, findsWidgets);
          await tester.pump(const Duration(seconds: 1));

          // Tap the first "Customize" button to edit the first Creator card
          await tester.tap(customizeButtonFinder.first);
          await tester.pump(const Duration(seconds: 1));

          // Verify "Edit card details" sheet is shown
          expect(find.text('Edit card details'), findsOneWidget);

          // Find Title field and enter custom text
          final titleFieldFinder = find.widgetWithText(TextField, 'Title');
          expect(titleFieldFinder, findsOneWidget);

          await tester.enterText(titleFieldFinder, 'Custom Training Card');
          await tester.pump(const Duration(seconds: 1));

          // Find Save button and tap it
          final saveButtonFinder = find.text('Save changes');
          expect(saveButtonFinder, findsOneWidget);
          await tester.scrollUntilVisible(
            saveButtonFinder,
            100.0,
            scrollable: find.byType(Scrollable).last,
          );
          await tester.pump(const Duration(seconds: 1));

          await tester.tap(saveButtonFinder);
          await tester.pump(const Duration(seconds: 1));

          // Verify we returned to main WidgetStudioScreen and customized title is rendered
          expect(
            find.descendant(
              of: find.byType(WidgetStudioScreen),
              matching: find.text('Custom Training Card'),
            ),
            findsOneWidget,
          );
        } finally {
          debugDefaultTargetPlatformOverride = null;
          await tester.binding.setSurfaceSize(null);
        }
      },
    );

    testWidgets(
      'renders shoe rotation stats card, opens customizer sheet, changes theme to Cyberpunk, and saves changes',
      (WidgetTester tester) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.fuchsia;
        await tester.binding.setSurfaceSize(const Size(800, 1600));

        try {
          await tester.pumpWidget(
            MaterialApp(home: WidgetStudioScreen(profile: mockProfile)),
          );

          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));
          for (int i = 0; i < 5; i++) {
            await tester.pump(const Duration(seconds: 1));
          }

          // Scroll down to bring Creator Mode into view
          await tester.drag(
            find.byType(CustomScrollView),
            const Offset(0, -1200),
          );
          await tester.pump(const Duration(seconds: 2));

          // Verify that the "Shoe rotation stats" card is rendered
          expect(find.text('Shoe rotation stats'), findsWidgets);

          // Find "Customize" button
          final customizeButtonFinder = find.text('Customize');
          expect(customizeButtonFinder, findsWidgets);

          // Tap the last "Customize" button to edit the shoe card (which is added at the end)
          final customizeButton = customizeButtonFinder.last;
          await tester.scrollUntilVisible(
            customizeButton,
            100.0,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.pumpAndSettle();
          await tester.tap(customizeButton);
          await tester.pump(const Duration(seconds: 1));

          // Verify "Edit card details" sheet is shown
          expect(find.text('Edit card details'), findsOneWidget);

          // Find "Card Theme" dropdown and change theme to Cyberpunk
          final themeDropdownFinder = find.widgetWithText(
            DropdownButtonFormField<CreatorCardTheme>,
            'Card Theme',
          );
          expect(themeDropdownFinder, findsOneWidget);

          // Open the dropdown
          await tester.scrollUntilVisible(
            themeDropdownFinder,
            100.0,
            scrollable: find.byType(Scrollable).last,
          );
          await tester.pumpAndSettle();
          await tester.tap(themeDropdownFinder);
          await tester.pump(const Duration(seconds: 1));

          // Find "Cyberpunk" dropdown item and tap it
          final cyberpunkOption = find.text('Cyberpunk').last;
          await tester.tap(cyberpunkOption);
          await tester.pump(const Duration(seconds: 1));

          // Find Save button and tap it
          final saveButtonFinder = find.text('Save changes');
          expect(saveButtonFinder, findsOneWidget);
          await tester.scrollUntilVisible(
            saveButtonFinder,
            100.0,
            scrollable: find.byType(Scrollable).last,
          );
          await tester.pump(const Duration(seconds: 1));

          await tester.tap(saveButtonFinder);
          await tester.pump(const Duration(seconds: 1));

          // Check if the customized card is rendered on the screen
          expect(find.text('Shoe rotation stats'), findsWidgets);
        } finally {
          debugDefaultTargetPlatformOverride = null;
          await tester.binding.setSurfaceSize(null);
        }
      },
    );
  });
}
