import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'Batch 614 promotes 19 additional screens to declare headingLevel: 1',
    () {
      const promotedScreens = <String>[
        'lib/screens/fantasy_athletics_screen.dart',
        'lib/screens/game_mode/offline_progress_screen.dart',
        'lib/screens/game_mode/physio_rehab_screen.dart',
        'lib/screens/map/mapy_route_planner_screen.dart',
        'lib/screens/map/shoewise_route_planner_screen.dart',
        'lib/screens/setup/welcome_onboarding_screen.dart',
        'lib/screens/social/athlete_qr_scanner_screen.dart',
        'lib/screens/social/combined_events_screen.dart',
        'lib/screens/social/relay_race_screen.dart',
        'lib/screens/social/team_roster_screen.dart',
        'lib/screens/unity_world_screen.dart',
        'lib/screens/wellness/leg_stiffness_optimizer_screen.dart',
        'lib/screens/wellness/special_3d_effects_showcase_screen.dart',
        'lib/screens/game_mode/daily_challenges_screen.dart',
        'lib/screens/game_mode/career_hub_screen.dart',
        'lib/screens/game_mode/race_result_screen.dart',
        'lib/screens/game_mode/training_screen.dart',
        'lib/screens/training/gym_workout_review_screen.dart',
        'lib/screens/training/training_plan_review_screen.dart',
      ];

      final missing = <String>[];
      for (final path in promotedScreens) {
        if (!File(path).readAsStringSync().contains('headingLevel: 1')) {
          missing.add(path);
        }
      }

      expect(
        missing,
        isEmpty,
        reason: 'Screens missing headingLevel: 1:\n${missing.join('\n')}',
      );
    },
  );
}
