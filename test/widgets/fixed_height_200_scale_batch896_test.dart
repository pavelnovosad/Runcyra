import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Batch 896 (a5dc9662): fixed-height 200% text-scale guards', () {
    test(
      'all 6 horizontal carousels stack vertically above 1.3x text scale',
      () {
        const files = <String>[
          'lib/widgets/wellness/wellness_dashboard_section.dart',
          'lib/widgets/personal_bests/personal_bests_progression_hub.dart',
          'lib/screens/athletics_leaderboard_screen.dart',
          'lib/screens/nutrition/nutrition_tips_screen.dart',
          'lib/screens/profile/challenge_control_center_screen.dart',
          'lib/screens/profile/performance_lab_screen.dart',
        ];
        for (final path in files) {
          final src = File(path).readAsStringSync();
          expect(
            src,
            contains('constraints.maxWidth < 360 ||'),
            reason: '$path must gate horizontal carousel on text scale too',
          );
          expect(
            src,
            contains('MediaQuery.textScalerOf(context).scale(1) > 1.3'),
            reason: '$path must stack vertically above 1.3x text scale',
          );
        }
      },
    );

    test(
      'activity_recording_screen uses minHeight for treadmill deck and Calibrate & Save',
      () {
        final src = File(
          'lib/screens/training/activity_recording_screen.dart',
        ).readAsStringSync();
        expect(
          src,
          contains('constraints: const BoxConstraints(minHeight: 220)'),
        );
        expect(src, isNot(contains('return Container(\n      height: 220,')));
        expect(
          src,
          contains(
            'ConstrainedBox(\n'
            '                            constraints: const BoxConstraints(\n'
            '                              minWidth: double.infinity,\n'
            '                              minHeight: 50,\n'
            '                            ),',
          ),
        );
      },
    );

    test(
      'race_simulator_screen scales horizontal rail heights by textScaler',
      () {
        final src = File(
          'lib/widgets/game_mode/race_simulator_screen.dart',
        ).readAsStringSync();
        expect(
          src,
          contains('56 *'),
          reason: 'discipline rail outer height must scale with textScaler',
        );
        expect(
          src,
          contains('182 *'),
          reason: 'records rail outer height must scale with textScaler',
        );
        expect(
          src,
          contains(
            '54 * MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0)',
          ),
          reason: 'discipline rail inner height must scale with textScaler',
        );
      },
    );
  });
}
