import 'package:flutter_test/flutter_test.dart';

import 'package:athletics_app/data/talent_tree_data.dart';
import 'package:athletics_app/models/talent_ascension.dart';
import 'package:athletics_app/models/talent_build.dart';
import 'package:athletics_app/models/talent_node.dart';

TalentNode _node(List<TalentNode> branch, String id) =>
    branch.firstWhere((TalentNode n) => n.id == id);

void main() {
  group('TalentLoadout', () {
    test('holds at most three skills and refuses duplicates', () {
      TalentLoadout loadout = const TalentLoadout.empty();
      expect(loadout.freeSlots, kMaxEquippedSkills);

      loadout = loadout.equip('a').equip('b').equip('c');
      expect(loadout.equipped, <String>['a', 'b', 'c']);
      expect(loadout.isFull, isTrue);

      expect(
        loadout.equip('d').equipped,
        <String>['a', 'b', 'c'],
        reason: 'a full loadout rejects a fourth skill',
      );
      expect(
        loadout.equip('a').equipped,
        <String>['a', 'b', 'c'],
        reason: 'equipping something already slotted changes nothing',
      );
    });

    test('toggle removes and re-adds', () {
      final TalentLoadout loadout = const TalentLoadout.empty()
          .equip('a')
          .equip('b');
      expect(loadout.toggle('a').equipped, <String>['b']);
      expect(loadout.toggle('a').toggle('a').equipped, <String>['b', 'a']);
    });

    test('pruning drops skills the athlete no longer owns', () {
      final TalentLoadout loadout = const TalentLoadout.empty()
          .equip('a')
          .equip('b')
          .equip('c');
      expect(loadout.prunedTo(<String>{'a', 'c'}).equipped, <String>['a', 'c']);
    });

    test('auto-fill migrates a save that predates the slot system', () {
      // Old saves only stored "everything unlocked"; the first three fill in.
      final TalentLoadout migrated = const TalentLoadout.empty().autoFilledFrom(
        <String>['x', 'y', 'z', 'w'],
      );
      expect(migrated.equipped, <String>['x', 'y', 'z']);
    });
  });

  group('TalentRespec', () {
    test('refunds the price actually paid for the top rank', () {
      final List<TalentNode> branch = TalentTreeData.speedTree();
      final TalentNode node = _node(branch, 'sp_freq')..rank = 2;

      final RefundVerdict verdict = TalentRespec.verdict(
        node: node,
        allNodes: branch,
        coins: 500,
      );

      expect(verdict.allowed, isTrue);
      expect(verdict.coinCost, kRefundCoinCostPerRank);
      expect(verdict.refundedPoints, node.costForRank(2));
    });

    test('refuses to orphan an unlocked child', () {
      final List<TalentNode> branch = TalentTreeData.speedTree();
      _node(branch, 'sp_block').rank = 1;
      _node(branch, 'sp_freq').rank = 1;

      final RefundVerdict verdict = TalentRespec.verdict(
        node: _node(branch, 'sp_block'),
        allNodes: branch,
        coins: 500,
      );

      expect(verdict.allowed, isFalse);
      expect(verdict.blockedBy, contains('Frekvenční'));
    });

    test('refuses without coins, and refuses an unowned talent', () {
      final List<TalentNode> branch = TalentTreeData.speedTree();
      final TalentNode node = _node(branch, 'sp_block')..rank = 1;

      expect(
        TalentRespec.verdict(node: node, allNodes: branch, coins: 0).allowed,
        isFalse,
      );
      node.rank = 0;
      expect(
        TalentRespec.verdict(node: node, allNodes: branch, coins: 500).allowed,
        isFalse,
      );
    });
  });

  group('BuildSwitchPlan', () {
    test('prices a switch in both directions', () {
      final List<TalentNode> branch = TalentTreeData.speedTree();
      final TalentNode root = _node(branch, 'sp_block')..rank = 2;
      final TalentNode freq = _node(branch, 'sp_freq');

      final BuildSwitchPlan plan = BuildSwitchPlan.between(
        nodes: branch,
        target: <String, int>{root.id: 1, freq.id: 1},
        availablePoints: 10,
        availableCoins: 500,
      );

      expect(plan.ranksRemoved, 1);
      expect(plan.ranksAdded, 1);
      expect(plan.pointsRefunded, root.costForRank(2));
      expect(plan.pointsSpent, freq.costForRank(1));
      expect(plan.coinCost, kRefundCoinCostPerRank);
      expect(plan.isAffordable, isTrue);
    });

    test('refunded points count towards what the switch can pay for', () {
      final List<TalentNode> branch = TalentTreeData.speedTree();
      final TalentNode root = _node(branch, 'sp_block')..rank = 3;

      final BuildSwitchPlan plan = BuildSwitchPlan.between(
        nodes: branch,
        target: <String, int>{root.id: 0, 'sp_lift': 1},
        availablePoints: 0,
        availableCoins: 500,
      );

      expect(plan.pointsRefunded, greaterThan(0));
      expect(
        plan.hasEnoughPoints,
        isTrue,
        reason: 'the refund pays for the new rank even with zero on hand',
      );
    });

    test('reports exactly what is missing', () {
      final List<TalentNode> branch = TalentTreeData.speedTree();
      final BuildSwitchPlan plan = BuildSwitchPlan.between(
        nodes: branch,
        target: <String, int>{'sp_block': 3},
        availablePoints: 0,
        availableCoins: 0,
      );

      expect(plan.isAffordable, isFalse);
      expect(plan.missingPoints, plan.pointsSpent);
      expect(plan.missingCoins, 0, reason: 'nothing is being refunded');
    });

    test('an identical build is a no-op', () {
      final List<TalentNode> branch = TalentTreeData.speedTree();
      _node(branch, 'sp_block').rank = 2;
      final BuildSwitchPlan plan = BuildSwitchPlan.between(
        nodes: branch,
        target: <String, int>{'sp_block': 2},
        availablePoints: 5,
        availableCoins: 5,
      );
      expect(plan.isNoOp, isTrue);
    });
  });

  group('TalentBuildPreset', () {
    test('survives a JSON round trip', () {
      final TalentBuildPreset preset = TalentBuildPreset(
        name: 'Sprinter',
        ranks: <String, int>{'sp_block': 3, 'sp_freq': 2},
        equipped: <String>['adrenaline_overdrive'],
        savedAt: DateTime(2026, 8, 21, 12, 30),
      );

      final List<TalentBuildPreset> decoded = TalentBuildPreset.decodeAll(
        TalentBuildPreset.encodeAll(<TalentBuildPreset>[preset]),
      );

      expect(decoded, hasLength(1));
      expect(decoded.first.name, 'Sprinter');
      expect(decoded.first.ranks, preset.ranks);
      expect(decoded.first.equipped, preset.equipped);
      expect(decoded.first.totalRanks, 5);
    });

    test('ignores malformed storage instead of throwing', () {
      expect(TalentBuildPreset.decodeAll(null), isEmpty);
      expect(TalentBuildPreset.decodeAll('not json'), isEmpty);
      expect(TalentBuildPreset.decodeAll('{"not":"a list"}'), isEmpty);
    });
  });

  group('TalentAscension', () {
    test('gates on the weakest branch, not the average', () {
      expect(TalentAscensionData.achievedAt(0.0), isEmpty);
      expect(TalentAscensionData.achievedAt(0.15), hasLength(1));
      expect(TalentAscensionData.achievedAt(0.85), hasLength(4));

      expect(
        weakestCompletion(<double>[1.0, 1.0, 0.1]),
        closeTo(0.1, 1e-9),
        reason: 'two maxed branches cannot carry a neglected third',
      );
    });

    test('every tier pays a real bonus and names the next target', () {
      for (final TalentAscension a in TalentAscensionData.all) {
        expect(a.totalBonus, greaterThan(0));
        expect(a.bonuses.values.every((int v) => v > 0), isTrue);
      }
      expect(TalentAscensionData.next(0.0)!.tier, 1);
      expect(TalentAscensionData.next(1.0), isNull);
    });
  });
}
