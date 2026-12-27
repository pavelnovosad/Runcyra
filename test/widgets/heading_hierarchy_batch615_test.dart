import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'Batch 615 finishes headingLevel: 1 coverage across final 10 standalone screens',
    () {
      const promoted = <String>[
        'lib/screens/profile_screen.dart',
        'lib/screens/training/activity_recording_screen.dart',
        'lib/screens/training/live_spectator_screen.dart',
        'lib/screens/training/training_log_screen.dart',
        'lib/screens/onboarding/apple_runner_onboarding_screen.dart',
        'lib/screens/game_mode/rhythm_runner_screen.dart',
        'lib/screens/training/live_gym_workout_screen.dart',
        'lib/screens/social/athlete_search_screen.dart',
        'lib/widgets/talent/talent_hud.dart',
        'lib/screens/athlete_spotlight_screen.dart',
      ];

      final missing = <String>[];
      for (final path in promoted) {
        if (!File(path).readAsStringSync().contains('headingLevel: 1')) {
          missing.add(path);
        }
      }

      expect(
        missing,
        isEmpty,
        reason: 'Files missing headingLevel: 1:\n${missing.join('\n')}',
      );
    },
  );
}
