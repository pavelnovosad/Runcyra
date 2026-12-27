import 'dart:io';
import 'dart:ui' show CheckedState, SemanticsRole, Tristate;

import 'package:athletics_app/widgets/cyra/cyra_focusable_tap.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

SemanticsNode? _findNode(
  SemanticsNode node,
  bool Function(SemanticsNode) predicate,
) {
  if (predicate(node)) return node;
  SemanticsNode? hit;
  node.visitChildren((child) {
    hit ??= _findNode(child, predicate);
    return hit == null;
  });
  return hit;
}

void main() {
  testWidgets(
    'CyraFocusableTap suppresses button flag for tab and mutually exclusive radio',
    (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                Semantics(
                  role: SemanticsRole.tabBar,
                  container: true,
                  explicitChildNodes: true,
                  child: Row(
                    children: [
                      CyraFocusableTap(
                        selected: true,
                        inMutuallyExclusiveGroup: true,
                        semanticRole: SemanticsRole.tab,
                        semanticLabel: 'Tab A',
                        onTap: () {},
                        child: const Text('Tab A'),
                      ),
                    ],
                  ),
                ),
                Semantics(
                  role: SemanticsRole.radioGroup,
                  container: true,
                  explicitChildNodes: true,
                  child: Row(
                    children: [
                      CyraFocusableTap(
                        selected: true,
                        inMutuallyExclusiveGroup: true,
                        semanticLabel: 'Option A',
                        onTap: () {},
                        child: const Text('Option A'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();

      final root = tester
          .binding
          .renderViews
          .first
          .owner!
          .semanticsOwner!
          .rootSemanticsNode!;
      final tabNode = _findNode(
        root,
        (n) => n.getSemanticsData().label == 'Tab A',
      );
      expect(tabNode, isNotNull);
      expect(tabNode!.getSemanticsData().role, SemanticsRole.tab);
      expect(tabNode.getSemanticsData().flagsCollection.isButton, isFalse);

      final radioNode = _findNode(
        root,
        (n) => n.getSemanticsData().label == 'Option A',
      );
      expect(radioNode, isNotNull);
      final radioData = radioNode!.getSemanticsData();
      expect(radioData.flagsCollection.isButton, isFalse);
      expect(radioData.flagsCollection.isInMutuallyExclusiveGroup, isTrue);
      expect(radioData.flagsCollection.isChecked, CheckedState.isTrue);
      expect(radioData.flagsCollection.isSelected, Tristate.isTrue);
      handle.dispose();
    },
  );

  test(
    'all 11 Batch 611 selector/tab files declare roles and group semantics',
    () {
      final checks = <String, List<String>>{
        'lib/screens/game_mode/rhythm_runner_screen.dart': [
          'SemanticsRole.radioGroup',
          'checked: isSelected',
          'inMutuallyExclusiveGroup: true',
        ],
        'lib/screens/map/shoewise_route_planner_screen.dart': [
          'SemanticsRole.radioGroup',
          'checked: isSelected',
          'inMutuallyExclusiveGroup: true',
        ],
        'lib/screens/training/training_plan_screen.dart': [
          'SemanticsRole.tabBar',
          'SemanticsRole.tab',
          'inMutuallyExclusiveGroup: true',
        ],
        'lib/screens/wellness/gym_anatomy_academy_part.dart': [
          'SemanticsRole.radioGroup',
          'checked: isSelected',
          'inMutuallyExclusiveGroup: true',
        ],
        'lib/widgets/cyra/juice_metrics.dart': [
          'SemanticsRole.radioGroup',
          'selected: isSelected',
          'inMutuallyExclusiveGroup: true',
        ],
        'lib/widgets/game_mode/shop/shop_cards.dart': [
          'selected: widget.selected',
          'inMutuallyExclusiveGroup: true',
        ],
        'lib/widgets/talent/talent_hud.dart': [
          'SemanticsRole.tabBar',
          'SemanticsRole.tab',
          'inMutuallyExclusiveGroup: true',
        ],
        'lib/widgets/training/pace_and_split_calculator_modal.dart': [
          'SemanticsRole.radioGroup',
          'selected: isSelected',
          'inMutuallyExclusiveGroup: true',
        ],
        'lib/screens/map/mapy_route_planner_screen.dart': [
          'SemanticsRole.radioGroup',
          'checked: isSelected',
          'inMutuallyExclusiveGroup: true',
        ],
        'lib/widgets/social/athlete_connections_sheet.dart': [
          'SemanticsRole.tabBar',
          'SemanticsRole.tab',
        ],
        'lib/widgets/map/territory_sheets.dart': [
          'SemanticsRole.tabBar',
          'SemanticsRole.tab',
        ],
      };

      for (final entry in checks.entries) {
        final text = File(entry.key).readAsStringSync();
        for (final needle in entry.value) {
          expect(
            text,
            contains(needle),
            reason: '${entry.key} missing $needle',
          );
        }
      }

      final connections = File(
        'lib/widgets/social/athlete_connections_sheet.dart',
      ).readAsStringSync();
      final tabMethodStart = connections.indexOf('Widget _buildTabItem');
      final tabMethodSlice = connections.substring(
        tabMethodStart,
        tabMethodStart + 1200,
      );
      expect(tabMethodSlice, isNot(contains('header: true')));
    },
  );
}
