import 'dart:io';

import 'package:athletics_app/widgets/common/accessible_map_scope.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';

SemanticsNode? _findNode(
  SemanticsNode node,
  bool Function(SemanticsNode) predicate,
) {
  if (predicate(node)) return node;
  SemanticsNode? hit;
  node.visitChildren((child) {
    hit ??= _findNode(child, predicate);
    return hit == null;
  });
  return hit;
}

void main() {
  testWidgets(
    'AccessibleMapScope exposes label, keyboard hint, and preserves child controls',
    (tester) async {
      final handle = tester.ensureSemantics();
      final controller = MapController();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AccessibleMapScope(
              label: 'Interactive map',
              mapController: controller,
              child: const Center(child: Text('Pin')),
            ),
          ),
        ),
      );
      await tester.pump();

      final root = tester
          .binding
          .renderViews
          .first
          .owner!
          .semanticsOwner!
          .rootSemanticsNode!;
      final node = _findNode(
        root,
        (n) =>
            n.getSemanticsData().label == 'Interactive map' &&
            n.getSemanticsData().hint.contains('arrow keys'),
      );
      expect(node, isNotNull);
      expect(find.text('Pin'), findsOneWidget);
      handle.dispose();
    },
  );

  test(
    'all 10 FlutterMap viewports in lib/ are wrapped in AccessibleMapScope',
    () {
      var total = 0;
      final unwrapped = <String>[];
      for (final entity in Directory('lib').listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final text = entity.readAsStringSync();
        final lines = text.split('\n');
        for (var i = 0; i < lines.length; i++) {
          if (!lines[i].contains('FlutterMap(')) continue;
          total++;
          final prevStart = (i - 6).clamp(0, lines.length);
          final prev = lines.sublist(prevStart, i + 1).join('\n');
          if (!prev.contains('AccessibleMapScope(')) {
            unwrapped.add('${entity.path}:${i + 1}');
          }
        }
      }
      expect(total, greaterThanOrEqualTo(10));
      expect(
        unwrapped,
        isEmpty,
        reason:
            'FlutterMap missing AccessibleMapScope:\n${unwrapped.join('\n')}',
      );
    },
  );
}
