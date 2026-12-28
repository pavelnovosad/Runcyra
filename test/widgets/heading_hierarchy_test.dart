import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Semantics exposes headingLevel 1, 2, and 3 cleanly', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: <Widget>[
              Semantics(
                header: true,
                headingLevel: 1,
                child: const Text('Page'),
              ),
              Semantics(
                header: true,
                headingLevel: 2,
                child: const Text('Section'),
              ),
              Semantics(
                header: true,
                headingLevel: 3,
                child: const Text('Card'),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);

    expect(
      tester.getSemantics(find.text('Page')).getSemanticsData().headingLevel,
      1,
    );
    expect(
      tester.getSemantics(find.text('Section')).getSemanticsData().headingLevel,
      2,
    );
    expect(
      tester.getSemantics(find.text('Card')).getSemanticsData().headingLevel,
      3,
    );

    handle.dispose();
  });

  test(
    'zero flat Semantics(header: true) without headingLevel remain in lib/',
    () {
      final headerTrue = RegExp(r'\bheader\s*:\s*true\b');
      final missing = <String>[];
      var withLevel = 0;

      for (final entity in Directory('lib').listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final path = entity.path.replaceAll('\\', '/');
        final lines = entity.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          if (!headerTrue.hasMatch(lines[i])) continue;
          final start = (i - 2).clamp(0, lines.length);
          final end = (i + 5).clamp(0, lines.length);
          final window = lines.sublist(start, end).join('\n');
          if (window.contains('headingLevel')) {
            withLevel++;
          } else {
            missing.add('$path:${i + 1}');
          }
        }
      }

      expect(withLevel, greaterThanOrEqualTo(250));
      expect(
        missing,
        isEmpty,
        reason:
            'Found Semantics(header: true) without headingLevel:\n${missing.join('\n')}',
      );
    },
  );

  test(
    'every non-allowlisted H1-only Scaffold screen declares H2 section headings',
    () {
      // Strictly documented allowlist for genuinely single-section shells,
      // full-screen map/3D canvases, tabbed/search/feed views, and single-stage
      // interactive tools or game_mode minigames (WCAG 2.2 SC 1.3.1 G141/H42).
      const singleSectionAllowlist = <String>{
        // Shells, 3D hosts, and full-screen map canvas
        'lib/screens/game_world_safe_screen.dart',
        'lib/screens/map/map_screen.dart',
        'lib/screens/training/training_shell.dart',
        'lib/screens/unity_world_screen.dart',
        // Single-flow tools, onboarding, search, feed, and live spectator
        'lib/screens/nutrition/add_food_screen.dart',
        'lib/screens/onboarding/apple_runner_onboarding_screen.dart',
        'lib/screens/setup/welcome_onboarding_screen.dart',
        'lib/screens/social/athlete_search_screen.dart',
        'lib/screens/social/feed_screen.dart',
        'lib/screens/training/live_spectator_screen.dart',
        'lib/screens/wellness/hrv_breathing_screen.dart',
        // Single-stage game_mode & gamification arena screens
        'lib/screens/game_mode/ai_shadow_duel_screen.dart',
        'lib/screens/game_mode/currency_vault_screen.dart',
        'lib/screens/game_mode/ekg_guild_raid_screen.dart',
        'lib/screens/game_mode/equipment_shop_screen.dart',
        'lib/screens/game_mode/guild_fortress_screen.dart',
        'lib/screens/game_mode/offline_progress_screen.dart',
        'lib/screens/game_mode/p2p_wager_duels_screen.dart',
        'lib/screens/game_mode/physio_rehab_screen.dart',
        'lib/screens/game_mode/race_result_screen.dart',
        'lib/screens/game_mode/rhythm_runner_screen.dart',
        'lib/screens/game_mode/season_end_screen.dart',
        'lib/screens/game_mode/shoe_lab_screen.dart',
        'lib/screens/game_mode/training_screen.dart',
        'lib/screens/gamification/cyra_arena_screen.dart',
      };

      final partOfRe = RegExp(r'''part of\s+['"]([^'"]+)['"]''');
      final scaffoldRe = RegExp(
        r'\b(Scaffold|AppSectionScaffold|CyraScaffold)\(',
      );
      final h1Re = RegExp(
        r'headingLevel\s*:\s*1\b|SemanticHeading\([^)]*level\s*:\s*1\b|CyraSectionHeader\([^)]*headingLevel\s*:\s*1\b',
      );
      final h2Re = RegExp(
        r'headingLevel\s*:\s*2\b|SemanticHeading\([^)]*level\s*:\s*2\b|CyraSectionHeader\(|CyraGroupedSection\(|CyraGroupedList\(',
      );

      final grouped = <String, List<String>>{};
      for (final entity in Directory('lib/screens').listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final path = entity.path.replaceAll('\\', '/');
        final content = entity.readAsStringSync();
        final match = partOfRe.firstMatch(content);
        if (match != null) {
          final parentDir = File(path).parent.path.replaceAll('\\', '/');
          final parentPath = Uri.directory(
            '$parentDir/',
          ).resolve(match.group(1)!).toFilePath().replaceAll('\\', '/');
          grouped.putIfAbsent(parentPath, () => <String>[]).add(path);
        } else {
          grouped.putIfAbsent(path, () => <String>[]);
        }
      }

      final unallowlisted = <String>[];
      for (final entry in grouped.entries) {
        final mainFile = File(entry.key);
        if (!mainFile.existsSync()) continue;
        final buffer = StringBuffer(mainFile.readAsStringSync());
        for (final part in entry.value) {
          buffer.writeln(File(part).readAsStringSync());
        }
        final combined = buffer.toString();
        if (!scaffoldRe.hasMatch(combined)) continue;
        if (h1Re.hasMatch(combined) && !h2Re.hasMatch(combined)) {
          if (!singleSectionAllowlist.contains(entry.key)) {
            unallowlisted.add(entry.key);
          }
        }
      }
      unallowlisted.sort();

      final staleAllowlist =
          singleSectionAllowlist.where((p) => !File(p).existsSync()).toList()
            ..sort();

      expect(
        staleAllowlist,
        isEmpty,
        reason:
            'Remove deleted screens from singleSectionAllowlist:\n${staleAllowlist.join('\n')}',
      );
      expect(
        unallowlisted,
        isEmpty,
        reason:
            'Found H1-only Scaffold screens missing H2 SemanticHeading/CyraSectionHeader:\n${unallowlisted.join('\n')}',
      );
    },
  );
}
