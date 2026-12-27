import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:athletics_app/data/talent_tree_data.dart';
import 'package:athletics_app/models/game_mode_athlete.dart';
import 'package:athletics_app/models/talent_build.dart';
import 'package:athletics_app/screens/game_mode/talent_tree_screen.dart';
import 'package:athletics_app/services/game_mode/unity_bridge.dart';
import 'package:athletics_app/models/talent_ascension.dart';
import 'package:athletics_app/widgets/talent/talent_ascension_strip.dart';
import 'package:athletics_app/widgets/talent/talent_detail_panel.dart';
import 'package:athletics_app/widgets/talent/talent_list_view.dart';
import 'package:athletics_app/widgets/talent/talent_loadout_bar.dart';

/// Ranks that unlock the speed branch's first ultimate outright.
final List<String> _speedChainMaxed = <String>[
  'sp_block:3',
  'sp_freq:3',
  'sp_thrust:3',
  'sp_stridelen:3',
  'sp_active_adrenaline:1',
];

GameModeAthlete _athlete({int talentPoints = 30}) =>
    GameModeAthlete.defaultFor('Tester').copyWith(talentPoints: talentPoints);

/// Pumps the screen in list mode, which makes every node reachable by a finder
/// without panning a canvas.
Future<void> _pumpList(
  WidgetTester tester, {
  int talentPoints = 30,
  Size size = const Size(430, 932),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MaterialApp(
      // Copying the ambient data matters: replacing it wholesale would wipe the
      // viewport size and silently force the narrow layout.
      home: Builder(
        builder: (BuildContext context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(accessibleNavigation: true),
          child: TalentTreeScreen(
            athlete: _athlete(talentPoints: talentPoints),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
}

/// Feeds the screen a coin balance the way Unity does at runtime.
Future<void> _grantCoins(WidgetTester tester, int coins) async {
  UnityBridge.instance.receive('{"type":"state_update","coins":$coins}');
  await tester.pump();
}

Future<void> _select(WidgetTester tester, String title) async {
  final Finder row = find.text(title);
  await tester.ensureVisible(row);
  await tester.pump(const Duration(milliseconds: 100));
  await tester.tap(row);
  await tester.pump(const Duration(milliseconds: 16));
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('Race slots', () {
    testWidgets('an owned ultimate can be put into a slot and taken back out', (
      WidgetTester tester,
    ) async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'unlocked_talent_node_ids': _speedChainMaxed,
        'equipped_active_skills': <String>[],
      });
      await _pumpList(tester);

      expect(find.byType(TalentListView), findsOneWidget);

      final TalentNode ultimate = TalentTreeData.speedTree().firstWhere(
        (TalentNode n) => n.id == 'sp_active_adrenaline',
      );
      await _select(tester, ultimate.title);

      final TalentDetailPanel panel = tester.widget(
        find.byType(TalentDetailPanel),
      );
      expect(panel.isUltimate, isTrue);
      expect(panel.isEquipped, isFalse);

      await tester.tap(find.text('VLOŽIT DO ZÁVODNÍHO SLOTU'));
      await tester.pump(const Duration(milliseconds: 300));

      final TalentDetailPanel equipped = tester.widget(
        find.byType(TalentDetailPanel),
      );
      expect(equipped.isEquipped, isTrue);

      await tester.tap(find.text('VE SLOTU · KLEPNUTÍM SUNDÁŠ'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        (tester.widget(find.byType(TalentDetailPanel)) as TalentDetailPanel)
            .isEquipped,
        isFalse,
      );
    });

    testWidgets('the loaded slots survive a save round trip', (
      WidgetTester tester,
    ) async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'unlocked_talent_node_ids': _speedChainMaxed,
        // A save from before the slot system listed only unlocked ultimates.
        'unlocked_active_skills': <String>['adrenaline_overdrive'],
      });
      // The console — and with it the slots — lives in the wide layout's rail.
      await _pumpList(tester, size: const Size(1280, 900));

      final TalentLoadoutBar bar = tester.widget(
        find.byType(TalentLoadoutBar).first,
      );
      expect(bar.loadout.equipped, <String>[
        'adrenaline_overdrive',
      ], reason: 'legacy saves migrate into the first slot');
      expect(bar.loadout.freeSlots, kMaxEquippedSkills - 1);
    });
  });

  group('Single-node respec', () {
    testWidgets('refunds a rank for coins and hands the points back', (
      WidgetTester tester,
    ) async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'unlocked_talent_node_ids': <String>['sp_block:2'],
      });
      await _pumpList(tester, talentPoints: 4);
      await _grantCoins(tester, 500);

      final TalentNode root = TalentTreeData.speedTree().firstWhere(
        (TalentNode n) => n.id == 'sp_block',
      );
      await _select(tester, root.title);

      final TalentDetailPanel before = tester.widget(
        find.byType(TalentDetailPanel),
      );
      expect(before.node.rank, 2);
      expect(before.refund.allowed, isTrue);
      final int pointsBefore = before.availablePoints;
      final int refunded = before.refund.refundedPoints;

      await tester.tap(find.textContaining('Vrátit hodnost'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(AlertDialog), findsOneWidget);
      await tester.tap(
        find
            .descendant(
              of: find.byType(AlertDialog),
              matching: find.byType(TextButton),
            )
            .first,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        tester
            .widget<TalentDetailPanel>(find.byType(TalentDetailPanel))
            .node
            .rank,
        2,
      );

      await tester.tap(find.textContaining('Vrátit hodnost'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(
        find
            .descendant(
              of: find.byType(AlertDialog),
              matching: find.byType(TextButton),
            )
            .last,
      );
      await tester.pump(const Duration(milliseconds: 400));

      final TalentDetailPanel after = tester.widget(
        find.byType(TalentDetailPanel),
      );
      expect(after.node.rank, 1);
      expect(after.availablePoints, pointsBefore + refunded);

      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('is refused without coins', (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'unlocked_talent_node_ids': <String>['sp_block:2'],
      });
      await _pumpList(tester, talentPoints: 4);

      final TalentNode root = TalentTreeData.speedTree().firstWhere(
        (TalentNode n) => n.id == 'sp_block',
      );
      await _select(tester, root.title);

      final TalentDetailPanel panel = tester.widget(
        find.byType(TalentDetailPanel),
      );
      expect(panel.refund.allowed, isFalse);
      expect(panel.refund.blockedBy, contains('mincí'));
    });
  });

  group('Cross-branch convergence', () {
    Future<void> pumpWithRanks(WidgetTester tester, List<String> ranks) async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'unlocked_talent_node_ids': ranks,
      });
      await _pumpList(tester, size: const Size(1280, 900));
    }

    List<String> maxed(List<TalentNode> branch) => <String>[
      for (final TalentNode n in branch) '${n.id}:${n.maxRank}',
    ];

    testWidgets('stays locked while one branch is untouched', (
      WidgetTester tester,
    ) async {
      // Depth alone must not pay: two branches empty means no convergence.
      await pumpWithRanks(tester, maxed(TalentTreeData.speedTree()));

      final TalentAscensionStrip strip = tester.widget(
        find.byType(TalentAscensionStrip).first,
      );
      expect(strip.weakestCompletion, 0.0);
      expect(strip.activeIds, isEmpty);
    });

    testWidgets('lights every tier once all three branches are maxed', (
      WidgetTester tester,
    ) async {
      await pumpWithRanks(tester, <String>[
        ...maxed(TalentTreeData.speedTree()),
        ...maxed(TalentTreeData.enduranceTree()),
        ...maxed(TalentTreeData.mentalTree()),
      ]);

      final TalentAscensionStrip strip = tester.widget(
        find.byType(TalentAscensionStrip).first,
      );
      expect(strip.weakestCompletion, 1.0);
      expect(strip.activeIds, hasLength(TalentAscensionData.all.length));
    });
  });
}
