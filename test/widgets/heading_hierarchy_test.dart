import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Semantics exposes headingLevel 1, 2, and 3 cleanly', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: <Widget>[
              Semantics(
                header: true,
                headingLevel: 1,
                child: const Text('Page'),
              ),
              Semantics(
                header: true,
                headingLevel: 2,
                child: const Text('Section'),
              ),
              Semantics(
                header: true,
                headingLevel: 3,
                child: const Text('Card'),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);

    expect(
      tester.getSemantics(find.text('Page')).getSemanticsData().headingLevel,
      1,
    );
    expect(
      tester.getSemantics(find.text('Section')).getSemanticsData().headingLevel,
      2,
    );
    expect(
      tester.getSemantics(find.text('Card')).getSemanticsData().headingLevel,
      3,
    );

    handle.dispose();
  });

  test(
    'zero flat Semantics(header: true) without headingLevel remain in lib/',
    () {
      final headerTrue = RegExp(r'\bheader\s*:\s*true\b');
      final missing = <String>[];
      var withLevel = 0;

      for (final entity in Directory('lib').listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final path = entity.path.replaceAll('\\', '/');
        final lines = entity.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          if (!headerTrue.hasMatch(lines[i])) continue;
          final start = (i - 2).clamp(0, lines.length);
          final end = (i + 5).clamp(0, lines.length);
          final window = lines.sublist(start, end).join('\n');
          if (window.contains('headingLevel')) {
            withLevel++;
          } else {
            missing.add('$path:${i + 1}');
          }
        }
      }

      expect(withLevel, greaterThanOrEqualTo(250));
      expect(
        missing,
        isEmpty,
        reason:
            'Found Semantics(header: true) without headingLevel:\n${missing.join('\n')}',
      );
    },
  );
}
