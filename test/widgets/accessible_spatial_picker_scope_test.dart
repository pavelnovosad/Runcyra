import 'dart:ui';

import 'package:athletics_app/widgets/common/accessible_spatial_picker_scope.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'AccessibleSpatialPickerScope exposes button/selected semantics and passes pointer events through',
    (tester) async {
      final handle = tester.ensureSemantics();
      String selected = 'a';
      int canvasTaps = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                return SizedBox(
                  width: 200,
                  height: 200,
                  child: AccessibleSpatialPickerScope(
                    label: 'Test spatial picker',
                    targets: [
                      AccessibleSpatialTarget(
                        id: 'a',
                        label: 'Target A',
                        selected: selected == 'a',
                        bounds: const Rect.fromLTRB(0, 0, 0.5, 1),
                        onSelect: () => setState(() => selected = 'a'),
                      ),
                      AccessibleSpatialTarget(
                        id: 'b',
                        label: 'Target B',
                        selected: selected == 'b',
                        bounds: const Rect.fromLTRB(0.5, 0, 1, 1),
                        onSelect: () => setState(() => selected = 'b'),
                      ),
                    ],
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => canvasTaps++,
                      child: const SizedBox.expand(),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      );

      final semanticsA = tester.getSemantics(find.bySemanticsLabel('Target A'));
      final semanticsB = tester.getSemantics(find.bySemanticsLabel('Target B'));
      expect(semanticsA.flagsCollection.isButton, isTrue);
      expect(semanticsA.flagsCollection.isSelected, isNot(Tristate.none));
      expect(semanticsA.flagsCollection.isSelected, Tristate.isTrue);
      expect(semanticsB.flagsCollection.isButton, isTrue);
      expect(semanticsB.flagsCollection.isSelected, Tristate.isFalse);
      expect(
        semanticsB.getSemanticsData().hasAction(SemanticsAction.tap),
        isTrue,
      );

      // Pointer tap passes straight through overlay to underlying GestureDetector.
      await tester.tap(find.byType(AccessibleSpatialPickerScope));
      await tester.pump();
      expect(canvasTaps, 1);

      // SemanticsAction.tap invokes target callback.
      tester.semantics.performAction(
        find.semantics.byLabel('Target B'),
        SemanticsAction.tap,
      );
      await tester.pump();
      expect(selected, 'b');

      // Keyboard arrow movement + Enter activates target A again.
      final targetNodes = tester.widgetList<Focus>(
        find.descendant(
          of: find.byType(AccessibleSpatialPickerScope),
          matching: find.byType(Focus),
        ),
      );
      targetNodes.last.focusNode!.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(selected, 'a');

      handle.dispose();
    },
  );
}
