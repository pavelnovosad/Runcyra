import 'dart:io';

import 'package:athletics_app/models/top_list_entry.dart';
import 'package:athletics_app/widgets/leaderboard/athletics_leaderboard_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'AthleticsLeaderboardPodiumCard(width: null) reflows cleanly inside 320px viewport',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final entry = TopListEntry(
        rank: 1,
        mark: '9.58',
        wind: '+0.9',
        athleteName: 'Usain Bolt With A Long Display Name',
        athleteId: '14201847',
        countryCode: 'JAM',
        venue: 'Berlin Olympiastadion',
        date: DateTime(2009, 8, 16),
        discipline: '100m',
        ageCategory: 'Senior',
        environment: 'Outdoor',
        year: '2009',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  AthleticsLeaderboardPodiumCard(
                    entry: entry,
                    width: null,
                    isFollowed: false,
                    onTap: () {},
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final size = tester.getSize(find.byType(AthleticsLeaderboardPodiumCard));
      expect(size.width, closeTo(288.0, 0.5));
    },
  );

  test(
    'Batch 740 static regression checks across all 11 remediated 320px reflow sites',
    () {
      String read(String path) => File(path).readAsStringSync();

      // 4 share-card modals constrain width cleanly inside 284px padded sheets.
      expect(
        read('lib/widgets/personal_bests/personal_bests_progression_hub.dart'),
        contains('BoxConstraints(maxWidth: 320, minHeight: 570)'),
      );
      expect(
        read('lib/screens/training/training_session_detail_screen.dart'),
        contains('BoxConstraints(maxWidth: 320, minHeight: 570)'),
      );
      final gymModal = read(
        'lib/widgets/social/gym_workout_story_share_modal.dart',
      );
      expect(gymModal, contains('BoxConstraints(maxWidth: 315)'));
      expect(gymModal, contains('aspectRatio: 9 / 16'));
      expect(
        gymModal,
        isNot(contains('width: 315,\n                      height:')),
      );

      final spotlight = read('lib/screens/athlete_spotlight_screen.dart');
      expect(spotlight, contains('BoxConstraints(maxWidth: 320)'));
      expect(
        spotlight,
        isNot(
          contains(
            RegExp(
              r'SingleChildScrollView\(\s*scrollDirection:\s*Axis\.horizontal,\s*child:\s*RepaintBoundary\(\s*key:\s*_shareCardKey',
            ),
          ),
        ),
      );

      // Boss health bar scales to actual track width instead of hardcoded 330px.
      final raid = read('lib/screens/game_mode/ekg_guild_raid_screen.dart');
      expect(raid, isNot(contains('330 * hpPercent')));
      expect(raid, contains('constraints.maxWidth *'));
      expect(raid, contains('hpPercent.clamp(0.0, 1.0)'));

      // All 6 non-tabular card rails switch to vertical Column below 360px.
      const rails = <String>[
        'lib/screens/nutrition/nutrition_tips_screen.dart',
        'lib/screens/profile/performance_lab_screen.dart',
        'lib/screens/profile/challenge_control_center_screen.dart',
        'lib/widgets/wellness/wellness_dashboard_section.dart',
        'lib/widgets/personal_bests/personal_bests_progression_hub.dart',
        'lib/screens/athletics_leaderboard_screen.dart',
      ];
      for (final path in rails) {
        final content = read(path);
        expect(
          content,
          contains('constraints.maxWidth < 360'),
          reason: 'Missing <360px LayoutBuilder reflow guard in $path',
        );
      }

      // Optional width param on podium card (default 220, null when stacked).
      expect(
        read('lib/widgets/leaderboard/athletics_leaderboard_card.dart'),
        contains('this.width = 220'),
      );
    },
  );
}
