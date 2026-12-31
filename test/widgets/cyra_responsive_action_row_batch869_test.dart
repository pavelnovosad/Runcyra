import 'dart:io';

import 'package:athletics_app/widgets/cyra/cyra_responsive_action_row.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'CyraResponsiveActionRow wraps cleanly at 200% text scale on 320px width',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 812),
              textScaler: TextScaler.linear(2.0),
            ),
            child: Scaffold(
              body: Padding(
                padding: const EdgeInsets.all(14),
                child: CyraResponsiveActionRow(
                  spaceBetween: true,
                  children: [
                    const Text(
                      'DETECTED EXERCISES (12)',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () {},
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Add exercise'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  test(
    'all 7 Batch 869 screens adopt CyraResponsiveActionRow and Quick Fuel semantics',
    () {
      for (final path in const [
        'lib/screens/today/apple_today_screen.dart',
        'lib/screens/social_hub_screen.dart',
        'lib/screens/training/live_gym_workout_screen.dart',
        'lib/screens/training/gym_workout_review_screen.dart',
        'lib/screens/training/training_plan_screen.dart',
        'lib/screens/game_mode/race_result_screen.dart',
        'lib/screens/game_mode/currency_vault_screen.dart',
      ]) {
        final src = File(path).readAsStringSync();
        expect(src, contains('CyraResponsiveActionRow'), reason: path);
      }

      final today = File(
        'lib/screens/today/apple_today_screen.dart',
      ).readAsStringSync();
      expect(today, contains('SemanticHeading(\n                level: 3,'));
      expect(
        today,
        contains("tooltip: '\${'Log food'.tr(context)}: \${food.name}'"),
      );
    },
  );
}
