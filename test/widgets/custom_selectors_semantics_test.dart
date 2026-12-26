import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:athletics_app/widgets/cyra/cyra_focusable_tap.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'CyraFocusableTap exposes mutually exclusive selected states cleanly',
    (tester) async {
      final handle = tester.ensureSemantics();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Row(
              children: <Widget>[
                CyraFocusableTap(
                  selected: true,
                  inMutuallyExclusiveGroup: true,
                  excludeSemantics: true,
                  semanticLabel: 'Day option',
                  onTap: () {},
                  child: const Text('Day'),
                ),
                CyraFocusableTap(
                  selected: false,
                  inMutuallyExclusiveGroup: true,
                  excludeSemantics: true,
                  semanticLabel: 'Week option',
                  onTap: () {},
                  child: const Text('Week'),
                ),
              ],
            ),
          ),
        ),
      );

      await tester.pump();
      expect(tester.takeException(), isNull);

      final dayData = tester
          .getSemantics(find.bySemanticsLabel('Day option'))
          .getSemanticsData();
      final weekData = tester
          .getSemantics(find.bySemanticsLabel('Week option'))
          .getSemanticsData();

      expect(dayData.flagsCollection.isInMutuallyExclusiveGroup, isTrue);
      expect(dayData.flagsCollection.isSelected, Tristate.isTrue);
      expect(weekData.flagsCollection.isInMutuallyExclusiveGroup, isTrue);
      expect(weekData.flagsCollection.isSelected, Tristate.isFalse);

      handle.dispose();
    },
  );

  test(
    'custom CyraFocusableTap and InkWell selectors in lib/ declare selected state',
    () {
      final selectionVar = RegExp(
        r'\b(isSelected|selected|active|isActive|isCurrent|isChosen)\b',
      );
      final missing = <String>[];
      const alreadyWrappedOuter = <String>{
        'lib/screens/training/training_shell.dart',
        'lib/widgets/game_mode/shop/shop_navigation.dart',
        'lib/widgets/lab/gene_card.dart',
        'lib/widgets/cyra/cyra_focusable_tap.dart',
      };

      for (final entity in Directory('lib').listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final path = entity.path.replaceAll('\\', '/');
        if (alreadyWrappedOuter.contains(path)) continue;
        final lines = entity.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          final line = lines[i];
          final isCyra = line.contains('CyraFocusableTap(');
          final isInk = line.contains('InkWell(');
          if (!isCyra && !isInk) continue;
          // Exclude the gear picker button (not a selection-state chip).
          if (path == 'lib/screens/training/activity_recording_screen.dart' &&
              lines
                  .sublist(i, (i + 12).clamp(0, lines.length))
                  .join('\n')
                  .contains('_showGearPickerSheet')) {
            continue;
          }
          // Skip CyraFocusableTap with non-selection semanticLabel containing "active".
          final block = lines
              .sublist(i, (i + 18).clamp(0, lines.length))
              .join('\n');
          final prev = lines
              .sublist((i - 6).clamp(0, lines.length), i + 1)
              .join('\n');
          final hasSelected =
              block.contains('selected:') || prev.contains('selected:');
          if (hasSelected) continue;
          if (isCyra &&
              RegExp(
                r'\b(isSelected|selected|isActive|currentIndex|selectedIndex|isChosen|isCurrent)\b',
              ).hasMatch(block)) {
            missing.add('$path:${i + 1} (CyraFocusableTap)');
          } else if (isInk && selectionVar.hasMatch(block)) {
            // Only flag true InkWell selector sites (not generic links mentioning "active").
            if (RegExp(
              r'\b(isSelected|selected|isActive|isCurrent|isChosen)\b',
            ).hasMatch(block)) {
              missing.add('$path:${i + 1} (InkWell)');
            }
          }
        }
      }

      expect(
        missing,
        isEmpty,
        reason:
            'Custom selectors missing selected semantics:\n${missing.join('\n')}',
      );
    },
  );
}
