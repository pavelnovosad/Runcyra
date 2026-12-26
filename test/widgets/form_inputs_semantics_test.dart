import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'all TextField/TextFormField/CupertinoTextField widgets in lib/ declare labelText or Semantics(label:)',
    () {
      final pat = RegExp(r'\b(TextField|TextFormField|CupertinoTextField)\(');
      final missing = <String>[];
      var total = 0;

      for (final entity in Directory('lib').listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final path = entity.path.replaceAll('\\', '/');
        final lines = entity.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          if (!pat.hasMatch(lines[i])) continue;
          total++;
          final prevStart = (i - 8).clamp(0, lines.length);
          final prev = lines.sublist(prevStart, i + 1).join('\n');
          final end = (i + 45).clamp(0, lines.length);
          final block = lines.sublist(i, end).join('\n');

          final hasLabel =
              block.contains('labelText:') ||
              (prev.contains('Semantics(') && prev.contains('label:')) ||
              block.contains('_inputDecoration(') ||
              block.contains('_decoration(') ||
              block.contains('fieldDecoration(') ||
              (lines[i].contains('CupertinoTextField(') &&
                  block.contains('placeholder:'));

          if (!hasLabel) {
            missing.add('$path:${i + 1}');
          }
        }
      }

      expect(total, greaterThan(50));
      expect(
        missing,
        isEmpty,
        reason: 'Text inputs missing accessible label:\n${missing.join('\n')}',
      );
    },
  );
}
