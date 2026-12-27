import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'all Slider and Slider.adaptive widgets in lib/ declare semanticFormatterCallback and label',
    () {
      final pat = RegExp(
        r'\b(?:Slider(?:\.adaptive)?|AccessibleAdaptiveSlider)\(',
      );
      final missingFmt = <String>[];
      final missingLbl = <String>[];
      var total = 0;

      for (final entity in Directory('lib').listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final path = entity.path.replaceAll('\\', '/');
        final lines = entity.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          if (!pat.hasMatch(lines[i])) continue;
          if (lines[i].contains('const AccessibleAdaptiveSlider(')) continue;
          total++;
          final prevStart = (i - 22).clamp(0, lines.length);
          final prev = lines.sublist(prevStart, i + 1).join('\n');
          final end = (i + 40).clamp(0, lines.length);
          final block = lines.sublist(i, end).join('\n');

          if (!block.contains('semanticFormatterCallback:')) {
            missingFmt.add('$path:${i + 1}');
          }
          if (!(prev.contains('Semantics(') && prev.contains('label:'))) {
            missingLbl.add('$path:${i + 1}');
          }
        }
      }

      // 7 sliders inside dead gym_anatomy parts were removed in batch 710.
      expect(total, greaterThanOrEqualTo(63));
      expect(
        missingFmt,
        isEmpty,
        reason:
            'Sliders missing semanticFormatterCallback:\n${missingFmt.join('\n')}',
      );
      expect(
        missingLbl,
        isEmpty,
        reason: 'Sliders missing Semantics(label:):\n${missingLbl.join('\n')}',
      );
    },
  );
}
