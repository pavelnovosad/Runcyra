import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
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

      // Verify Page 1 title (English default)
      expect(find.text('RUNCYRA ATHLETICS'), findsOneWidget);
      expect(find.text('Running telemetry'), findsOneWidget);
      expect(find.text('of the next generation'), findsOneWidget);
      expect(find.text('Grade Adjusted Pace (GAP)'), findsOneWidget);

      // Tap Continue button
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();

      // Should be on Privacy page
      expect(find.text('Your data belongs only to you'), findsOneWidget);

      // Tap Skip
      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();

      expect(finished, isTrue);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool(AppleRunnerOnboardingScreen.prefKey), isTrue);
    });

    testWidgets('Renders Czech translations when locale is cs', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('cs'),
          supportedLocales: const <Locale>[Locale('en'), Locale('cs')],
          localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: AppleRunnerOnboardingScreen(onFinish: () {}),
        ),
      );

      expect(find.text('Běžecká telemetrie'), findsOneWidget);
      expect(find.text('nové generace'), findsOneWidget);
      expect(find.text('Pokračovat'), findsOneWidget);

      await tester.tap(find.text('Pokračovat'));
      await tester.pumpAndSettle();

      expect(find.text('Tvoje data patří jen tobě'), findsOneWidget);
      expect(find.text('Přeskočit'), findsOneWidget);
    });
  });
}
