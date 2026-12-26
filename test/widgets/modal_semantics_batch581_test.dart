import 'package:athletics_app/widgets/cyra/cyra.dart';
import 'package:athletics_app/widgets/game/stadium_guide_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

void _expectDialogScope(WidgetTester tester, String expectedLabel) {
  final root = tester.getSemantics(find.byType(MaterialApp));
  SemanticsNode? match;
  void visit(SemanticsNode node) {
    final data = node.getSemanticsData();
    if (data.role == SemanticsRole.dialog &&
        data.flagsCollection.scopesRoute &&
        data.flagsCollection.namesRoute &&
        data.label.contains(expectedLabel)) {
      match = node;
      return;
    }
    node.visitChildren((child) {
      visit(child);
      return match == null;
    });
  }

  visit(root);
  expect(
    match,
    isNotNull,
    reason:
        'Expected SemanticsRole.dialog with scopesRoute & namesRoute containing "$expectedLabel"',
  );
}

void main() {
  testWidgets('ModalSemanticsScope exposes dialog, scopesRoute, namesRoute', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    try {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: ModalSemanticsScope(label: 'Test Modal', child: Text('Body')),
          ),
        ),
      );
      _expectDialogScope(tester, 'Test Modal');
    } finally {
      handle.dispose();
    }
  });

  testWidgets('CyraModal.showBottomSheet exposes dialog scope', (tester) async {
    final handle = tester.ensureSemantics();
    try {
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () {
                  CyraModal.showBottomSheet<void>(
                    context: context,
                    title: 'Sheet Title',
                    child: const Text('Content'),
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      _expectDialogScope(tester, 'Sheet Title');
    } finally {
      handle.dispose();
    }
  });

  testWidgets('CyraModal.showActionSheet exposes dialog scope', (tester) async {
    final handle = tester.ensureSemantics();
    try {
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () {
                  CyraModal.showActionSheet<void>(
                    context: context,
                    title: 'Actions Title',
                    actions: const [
                      CyraActionSheetItem<String>(label: 'Run', value: 'run'),
                    ],
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      _expectDialogScope(tester, 'Actions Title');
    } finally {
      handle.dispose();
    }
  });

  testWidgets('StadiumGuideDialog exposes dialog scope', (tester) async {
    final handle = tester.ensureSemantics();
    try {
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () => StadiumGuideDialog.show(context),
                child: const Text('Guide'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Guide'));
      await tester.pumpAndSettle();
      _expectDialogScope(tester, 'RUNCYRA STADION');
    } finally {
      handle.dispose();
    }
  });
}
