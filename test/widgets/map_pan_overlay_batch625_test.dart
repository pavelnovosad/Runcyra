import 'dart:io';

import 'package:athletics_app/widgets/common/map_directional_pan_overlay.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'MapDirectionalPanOverlay toggles between collapsed and 4-way pad',
    (tester) async {
      final controller = MapController();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MapDirectionalPanOverlay(mapController: controller),
          ),
        ),
      );

      expect(find.byTooltip('Pan map'), findsOneWidget);
      expect(find.byTooltip('Pan north'), findsNothing);

      final handle = tester.ensureSemantics();
      try {
        final data = tester
            .getSemantics(find.byType(IconButton))
            .getSemanticsData();
        expect(data.tooltip, 'Pan map');
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      } finally {
        handle.dispose();
      }

      await tester.tap(find.byTooltip('Pan map'));
      await tester.pump();

      expect(find.byTooltip('Pan north'), findsOneWidget);
      expect(find.byTooltip('Pan south'), findsOneWidget);
      expect(find.byTooltip('Pan east'), findsOneWidget);
      expect(find.byTooltip('Pan west'), findsOneWidget);

      await tester.tap(find.byTooltip('Close pan controls'));
      await tester.pump();
      expect(find.byTooltip('Pan map'), findsOneWidget);
    },
  );

  test(
    'all 9 interactive maps wire MapDirectionalPanOverlay and 3 center-select actions',
    () {
      const maps = <String>[
        'lib/screens/training/live_spectator_screen.dart',
        'lib/screens/training/add_edit_training_session_screen.dart',
        'lib/screens/training/training_session_detail_screen.dart',
        'lib/screens/training/activity_recording_screen.dart',
        'lib/screens/map/map_screen.dart',
        'lib/screens/map/mapy_route_planner_screen.dart',
        'lib/widgets/privacy/privacy_zone_settings_sheet.dart',
        'lib/widgets/training/best_efforts_section.dart',
        'lib/widgets/training/matched_run_ghost_slider.dart',
      ];
      for (final path in maps) {
        expect(
          File(path).readAsStringSync(),
          contains('MapDirectionalPanOverlay('),
          reason: '$path missing MapDirectionalPanOverlay',
        );
      }

      expect(
        File('lib/screens/map/map_screen.dart').readAsStringSync(),
        contains("'Inspect territory at center'"),
      );
      expect(
        File(
          'lib/screens/map/mapy_route_planner_screen.dart',
        ).readAsStringSync(),
        contains("'Set waypoint at map center'"),
      );
      expect(
        File(
          'lib/widgets/privacy/privacy_zone_settings_sheet.dart',
        ).readAsStringSync(),
        contains("'Set privacy zone at map center'"),
      );
    },
  );
}
