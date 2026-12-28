import 'dart:io';

import 'package:athletics_app/widgets/cyra/cyra_focusable_tap.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const focusRingColor = Color(0xFF1476FF);

  testWidgets(
    'CyraFocusableTap renders foreground #1476FF border and white halo on Tab over blue-selected opaque pill',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: CyraFocusableTap(
                useMaterialInk: true,
                selected: true,
                borderRadius: BorderRadius.circular(10),
                onTap: () {},
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF007AFF),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Text(
                    'Selected Pill',
                    style: TextStyle(color: Colors.white),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();

      final focusBoxes = tester
          .widgetList<DecoratedBox>(find.byType(DecoratedBox))
          .where((box) => box.position == DecorationPosition.foreground)
          .toList();

      expect(focusBoxes, isNotEmpty);
      final decoration = focusBoxes.first.decoration as BoxDecoration;
      final border = decoration.border as Border;
      expect(border.top.color, focusRingColor);
      expect(border.top.width, 2.0);
      expect(decoration.boxShadow, isNotNull);
      expect(decoration.boxShadow!.first.color, Colors.white);
      expect(decoration.boxShadow!.first.spreadRadius, 1.5);
    },
  );

  testWidgets(
    'CyraFocusableTap renders foreground ShapeDecoration with CircleBorder and white halo on Tab',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: CyraFocusableTap(
                useMaterialInk: true,
                customBorder: const CircleBorder(),
                onTap: () {},
                child: Container(
                  width: 48,
                  height: 48,
                  decoration: const BoxDecoration(
                    color: Color(0xFF1C1C1E),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.play_arrow, color: Colors.white),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();

      final focusBoxes = tester
          .widgetList<DecoratedBox>(find.byType(DecoratedBox))
          .where((box) => box.position == DecorationPosition.foreground)
          .toList();

      expect(focusBoxes, isNotEmpty);
      final decoration = focusBoxes.first.decoration as ShapeDecoration;
      expect(decoration.shape, isA<CircleBorder>());
      final shape = decoration.shape as CircleBorder;
      expect(shape.side.color, focusRingColor);
      expect(shape.side.width, 2.0);
      expect(decoration.shadows, isNotNull);
      expect(decoration.shadows!.first.color, Colors.white);
      expect(decoration.shadows!.first.spreadRadius, 1.5);
    },
  );

  test('All Batch 738A–738C migrated files use CyraFocusableTap', () {
    const migratedFiles = <String>[
      // Batch 738A (7 3D InkWell files)
      'lib/widgets/effects/spatial_3d_cardio_matrix.dart',
      'lib/widgets/effects/spatial_3d_discus_vortex.dart',
      'lib/widgets/effects/spatial_3d_exploded_shoe.dart',
      'lib/widgets/effects/spatial_3d_jump_trajectory.dart',
      'lib/widgets/effects/spatial_3d_pole_vault_mechanics.dart',
      'lib/widgets/effects/spatial_3d_stadium_track.dart',
      'lib/widgets/effects/spatial_3d_trophy_showcase.dart',
      // Batch 738B (10 core opaque InkWell files)
      'lib/screens/command_deck/unified_command_center_hub.dart',
      'lib/screens/game_mode/rhythm_runner_screen.dart',
      'lib/screens/main_shell.dart',
      'lib/screens/map/widgets/route_itinerary_sheet.dart',
      'lib/screens/nutrition/nutrition_tips_screen.dart',
      'lib/screens/profile/user_context_screen.dart',
      'lib/screens/training/ai_coach_chat_screen.dart',
      'lib/widgets/personal_bests/personal_bests_progression_hub.dart',
      'lib/widgets/profile/profile_equipment_section.dart',
      'lib/widgets/profile/profile_zones_section.dart',
      // Batch 738C (4 additional files; route_itinerary_sheet.dart listed above)
      'lib/screens/nutrition/add_food_screen.dart',
      'lib/screens/map/mapy_route_planner_screen.dart',
      'lib/screens/training/training_plan_screen.dart',
      'lib/screens/profile/athlete_holographic_trophy_screen.dart',
    ];

    for (final path in migratedFiles) {
      final file = File(path);
      expect(file.existsSync(), isTrue, reason: 'Missing file: $path');
      final content = file.readAsStringSync();
      expect(
        content.contains('CyraFocusableTap'),
        isTrue,
        reason: 'Expected CyraFocusableTap in $path',
      );
    }
  });
}
