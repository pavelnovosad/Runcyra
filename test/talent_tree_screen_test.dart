import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:athletics_app/models/game_mode_athlete.dart';
import 'package:athletics_app/models/talent_node.dart';
import 'package:athletics_app/models/talent_projection.dart';
import 'package:athletics_app/models/talent_resonance.dart';
import 'package:athletics_app/data/talent_tree_data.dart';
import 'package:athletics_app/screens/game_mode/talent_tree_screen.dart';
import 'package:athletics_app/widgets/cyra/cyra_focusable_tap.dart';
import 'package:athletics_app/widgets/talent/talent_constellation_view.dart';
import 'package:athletics_app/widgets/talent/talent_detail_panel.dart';
import 'package:athletics_app/widgets/talent/talent_hud.dart';
import 'package:athletics_app/widgets/talent/talent_list_view.dart';
import 'package:athletics_app/widgets/talent/talent_node_card.dart';
import 'package:athletics_app/widgets/talent/talent_tree_layout.dart';
import 'package:athletics_app/widgets/talent/talent_tree_theme.dart';

GameModeAthlete _athlete({int talentPoints = 8}) =>
    GameModeAthlete.defaultFor('Tester').copyWith(talentPoints: talentPoints);

Future<void> _pumpScreen(
  WidgetTester tester, {
  Size size = const Size(430, 932),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MaterialApp(home: TalentTreeScreen(athlete: _athlete())),
  );
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('TalentConstellation layout', () {
    test('places every node of a branch exactly once', () {
      for (final List<TalentNode> branch in <List<TalentNode>>[
        TalentTreeData.speedTree(),
        TalentTreeData.enduranceTree(),
        TalentTreeData.mentalTree(),
      ]) {
        final TalentConstellation c = TalentConstellation.build(
          TalentBranch.speed,
          branch,
        );

        expect(c.placements.length, branch.length);
        expect(
          c.total,
          branch.fold<int>(0, (int sum, TalentNode n) => sum + n.maxRank),
        );
        expect(
          c.placements.map((TalentNodePlacement p) => p.node.id).toSet().length,
          branch.length,
          reason: 'every node gets its own placement',
        );
      }
    });

    test(
      'links every prerequisite edge and keeps node cards inside the canvas',
      () {
        final List<TalentNode> branch = TalentTreeData.enduranceTree();
        final TalentConstellation c = TalentConstellation.build(
          TalentBranch.endurance,
          branch,
        );
        final int edges = branch
            .where((TalentNode n) => n.prerequisiteId != null)
            .length;

        expect(c.links.length, edges);

        const Size card = TalentTreeMetrics.nodeCard;
        for (final TalentNodePlacement p in c.placements) {
          expect(p.center.dx - card.width / 2, greaterThanOrEqualTo(0));
          expect(
            p.center.dx + card.width / 2,
            lessThanOrEqualTo(TalentTreeMetrics.canvas.width),
          );
          expect(
            p.center.dy + card.height / 2,
            lessThanOrEqualTo(TalentTreeMetrics.canvas.height),
          );
        }
      },
    );

    test(
      'lockedPathTo walks the prerequisite chain root-first and prices it',
      () {
        final List<TalentNode> branch = TalentTreeData.speedTree();
        final TalentConstellation c = TalentConstellation.build(
          TalentBranch.speed,
          branch,
        );

        // A capstone sits at the end of a five-node chain.
        final TalentNode capstone = branch.firstWhere(
          (TalentNode n) => n.id == 'sp_active_adrenaline',
        );
        final List<TalentNode> path = c.lockedPathTo(capstone.id);

        expect(
          path.first.prerequisiteId,
          isNull,
          reason: 'the path starts at the root',
        );
        expect(path.last.id, capstone.id);
        expect(path.length, 5);
        expect(
          c.lockedPathCost(capstone.id),
          path.fold<int>(0, (int sum, TalentNode n) => sum + n.costForRank(1)),
        );

        // Nodes already owned drop out of the path and out of its price.
        path.first.rank = 1;
        final List<TalentNode> shorter = c.lockedPathTo(capstone.id);
        expect(shorter.length, 4);
        expect(
          c.lockedPathCost(capstone.id),
          lessThan(
            path.fold<int>(
              0,
              (int sum, TalentNode n) => sum + n.costForRank(1),
            ),
          ),
        );
      },
    );

    test('nextSuggestion only offers reachable, affordable nodes', () {
      final List<TalentNode> branch = TalentTreeData.mentalTree();
      final TalentConstellation c = TalentConstellation.build(
        TalentBranch.mental,
        branch,
      );

      final TalentNodePlacement? first = c.nextSuggestion(1);
      expect(first, isNotNull);
      expect(
        first!.node.prerequisiteId,
        isNull,
        reason: 'only the root is reachable at the start',
      );

      expect(
        c.nextSuggestion(0),
        isNull,
        reason: 'nothing is affordable without points',
      );
    });

    test('ranks price up and pay out on a diminishing curve', () {
      final TalentNode passive = TalentTreeData.speedTree().firstWhere(
        (TalentNode n) => !n.isActiveSkill && n.prerequisiteId != null,
      );
      final TalentNode ultimate = TalentTreeData.speedTree().firstWhere(
        (TalentNode n) => n.isActiveSkill,
      );

      expect(passive.maxRank, 3);
      expect(
        ultimate.maxRank,
        1,
        reason: 'ultimates are a single all-or-nothing unlock',
      );

      expect(passive.nextRankCost, passive.cost);
      expect(passive.nextRankBonus, passive.statBonus);

      passive.rank = 1;
      expect(
        passive.nextRankCost,
        passive.cost + 1,
        reason: 'each rank costs one more',
      );
      expect(passive.nextRankBonus, (passive.statBonus / 2).ceil());
      expect(passive.investedBonus, passive.statBonus);
      expect(passive.investedCost, passive.cost);

      passive.rank = 3;
      expect(passive.isMaxed, isTrue);
      expect(passive.nextRankCost, 0);
      expect(passive.investedBonus, passive.maxBonus);
    });
  });

  group('Branch resonance', () {
    test('fires each tier exactly at its share of the branch', () {
      final List<TalentResonance> ladder = TalentResonanceData.forBranch(
        TalentBranch.speed,
      );

      expect(ladder.length, 4);
      expect(TalentResonanceData.achievedIn(TalentBranch.speed, 0.0), isEmpty);
      expect(
        TalentResonanceData.achievedIn(TalentBranch.speed, 0.25).length,
        1,
      );
      expect(
        TalentResonanceData.achievedIn(TalentBranch.speed, 0.74).length,
        2,
      );
      expect(TalentResonanceData.achievedIn(TalentBranch.speed, 1.0).length, 4);

      // Every tier has to actually pay something, or it is just a label.
      for (final TalentResonance r in TalentResonanceData.all) {
        expect(r.totalBonus, greaterThan(0));
        expect(r.bonuses.values.every((int v) => v > 0), isTrue);
      }
    });

    testWidgets('lights every tier once a branch is maxed out', (
      WidgetTester tester,
    ) async {
      // A fully maxed speed branch earns all four tiers.
      final List<String> maxed = TalentTreeData.speedTree()
          .map((TalentNode n) => '${n.id}:${n.maxRank}')
          .toList();
      SharedPreferences.setMockInitialValues(<String, Object>{
        'unlocked_talent_node_ids': maxed,
      });

      await _pumpScreen(tester, size: const Size(1280, 900));

      final TalentConstellationView view = tester.widget(
        find.byType(TalentConstellationView),
      );
      expect(view.constellation.completion, 1.0);
      expect(
        view.resonance,
        1.0,
        reason: 'all four tiers of the branch resonate',
      );
    });
  });

  group('Performance projection', () {
    test('improves monotonically with the attributes it depends on', () {
      TalentProjection at(int value) => TalentProjection.from(
        speed: value,
        power: value,
        technique: value,
        endurance: value,
        reaction: value,
        mental: value,
      );

      final TalentProjection weak = at(40);
      final TalentProjection strong = at(80);

      expect(strong.sprint100m, lessThan(weak.sprint100m));
      expect(strong.middle1500m, lessThan(weak.middle1500m));
      expect(strong.stamina, greaterThan(weak.stamina));
      expect(strong.explosiveness, greaterThan(weak.explosiveness));
    });

    test('formats sprint seconds and middle-distance clock time', () {
      expect(TalentProjection.formatSeconds(10.428), '10.43 s');
      expect(TalentProjection.formatSeconds(245.5), '4:05.5');
    });
  });

  group('Rank persistence', () {
    testWidgets(
      'reads the id:rank format and treats legacy bare ids as maxed',
      (WidgetTester tester) async {
        SharedPreferences.setMockInitialValues(<String, Object>{
          'unlocked_talent_node_ids': <String>['sp_block', 'sp_freq:2'],
        });

        await _pumpScreen(tester, size: const Size(1280, 900));

        final TalentConstellationView view = tester.widget(
          find.byType(TalentConstellationView),
        );
        final TalentConstellation c = view.constellation;

        expect(
          c.placementOf('sp_block')!.node.rank,
          3,
          reason: 'a legacy entry already granted the full bonus',
        );
        expect(c.placementOf('sp_freq')!.node.rank, 2);
        expect(c.placementOf('sp_thrust')!.node.rank, 0);
        expect(c.openedNodes, 2);
      },
    );
  });

  group('Accessibility', () {
    testWidgets('every node carries a spoken label', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await _pumpScreen(tester, size: const Size(1280, 900));

      final Finder firstCard = find.byType(TalentNodeCard).first;
      final TalentNodeCard card = tester.widget(firstCard);
      final SemanticsNode node = tester.getSemantics(
        find
            .descendant(of: firstCard, matching: find.byType(CyraFocusableTap))
            .first,
      );

      // The canvas is entirely painted, so without this a screen reader would
      // read an empty screen.
      expect(node.label, contains(card.placement.node.title));
      expect(
        node.label,
        contains(TalentStatPalette.label(card.placement.node.statKey)),
      );
      expect(
        node.label,
        isNot(contains('1 bodů')),
        reason: 'Czech plural forms must be correct in spoken labels',
      );
      expect(node.flagsCollection.isButton, isTrue);
      expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
      handle.dispose();
    });

    testWidgets('switches to the linear list when a screen reader is on', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (BuildContext context) => MediaQuery(
              data: MediaQuery.of(context).copyWith(accessibleNavigation: true),
              child: TalentTreeScreen(athlete: _athlete()),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(find.byType(TalentListView), findsOneWidget);
      expect(
        find.byType(TalentConstellationView),
        findsNothing,
        reason: 'the pan/zoom canvas is unreachable with a screen reader',
      );
    });
  });

  group('TalentTreeScreen', () {
    testWidgets('renders the nexus with a constellation and a HUD on a phone', (
      WidgetTester tester,
    ) async {
      await _pumpScreen(tester);

      expect(find.byType(TalentHud), findsOneWidget);
      expect(find.byType(TalentConstellationView), findsOneWidget);
      expect(find.byType(TalentBranchSwitcher), findsOneWidget);
      expect(find.byType(TalentNodeCard), findsWidgets);
      expect(
        find.byType(TalentDetailPanel),
        findsNothing,
        reason: 'nothing selected yet',
      );
    });

    testWidgets('selecting a node opens its diagnostic panel', (
      WidgetTester tester,
    ) async {
      await _pumpScreen(tester);

      await tester.tap(find.byType(TalentNodeCard).hitTestable().first);
      // First pump starts the panel transition, the second one settles it.
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(TalentDetailPanel), findsOneWidget);
      expect(find.textContaining('PODRŽ PRO AKTIVACI'), findsOneWidget);
      // The rank ladder spells out every step of a passive talent up front.
      expect(find.text('R1'), findsOneWidget);
      expect(find.text('R3'), findsOneWidget);
    });

    testWidgets(
      'holding the action button spends points and lights the node up',
      (WidgetTester tester) async {
        await _pumpScreen(tester);

        await tester.tap(find.byType(TalentNodeCard).hitTestable().first);
        await tester.pump(const Duration(milliseconds: 16));
        await tester.pump(const Duration(milliseconds: 400));

        final TalentDetailPanel before = tester.widget(
          find.byType(TalentDetailPanel),
        );
        final int pointsBefore = before.availablePoints;
        final int rankCost = before.node.nextRankCost;
        expect(before.node.rank, 0);

        final Finder action = find.textContaining('PODRŽ PRO AKTIVACI');
        final TestGesture gesture = await tester.startGesture(
          tester.getCenter(action),
        );
        // First pump starts the charge ticker, the second one advances it.
        await tester.pump(const Duration(milliseconds: 16));
        await tester.pump(
          TalentTreeMetrics.holdToUnlock + const Duration(milliseconds: 100),
        );
        await gesture.up();
        await tester.pump(const Duration(milliseconds: 200));

        final TalentDetailPanel after = tester.widget(
          find.byType(TalentDetailPanel),
        );
        expect(after.node.rank, 1, reason: 'the hold buys exactly one rank');
        expect(after.availablePoints, pointsBefore - rankCost);

        // A passive keeps two reinforcement ranks, so the button switches verb.
        expect(find.textContaining('PODRŽ PRO POSÍLENÍ'), findsOneWidget);
        expect(find.textContaining('PODRŽ PRO AKTIVACI'), findsNothing);

        // Let the celebration finish so no timers are left pending.
        await tester.pump(TalentTreeMetrics.unlockBurst);
      },
    );

    testWidgets('switching branches swaps the constellation', (
      WidgetTester tester,
    ) async {
      await _pumpScreen(tester, size: const Size(1280, 900));

      final Finder switcher = find.byType(TalentBranchSwitcher);
      expect(
        find.descendant(
          of: switcher,
          matching: find.text(TalentPalette.speed.shortLabel),
        ),
        findsOneWidget,
      );

      await tester.tap(
        find.descendant(
          of: switcher,
          matching: find.text(TalentPalette.mental.shortLabel),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));

      final TalentConstellationView view = tester.widget(
        find.byType(TalentConstellationView),
      );
      expect(view.constellation.branch, TalentBranch.mental);
    });
  });
}
