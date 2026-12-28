import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'ConstrainedBox(minHeight) button expands cleanly at 200% text scale on 320px width',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 640),
              textScaler: TextScaler.linear(2.0),
            ),
            child: Scaffold(
              body: Padding(
                padding: const EdgeInsets.all(16),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minWidth: double.infinity,
                    minHeight: 48,
                  ),
                  child: ElevatedButton.icon(
                    onPressed: () {},
                    icon: const Icon(Icons.flash_on),
                    label: const Text('Launch Ghost Runner Pacing Mode'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final size = tester.getSize(find.byType(ElevatedButton));
      expect(size.height, greaterThan(48.0));
    },
  );

  test(
    'Batch 741A converts 8 fixed-height buttons and 3 search bars to minHeight constraints',
    () {
      String read(String path) => File(path).readAsStringSync();

      expect(
        read('lib/screens/training/race_predictor_screen.dart'),
        contains('minHeight: 48'),
      );
      expect(
        read('lib/screens/wellness/gym_anatomy/gym_strength_section_part.dart'),
        contains('minHeight: 50'),
      );
      expect(
        read('lib/screens/social/athlete_qr_scanner_screen.dart'),
        contains('minHeight: 48'),
      );
      final gymModal = read(
        'lib/widgets/social/gym_workout_story_share_modal.dart',
      );
      expect(
        RegExp(r'minHeight:\s*50\b').allMatches(gymModal).length,
        greaterThanOrEqualTo(2),
      );
      expect(
        read('lib/screens/game_mode/diamond_league_screen.dart'),
        contains('minHeight: 48'),
      );
      expect(
        read('lib/screens/game_mode/shoe_lab_screen.dart'),
        contains('minHeight: 52'),
      );
      expect(
        read('lib/widgets/game/stadium_guide_dialog.dart'),
        contains('minHeight: 46'),
      );
      expect(
        read('lib/screens/command_deck_screen.dart'),
        contains('minHeight: 46'),
      );
      expect(
        read('lib/widgets/profile/profile_equipment_section.dart'),
        contains('minHeight: 44'),
      );
      expect(
        read('lib/widgets/social/athlete_connections_sheet.dart'),
        contains('minHeight: 44'),
      );
    },
  );

  test('No BoxFit.scaleDown wrappers remain anywhere under lib/', () {
    final hits = <String>[];
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final lines = entity.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (lines[i].contains('BoxFit.scaleDown')) {
          hits.add('${entity.path}:${i + 1}');
        }
      }
    }
    expect(
      hits,
      isEmpty,
      reason: 'Remaining BoxFit.scaleDown wrappers:\n${hits.join('\n')}',
    );
  });
}
