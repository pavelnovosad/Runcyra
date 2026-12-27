import 'dart:io';

import 'package:athletics_app/models/gene_locus.dart';
import 'package:athletics_app/widgets/lab/genome_ring.dart';
import 'package:athletics_app/widgets/spotlight_command_bar.dart';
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
    'GenomeRing preserves button role and tap action when interactive',
    (tester) async {
      final handle = tester.ensureSemantics();
      var selectedCount = 0;
      const loci = <GeneLocus>[
        GeneLocus(
          id: 'vo2',
          symbol: 'VO2',
          title: 'VO2 Max',
          description: 'Aerobic capacity',
          emblem: GeneEmblem.heart,
          color: Colors.cyan,
          rnaCost: 10,
          glycogenCost: 20,
          effectPerLevel: 2,
          effectUnit: '%',
          effectLabel: 'Aerobic boost',
          spliceHeadline: 'Splicing VO2',
          statContribution: <String, int>{'endurance': 1},
          maxLevel: 5,
        ),
        GeneLocus(
          id: 'lac',
          symbol: 'LAC',
          title: 'Lactate',
          description: 'Threshold pace',
          emblem: GeneEmblem.lactatePump,
          color: Colors.orange,
          rnaCost: 10,
          glycogenCost: 20,
          effectPerLevel: 2,
          effectUnit: '%',
          effectLabel: 'Clearance boost',
          spliceHeadline: 'Splicing LAC',
          statContribution: <String, int>{'speed': 1},
          maxLevel: 5,
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 240,
              height: 240,
              child: GenomeRing(
                loci: loci,
                levels: const <String, int>{'vo2': 2, 'lac': 3},
                ambient: const AlwaysStoppedAnimation<double>(0.2),
                selectedId: 'vo2',
                onSelect: (_) => selectedCount++,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final root = tester.getSemantics(find.byType(MaterialApp));
      final ringNode = _findNode(
        root,
        (n) =>
            n.getSemanticsData().label.contains('Mapa genomu') &&
            n.getSemanticsData().flagsCollection.isButton &&
            n.getSemanticsData().hasAction(SemanticsAction.tap),
      );
      expect(ringNode, isNotNull);

      // Tap on the outer locus ring arc (center hole intentionally ignores taps).
      await tester.tapAt(
        tester.getCenter(find.byType(GenomeRing)) + const Offset(0, -85),
      );
      await tester.pump();
      expect(selectedCount, greaterThanOrEqualTo(1));

      handle.dispose();
    },
  );

  testWidgets(
    'SpotlightCommandBar exposes labeled dismiss backdrop and live-region empty state',
    (tester) async {
      final handle = tester.ensureSemantics();
      var closed = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SpotlightCommandBar(
              profile: null,
              onClose: () => closed = true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'zzzxqqq_nomatch_999');
      await tester.pumpAndSettle();

      final root = tester.getSemantics(find.byType(MaterialApp));
      final closeNode = _findNode(
        root,
        (n) =>
            n.getSemanticsData().label.contains('Close') &&
            n.getSemanticsData().flagsCollection.isButton,
      );
      expect(closeNode, isNotNull);

      final emptyLive = _findNode(
        root,
        (n) =>
            n.getSemanticsData().flagsCollection.isLiveRegion &&
            n.getSemanticsData().label.contains('No matching'),
      );
      expect(emptyLive, isNotNull);

      await tester.tapAt(const Offset(10, 10));
      await tester.pump();
      expect(closed, isTrue);

      handle.dispose();
    },
  );

  test('all e9079313 icon-only sites and 16b7bd3c live-region sites are covered', () {
    const iconFiles = <String>[
      'lib/screens/unity_world_screen.dart',
      'lib/screens/news/news_screen.dart',
      'lib/widgets/whoop/habit_impact_analytics_sheet.dart',
      'lib/widgets/whoop/habit_impact_journal_sheet.dart',
      'lib/widgets/profile/profile_zones_section.dart',
      'lib/screens/map/mapy_route_planner_screen.dart',
      'lib/widgets/effects/spatial_3d_jump_trajectory.dart',
      'lib/widgets/effects/spatial_3d_exploded_shoe.dart',
      'lib/widgets/effects/spatial_3d_cardio_matrix.dart',
      'lib/widgets/effects/spatial_3d_stadium_track.dart',
      'lib/widgets/spotlight_command_bar.dart',
      'lib/widgets/lab/genome_ring.dart',
      'lib/screens/profile/performance_lab_screen.dart',
      'lib/widgets/talent/talent_loadout_bar.dart',
    ];
    for (final path in iconFiles) {
      final src = File(path).readAsStringSync();
      expect(
        src.contains('Tooltip(') ||
            src.contains('semanticLabel:') ||
            src.contains('onTap: activate') ||
            (src.contains('button: true') && src.contains('label:')),
        isTrue,
        reason: '$path is missing accessible icon/control naming or role',
      );
    }

    // Verify the exact 2 previously-unlabeled InkWell icon buttons (Batch 598).
    final perfLab = File(
      'lib/screens/profile/performance_lab_screen.dart',
    ).readAsStringSync();
    expect(
      perfLab,
      contains(
        "final backButton = Semantics(\n          button: true,\n          container: true,\n          label: 'Back'.tr(context),",
      ),
    );
    final loadoutBar = File(
      'lib/widgets/talent/talent_loadout_bar.dart',
    ).readAsStringSync();
    expect(loadoutBar, contains("'Assign race talent slot'"));

    // Verify the exact 3 previously-unannounced live-region sites (Batch 598).
    expect(
      File('lib/screens/profile/settings_screen.dart').readAsStringSync(),
      contains(
        "Semantics(\n                liveRegion: true,\n                child: Text(\n                  'No section matches",
      ),
    );
    expect(
      File('lib/screens/nutrition/recipe_hub_screen.dart').readAsStringSync(),
      contains(
        "Semantics(\n                liveRegion: true,\n                child: Text(\n                  '\${_filteredRecipes.length}",
      ),
    );
    expect(
      File('lib/screens/training/chronic_load_screen.dart').readAsStringSync(),
      contains(
        'Widget _buildEmptyStateCard() {\n    return Semantics(\n      liveRegion: true,',
      ),
    );

    const liveRegionFiles = <String>[
      'lib/widgets/spotlight_command_bar.dart',
      'lib/screens/nutrition/recipe_hub_screen.dart',
      'lib/widgets/privacy/privacy_zone_settings_sheet.dart',
      'lib/screens/news/news_screen.dart',
      'lib/screens/training/chronic_load_screen.dart',
      'lib/screens/social/feed_screen.dart',
      'lib/screens/event_hub_screen.dart',
      'lib/screens/wellness/scientific_labs_screen.dart',
      'lib/screens/profile/settings_screen.dart',
    ];
    for (final path in liveRegionFiles) {
      expect(
        File(path).readAsStringSync(),
        contains('liveRegion: true'),
        reason: '$path must expose liveRegion: true for dynamic status updates',
      );
    }
  });
}
