import 'dart:io';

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

  testWidgets(
    'showCyraModalBottomSheet exposes dialog scope with custom and default labels',
    (tester) async {
      final handle = tester.ensureSemantics();
      try {
        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: Column(
                  children: [
                    ElevatedButton(
                      onPressed: () {
                        showCyraModalBottomSheet<void>(
                          context: context,
                          semanticLabel: 'Custom Sheet',
                          builder: (_) => const Text('Sheet Body'),
                        );
                      },
                      child: const Text('Custom'),
                    ),
                    ElevatedButton(
                      onPressed: () {
                        showCyraModalBottomSheet<void>(
                          context: context,
                          builder: (_) => const Text('Default Sheet Body'),
                        );
                      },
                      child: const Text('Default'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Custom'));
        await tester.pumpAndSettle();
        _expectDialogScope(tester, 'Custom Sheet');

        // Dismiss via modal barrier
        await tester.tapAt(const Offset(10, 10));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Default'));
        await tester.pumpAndSettle();
        _expectDialogScope(tester, 'Dialog');
      } finally {
        handle.dispose();
      }
    },
  );

  test(
    'every showModalBottomSheet call in lib/ uses ModalSemanticsScope and barrierLabel',
    () {
      final offenders = <String>[];
      final rawCall = RegExp(r'\bshowModalBottomSheet\s*(?:<[^>]*>)?\s*\(');
      const allowedDirect = <String>{
        'lib/widgets/cyra/modal_semantics_scope.dart',
        'lib/widgets/cyra/cyra_modal.dart',
        'lib/screens/training/activity_recording_screen.dart',
        'lib/screens/map/mapy_route_planner_screen.dart',
      };

      for (final entity in Directory('lib').listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final path = entity.path.replaceAll('\\', '/');
        if (allowedDirect.contains(path)) continue;
        final content = entity.readAsStringSync();
        if (rawCall.hasMatch(content)) {
          offenders.add(path);
        }
      }

      expect(
        offenders,
        isEmpty,
        reason:
            'Unwrapped showModalBottomSheet calls remain (use showCyraModalBottomSheet): $offenders',
      );
    },
  );
}
