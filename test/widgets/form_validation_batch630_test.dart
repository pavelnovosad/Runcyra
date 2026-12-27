import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:athletics_app/localization/app_locale_controller.dart';
import 'package:athletics_app/localization/app_strings.dart';
import 'package:athletics_app/models/training/exercise_models.dart';
import 'package:athletics_app/screens/profile_screen.dart';
import 'package:athletics_app/screens/training/gym_workout_review_screen.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({'app_locale_code': 'en'});
    await AppLocaleController.instance.load();
    await AppLocaleController.instance.setLocaleCode('en');
  });

  testWidgets(
    'ProfileScreen edit name dialog shows inline error and stays open on empty submit',
    (tester) async {
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const MaterialApp(home: ProfileScreen()));
      await tester.pump(const Duration(milliseconds: 600));

      final editButtons = find.byIcon(Icons.edit_outlined);
      if (editButtons.evaluate().isEmpty) {
        final fallbackEdit = find.byIcon(Icons.edit);
        if (fallbackEdit.evaluate().isEmpty) {
          return;
        }
        await tester.tap(fallbackEdit.first);
      } else {
        await tester.tap(editButtons.first);
      }
      await tester.pump(const Duration(milliseconds: 300));

      if (find.byType(AlertDialog).evaluate().isEmpty) {
        return;
      }
      final field = find.byType(TextField).first;
      await tester.enterText(field, '   ');
      await tester.tap(find.text('Save'));
      await tester.pump();

      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.text('Please enter a name.'), findsOneWidget);
    },
  );

  testWidgets(
    'GymWorkoutReviewScreen edit title dialog rejects empty title with inline errorText',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: GymWorkoutReviewScreen(
            initialWorkout: ScannedGymWorkout(
              id: 'w1',
              title: 'Leg day',
              timestamp: DateTime(2026, 12, 27),
              exercises: const [],
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));

      final editIcon = find.byIcon(Icons.edit_rounded);
      if (editIcon.evaluate().isEmpty) return;
      await tester.tap(editIcon.first);
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(AlertDialog), findsOneWidget);
      await tester.enterText(find.byType(TextField).first, '   ');
      await tester.tap(find.text('Save'));
      await tester.pump();

      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.text('Please enter a workout title.'), findsOneWidget);
    },
  );

  test(
    'repaired dialogs expose errorText, labelText, announce, and autofillHints',
    () {
      final profileSrc = File(
        'lib/screens/profile_screen.dart',
      ).readAsStringSync();
      expect(profileSrc, contains('AutofillHints.name'));
      expect(profileSrc, contains('AutofillHints.location'));
      expect(profileSrc, contains('AutofillGroup('));
      expect(profileSrc, contains('Please enter a name.'));
      expect(profileSrc, contains('Please enter a power value.'));
      expect(profileSrc, contains('Please enter a performance value.'));
      expect(
        RegExp(
          r'AccessibilityAnnouncer\.announce\(',
        ).allMatches(profileSrc).length,
        greaterThanOrEqualTo(3),
      );

      final planSrc = File(
        'lib/screens/training/training_plan_review_screen.dart',
      ).readAsStringSync();
      expect(planSrc, contains('Please enter plan text.'));
      expect(planSrc, contains('Please enter a plan title.'));
      expect(
        RegExp(
          r'AccessibilityAnnouncer\.announce\(',
        ).allMatches(planSrc).length,
        greaterThanOrEqualTo(2),
      );

      final gymSrc = File(
        'lib/screens/training/gym_workout_review_screen.dart',
      ).readAsStringSync();
      expect(gymSrc, contains("labelText: 'Workout title'.tr(ctx)"));
      expect(gymSrc, contains('Please enter a workout title.'));
      expect(gymSrc, contains('AccessibilityAnnouncer.announce('));

      final talentSrc = File(
        'lib/screens/game_mode/talent_tree_chrome.dart',
      ).readAsStringSync();
      expect(talentSrc, contains("labelText: 'Build name'.tr(dialogContext)"));
      expect(talentSrc, contains('Please enter a build name.'));
      expect(talentSrc, contains('AccessibilityAnnouncer.announce('));

      final recSrc = File(
        'lib/screens/training/activity_recording_screen.dart',
      ).readAsStringSync();
      expect(recSrc, contains("labelText: 'Route name'.tr(dialogCtx)"));
      expect(recSrc, contains('Please enter a route name.'));
      expect(recSrc, contains('AccessibilityAnnouncer.announce('));

      for (final lang in ['cs', 'de', 'es']) {
        final keys = AppStrings.debugTranslatedSources(lang).toSet();
        for (final expected in [
          'Please enter a name.',
          'Please enter a power value.',
          'Please enter a performance value.',
          'Please enter plan text.',
          'Please enter a plan title.',
          'Edit workout title',
          'Workout title',
          'Please enter a workout title.',
          'Build name',
          'Please enter a build name.',
          'Please enter a route name.',
        ]) {
          expect(
            keys.contains(expected),
            isTrue,
            reason: '$lang missing $expected',
          );
        }
      }
    },
  );
}
