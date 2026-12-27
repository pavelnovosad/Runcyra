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
    'showCyraModalBottomSheet exposes dialog scope with required descriptive label',
    (tester) async {
      final handle = tester.ensureSemantics();
      try {
        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: ElevatedButton(
                  onPressed: () {
                    showCyraModalBottomSheet<void>(
                      context: context,
                      semanticLabel: 'Custom Sheet',
                      builder: (_) => const Text('Sheet Body'),
                    );
                  },
                  child: const Text('Custom'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Custom'));
        await tester.pumpAndSettle();
        _expectDialogScope(tester, 'Custom Sheet');
      } finally {
        handle.dispose();
      }
    },
  );

  testWidgets('modal wrappers reject empty labels in debug mode', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Column(
              children: [
                ElevatedButton(
                  onPressed: () {
                    expect(
                      () => showCyraModalBottomSheet<void>(
                        context: context,
                        semanticLabel: '   ',
                        builder: (_) => const Text('Body'),
                      ),
                      throwsAssertionError,
                    );
                  },
                  child: const Text('EmptyCyra'),
                ),
                ElevatedButton(
                  onPressed: () {
                    expect(
                      () => CyraModal.showBottomSheet<void>(
                        context: context,
                        child: const Text('Body'),
                      ),
                      throwsAssertionError,
                    );
                  },
                  child: const Text('EmptyBottom'),
                ),
                ElevatedButton(
                  onPressed: () {
                    expect(
                      () => CyraModal.showActionSheet<void>(
                        context: context,
                        actions: const [
                          CyraActionSheetItem<String>(
                            label: 'Run',
                            value: 'run',
                          ),
                        ],
                      ),
                      throwsAssertionError,
                    );
                  },
                  child: const Text('EmptyAction'),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('EmptyCyra'));
    await tester.tap(find.text('EmptyBottom'));
    await tester.tap(find.text('EmptyAction'));
    await tester.pump();
  });

  testWidgets(
    'CyraModal.showBottomSheet and showActionSheet accept explicit semanticLabel',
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
                        CyraModal.showBottomSheet<void>(
                          context: context,
                          semanticLabel: 'Meet Details Modal',
                          child: const Text('Body'),
                        );
                      },
                      child: const Text('Bottom'),
                    ),
                    ElevatedButton(
                      onPressed: () {
                        CyraModal.showActionSheet<void>(
                          context: context,
                          semanticLabel: 'Workout Actions Modal',
                          actions: const [
                            CyraActionSheetItem<String>(
                              label: 'Run',
                              value: 'run',
                            ),
                          ],
                        );
                      },
                      child: const Text('Action'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Bottom'));
        await tester.pumpAndSettle();
        _expectDialogScope(tester, 'Meet Details Modal');

        await tester.tapAt(const Offset(10, 10));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Action'));
        await tester.pumpAndSettle();
        _expectDialogScope(tester, 'Workout Actions Modal');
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

  test(
    'every Cyra modal sheet call in lib/ supplies a descriptive non-generic label',
    () {
      final callRe = RegExp(
        r'\b(showCyraModalBottomSheet|CyraModal\.showBottomSheet|CyraModal\.showActionSheet)\s*(?:<[^>]*>)?\s*\(',
      );
      final genericLabel = RegExp(
        r"""(?:semanticLabel|title)\s*:\s*['"](?:Dialog|Sheet|Action sheet)['"]""",
      );
      final offenders = <String>[];

      for (final entity in Directory('lib').listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final path = entity.path.replaceAll('\\', '/');
        if (path == 'lib/widgets/cyra/modal_semantics_scope.dart' ||
            path == 'lib/widgets/cyra/cyra_modal.dart') {
          continue;
        }
        final lines = entity.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          final m = callRe.firstMatch(lines[i]);
          if (m == null) continue;
          final kind = m.group(1)!;
          final window = lines
              .sublist(i, (i + 12).clamp(0, lines.length))
              .join('\n');
          if (kind == 'showCyraModalBottomSheet' &&
              !window.contains('semanticLabel:')) {
            offenders.add('$path:${i + 1} missing semanticLabel');
          } else if (kind != 'showCyraModalBottomSheet' &&
              !window.contains('title:') &&
              !window.contains('semanticLabel:')) {
            offenders.add('$path:${i + 1} missing title/semanticLabel');
          }
          if (genericLabel.hasMatch(window)) {
            offenders.add('$path:${i + 1} uses generic label');
          }
        }
      }

      expect(
        offenders,
        isEmpty,
        reason: 'Modal sheet label violations: $offenders',
      );
    },
  );
}
