import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:athletics_app/screens/nutrition/nutrition_tips_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('NutritionTipsScreen AppBar switch exposes semantic label', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();

    await tester.pumpWidget(const MaterialApp(home: NutritionTipsScreen()));
    await tester.pump();
    expect(tester.takeException(), isNull);

    final switchNode = tester.getSemantics(find.byType(Switch));
    expect(switchNode.label, 'Technical view');
    expect(switchNode.flagsCollection.isToggled, Tristate.isTrue);

    await tester.tap(find.byType(Switch));
    await tester.pump();
    expect(tester.takeException(), isNull);

    handle.dispose();
  });

  test(
    'all native switches and dropdowns in lib/ have semantic labels or labelText',
    () {
      final controlPattern = RegExp(
        r'\b(Switch(?:\.adaptive)?|CupertinoSwitch|DropdownButton(?:FormField)?(?:<[^>]+>)?)\(',
      );
      final missing = <String>[];

      final libDir = Directory('lib');
      for (final entity in libDir.listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final normalizedPath = entity.path.replaceAll('\\', '/');
        if (normalizedPath.endsWith('lib/widgets/cyra/cyra_switch.dart')) {
          continue;
        }
        final lines = entity.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          final match = controlPattern.firstMatch(lines[i]);
          if (match == null) continue;
          final kind = match.group(1)!;

          final start = (i - 8) < 0 ? 0 : i - 8;
          final preceding = lines.sublist(start, i + 1).join('\n');
          final hasSemanticLabel =
              preceding.contains('Semantics(') && preceding.contains('label:');

          var hasDecorationLabel = false;
          if (kind.startsWith('DropdownButtonFormField')) {
            final end = (i + 45) > lines.length ? lines.length : i + 45;
            final window = lines.sublist(i, end).join('\n');
            hasDecorationLabel =
                window.contains('labelText:') ||
                window.contains('_decoration(') ||
                window.contains('_inputDecoration(');
          }

          if (!hasSemanticLabel && !hasDecorationLabel) {
            missing.add('$normalizedPath:${i + 1} ($kind)');
          }
        }
      }

      expect(
        missing,
        isEmpty,
        reason:
            'Native switches/dropdowns without Semantics(label:) or labelText:\n${missing.join('\n')}',
      );
    },
  );
}
