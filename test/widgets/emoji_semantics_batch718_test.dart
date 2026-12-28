import 'dart:io';

import 'package:athletics_app/localization/app_locale_controller.dart';
import 'package:athletics_app/models/segment_models.dart';
import 'package:athletics_app/widgets/map/live_segment_duel_hud.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart' as ll;
import 'package:shared_preferences/shared_preferences.dart';

void _collectLabels(SemanticsNode node, List<String> out) {
  final label = node.getSemanticsData().label;
  if (label.isNotEmpty) out.add(label);
  node.visitChildren((child) {
    _collectLabels(child, out);
    return true;
  });
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    AppLocaleController.instance.setLocaleCode('en');
  });
  tearDown(() => AppLocaleController.instance.setLocaleCode('en'));

  testWidgets(
    'LiveSegmentDuelHud dual-avatar track exposes localized duel progress label and excludes ghost emoji',
    (tester) async {
      final handle = tester.ensureSemantics();
      try {
        const segment = LiveSegment(
          id: 'seg-718',
          name: 'Letna Sprint',
          cityDistrict: 'Praha 7',
          distanceMeters: 1000,
          elevationGainMeters: 10,
          averageGradientPercent: 1.0,
          category: SegmentCategory.flat,
          startPoint: ll.LatLng(50.09, 14.41),
          endPoint: ll.LatLng(50.095, 14.42),
          polyline: <ll.LatLng>[ll.LatLng(50.09, 14.41)],
          prTime: Duration(seconds: 240),
          komTime: Duration(seconds: 210),
        );
        const target = GhostPacerTarget(
          type: GhostPacerType.personalRecordPR,
          displayName: 'PR',
          targetTime: Duration(seconds: 240),
          averagePaceMinKm: 4.0,
        );
        const duel = LiveSegmentDuelState(
          segment: segment,
          ghostTarget: target,
          status: SegmentRaceStatus.racing,
          userDistanceCoveredM: 500,
          ghostDistanceCoveredM: 450,
          timeElapsed: Duration(seconds: 115),
          leadDeltaSeconds: 5.0,
          leadDeltaMeters: 50.0,
          currentPaceMinKm: 3.85,
          estimatedFinishTime: Duration(seconds: 230),
          isNewPr: true,
        );

        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(body: LiveSegmentDuelHud(duelState: duel)),
          ),
        );
        await tester.pump();

        final labels = <String>[];
        _collectLabels(tester.getSemantics(find.byType(MaterialApp)), labels);
        expect(
          labels.any(
            (l) => l.contains('Segment duel: you 50%, ghost 45%, ahead'),
          ),
          isTrue,
          reason: 'Expected duel summary label in $labels',
        );
        expect(labels.any((l) => l.contains('👻')), isFalse);
      } finally {
        handle.dispose();
      }
    },
  );

  test(
    'all 16 Batch 718 (ed9f594d) informative and decorative emoji sites are remediated',
    () {
      // 3 informative areas
      final arena = File(
        'lib/screens/gamification/cyra_arena_screen.dart',
      ).readAsStringSync();
      expect(arena, contains('Day {day}: completed'));
      expect(arena, contains('Day {day}: next workout'));
      expect(arena, contains('Day {day}: upcoming'));
      expect(
        arena,
        contains("ExcludeSemantics(\n                        child: Text('🔥'"),
      );

      final pacing = File(
        'lib/screens/training/tactical_race_pacing_screen.dart',
      ).readAsStringSync();
      expect(pacing, contains("label: 'Fueling reminder'.tr()"));

      final duel = File(
        'lib/widgets/map/live_segment_duel_hud.dart',
      ).readAsStringSync();
      expect(
        duel,
        contains('Segment duel: you {userPct}%, ghost {ghostPct}%, ahead'),
      );
      expect(
        duel,
        contains('Segment duel: you {userPct}%, ghost {ghostPct}%, behind'),
      );

      // Decorative emoji exclusions across 7 additional files
      for (final entry in const <String, List<String>>{
        'lib/screens/game_mode/ekg_guild_raid_screen.dart': ["'🐉'"],
        'lib/screens/training/training_session_detail_screen.dart': [
          "'🔥'",
          "'⚡'",
        ],
        'lib/screens/map/mapy_route_planner_screen.dart': [
          "'🏁'",
          "'☁'",
          "'👑'",
        ],
        'lib/widgets/analytics/live_fueling_widget.dart': ["'🧈'", "'🍚'"],
        'lib/widgets/training/matched_run_history_card.dart': ["'👑'", "'📍'"],
        'lib/widgets/training/matched_run_ghost_slider.dart': ["'💡'"],
        'lib/widgets/training/best_efforts_section.dart': ["'🥇'"],
      }.entries) {
        final src = File(entry.key).readAsStringSync();
        expect(src, contains('ExcludeSemantics('), reason: entry.key);
        for (final glyph in entry.value) {
          expect(src, contains(glyph), reason: '${entry.key} missing $glyph');
        }
      }
    },
  );

  test(
    'all 11 Batch 726 (ed9f594d) remaining informative and decorative emoji sites are remediated',
    () {
      final stats = File(
        'lib/screens/game_mode/stats_screen.dart',
      ).readAsStringSync();
      expect(stats, contains("semanticLabel: 'Gold medals'.tr()"));
      expect(stats, contains("semanticLabel: 'Silver medals'.tr()"));
      expect(stats, contains("semanticLabel: 'Bronze medals'.tr()"));
      expect(stats, contains('excludeSemantics: semanticLabel != null'));

      final training = File(
        'lib/screens/game_mode/training_screen.dart',
      ).readAsStringSync();
      expect(training, contains("semanticLabel: 'Energy'.tr()"));
      expect(training, contains("semanticLabel: 'Morale'.tr()"));
      expect(training, contains("semanticLabel: 'Coins'.tr()"));
      expect(training, contains("label: '\$semanticLabel: \$value'"));

      for (final entry in const <String, List<String>>{
        'lib/screens/gamification/cyra_arena_screen.dart': ['Text(trophy'],
        'lib/screens/game_mode/currency_vault_screen.dart': ['Text(emoji'],
        'lib/screens/game_mode/ekg_guild_raid_screen.dart': [
          "member['avatar']",
        ],
        'lib/screens/profile/athlete_holographic_trophy_screen.dart': ["'⚡'"],
        'lib/widgets/today/interactive_team_challenge_card.dart': [
          'Text(_statusEmoji',
        ],
        'lib/widgets/live/live_cheer_bar.dart': [
          'Text(p.emoji',
          'Text(widget.emoji',
        ],
        'lib/widgets/talent/talent_hud.dart': ['Text(p.sigil'],
        'lib/widgets/training/matched_run_ghost_slider.dart': ["'👻'"],
      }.entries) {
        final src = File(entry.key).readAsStringSync();
        for (final needle in entry.value) {
          final idx = src.indexOf(needle);
          expect(idx, greaterThanOrEqualTo(0), reason: '${entry.key}: $needle');
          final windowStart = idx - 160 < 0 ? 0 : idx - 160;
          expect(
            src.substring(windowStart, idx),
            contains('ExcludeSemantics('),
            reason: '${entry.key} missing ExcludeSemantics around $needle',
          );
        }
      }
    },
  );
}
