import 'dart:io';

import 'package:athletics_app/widgets/game_mode/shop/shop_navigation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'ShopEmptyState exposes liveRegion on empty text while keeping reset button separate',
    (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: ShopEmptyState(onReset: () {})),
        ),
      );
      await tester.pump();

      final textData = tester
          .getSemantics(find.text('Tomuhle filtru nic neodpovídá'))
          .getSemanticsData();
      expect(textData.flagsCollection.isLiveRegion, isTrue);

      final btnData = tester
          .getSemantics(find.text('Zrušit filtry'))
          .getSemanticsData();
      expect(btnData.flagsCollection.isButton, isTrue);
      expect(btnData.flagsCollection.isLiveRegion, isFalse);

      handle.dispose();
    },
  );

  test(
    'all 10 Batch 623 dynamic status sites declare Semantics(liveRegion: true)',
    () {
      const sites = <String>[
        'lib/main.dart',
        'lib/screens/profile_screen.dart',
        'lib/screens/wellness/scientific_labs_screen.dart',
        'lib/screens/training/training_log_screen.dart',
        'lib/screens/command_deck_screen.dart',
        'lib/widgets/game_mode/shop/shop_navigation.dart',
        'lib/screens/wellness/gym_anatomy/gym_strength_section_part.dart',
        'lib/screens/training/aero_wind_radar_screen.dart',
        'lib/widgets/training/best_efforts_medal_grid.dart',
        'lib/screens/game_mode/training_screen.dart',
      ];
      for (final path in sites) {
        expect(
          File(path).readAsStringSync(),
          contains('liveRegion: true'),
          reason: '$path missing liveRegion: true',
        );
      }
    },
  );
}
