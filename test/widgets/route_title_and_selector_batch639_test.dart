import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:athletics_app/widgets/cyra/cyra_route_title.dart';
import 'package:athletics_app/widgets/cyra/cyra_segmented_control.dart';

void main() {
  testWidgets(
    'CyraRouteTitleObserver ignores DialogRoute/ModalBottomSheetRoute push and pop',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          navigatorObservers: <NavigatorObserver>[
            CyraRouteTitleObserver.instance,
          ],
          home: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    settings: const RouteSettings(name: '/privacy_settings'),
                    builder: (pageCtx) => Scaffold(
                      body: ElevatedButton(
                        onPressed: () {
                          showDialog<void>(
                            context: pageCtx,
                            builder: (dialogCtx) => AlertDialog(
                              title: const Text('Confirm'),
                              actions: [
                                TextButton(
                                  onPressed: () =>
                                      Navigator.of(dialogCtx).pop(),
                                  child: const Text('OK'),
                                ),
                              ],
                            ),
                          );
                        },
                        child: const Text('Open dialog'),
                      ),
                    ),
                  ),
                );
              },
              child: const Text('Go'),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Go'));
      await tester.pumpAndSettle();
      expect(
        CyraRouteTitleObserver.instance.activeTitle.value,
        'Privacy Settings',
      );

      await tester.tap(find.text('Open dialog'));
      await tester.pumpAndSettle();
      expect(
        CyraRouteTitleObserver.instance.activeTitle.value,
        'Privacy Settings',
      );

      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(
        CyraRouteTitleObserver.instance.activeTitle.value,
        'Privacy Settings',
      );

      // Verify setActiveTabTitle preserves active tab title on root route pop.
      CyraRouteTitleObserver.instance.setActiveTabTitle('Training');
      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await tester.pumpAndSettle();
      expect(CyraRouteTitleObserver.instance.activeTitle.value, 'Training');

      // Reset observer singleton for subsequent tests.
      CyraRouteTitleObserver.instance.setActiveTabTitle('RunCyra');
    },
  );

  testWidgets(
    'CyraSegmentedControl exposes SemanticsRole.tab without button flag',
    (tester) async {
      final handle = tester.ensureSemantics();

      var value = 'day';
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => CyraSegmentedControl<String>(
                items: const <CyraSegmentItem<String>>[
                  CyraSegmentItem(value: 'day', label: 'Day'),
                  CyraSegmentItem(value: 'week', label: 'Week'),
                ],
                selectedValue: value,
                onChanged: (next) => setState(() => value = next),
              ),
            ),
          ),
        ),
      );

      final dayNode = tester.getSemantics(find.text('Day'));
      expect(dayNode.role, SemanticsRole.tab);
      expect(dayNode.flagsCollection.isButton, isFalse);

      final weekNode = tester.getSemantics(find.text('Week'));
      expect(weekNode.role, SemanticsRole.tab);
      expect(weekNode.flagsCollection.isButton, isFalse);

      handle.dispose();
    },
  );

  test(
    'GymAnatomyAtlasScreen side segment buttons live in radioGroup with inMutuallyExclusiveGroup',
    () {
      final src = File(
        'lib/screens/wellness/gym_anatomy_atlas_screen.dart',
      ).readAsStringSync();
      expect(src, contains('SemanticsRole.radioGroup'));
      final methodIdx = src.indexOf(
        'Widget _buildSideSegmentButton(MuscleViewSide side, String label)',
      );
      expect(methodIdx, greaterThan(0));
      final snippet = src.substring(methodIdx, methodIdx + 400);
      expect(snippet, contains('inMutuallyExclusiveGroup: true'));
    },
  );
}
