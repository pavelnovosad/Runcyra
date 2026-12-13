import 'package:flutter_test/flutter_test.dart';

import 'package:athletics_app/data/talent_tree_data.dart';
import 'package:athletics_app/models/game_mode_athlete.dart';
import 'package:athletics_app/models/talent_build.dart';
import 'package:athletics_app/models/talent_node.dart';
import 'package:athletics_app/screens/game_mode/talent_tree_state.dart';

const Map<String, String> _skillIds = <String, String>{
  'sp_active_adrenaline': 'adrenaline_overdrive',
  'sp_active_kinetic': 'kinetic_surge',
  'sp_active_hyperdrive': 'hyperdrive',
  'end_active_matrix': 'aerobic_lung_matrix',
  'end_active_wind': 'wind_rider',
  'end_active_oxygenation': 'oxygenation_surge',
  'men_active_zone': 'zone_focus',
  'men_active_will': 'iron_will',
  'men_active_transcendence': 'zen_transcendence',
};

TalentTreeState _state({int points = 40, int coins = 0}) {
  final TalentTreeState state = TalentTreeState(
    athlete: GameModeAthlete.defaultFor(
      'Tester',
    ).copyWith(talentPoints: points),
    branches: <List<TalentNode>>[
      TalentTreeData.speedTree(),
      TalentTreeData.enduranceTree(),
      TalentTreeData.mentalTree(),
    ],
    skillIdByNodeId: _skillIds,
  );
  state.coins = coins;
  return state;
}

TalentNode _node(TalentTreeState state, String id) => state.nodesById[id]!;

void main() {
  group('Investing', () {
    test('spends points, raises the stat and marks the build dirty', () {
      final TalentTreeState state = _state();
      final TalentNode root = _node(state, 'sp_block');
      final int before = state.statOf(root.statKey);
      final int points = state.points;

      final InvestOutcome outcome = state.invest(root);

      expect(outcome.applied, isTrue);
      expect(outcome.firstRank, isTrue);
      expect(root.rank, 1);
      expect(state.points, points - root.costForRank(1));
      expect(state.statOf(root.statKey), before + outcome.gain);
      expect(state.dirty, isTrue);
    });

    test('refuses a node whose prerequisite is missing, naming it', () {
      final TalentTreeState state = _state();
      final InvestOutcome outcome = state.invest(_node(state, 'sp_freq'));

      expect(outcome.applied, isFalse);
      expect(outcome.blockedBy, _node(state, 'sp_block').title);
      expect(state.dirty, isFalse);
    });

    test('refuses when the points are not there', () {
      final TalentTreeState state = _state(points: 0);
      expect(state.invest(_node(state, 'sp_block')).applied, isFalse);
    });
  });

  group('Reset', () {
    test('returns every point spent and clears the slots', () {
      final TalentTreeState state = _state(points: 40);
      final int startingPoints = state.points;
      final int startingSpeed = state.speed;

      for (final String id in <String>[
        'sp_block',
        'sp_block',
        'sp_freq',
        'sp_freq',
      ]) {
        state.invest(_node(state, id));
      }
      state.loadout = const TalentLoadout.empty().equip('adrenaline_overdrive');
      expect(state.points, lessThan(startingPoints));

      final int refunded = state.resetAll();

      expect(refunded, greaterThan(0));
      expect(
        state.points,
        startingPoints,
        reason: 'a reset must return exactly what was spent',
      );
      expect(
        state.speed,
        startingSpeed,
        reason: 'and undo every stat it granted',
      );
      expect(state.totalRanks, 0);
      expect(state.loadout.equipped, isEmpty);
    });

    test('undoes resonance bonuses too, not just the nodes', () {
      final TalentTreeState state = _state(points: 400);
      final int startingSpeed = state.speed;

      // Max the speed branch so several resonance tiers fire.
      for (final TalentNode node in state.branches[0]) {
        while (!node.isMaxed && state.invest(node).applied) {}
      }
      expect(state.activeResonances, isNotEmpty);

      state.resetAll();

      expect(state.activeResonances, isEmpty);
      expect(state.activeAscensions, isEmpty);
      expect(state.speed, startingSpeed);
    });
  });

  group('Stat cap', () {
    test('investment past the cap is stored and comes back on reset', () {
      // Clamping on the way in used to lose the overflow, so an athlete who
      // maxed a branch and later respecced ended up weaker than they started.
      final TalentTreeState state = _state(points: 400);
      final int startingSpeed = state.speed;

      for (final TalentNode node in state.branches[0]) {
        while (!node.isMaxed && state.invest(node).applied) {}
      }
      expect(state.speed, TalentTreeState.statCap);
      expect(state.isCapped('speed'), isTrue);

      state.resetAll();

      expect(state.speed, startingSpeed);
    });

    test('a capped attribute refuses further raw allocation', () {
      final TalentTreeState state = _state(points: 400);
      while (!state.isCapped('speed') && state.allocateStat('speed')) {}

      expect(state.speed, TalentTreeState.statCap);
      expect(state.allocateStat('speed'), isFalse);
    });
  });

  group('Presets', () {
    test('switching builds leaves the athlete where the preset says', () {
      final TalentTreeState state = _state(points: 40, coins: 500);
      state.invest(_node(state, 'sp_block'));
      state.invest(_node(state, 'sp_block'));

      final TalentBuildPreset preset = TalentBuildPreset(
        name: 'Jiný build',
        ranks: <String, int>{'sp_block': 1, 'sp_lift': 1},
        equipped: const <String>[],
        savedAt: DateTime(2026),
      );

      expect(state.applyPreset(preset), isTrue);
      expect(_node(state, 'sp_block').rank, 1);
      expect(_node(state, 'sp_lift').rank, 1);
      expect(
        state.coins,
        lessThan(500),
        reason: 'giving ranks back costs coins',
      );
    });

    test('an unaffordable preset changes nothing', () {
      final TalentTreeState state = _state(points: 0, coins: 0);
      final TalentBuildPreset preset = TalentBuildPreset(
        name: 'Drahý',
        ranks: <String, int>{'sp_block': 3},
        equipped: const <String>[],
        savedAt: DateTime(2026),
      );

      expect(state.applyPreset(preset), isFalse);
      expect(_node(state, 'sp_block').rank, 0);
      expect(state.dirty, isFalse);
    });
  });

  group('Loadout', () {
    test('a refunded ultimate is dropped from its slot', () {
      final TalentTreeState state = _state(points: 400, coins: 500);
      for (final TalentNode node in state.branches[0]) {
        while (!node.isMaxed && state.invest(node).applied) {}
      }

      final TalentNode ultimate = _node(state, 'sp_active_adrenaline');
      expect(state.toggleEquipped(ultimate), isTrue);
      expect(state.isEquipped(ultimate), isTrue);

      state.refundRank(ultimate);

      expect(ultimate.isUnlocked, isFalse);
      expect(
        state.isEquipped(ultimate),
        isFalse,
        reason: 'a slot cannot hold an ultimate the athlete no longer owns',
      );
    });

    test('never auto-fills a slot the athlete emptied', () {
      final TalentTreeState state = _state(points: 400);
      for (final TalentNode node in state.branches[0]) {
        while (!node.isMaxed && state.invest(node).applied) {}
      }

      expect(
        state.loadout.equipped,
        isEmpty,
        reason: 'unlocking an ultimate must not silently equip it',
      );
    });
  });
}
