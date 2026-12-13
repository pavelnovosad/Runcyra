import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:athletics_app/screens/onboarding/apple_runner_onboarding_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AppleRunnerOnboardingScreen Tests', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    testWidgets('Renders onboarding page 1 and moves to next page on click', (
      tester,
    ) async {
      bool finished = false;

      await tester.pumpWidget(
        MaterialApp(
          home: AppleRunnerOnboardingScreen(
            onFinish: () {
              finished = true;
            },
          ),
        ),
      );

      // Verify Page 1 title
      expect(find.text('RUNCYRA ATHLETICS'), findsOneWidget);
      expect(find.text('Běžecká telemetrie'), findsOneWidget);
      expect(find.text('nové generace'), findsOneWidget);
      expect(find.text('Grade Adjusted Pace (GAP)'), findsOneWidget);

      // Tap Pokračovat button
      await tester.tap(find.text('Pokračovat'));
      await tester.pumpAndSettle();

      // Should be on Privacy page
      expect(find.text('Tvoje data patří jen tobě'), findsOneWidget);

      // Tap Skip / Přeskočit
      await tester.tap(find.text('Přeskočit'));
      await tester.pumpAndSettle();

      expect(finished, isTrue);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool(AppleRunnerOnboardingScreen.prefKey), isTrue);
    });
  });
}
