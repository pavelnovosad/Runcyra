import 'dart:io';

import 'package:athletics_app/theme/app_theme.dart';
import 'package:athletics_app/widgets/common/accessible_timing_gauge.dart';
import 'package:athletics_app/widgets/common/minigame_timing_controller.dart';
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

  testWidgets(
    'AccessibleTimingGauge feedback expands cleanly at 200% text scale on 320px width',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = MinigameTimingController(
        vsync: tester,
        baseDuration: const Duration(milliseconds: 1200),
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 640),
              textScaler: TextScaler.linear(2.0),
            ),
            child: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: AccessibleTimingGauge(
                  controller: controller,
                  semanticLabel: 'Release timing',
                  feedbackText:
                      'Perfect release window achieved on final stride',
                  feedbackColor: AppTheme.accessibleGreen,
                  showModeSelector: false,
                  painterBuilder: (_) => const _EmptyGaugePainter(),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.pump();
      expect(tester.takeException(), isNull);
      final textSize = tester.getSize(
        find.text('Perfect release window achieved on final stride'),
      );
      expect(textSize.height, greaterThan(36.0));
    },
  );

  test(
    'Batch 777B converts all remaining 26 fixed-height sites to minHeight/intrinsic layouts',
    () {
      String read(String path) => File(path).readAsStringSync();

      for (final (path, needle) in const <(String, String)>[
        ('lib/screens/game_mode/season_end_screen.dart', 'minHeight: 52'),
        ('lib/widgets/common/accessible_timing_gauge.dart', 'minHeight: 36'),
        (
          'lib/widgets/game_mode/shop/shop_navigation.dart',
          'SingleChildScrollView(',
        ),
        (
          'lib/screens/training/tactical_race_pacing_screen.dart',
          'minHeight: 44',
        ),
        (
          'lib/widgets/personal_bests/personal_bests_progression_hub.dart',
          'minHeight: 42',
        ),
        (
          'lib/widgets/training/workout_ingestion_picker_sheet.dart',
          'minHeight: 38',
        ),
        ('lib/screens/nutrition/recipe_hub_screen.dart', 'minHeight: 32'),
        ('lib/widgets/live/live_telemetry_hud.dart', 'minHeight: 32'),
        (
          'lib/screens/training/add_edit_training_session_screen.dart',
          'minHeight: 36',
        ),
        (
          'lib/screens/training/add_edit_training_session_screen.dart',
          'minHeight: 34',
        ),
        ('lib/widgets/game_mode/shop/shop_panels.dart', 'minHeight: 50'),
        ('lib/widgets/talent/talent_detail_panel.dart', 'minHeight: 46'),
        ('lib/widgets/talent/talent_hud.dart', 'minHeight: 40'),
        ('lib/screens/game_mode/race_result_screen.dart', 'minHeight: 52'),
        ('lib/screens/gamification/cyra_arena_screen.dart', 'minHeight: 48'),
        (
          'lib/screens/training/supercompensation_taper_screen.dart',
          'minHeight: 50',
        ),
        ('lib/screens/social/weekly_aura_share_screen.dart', 'minHeight: 40'),
        ('lib/screens/unity_world_screen.dart', 'minHeight: 42'),
        ('lib/screens/training/live_spectator_screen.dart', 'minHeight: 54'),
        ('lib/widgets/talent/talent_loadout_bar.dart', 'minHeight: 58'),
        ('lib/widgets/game_mode/shop/shop_loadout_sheet.dart', 'minHeight: 46'),
        ('lib/widgets/analytics/live_fueling_widget.dart', 'minHeight: 24'),
        ('lib/widgets/zone_visualizer.dart', 'minHeight: 32'),
        ('lib/screens/game_mode/decathlon_hub_screen.dart', 'minHeight: 32'),
        ('lib/widgets/effects/spatial_3d_stadium_track.dart', 'minHeight: 30'),
      ]) {
        expect(read(path), contains(needle), reason: '$path missing $needle');
      }
      expect(
        read('lib/widgets/game_mode/shop/shop_panels.dart'),
        matches(
          RegExp(
            r'MediaQuery\.textScalerOf\(context\)\.scale\(1\)\s*>\s*1\.3\s*\?\s*2\s*:\s*1',
          ),
        ),
      );
    },
  );

  test(
    'LiveTrainingBar and RouteItinerarySheet carousels replace fixed heights with scale-aware layouts (a5dc9662)',
    () {
      final liveBar = File(
        'lib/widgets/live/live_training_bar.dart',
      ).readAsStringSync();
      expect(liveBar, isNot(contains('SizedBox(\n            height: 64,')));
      expect(liveBar, contains('minHeight: 64'));
      expect(
        liveBar,
        contains('MediaQuery.textScalerOf(context).scale(1) > 1.3'),
      );
      expect(liveBar, contains('maxLines: 2'));

      final routeSheet = File(
        'lib/screens/map/widgets/route_itinerary_sheet.dart',
      ).readAsStringSync();
      expect(routeSheet, isNot(contains('SizedBox(\n      height: 76,')));
      expect(routeSheet, contains('minHeight: 76'));
      expect(routeSheet, contains('SemanticsRole.radioGroup'));
      expect(
        routeSheet,
        contains('MediaQuery.textScalerOf(context).scale(1) > 1.3'),
      );
    },
  );
}

class _EmptyGaugePainter extends CustomPainter {
  const _EmptyGaugePainter();

  @override
  void paint(Canvas canvas, Size size) {}

  @override
  bool shouldRepaint(covariant _EmptyGaugePainter oldDelegate) => false;
}
