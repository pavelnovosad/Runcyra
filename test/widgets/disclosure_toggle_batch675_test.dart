import 'dart:io';
import 'dart:ui';

import 'package:athletics_app/widgets/cyra/accessible_draggable_sheet.dart';
import 'package:athletics_app/widgets/cyra/cyra_disclosure_toggle.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

SemanticsNode? _findExpandedNode(SemanticsNode node) {
  if (node.getSemanticsData().flagsCollection.isExpanded != Tristate.none) {
    return node;
  }
  SemanticsNode? hit;
  node.visitChildren((child) {
    hit ??= _findExpandedNode(child);
    return hit == null;
  });
  return hit;
}

void main() {
  testWidgets(
    'CyraDisclosureToggle merges expanded state cleanly on IconButton and focusable targets',
    (tester) async {
      final handle = tester.ensureSemantics();
      var expanded = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => Column(
                children: [
                  CyraDisclosureToggle(
                    isExpanded: expanded,
                    child: IconButton(
                      tooltip: 'Toggle details',
                      icon: const Icon(Icons.expand_more),
                      onPressed: () => setState(() => expanded = !expanded),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final before = _findExpandedNode(
        tester.getSemantics(find.byType(MaterialApp)),
      );
      expect(before, isNotNull);
      expect(
        before!.getSemanticsData().flagsCollection.isExpanded,
        Tristate.isFalse,
      );
      bool hasButton(SemanticsNode n) {
        if (n.getSemanticsData().flagsCollection.isButton) return true;
        var found = false;
        n.visitChildren((c) {
          if (!found) found = hasButton(c);
          return !found;
        });
        return found;
      }

      expect(hasButton(before), isTrue);

      await tester.tap(find.byType(IconButton));
      await tester.pump();

      final after = _findExpandedNode(
        tester.getSemantics(find.byType(MaterialApp)),
      );
      expect(after, isNotNull);
      expect(
        after!.getSemanticsData().flagsCollection.isExpanded,
        Tristate.isTrue,
      );

      // Focusable variant exposes button + expanded state on one node.
      var customExpanded = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => CyraDisclosureToggle.focusable(
                isExpanded: customExpanded,
                onTap: () => setState(() => customExpanded = !customExpanded),
                child: const Text('More'),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final customBefore = _findExpandedNode(
        tester.getSemantics(find.byType(MaterialApp)),
      );
      expect(customBefore, isNotNull);
      expect(customBefore!.getSemanticsData().flagsCollection.isButton, isTrue);
      expect(
        customBefore.getSemanticsData().flagsCollection.isExpanded,
        Tristate.isFalse,
      );

      await tester.tap(find.text('More'));
      await tester.pump();

      final customAfter = _findExpandedNode(
        tester.getSemantics(find.byType(MaterialApp)),
      );
      expect(customAfter, isNotNull);
      expect(
        customAfter!.getSemanticsData().flagsCollection.isExpanded,
        Tristate.isTrue,
      );

      handle.dispose();
    },
  );

  testWidgets('AccessibleDraggableSheet resize button exposes expanded state', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AccessibleDraggableSheet(
            builder: (context, controller) => ListView(
              controller: controller,
              children: const [SizedBox(height: 100)],
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    final node = _findExpandedNode(
      tester.getSemantics(find.byType(MaterialApp)),
    );
    expect(node, isNotNull);
    expect(
      node!.getSemanticsData().flagsCollection.isExpanded,
      Tristate.isFalse,
    );

    handle.dispose();
  });

  test(
    'source regression: all 7 disclosure sites use CyraDisclosureToggle and no Expand/Collapse IconButton omits expanded semantics',
    () {
      const migrated = <String>[
        'lib/widgets/cyra/accessible_draggable_sheet.dart',
        'lib/widgets/profile/profile_equipment_section.dart',
        'lib/screens/training/activity_recording_screen.dart',
        'lib/screens/training/cardio_drift_screen.dart',
        'lib/screens/command_deck_screen.dart',
        'lib/screens/training/training_log_screen.dart',
        'lib/widgets/training/matched_run_history_card.dart',
      ];
      for (final path in migrated) {
        expect(
          File(path).readAsStringSync(),
          contains('CyraDisclosureToggle'),
          reason: '$path must adopt CyraDisclosureToggle',
        );
      }

      // Scan lib/ for explicit Expand/Collapse sheet/panel tooltips lacking expanded:/CyraDisclosureToggle.
      var examined = 0;
      final offenders = <String>[];
      final pat = RegExp(
        r"tooltip:\s*[^,]{0,120}'(?:Expand|Collapse) sheet'|tooltip:\s*[^,]{0,120}'(?:Show|Hide) map'",
        dotAll: true,
      );
      for (final entity in Directory('lib').listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final src = entity.readAsStringSync();
        for (final m in pat.allMatches(src)) {
          examined++;
          final start = (m.start - 600).clamp(0, src.length);
          final ctx = src.substring(start, m.end);
          if (!ctx.contains('CyraDisclosureToggle') &&
              !ctx.contains('expanded:')) {
            final line = '\n'.allMatches(src.substring(0, m.start)).length + 1;
            offenders.add('${entity.path}:$line');
          }
        }
      }
      expect(examined, greaterThanOrEqualTo(2));
      expect(
        offenders,
        isEmpty,
        reason: 'Disclosure controls missing expanded semantics:\n$offenders',
      );
    },
  );
}
