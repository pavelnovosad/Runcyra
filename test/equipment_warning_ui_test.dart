import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:athletics_app/models/user_profile.dart';
import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/screens/training/add_edit_training_session_screen.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';
import 'package:athletics_app/services/training/training_service.dart';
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
    equipment: [
      EquipmentItem(
        id: 'shoe_new',
        name: 'Fresh Foam 1080',
        category: EquipmentCategory.runningShoes,
        addedAt: DateTime(2026, 1, 1),
        totalDistance: 0.0,
      ),
      EquipmentItem(
        id: 'shoe_500',
        name: 'Pegasus Old',
        category: EquipmentCategory.runningShoes,
        addedAt: DateTime(2026, 1, 1),
        totalDistance: 510.0,
      ),
      EquipmentItem(
        id: 'shoe_flat',
        name: 'Racing Flat',
        category: EquipmentCategory.runningShoes,
        addedAt: DateTime(2026, 1, 1),
        totalDistance: 450.0,
      ),
    ],
  );

  final mockSessions = [
    TrainingSession(
      id: 'run_1',
      dateTime: DateTime(2026, 5, 20),
      distance: 510.0,
      duration: const Duration(hours: 1),
      heartRateZone: 3,
      paceZone: 3,
      perceivedExertion: 6,
      equipmentId: 'shoe_500',
      activityType: ActivityType.running,
    ),
    TrainingSession(
      id: 'run_2',
      dateTime: DateTime(2026, 5, 20),
      distance: 595.0,
      duration: const Duration(hours: 1),
      heartRateZone: 3,
      paceZone: 3,
      perceivedExertion: 6,
      equipmentId: 'shoe_flat',
      activityType: ActivityType.running,
    ),
  ];

  setUp(() async {
    UserProfileService.clearCache();
    TrainingService.clearCache();

    SharedPreferences.setMockInitialValues({
      'app_locale_code': 'en',
      'training_sessions': mockSessions
          .map((s) => jsonEncode(s.toJson()))
          .toList(),
    });

    await SecureStorageService.instance.clear();
    await UserProfileService().saveProfile(mockProfile);
    await AppLocaleController.instance.load();
  });

  group('AddEditTrainingSessionScreen Shoe Warning Tests', () {
    testWidgets(
      'renders training session screen and does not show warning for new shoe',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          const MaterialApp(home: AddEditTrainingSessionScreen()),
        );

        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        await tester.drag(find.byType(ListView).first, const Offset(0, -300));
        await tester.pump(const Duration(milliseconds: 300));
        final dropdownFinder = find.byKey(const Key('equipment_dropdown'));
        expect(dropdownFinder, findsOneWidget);

        await tester.tap(dropdownFinder);
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));

        final newItemFinder = find.text('Fresh Foam 1080').last;
        await tester.tap(newItemFinder);
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));

        // Verify that warning card is not displayed
        expect(
          find.byKey(const ValueKey('equipment_warning_card')),
          findsNothing,
        );
      },
    );

    testWidgets('displays warning card when selecting a shoe over 500 km', (
      WidgetTester tester,
    ) async {
      await AppLocaleController.instance.setLocaleCode('en');
      await tester.pumpWidget(
        const MaterialApp(home: AddEditTrainingSessionScreen()),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      await tester.drag(find.byType(ListView).first, const Offset(0, -300));
      await tester.pump(const Duration(milliseconds: 300));
      final dropdownFinder = find.byKey(const Key('equipment_dropdown'));
      await tester.tap(dropdownFinder);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      final oldItemFinder = find.text('Pegasus Old').last;
      await tester.tap(oldItemFinder);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      // Verify that warning card is displayed
      expect(
        find.byKey(const ValueKey('equipment_warning_card')),
        findsOneWidget,
      );
      expect(find.text('WARNING'), findsOneWidget);
      expect(
        find.textContaining('Shoe exceeded 500 km: 510 km.'),
        findsOneWidget,
      );
    });

    testWidgets(
      'displays critical warning card when selecting a flat shoe (cushioning < 20%)',
      (WidgetTester tester) async {
        await AppLocaleController.instance.setLocaleCode('en');
        await tester.pumpWidget(
          const MaterialApp(home: AddEditTrainingSessionScreen()),
        );

        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        await tester.drag(find.byType(ListView).first, const Offset(0, -300));
        await tester.pump(const Duration(milliseconds: 300));
        final dropdownFinder = find.byKey(const Key('equipment_dropdown'));
        await tester.tap(dropdownFinder);
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));

        final flatItemFinder = find.text('Racing Flat').last;
        await tester.tap(flatItemFinder);
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));

        // Verify that critical warning card is displayed
        expect(
          find.byKey(const ValueKey('equipment_warning_card')),
          findsOneWidget,
        );
        expect(find.text('CRITICAL'), findsOneWidget);
        expect(
          find.textContaining('Critical wear: Cushioning integrity is at 15%.'),
          findsOneWidget,
        );
      },
    );

    testWidgets('supports Czech localization for shoe warnings', (
      WidgetTester tester,
    ) async {
      await AppLocaleController.instance.setLocaleCode('cs');
      await tester.pumpWidget(
        const MaterialApp(home: AddEditTrainingSessionScreen()),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      await tester.drag(find.byType(ListView).first, const Offset(0, -300));
      await tester.pump(const Duration(milliseconds: 300));
      final dropdownFinder = find.byKey(const Key('equipment_dropdown'));
      await tester.tap(dropdownFinder);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      final oldItemFinder = find.text('Pegasus Old').last;
      await tester.tap(oldItemFinder);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      // Verify Czech warning texts
      expect(find.text('VAROVÁNÍ'), findsOneWidget);
      expect(
        find.textContaining(
          'Bota překročila 500 km: 510 km. Integrita tlumení je 27%.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('supports German localization for shoe warnings', (
      WidgetTester tester,
    ) async {
      await AppLocaleController.instance.setLocaleCode('de');
      await tester.pumpWidget(
        const MaterialApp(home: AddEditTrainingSessionScreen()),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      await tester.drag(find.byType(ListView).first, const Offset(0, -300));
      await tester.pump(const Duration(milliseconds: 300));
      final dropdownFinder = find.byKey(const Key('equipment_dropdown'));
      await tester.tap(dropdownFinder);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      final flatItemFinder = find.text('Racing Flat').last;
      await tester.tap(flatItemFinder);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      // Verify German warning texts
      expect(find.text('KRITISCH'), findsOneWidget);
      expect(
        find.textContaining(
          'Kritischer Verschleiß: Die Dämpfungsintegrität liegt bei 15%.',
        ),
        findsOneWidget,
      );
    });
  });
}
