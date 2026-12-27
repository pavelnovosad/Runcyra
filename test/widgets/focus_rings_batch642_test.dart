import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:athletics_app/theme/app_theme.dart';
import 'package:athletics_app/widgets/common/accessible_map_scope.dart';
import 'package:athletics_app/widgets/effects/spatial_3d_coverflow.dart';

void main() {
  testWidgets(
    'AccessibleMapScope renders foreground focus ring border when focused via keyboard',
    (tester) async {
      final controller = MapController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                const TextField(decoration: InputDecoration(labelText: 'Pre')),
                SizedBox(
                  height: 200,
                  child: AccessibleMapScope(
                    label: 'Route map',
                    mapController: controller,
                    child: const ColoredBox(color: Colors.grey),
                  ),
                ),
              ],
            ),
          ),
        ),
      );

      await tester.tap(find.byType(TextField));
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();

      final boxes = tester.widgetList<DecoratedBox>(
        find.descendant(
          of: find.byType(AccessibleMapScope),
          matching: find.byType(DecoratedBox),
        ),
      );
      final hasFocusBorder = boxes.any((box) {
        if (box.position != DecorationPosition.foreground) return false;
        final dec = box.decoration;
        if (dec is! BoxDecoration) return false;
        final border = dec.border;
        return border is Border &&
            border.top.color == AppTheme.focusRingColor &&
            border.top.width >= 2.0;
      });
      expect(hasFocusBorder, isTrue);
    },
  );

  testWidgets(
    'Spatial3DCoverflow renders foreground focus ring border when focused',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                const TextField(decoration: InputDecoration(labelText: 'Pre')),
                Expanded(
                  child: Spatial3DCoverflow(
                    itemCount: 3,
                    semanticLabel: 'Deck',
                    itemBuilder: (_, index, _) => ColoredBox(
                      color: Colors.blueGrey,
                      child: Center(child: Text('Item $index')),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );

      await tester.tap(find.byType(TextField));
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();

      final boxes = tester.widgetList<DecoratedBox>(
        find.descendant(
          of: find.byType(Spatial3DCoverflow),
          matching: find.byType(DecoratedBox),
        ),
      );
      final hasFocusBorder = boxes.any((box) {
        if (box.position != DecorationPosition.foreground) return false;
        final dec = box.decoration;
        if (dec is! BoxDecoration) return false;
        final border = dec.border;
        return border is Border &&
            border.top.color == AppTheme.focusRingColor &&
            border.top.width >= 2.0;
      });
      expect(hasFocusBorder, isTrue);
    },
  );

  test(
    'training_plan_screen and add_edit_training_session_screen wire focus rings',
    () {
      final planSrc = File(
        'lib/screens/training/training_plan_screen.dart',
      ).readAsStringSync();
      expect(planSrc, contains('_coachDeckFocused'));
      expect(planSrc, contains('AppTheme.focusRingColor'));

      final editSrc = File(
        'lib/screens/training/add_edit_training_session_screen.dart',
      ).readAsStringSync();
      expect(editSrc, contains('hoursFocused'));
      expect(editSrc, contains('minutesFocused'));
      expect(editSrc, contains('AppTheme.focusRingColor'));
    },
  );
}
