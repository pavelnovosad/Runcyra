import 'dart:io';
import 'dart:ui';

import 'package:athletics_app/models/top_list_entry.dart';
import 'package:athletics_app/widgets/cyra/cyra_input.dart';
import 'package:athletics_app/widgets/leaderboard/athletics_leaderboard_card.dart';
import 'package:athletics_app/widgets/talent/talent_side_console.dart';
import 'package:athletics_app/widgets/talent/talent_tree_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

SemanticsNode? _findToggledNode(SemanticsNode node) {
  if (node.getSemanticsData().flagsCollection.isToggled != Tristate.none) {
    return node;
  }
  SemanticsNode? hit;
  node.visitChildren((child) {
    hit ??= _findToggledNode(child);
    return hit == null;
  });
  return hit;
}

void main() {
  testWidgets(
    'CyraTextField password visibility IconButton exposes and flips toggled semantics',
    (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: CyraTextField(labelText: 'Password', obscureText: true),
          ),
        ),
      );
      await tester.pump();

      final before = _findToggledNode(
        tester.getSemantics(find.byType(MaterialApp)),
      );
      expect(before, isNotNull);
      expect(
        before!.getSemanticsData().flagsCollection.isToggled,
        Tristate.isFalse,
      );

      await tester.tap(find.byType(IconButton));
      await tester.pump();

      final after = _findToggledNode(
        tester.getSemantics(find.byType(MaterialApp)),
      );
      expect(after, isNotNull);
      expect(
        after!.getSemanticsData().flagsCollection.isToggled,
        Tristate.isTrue,
      );

      handle.dispose();
    },
  );

  testWidgets(
    'TalentCameraButton exposes toggled state when toggled is provided',
    (tester) async {
      final handle = tester.ensureSemantics();
      var overview = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => TalentCameraButton(
                icon: Icons.fit_screen_rounded,
                tooltip: 'Overview',
                palette: TalentPalette.speed,
                toggled: overview,
                onTap: () => setState(() => overview = !overview),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final before = _findToggledNode(
        tester.getSemantics(find.byType(MaterialApp)),
      );
      expect(before, isNotNull);
      expect(
        before!.getSemanticsData().flagsCollection.isToggled,
        Tristate.isFalse,
      );

      await tester.tap(find.byType(TalentCameraButton));
      await tester.pump();

      final after = _findToggledNode(
        tester.getSemantics(find.byType(MaterialApp)),
      );
      expect(after, isNotNull);
      expect(
        after!.getSemanticsData().flagsCollection.isToggled,
        Tristate.isTrue,
      );

      handle.dispose();
    },
  );

  test(
    'all Batch 674 & 679 (72a10381) files declare toggled semantics and remove false radio role',
    () {
      const checks = <String, String>{
        'lib/widgets/cyra/cyra_input.dart': 'toggled: _obscureVisible',
        'lib/screens/nutrition/barcode_scanner_screen.dart':
            'toggled: _torchEnabled',
        'lib/screens/profile/analytics_dashboard_screen.dart':
            'toggled: _autoRefreshPaused',
        'lib/screens/profile/system_health_screen.dart':
            'toggled: _autoRefreshPaused',
        'lib/screens/training/training_session_detail_screen.dart':
            'toggled: _colorRouteByPace',
        'lib/screens/wellness/gym_anatomy/gym_strength_section_part.dart':
            'toggled: _sortExercisesByReadiness',
        'lib/screens/map/map_screen.dart': 'toggled: _showTerritories',
        'lib/screens/wellness/gym_anatomy_academy_part.dart':
            'toggled: _exerciseAutoPlay',
        'lib/screens/wellness/gym_anatomy_science_part.dart':
            'toggled: _gaitAutoPlay',
        'lib/screens/nutrition/race_fueling_strategy_screen.dart':
            'toggled: active',
        // Batch 679 (11 remaining sites)
        'lib/screens/training/activity_recording_screen.dart':
            'toggled: _isVoiceCoachEnabled',
        'lib/widgets/analytics/metabolic_ramp_test_modal.dart':
            'toggled: _audioMuted',
        'lib/screens/athlete_spotlight_screen.dart': 'toggled: _isFollowed',
        'lib/widgets/effects/spatial_3d_hurdle_kinematics.dart':
            'toggled: _isPlaying',
        'lib/widgets/effects/spatial_3d_relay_exchange.dart':
            'toggled: _isPlaying',
        'lib/widgets/effects/spatial_3d_pole_vault_mechanics.dart':
            'toggled: _isPlaying',
        'lib/screens/wellness/gym_anatomy_atlas_screen.dart':
            'toggled: _use3DModelInAtlas',
        'lib/widgets/talent/talent_side_console.dart': 'toggled: overview',
      };
      for (final entry in checks.entries) {
        expect(
          File(entry.key).readAsStringSync(),
          contains(entry.value),
          reason: '${entry.key} missing ${entry.value}',
        );
      }
      final recSrc = File(
        'lib/screens/training/activity_recording_screen.dart',
      ).readAsStringSync();
      expect(recSrc, contains('toggled: _autoPauseEnabled'));
      expect(recSrc, contains('toggled: _isDarkMap'));
      expect(
        File(
          'lib/screens/training/training_session_detail_screen.dart',
        ).readAsStringSync(),
        contains('toggled: _isDarkMap'),
      );
      expect(
        File('lib/screens/map/map_screen.dart').readAsStringSync(),
        contains('toggled: _isDarkMap'),
      );
      expect(
        File(
          'lib/screens/nutrition/race_fueling_strategy_screen.dart',
        ).readAsStringSync(),
        isNot(contains('inMutuallyExclusiveGroup: true')),
      );

      // Batch 683 (11 remaining sites)
      final addFoodSrc = File(
        'lib/screens/nutrition/add_food_screen.dart',
      ).readAsStringSync();
      expect(addFoodSrc, contains('toggled: isFavorite'));
      expect(addFoodSrc, contains('toggled: isInLibrary'));

      final liveGymSrc = File(
        'lib/screens/training/live_gym_workout_screen.dart',
      ).readAsStringSync();
      expect(liveGymSrc, contains('toggled: ex.supersetGroupId != null'));
      expect(liveGymSrc, contains('toggled: s.isCompleted'));

      final aiCoachSrc = File(
        'lib/screens/training/ai_coach_chat_screen.dart',
      ).readAsStringSync();
      expect(aiCoachSrc, contains('toggled: isPlaying'));
      expect(aiCoachSrc, isNot(contains("tooltip: 'Sound on'.tr()")));

      expect(
        File(
          'lib/screens/command_deck/unified_command_center_hub.dart',
        ).readAsStringSync(),
        contains('toggled: isPinned'),
      );
      expect(
        File('lib/screens/event_hub_screen.dart').readAsStringSync(),
        contains('toggled: hasAlert'),
      );
      final qrSrc = File(
        'lib/screens/social/athlete_qr_scanner_screen.dart',
      ).readAsStringSync();
      expect(qrSrc, contains('toggled: isTorchOn'));
      expect(qrSrc, contains('toggled: toggled'));
      expect(
        File('lib/screens/social/feed_screen.dart').readAsStringSync(),
        contains('toggled: isLiked'),
      );
      final lbSrc = File(
        'lib/widgets/leaderboard/athletics_leaderboard_card.dart',
      ).readAsStringSync();
      expect(lbSrc, contains('toggled: isFantasyPicked'));
      expect(lbSrc, contains('toggled: isFollowed'));
      expect(lbSrc, contains('toggled: toggled'));

      // Batch 692 (final 4 sites for 72a10381)
      expect(
        File(
          'lib/screens/wellness/gym_anatomy_atlas_screen.dart',
        ).readAsStringSync(),
        contains('toggled: _showHudHotspots'),
      );
      expect(
        File('lib/screens/command_deck_screen.dart').readAsStringSync(),
        contains('toggled: widget.isPinned'),
      );
      expect(
        File('lib/widgets/game_mode/shop/shop_panels.dart').readAsStringSync(),
        contains('toggled: wishlisted'),
      );
      expect(
        File(
          'lib/widgets/profile/profile_equipment_section.dart',
        ).readAsStringSync(),
        contains('toggled: item.isDefault'),
      );
    },
  );

  testWidgets(
    'AthleticsLeaderboardEntryCard toggles flip isToggled semantics',
    (tester) async {
      await initializeDateFormatting('en');
      final handle = tester.ensureSemantics();
      final entry = TopListEntry(
        rank: 1,
        mark: '9.85',
        athleteName: 'Test Runner',
        athleteId: 'test-1',
        countryCode: 'CZE',
        venue: 'Prague',
        date: DateTime(2026, 6, 1),
        discipline: '100m',
        ageCategory: 'Senior',
        environment: 'Outdoor',
        year: '2026',
      );
      var fantasy = false;
      var followed = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => AthleticsLeaderboardEntryCard(
                entry: entry,
                isFollowed: followed,
                isFantasyPicked: fantasy,
                onOpenAthlete: () {},
                onToggleFantasy: () => setState(() => fantasy = !fantasy),
                onToggleFollow: () => setState(() => followed = !followed),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final fantasyBefore = tester.getSemantics(
        find.bySemanticsLabel('Fantasy pick'),
      );
      final followBefore = tester.getSemantics(
        find.bySemanticsLabel('Favourite'),
      );
      expect(
        fantasyBefore.getSemanticsData().flagsCollection.isToggled,
        Tristate.isFalse,
      );
      expect(
        followBefore.getSemanticsData().flagsCollection.isToggled,
        Tristate.isFalse,
      );

      await tester.tap(find.bySemanticsLabel('Fantasy pick'));
      await tester.tap(find.bySemanticsLabel('Favourite'));
      await tester.pump();

      final fantasyAfter = tester.getSemantics(
        find.bySemanticsLabel('Fantasy pick'),
      );
      final followAfter = tester.getSemantics(
        find.bySemanticsLabel('Favourite'),
      );
      expect(
        fantasyAfter.getSemanticsData().flagsCollection.isToggled,
        Tristate.isTrue,
      );
      expect(
        followAfter.getSemanticsData().flagsCollection.isToggled,
        Tristate.isTrue,
      );

      handle.dispose();
    },
  );

  test('Batch 703 remaining 5 toggles expose toggled semantics (72a10381)', () {
    expect(
      File('lib/widgets/map/live_segment_duel_hud.dart').readAsStringSync(),
      contains('toggled: segment.isStarred'),
    );
    expect(
      File(
        'lib/widgets/effects/spatial_3d_discus_vortex.dart',
      ).readAsStringSync(),
      contains('toggled: _isPlaying'),
    );
    final eventHub = File(
      'lib/screens/event_hub_screen.dart',
    ).readAsStringSync();
    expect(eventHub, contains('toggled: isFollowed'));
    expect(eventHub, contains('toggled: isTracked'));
    expect(
      File('lib/widgets/talent/talent_detail_panel.dart').readAsStringSync(),
      contains('toggled: widget.isEquipped'),
    );
  });
}
