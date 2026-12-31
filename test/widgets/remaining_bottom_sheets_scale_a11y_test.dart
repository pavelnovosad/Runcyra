import 'dart:io';

import 'package:athletics_app/widgets/cyra/modal_semantics_scope.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Batch 945 scroll-safe showCyraModalBottomSheet (d9f76052)', () {
    testWidgets(
      'enableVerticalScroll + includeKeyboardInsets scroll cleanly at 360x640 / 200% scale',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(360, 640));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(360, 640),
                textScaler: TextScaler.linear(2.0),
                viewInsets: EdgeInsets.only(bottom: 240),
              ),
              child: Scaffold(
                body: Builder(
                  builder: (context) => ElevatedButton(
                    onPressed: () {
                      showCyraModalBottomSheet<void>(
                        context: context,
                        semanticLabel: 'Test scroll-safe sheet',
                        enableVerticalScroll: true,
                        includeKeyboardInsets: true,
                        builder: (_) => Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const Text(
                                'Long modal heading that wraps across multiple lines at 200 percent text scale',
                              ),
                              const SizedBox(height: 16),
                              for (var i = 0; i < 6; i++) ...[
                                Text('Option row $i with descriptive copy'),
                                const SizedBox(height: 12),
                              ],
                              const TextField(
                                decoration: InputDecoration(
                                  labelText: 'Challenge name',
                                ),
                              ),
                              const SizedBox(height: 16),
                              ElevatedButton(
                                onPressed: () {},
                                child: const Text('Submit'),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                    child: const Text('Open sheet'),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open sheet'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.ensureVisible(find.text('Submit'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );

    test(
      'showCyraModalBottomSheet defaults to isScrollControlled = true and all 12 clean sheets opt into enableVerticalScroll',
      () {
        final helperSrc = File(
          'lib/widgets/cyra/modal_semantics_scope.dart',
        ).readAsStringSync();
        expect(helperSrc, contains('bool isScrollControlled = true,'));
        expect(helperSrc, contains('bool enableVerticalScroll = false,'));
        expect(helperSrc, contains('bool includeKeyboardInsets = false,'));
        expect(helperSrc, contains('SingleChildScrollView(child: content)'));

        for (final path in const <String>[
          'lib/widgets/map/territory_sheets.dart',
          'lib/screens/training/training_plan_review_screen.dart',
          'lib/screens/profile/challenge_control_center_screen.dart',
          'lib/screens/wellness/gym_anatomy/gym_strength_section_part.dart',
          'lib/screens/today/apple_today_screen.dart',
          'lib/screens/nutrition/glucose_command_center_screen.dart',
          'lib/widgets/training/garmin_race_predictor_card.dart',
          'lib/screens/athlete_spotlight_screen.dart',
          'lib/screens/game_mode/training_screen.dart',
          'lib/widgets/social/athlete_qr_sheet.dart',
          'lib/widgets/auth/apple_google_sign_in_card.dart',
          'lib/widgets/gamification/streak_wager_modal.dart',
        ]) {
          expect(
            File(path).readAsStringSync(),
            contains('enableVerticalScroll: true'),
            reason: '$path must opt into enableVerticalScroll: true',
          );
        }

        for (final formPath in const <String>[
          'lib/screens/profile/challenge_control_center_screen.dart',
          'lib/screens/wellness/gym_anatomy/gym_strength_section_part.dart',
        ]) {
          expect(
            File(formPath).readAsStringSync(),
            contains('includeKeyboardInsets: true'),
            reason: '$formPath must opt into includeKeyboardInsets: true',
          );
        }
      },
    );
  });
}
