import 'dart:io';

import 'package:athletics_app/widgets/cyra/cyra_grouped_list.dart';
import 'package:athletics_app/widgets/cyra/cyra_section_header.dart';
import 'package:athletics_app/widgets/cyra/semantic_heading.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('SemanticHeading exposes headingLevel 1..6 and asserts range', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    try {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: <Widget>[
                for (var level = 1; level <= 6; level++)
                  SemanticHeading(level: level, child: Text('Heading $level')),
              ],
            ),
          ),
        ),
      );
      await tester.pump();

      for (var level = 1; level <= 6; level++) {
        expect(
          tester
              .getSemantics(find.text('Heading $level'))
              .getSemanticsData()
              .headingLevel,
          level,
        );
      }

      expect(
        () => SemanticHeading(level: 0, child: const Text('Bad')),
        throwsAssertionError,
      );
      expect(
        () => SemanticHeading(level: 7, child: const Text('Bad')),
        throwsAssertionError,
      );
    } finally {
      handle.dispose();
    }
  });

  testWidgets(
    'CyraSectionHeader and CyraGroupedSection forward custom headingLevel',
    (tester) async {
      final handle = tester.ensureSemantics();
      try {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: Column(
                children: <Widget>[
                  CyraSectionHeader(title: 'Default Header'),
                  CyraSectionHeader(title: 'Sub Header', headingLevel: 3),
                  CyraGroupedSection(
                    header: 'Grouped H3',
                    headingLevel: 3,
                    children: <Widget>[Text('Row')],
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pump();

        expect(
          tester
              .getSemantics(find.text('DEFAULT HEADER'))
              .getSemanticsData()
              .headingLevel,
          2,
        );
        expect(
          tester
              .getSemantics(find.text('SUB HEADER'))
              .getSemanticsData()
              .headingLevel,
          3,
        );
        expect(
          tester
              .getSemantics(find.text('GROUPED H3'))
              .getSemanticsData()
              .headingLevel,
          3,
        );
      } finally {
        handle.dispose();
      }
    },
  );

  test(
    'top-level hierarchy anomalies remain fixed in Map, TalentHud, and TrainingShell',
    () {
      final headingRe = RegExp(r'headingLevel\s*:\s*(\d)');

      // MainShell's dead _openWorkspaceSheet was removed in batch 710; each
      // IndexedStack tab provides its own level-1 heading.
      for (final path in const <String>[
        'lib/screens/map/map_screen.dart',
        'lib/widgets/talent/talent_hud.dart',
        'lib/screens/training/training_shell.dart',
      ]) {
        final content = File(path).readAsStringSync();
        final levels = headingRe
            .allMatches(content)
            .map((m) => int.parse(m.group(1)!))
            .toList();
        expect(
          levels,
          contains(1),
          reason: '$path must declare a headingLevel: 1',
        );
        expect(
          levels.first,
          1,
          reason: '$path first heading must be level 1, got $levels',
        );
      }

      final talentHud = File(
        'lib/widgets/talent/talent_hud.dart',
      ).readAsStringSync();
      expect(
        talentHud.contains(
          "headingLevel: 3,\n                        child: Text(\n                          'TALENTOVÝ NEXUS'",
        ),
        isFalse,
        reason: 'TALENTOVÝ NEXUS eyebrow must not be a heading',
      );
    },
  );
}
