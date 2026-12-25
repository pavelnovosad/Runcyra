import 'dart:convert';

import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/screens/training/training_log_screen.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';
import 'package:athletics_app/services/training/training_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initializeDateFormatting('en');
    await initializeDateFormatting('cs');
  });

  setUp(() {
    TrainingService.clearCache();
    SecureStorageService.instance.setMockInitialized();
    final oldRun = TrainingSession(
      id: 'hist_berlin_1',
      dateTime: DateTime.now().subtract(const Duration(days: 120)),
      distance: 15.0,
      duration: const Duration(minutes: 75),
      heartRateZone: 3,
      paceZone: 3,
      perceivedExertion: 7,
      notes: 'Berlin Marathon Prep Run',
    );
    SharedPreferences.setMockInitialValues(<String, Object>{
      'training_sessions': <String>[jsonEncode(oldRun.toJson())],
    });
  });

  testWidgets(
    'Batch 484 global search finds historical session even when current week is empty',
    (tester) async {
      await tester.pumpWidget(const MaterialApp(home: TrainingLogScreen()));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      // Current week is empty before searching
      expect(find.text('Zatím žádné aktivity'), findsOneWidget);

      // Expand search bar and query the historical session from 120 days ago
      final searchButton = find.bySemanticsLabel('Hledat v deníku');
      expect(searchButton, findsOneWidget);
      await tester.tap(searchButton);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      await tester.enterText(find.byType(TextField), 'Berlin');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump(const Duration(milliseconds: 200));

      // Historical session is found across full history and hero shows filtered count (1)
      expect(find.text('Berlin Marathon Prep Run'), findsOneWidget);
      expect(find.text('Zatím žádné aktivity'), findsNothing);
      expect(find.text('1'), findsWidgets);
    },
  );
}
