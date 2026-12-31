import 'dart:io';
import 'dart:ui' show CheckedState, Tristate;

import 'package:athletics_app/models/shop_browsing.dart';
import 'package:athletics_app/widgets/cyra/cyra_focusable_tap.dart';
import 'package:athletics_app/widgets/cyra/cyra_selector_group.dart';
import 'package:athletics_app/widgets/game_mode/shop/shop_navigation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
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
                r'\b(isSelected|isSel|isSubSel|selected|isActive|currentIndex|selectedIndex|isChosen|isCurrent)\b|color\s*:\s*!?(?:_isYearly|_isWorkoutPlanned)\b|_currentTitle\s*==|(?<!semanticLabel:\n)\b(?:color|border)\s*:[^\n]*_selected\w+\s*==',
              ).hasMatch(
                block.replaceAll(RegExp(r'semanticLabel\s*:[^,]+,'), ''),
              )) {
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

  test(
    'no raw Semantics combines button: true with inMutuallyExclusiveGroup: true',
    () {
      final conflicts = <String>[];
      final semanticsStart = RegExp(r'\bSemantics\s*\(');
      final buttonTrue = RegExp(r'\bbutton\s*:\s*true\b');

      for (final entity in Directory('lib').listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final path = entity.path.replaceAll('\\', '/');
        final text = entity.readAsStringSync();
        for (final m in semanticsStart.allMatches(text)) {
          final start = m.start;
          var depth = 0;
          var headerEnd = start;
          for (var i = start; i < text.length; i++) {
            final ch = text[i];
            if (ch == '(') {
              depth++;
            } else if (ch == ')') {
              depth--;
              if (depth == 0) {
                headerEnd = i + 1;
                break;
              }
            } else if (depth == 1 &&
                i + 6 <= text.length &&
                text.substring(i, i + 6) == 'child:') {
              headerEnd = i;
              break;
            }
          }
          final block = text.substring(start, headerEnd);
          if (block.contains('inMutuallyExclusiveGroup: true') &&
              buttonTrue.hasMatch(block)) {
            final line = '\n'.allMatches(text.substring(0, start)).length + 1;
            conflicts.add('$path:$line');
          }
        }
      }

      expect(
        conflicts,
        isEmpty,
        reason:
            'Raw Semantics(button: true, inMutuallyExclusiveGroup: true) '
            'conflicts found:\n${conflicts.join('\n')}',
      );
    },
  );

  test(
    'every inMutuallyExclusiveGroup and SemanticsRole.tab control sits in a group role',
    () {
      const crossFileHelpers = <String, String>{
        'lib/widgets/game_mode/shop/shop_cards.dart':
            'lib/screens/game_mode/equipment_shop_screen.dart',
      };
      final missingGroup = <String>[];
      final tabsMissingTabBar = <String>[];
      final tabsMissingMutuallyExclusive = <String>[];
      final tabRolePattern = RegExp(r'SemanticsRole\.tab\b');
      final partOfPattern = RegExp(r"part of\s+'([^']+)'\s*;");

      String effectiveSource(File file, String text) {
        final path = file.path.replaceAll('\\', '/');
        final helperTarget = crossFileHelpers[path];
        if (helperTarget != null) {
          return '$text\n${File(helperTarget).readAsStringSync()}';
        }
        final partMatch = partOfPattern.firstMatch(text);
        if (partMatch != null) {
          final parentFile = File('${file.parent.path}/${partMatch.group(1)!}');
          if (parentFile.existsSync()) {
            return '$text\n${parentFile.readAsStringSync()}';
          }
        }
        return text;
      }

      for (final entity in Directory('lib').listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final path = entity.path.replaceAll('\\', '/');
        if (path == 'lib/widgets/cyra/cyra_focusable_tap.dart') continue;

        final text = entity.readAsStringSync();
        final source = effectiveSource(entity, text);
        final hasGroup =
            source.contains('SemanticsRole.radioGroup') ||
            source.contains('SemanticsRole.tabBar') ||
            source.contains('CyraSelectorGroup.radio') ||
            source.contains('CyraSelectorGroup.tabBar') ||
            source.contains('SliverCyraSelectorGroup.radio') ||
            source.contains('SliverCyraSelectorGroup.tabBar');

        if (text.contains('inMutuallyExclusiveGroup: true') && !hasGroup) {
          missingGroup.add(path);
        }

        if (tabRolePattern.hasMatch(text)) {
          if (!source.contains('SemanticsRole.tabBar') &&
              !source.contains('CyraSelectorGroup.tabBar') &&
              !source.contains('SliverCyraSelectorGroup.tabBar')) {
            tabsMissingTabBar.add(path);
          }
          for (final m in tabRolePattern.allMatches(text)) {
            final start = (m.start - 180).clamp(0, text.length);
            final end = (m.end + 260).clamp(0, text.length);
            final window = text.substring(start, end);
            if (!window.contains('inMutuallyExclusiveGroup: true')) {
              final line =
                  '\n'.allMatches(text.substring(0, m.start)).length + 1;
              tabsMissingMutuallyExclusive.add('$path:$line');
            }
          }
        }
      }

      expect(
        missingGroup,
        isEmpty,
        reason:
            'Files with inMutuallyExclusiveGroup: true missing SemanticsRole.radioGroup '
            'or SemanticsRole.tabBar:\n${missingGroup.join('\n')}',
      );
      expect(
        tabsMissingTabBar,
        isEmpty,
        reason:
            'Files with SemanticsRole.tab missing SemanticsRole.tabBar:\n'
            '${tabsMissingTabBar.join('\n')}',
      );
      expect(
        tabsMissingMutuallyExclusive,
        isEmpty,
        reason:
            'SemanticsRole.tab controls missing inMutuallyExclusiveGroup: true:\n'
            '${tabsMissingMutuallyExclusive.join('\n')}',
      );
    },
  );

  testWidgets(
    'SliverSemantics radioGroup wraps SliverGrid items cleanly in CustomScrollView',
    (tester) async {
      final handle = tester.ensureSemantics();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CustomScrollView(
              slivers: <Widget>[
                SliverSemantics(
                  role: SemanticsRole.radioGroup,
                  container: true,
                  explicitChildNodes: true,
                  sliver: SliverGrid(
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                        ),
                    delegate: SliverChildListDelegate(<Widget>[
                      CyraFocusableTap(
                        selected: true,
                        inMutuallyExclusiveGroup: true,
                        excludeSemantics: true,
                        semanticLabel: 'Item A',
                        onTap: () {},
                        child: const Text('A'),
                      ),
                      CyraFocusableTap(
                        selected: false,
                        inMutuallyExclusiveGroup: true,
                        excludeSemantics: true,
                        semanticLabel: 'Item B',
                        onTap: () {},
                        child: const Text('B'),
                      ),
                    ]),
                  ),
                ),
              ],
            ),
          ),
        ),
      );

      await tester.pump();
      expect(tester.takeException(), isNull);

      final itemANode = tester.getSemantics(find.bySemanticsLabel('Item A'));
      var hasRadioGroupAncestor = false;
      var cursor = itemANode.parent;
      while (cursor != null) {
        if (cursor.getSemanticsData().role == SemanticsRole.radioGroup) {
          hasRadioGroupAncestor = true;
          break;
        }
        cursor = cursor.parent;
      }
      expect(
        hasRadioGroupAncestor,
        isTrue,
        reason: 'Expected an ancestor node with SemanticsRole.radioGroup',
      );
      expect(
        itemANode.getSemanticsData().flagsCollection.isInMutuallyExclusiveGroup,
        isTrue,
      );
      expect(
        itemANode.getSemanticsData().flagsCollection.isSelected,
        Tristate.isTrue,
      );

      handle.dispose();
    },
  );

  testWidgets(
    'Semantics tabBar wraps mutually exclusive CyraFocusableTap tabs cleanly',
    (tester) async {
      final handle = tester.ensureSemantics();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Semantics(
              role: SemanticsRole.tabBar,
              container: true,
              explicitChildNodes: true,
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: CyraFocusableTap(
                      useMaterialInk: true,
                      expand: true,
                      semanticRole: SemanticsRole.tab,
                      inMutuallyExclusiveGroup: true,
                      selected: true,
                      excludeSemantics: true,
                      semanticLabel: 'Climate Tab',
                      onTap: () {},
                      child: const Text('Climate'),
                    ),
                  ),
                  Expanded(
                    child: CyraFocusableTap(
                      useMaterialInk: true,
                      expand: true,
                      semanticRole: SemanticsRole.tab,
                      inMutuallyExclusiveGroup: true,
                      selected: false,
                      excludeSemantics: true,
                      semanticLabel: 'Carb Tab',
                      onTap: () {},
                      child: const Text('Carb'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      await tester.pump();
      expect(tester.takeException(), isNull);

      final tabNode = tester.getSemantics(find.bySemanticsLabel('Climate Tab'));
      final tabData = tabNode.getSemanticsData();
      expect(tabNode.parent?.getSemanticsData().role, SemanticsRole.tabBar);
      expect(tabData.role, SemanticsRole.tab);
      expect(tabData.flagsCollection.isInMutuallyExclusiveGroup, isTrue);
      expect(tabData.flagsCollection.isSelected, Tristate.isTrue);

      handle.dispose();
    },
  );

  testWidgets(
    'CyraSelectorGroup.radio and .tabBar propagate group & item semantics automatically',
    (tester) async {
      final handle = tester.ensureSemantics();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                CyraSelectorGroup.radio(
                  semanticLabel: 'Mode Group',
                  child: Row(
                    children: [
                      CyraFocusableTap(
                        selected: true,
                        excludeSemantics: true,
                        semanticLabel: 'Mode A',
                        onTap: () {},
                        child: const Text('A'),
                      ),
                      CyraFocusableTap(
                        selected: false,
                        excludeSemantics: true,
                        semanticLabel: 'Mode B',
                        onTap: () {},
                        child: const Text('B'),
                      ),
                    ],
                  ),
                ),
                CyraSelectorGroup.tabBar(
                  semanticLabel: 'View Tabs',
                  child: Row(
                    children: [
                      CyraFocusableTap(
                        selected: true,
                        excludeSemantics: true,
                        semanticLabel: 'Tab One',
                        onTap: () {},
                        child: const Text('One'),
                      ),
                      CyraFocusableTap(
                        selected: false,
                        excludeSemantics: true,
                        semanticLabel: 'Tab Two',
                        onTap: () {},
                        child: const Text('Two'),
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
      expect(tester.takeException(), isNull);

      final radioNode = tester.getSemantics(find.bySemanticsLabel('Mode A'));
      final radioData = radioNode.getSemanticsData();
      expect(
        radioNode.parent?.getSemanticsData().role,
        SemanticsRole.radioGroup,
      );
      expect(radioData.flagsCollection.isInMutuallyExclusiveGroup, isTrue);
      expect(radioData.flagsCollection.isChecked, CheckedState.isTrue);
      expect(radioData.flagsCollection.isButton, isFalse);

      final tabNode = tester.getSemantics(find.bySemanticsLabel('Tab One'));
      final tabData = tabNode.getSemanticsData();
      expect(tabNode.parent?.getSemanticsData().role, SemanticsRole.tabBar);
      expect(tabData.role, SemanticsRole.tab);
      expect(tabData.flagsCollection.isInMutuallyExclusiveGroup, isTrue);
      expect(tabData.flagsCollection.isSelected, Tristate.isTrue);
      expect(tabData.flagsCollection.isButton, isFalse);

      handle.dispose();
    },
  );

  testWidgets(
    'ShopToolbar isolates boolean filter chips from category radioGroup (071e1b83)',
    (tester) async {
      final handle = tester.ensureSemantics();
      final controller = TextEditingController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ShopToolbar(
              controller: controller,
              sort: ShopSort.recommended,
              onSortChanged: (_) {},
              onlyAffordable: true,
              onAffordableToggled: (_) {},
              onlyOwned: false,
              onOwnedToggled: (_) {},
              onlyWishlist: false,
              onWishlistToggled: (_) {},
              categories: const ['shoes', 'apparel'],
              activeCategory: 'shoes',
              onCategorySelected: (_) {},
              resultCount: 12,
            ),
          ),
        ),
      );
      await tester.pump();

      final affordableNode = tester.getSemantics(
        find.bySemanticsLabel('Affordable'),
      );
      final affordableData = affordableNode.getSemanticsData();
      expect(
        affordableData.flagsCollection.isInMutuallyExclusiveGroup,
        isFalse,
      );
      expect(affordableData.flagsCollection.isToggled, Tristate.isTrue);

      final shoesNode = tester.getSemantics(find.bySemanticsLabel('shoes'));
      final shoesData = shoesNode.getSemanticsData();
      expect(
        shoesNode.parent?.getSemanticsData().role,
        SemanticsRole.radioGroup,
      );
      expect(shoesData.flagsCollection.isInMutuallyExclusiveGroup, isTrue);
      expect(shoesData.flagsCollection.isChecked, CheckedState.isTrue);
      expect(shoesData.flagsCollection.isButton, isFalse);

      final allNode = tester.getSemantics(find.bySemanticsLabel('All'));
      expect(
        allNode.getSemanticsData().flagsCollection.isChecked,
        CheckedState.isFalse,
      );

      handle.dispose();
    },
  );

  test(
    'all CyraFocusableTap(selected: ...) files declare group semantics or reasoned allowlist (071e1b83)',
    () {
      const allowlist = <String, String>{
        'lib/screens/main_shell.dart':
            'Bottom nav shell items with nav semantics',
        'lib/screens/training/ai_coach_chat_screen.dart':
            'Standalone chat prompt toggle',
        'lib/screens/training/live_gym_workout_screen.dart':
            'Standalone set/exercise toggle',
        'lib/screens/training/race_predictor_screen.dart':
            'Legacy selector wrapper',
        'lib/screens/training/training_plan_insights_part.dart':
            'Part file inheriting group from training_plan_screen.dart',
        'lib/screens/training/training_session_detail_screen.dart':
            'Standalone card selection state',
        'lib/screens/setup/welcome_onboarding_screen.dart':
            'Multi-select onboarding choices',
        'lib/screens/game_mode/physio_rehab_screen.dart':
            '2D spatial anatomy/rehab pins',
        'lib/screens/profile/user_context_screen.dart':
            'Multi-select context toggle chips',
        'lib/screens/nutrition/race_fueling_strategy_screen.dart':
            'Multi-select fueling toggle chips',
        'lib/widgets/game_mode/shop/shop_cards.dart':
            'Individual catalog card selection state',
        'lib/widgets/effects/spatial_3d_cardio_matrix.dart':
            '3D spatial interactive pins',
        'lib/widgets/effects/spatial_3d_exploded_shoe.dart':
            '3D spatial interactive pins',
        'lib/widgets/effects/spatial_3d_hurdle_kinematics.dart':
            '3D spatial interactive pins',
        'lib/widgets/effects/spatial_3d_jump_trajectory.dart':
            '3D spatial interactive pins',
        'lib/widgets/effects/spatial_3d_relay_exchange.dart':
            '3D spatial interactive pins',
        'lib/widgets/talent/talent_node_card.dart':
            '2D spatial talent tree node',
      };
      const remediatedFiles = <String>[
        'lib/widgets/social/gym_workout_story_share_modal.dart',
        'lib/screens/training/activity_recording_screen.dart',
        'lib/widgets/game_mode/shop/shop_navigation.dart',
        'lib/screens/training/training_plan_screen.dart',
      ];
      for (final p in remediatedFiles) {
        expect(
          allowlist.containsKey(p),
          isFalse,
          reason: '$p must not be allowlisted',
        );
        expect(
          File(p).readAsStringSync(),
          contains('CyraSelectorGroup.radio('),
          reason:
              '$p must wrap single-select controls in CyraSelectorGroup.radio',
        );
      }

      final offenders = <String>[];
      final selectedPattern = RegExp(r'\bselected\s*:');
      for (final entity in Directory('lib').listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final normalized = entity.path.replaceAll('\\', '/');
        final text = entity.readAsStringSync();
        if (!text.contains('CyraFocusableTap(') ||
            !selectedPattern.hasMatch(text)) {
          continue;
        }
        final hasGroup =
            text.contains('CyraSelectorGroup') ||
            text.contains('SliverCyraSelectorGroup') ||
            text.contains('SemanticsRole.radioGroup') ||
            text.contains('SemanticsRole.tabBar');
        if (!hasGroup && !allowlist.containsKey(normalized)) {
          offenders.add(normalized);
        }
      }
      expect(
        offenders,
        isEmpty,
        reason:
            'Ungrouped CyraFocusableTap(selected: ...) files found: $offenders',
      );
    },
  );

  test(
    'Batch 944 wraps all 11 selector groups in CyraSelectorGroup (160dcd7e)',
    () {
      const radioFiles = <String, int>{
        'lib/widgets/premium/pro_paywall_sheet.dart': 1,
        'lib/screens/wellness/gym_anatomy/gym_strength_section_part.dart': 2,
        'lib/screens/wellness/gym_anatomy_atlas_screen.dart': 3,
        'lib/screens/game_mode/decathlon_hub_screen.dart': 1,
        'lib/widgets/social/gym_workout_story_share_modal.dart': 1,
        'lib/widgets/effects/spatial_3d_javelin_aero.dart': 1,
      };
      for (final entry in radioFiles.entries) {
        final src = File(entry.key).readAsStringSync();
        expect(
          'CyraSelectorGroup.radio('.allMatches(src).length,
          greaterThanOrEqualTo(entry.value),
          reason:
              '${entry.key} must wrap ${entry.value} radio selector group(s)',
        );
      }

      for (final tabFile in const <String>[
        'lib/screens/game_mode/diamond_league_screen.dart',
        'lib/screens/game_mode/shoe_lab_screen.dart',
      ]) {
        expect(
          File(tabFile).readAsStringSync(),
          contains('CyraSelectorGroup.tabBar('),
          reason:
              '$tabFile must wrap segmented tabs in CyraSelectorGroup.tabBar',
        );
      }
    },
  );
}
