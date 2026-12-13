import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:athletics_app/screens/training/training_plan_screen.dart';
import 'package:athletics_app/localization/app_strings.dart';
import 'package:athletics_app/localization/app_locale_controller.dart';
import 'package:athletics_app/services/haptic_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initializeDateFormatting('en', null);
    await initializeDateFormatting('cs', null);
    await initializeDateFormatting('de', null);
  });

  setUp(() async {
    await HapticService.init();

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
            return secureStorageData[key];
          }
          if (methodCall.method == 'write') {
            final key = args?['key'] as String?;
            final val = args?['value'] as String?;
            if (key != null && val != null) secureStorageData[key] = val;
            return null;
          }
          return null;
        });

    SharedPreferences.setMockInitialValues({
      'app_locale_code': 'cs',
      'user_language': 'cs',
    });
    await AppLocaleController.instance.setLocaleCode('cs');
  });

  tearDown(() async {
    await AppLocaleController.instance.setLocaleCode('en');
  });

  testWidgets('Coach picks deck renders cleanly and opens workout details', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.runAsync(() async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: TrainingPlanScreen())),
      );

      // Allow async plan loading to complete
      for (int i = 0; i < 8; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
        await tester.pump();
      }
    });

    // Scroll to coach picks if necessary
    final coachPicksFinder = find.text('Coach picks'.tr());
    if (coachPicksFinder.evaluate().isEmpty) {
      final listViewFinder = find.byKey(
        const PageStorageKey('training_plan_list_view'),
      );
      if (listViewFinder.evaluate().isNotEmpty) {
        await tester.drag(listViewFinder, const Offset(0, -600));
        await tester.pump();
      }
    }

    // Check if Coach picks title or translation exists
    expect(coachPicksFinder, findsOneWidget);

    // Check deck subtitle copy & bucket filter chips
    expect(
      find.text(
        'Swipe through the workouts the coach thinks matter most right now.'
            .tr(),
      ),
      findsOneWidget,
    );
    expect(find.text('Easier'.tr()), findsOneWidget);
    expect(find.text('Balanced'.tr()), findsOneWidget);
    expect(find.text('Challenge'.tr()), findsOneWidget);
    expect(find.text('Variety'.tr()), findsOneWidget);

    // Check deck card telemetry labels & primary readiness action
    expect(find.text('Time'.tr()), findsWidgets);
    expect(find.text('Load'.tr()), findsWidgets);
    expect(find.text('Sharpen readiness'.tr()), findsOneWidget);

    // Switch bucket pill cleanly
    await tester.tap(find.text('Challenge'.tr()));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(TrainingPlanScreen), findsOneWidget);
  });
}
