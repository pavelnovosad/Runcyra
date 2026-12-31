import 'dart:io';

import 'package:athletics_app/models/talent_node.dart';
import 'package:athletics_app/models/talent_projection.dart';
import 'package:athletics_app/models/talent_resonance.dart';
import 'package:athletics_app/models/zone_data.dart';
import 'package:athletics_app/widgets/space_command_surfaces.dart';
import 'package:athletics_app/widgets/talent/talent_projection_card.dart';
import 'package:athletics_app/widgets/talent/talent_resonance_bar.dart';
import 'package:athletics_app/widgets/talent/talent_tree_theme.dart';
import 'package:athletics_app/widgets/zone_visualizer.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void _collectNodes(SemanticsNode node, List<SemanticsNode> out) {
  out.add(node);
  node.visitChildren((child) {
    _collectNodes(child, out);
    return true;
  });
}

void main() {
  testWidgets(
    'SpaceHeroOrb exposes a single merged node with label and clampedScore',
    (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SpaceHeroOrb(
              score: 82,
              label: 'Readiness',
              accent: Color(0xFF30D158),
            ),
          ),
        ),
      );
      await tester.pump();

      final node = tester.getSemantics(find.byType(SpaceHeroOrb));
      final data = node.getSemanticsData();
      expect(data.label, 'Readiness');
      expect(data.value, '82 out of 100');

      handle.dispose();
    },
  );

  testWidgets(
    'TalentResonanceBar includes fill percentage and achieved state',
    (tester) async {
      final handle = tester.ensureSemantics();
      final controller = AnimationController(
        vsync: tester,
        duration: const Duration(milliseconds: 500),
        value: 0.25,
      );
      const ladder = <TalentResonance>[
        TalentResonance(
          branch: TalentBranch.speed,
          tier: 1,
          threshold: 0.5,
          title: 'First Spark',
          description: 'Tier 1 synergy',
          primaryStat: 'speed',
          primaryBonus: 2,
        ),
        TalentResonance(
          branch: TalentBranch.speed,
          tier: 2,
          threshold: 1.0,
          title: 'Peak Surge',
          description: 'Tier 2 synergy',
          primaryStat: 'speed',
          primaryBonus: 4,
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TalentResonanceBar(
              palette: TalentPalette.speed,
              ladder: ladder,
              completion: 0.75,
              ambient: controller,
              onTapTier: (_) {},
            ),
          ),
        ),
      );
      await tester.pump();

      final nodes = <SemanticsNode>[];
      _collectNodes(
        tester.getSemantics(find.byType(TalentResonanceBar)),
        nodes,
      );
      final labels = nodes.map((n) => n.getSemanticsData().label).toList();
      expect(
        labels.any((l) => l.contains('First Spark, 100%, achieved')),
        isTrue,
      );
      expect(labels.any((l) => l.contains('Peak Surge, 50%')), isTrue);

      controller.dispose();
      handle.dispose();
    },
  );

  testWidgets(
    'TalentProjectionCard exposes current value and projected gain semantics',
    (tester) async {
      final handle = tester.ensureSemantics();
      const current = TalentProjection(
        sprint100m: 11.50,
        middle1500m: 260,
        stamina: 62,
        explosiveness: 70,
      );
      const preview = TalentProjection(
        sprint100m: 11.35,
        middle1500m: 256,
        stamina: 68,
        explosiveness: 74,
      );

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: TalentProjectionCard(
              current: current,
              preview: preview,
              palette: TalentPalette.speed,
            ),
          ),
        ),
      );
      await tester.pump();

      final nodes = <SemanticsNode>[];
      _collectNodes(
        tester.getSemantics(find.byType(TalentProjectionCard)),
        nodes,
      );
      final values = nodes.map((n) => n.getSemanticsData().value).toList();
      expect(values.any((v) => v.contains('62 / 100, +6')), isTrue);
      expect(values.any((v) => v.contains('70 / 100, +4')), isTrue);

      handle.dispose();
    },
  );

  testWidgets(
    'ZoneVisualizer exposes zone bar semantics once without duplicate mirror track',
    (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: ZoneVisualizer(
                type: 'hr',
                embedded: true,
                zoneDistributions: <ZoneDistribution>[
                  ZoneDistribution(
                    zone: 2,
                    name: 'Aerobic Base',
                    duration: Duration(minutes: 30),
                    percentage: 60.0,
                    color: Color(0xFF30D158),
                    rangeLabel: '130-145 bpm',
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final nodes = <SemanticsNode>[];
      _collectNodes(tester.getSemantics(find.byType(ZoneVisualizer)), nodes);
      final matches = nodes
          .map((n) => n.getSemanticsData())
          .where((d) => d.label == 'Aerobic Base' && d.value.endsWith('%'))
          .toList();
      expect(matches.length, 1);

      handle.dispose();
    },
  );

  test('all 12 Batch 684 (74b36efd) files expose progress bar semantics', () {
    const checks = <String, List<String>>{
      'lib/widgets/today/today_shoe_wear_card.dart': <String>[
        "label: 'Shoe wear'",
        'wearRatio.clamp(0.0, 1.0)',
      ],
      'lib/screens/profile/recovery_center_screen.dart': <String>[
        "label: 'DAILY READINESS'.tr()",
        'score.clamp(0, 100)',
        'label: title',
        'progress.clamp(0.0, 1.0)',
      ],
      'lib/screens/profile/performance_lab_screen.dart': <String>[
        'label: metric.label',
        'metric.progress.clamp(0.0, 1.0)',
      ],
      'lib/screens/command_deck/biofeedback_system_hub.dart': <String>[
        'label: metric.label.tr(context)',
        'progress.clamp(0.0, 1.0)',
      ],
      'lib/screens/command_deck/athlete_identity_hub.dart': <String>[
        'label: metric.label.tr()',
        'pct.clamp(0.0, 1.0)',
      ],
      'lib/screens/training/training_log_screen.dart': <String>[
        'progress.percentInt',
      ],
      'lib/widgets/zone_visualizer.dart': <String>[
        'label: dist.name',
        'ExcludeSemantics(',
      ],
      'lib/widgets/talent/talent_resonance_bar.dart': <String>[
        "achieved ? ', achieved' : ''",
      ],
      'lib/widgets/talent/talent_detail_panel.dart': <String>[
        'TalentStatPalette.label(node.statKey)',
        r'${widget.currentValue} / 99',
      ],
      'lib/widgets/talent/talent_projection_card.dart': <String>[
        r'${value.round()} / 100',
      ],
      'lib/screens/game_mode/ekg_guild_raid_screen.dart': <String>[
        "label: 'BOSS HEALTH POOL:'.tr()",
        'hpPercent.clamp(0.0, 1.0)',
      ],
      'lib/widgets/space_command_surfaces.dart': <String>[
        r"value: '${clampedScore.round()} out of 100'",
        'excludeSemantics: true',
      ],
    };

    for (final entry in checks.entries) {
      final src = File(entry.key).readAsStringSync();
      for (final needle in entry.value) {
        expect(src, contains(needle), reason: '${entry.key} missing $needle');
      }
    }
  });
}
