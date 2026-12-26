import 'dart:ui' show Tristate;

import 'package:athletics_app/widgets/common/error_boundary.dart';
import 'package:athletics_app/widgets/cyra/cyra_focusable_tap.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('CyraFocusableTap exposes expanded/collapsed semantics', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    try {
      bool expanded = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => CyraFocusableTap(
                expanded: expanded,
                semanticLabel: 'Details',
                onTap: () => setState(() => expanded = !expanded),
                child: const Text('Toggle'),
              ),
            ),
          ),
        ),
      );

      expect(
        tester
            .getSemantics(find.byType(CyraFocusableTap))
            .flagsCollection
            .isExpanded,
        Tristate.isFalse,
      );

      await tester.tap(find.byType(CyraFocusableTap));
      await tester.pump();

      expect(
        tester
            .getSemantics(find.byType(CyraFocusableTap))
            .flagsCollection
            .isExpanded,
        Tristate.isTrue,
      );
    } finally {
      handle.dispose();
    }
  });

  testWidgets('DegradedStateWidget exposes expanded state on detail toggle', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    try {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DegradedStateWidget(
              message: 'Failed to load',
              screenName: 'TestScreen',
              errorDetail: 'Sample error trace',
              onRetry: () {},
            ),
          ),
        ),
      );

      final toggle = find.byType(CyraFocusableTap).first;
      expect(
        tester.getSemantics(toggle).flagsCollection.isExpanded,
        Tristate.isFalse,
      );

      await tester.tap(toggle);
      await tester.pump();

      expect(
        tester.getSemantics(toggle).flagsCollection.isExpanded,
        Tristate.isTrue,
      );
    } finally {
      handle.dispose();
    }
  });
}
