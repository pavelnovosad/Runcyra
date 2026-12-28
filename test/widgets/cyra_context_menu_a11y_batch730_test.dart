import 'dart:ui' show Tristate;

import 'package:athletics_app/widgets/cyra/cyra_context_menu.dart';
import 'package:athletics_app/widgets/cyra/juice_metrics.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void _collectButtonLabels(SemanticsNode node, List<String> out) {
  final data = node.getSemanticsData();
  if (data.flagsCollection.isButton) {
    out.add(data.label);
  }
  node.visitChildren((child) {
    _collectButtonLabels(child, out);
    return true;
  });
}

void main() {
  group('Batch 730 CyraContextMenu a11y (00e8656e)', () {
    testWidgets(
      'TopLitSurface + CyraContextMenu.show exposes single button role, Enter invokes onTap, Shift+F10 opens menu',
      (tester) async {
        final handle = tester.ensureSemantics();
        var opened = 0;
        var deleted = 0;
        final cardKey = GlobalKey();
        try {
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: Builder(
                  builder: (ctx) => TopLitSurface(
                    key: cardKey,
                    onTap: () => opened++,
                    onLongPress: () => CyraContextMenu.show(
                      ctx,
                      targetKey: cardKey,
                      actions: <CyraContextMenuAction>[
                        CyraContextMenuAction(
                          label: 'Edit Workout',
                          onTap: () {},
                        ),
                        CyraContextMenuAction(
                          label: 'Delete Workout',
                          isDestructive: true,
                          onTap: () => deleted++,
                        ),
                      ],
                      preview: const Text('Preview Copy'),
                    ),
                    child: const Text('Morning 10K'),
                  ),
                ),
              ),
            ),
          );
          await tester.pump();

          final buttons = <String>[];
          _collectButtonLabels(
            tester.getSemantics(find.byType(TopLitSurface)),
            buttons,
          );
          expect(buttons, hasLength(1));

          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump();
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await tester.pump();
          expect(opened, 1);

          await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
          await tester.sendKeyEvent(LogicalKeyboardKey.f10);
          await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
          await tester.pumpAndSettle();

          expect(find.text('Edit Workout'), findsOneWidget);
          expect(find.text('Delete Workout'), findsOneWidget);
          expect(deleted, 0);
        } finally {
          handle.dispose();
        }
      },
    );

    testWidgets(
      'non-tappable CyraContextMenu does not announce a button role and exposes long-press/custom action',
      (tester) async {
        final handle = tester.ensureSemantics();
        try {
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: CyraContextMenu(
                  actions: <CyraContextMenuAction>[
                    CyraContextMenuAction(label: 'Share Card', onTap: () {}),
                  ],
                  child: const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('Static Header'),
                  ),
                ),
              ),
            ),
          );
          await tester.pump();

          final buttons = <String>[];
          _collectButtonLabels(
            tester.getSemantics(find.byType(CyraContextMenu)),
            buttons,
          );
          expect(buttons, isEmpty);

          final nodeData = tester
              .getSemantics(find.byType(CyraContextMenu))
              .getSemanticsData();
          expect(nodeData.actions & SemanticsAction.longPress.index, isNonZero);
        } finally {
          handle.dispose();
        }
      },
    );

    testWidgets(
      'overlay isolates preview from tap/focus/semantics, focuses first action, and emits label once',
      (tester) async {
        final handle = tester.ensureSemantics();
        var previewTapped = 0;
        var primaryActivated = 0;
        try {
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: Center(
                  child: CyraContextMenu(
                    preview: GestureDetector(
                      key: const Key('preview-tap'),
                      onTap: () => previewTapped++,
                      child: const Text('Live Preview Label'),
                    ),
                    actions: <CyraContextMenuAction>[
                      CyraContextMenuAction(
                        label: 'Primary Action',
                        icon: Icons.edit,
                        onTap: () => primaryActivated++,
                      ),
                      CyraContextMenuAction(
                        label: 'Secondary Action',
                        onTap: () {},
                      ),
                    ],
                    child: const Text('Trigger Card'),
                  ),
                ),
              ),
            ),
          );

          await tester.longPress(find.text('Trigger Card'));
          await tester.pumpAndSettle();

          // Initial focus lands on the first action row before any tap.
          final firstActionElement = tester.element(
            find.text('Primary Action'),
          );
          expect(Focus.of(firstActionElement).hasPrimaryFocus, isTrue);

          final overlayButtons = <String>[];
          _collectButtonLabels(
            tester.getSemantics(find.byType(MaterialApp)),
            overlayButtons,
          );
          expect(overlayButtons, contains('Primary Action'));
          expect(
            overlayButtons.where((l) => l.contains('Live Preview Label')),
            isEmpty,
          );
          // Action row label must equal 'Primary Action' once, never duplicated.
          final primaryLabels = overlayButtons
              .where((l) => l.contains('Primary Action'))
              .toList();
          expect(primaryLabels, <String>['Primary Action']);

          // Pressing Enter activates the focused first action.
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await tester.pumpAndSettle();
          expect(primaryActivated, 1);

          // Re-open menu and confirm semantic tap invokes Primary Action and exposes focus state.
          await tester.longPress(find.text('Trigger Card'));
          await tester.pumpAndSettle();

          SemanticsNode? primaryButtonNode;
          void findPrimaryNode(SemanticsNode node) {
            final d = node.getSemanticsData();
            if (d.flagsCollection.isButton && d.label == 'Primary Action') {
              primaryButtonNode = node;
              return;
            }
            node.visitChildren((child) {
              if (primaryButtonNode == null) findPrimaryNode(child);
              return true;
            });
          }

          findPrimaryNode(tester.getSemantics(find.byType(MaterialApp)));
          expect(primaryButtonNode, isNotNull);
          final primaryData = primaryButtonNode!.getSemanticsData();
          expect(primaryData.label, 'Primary Action');
          expect(primaryData.flagsCollection.isButton, isTrue);
          expect(primaryData.flagsCollection.isFocused, Tristate.isTrue);
          expect(primaryData.hasAction(SemanticsAction.tap), isTrue);

          primaryButtonNode!.owner!.performAction(
            primaryButtonNode!.id,
            SemanticsAction.tap,
          );
          await tester.pumpAndSettle();
          expect(primaryActivated, 2);
          expect(find.text('Primary Action'), findsNothing);

          // Re-open menu and confirm preview tap is ignored (passes through to backdrop).
          await tester.longPress(find.text('Trigger Card'));
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const Key('preview-tap')),
            warnIfMissed: false,
          );
          await tester.pumpAndSettle();
          expect(previewTapped, 0);
        } finally {
          handle.dispose();
        }
      },
    );
  });
}
