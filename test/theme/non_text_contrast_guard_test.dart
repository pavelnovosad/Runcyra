import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'lib/ contains zero low-contrast SC 1.4.11 overrides in OutlineInputBorder, LinearProgressIndicator, or OutlinedButton',
    () {
      final libDir = Directory('lib');
      expect(libDir.existsSync(), isTrue);

      final lowPat = RegExp(
        r'(Colors\.(?:black|white)\.with(?:Values\s*\(\s*alpha:\s*(0?\.\d+)|Opacity\s*\(\s*(0?\.\d+))|Colors\.(?:white(?:10|12|24|30)|black12|black26)|Color\(\s*0xFFE5E5EA\s*\)|AppTheme\.shellSurfaceAlt)',
      );
      final blockSpecs = <String, RegExp>{
        'OutlineInputBorder': RegExp(r'OutlineInputBorder\s*\('),
        'LinearProgressIndicator': RegExp(r'LinearProgressIndicator\s*\('),
        'OutlinedButton': RegExp(r'OutlinedButton(?:\.icon)?\.styleFrom\s*\('),
      };

      final violations = <String>[];
      final dartFiles =
          libDir
              .listSync(recursive: true)
              .whereType<File>()
              .where((f) => f.path.endsWith('.dart'))
              .toList()
            ..sort((a, b) => a.path.compareTo(b.path));

      for (final file in dartFiles) {
        final text = file.readAsStringSync();
        final lines = text.split('\n');
        for (final entry in blockSpecs.entries) {
          final label = entry.key;
          for (final match in entry.value.allMatches(text)) {
            final start = match.start;
            var depth = 0;
            var end = start;
            for (var k = match.end - 1; k < text.length; k++) {
              if (text[k] == '(') {
                depth++;
              } else if (text[k] == ')') {
                depth--;
                if (depth == 0) {
                  end = k + 1;
                  break;
                }
              }
            }
            final snippet = text.substring(start, end);
            for (final lm in lowPat.allMatches(snippet)) {
              final alphaStr = lm.group(2) ?? lm.group(3);
              if (alphaStr != null) {
                final alpha = double.tryParse(alphaStr);
                if (alpha != null && alpha >= 0.42) continue;
              }
              if (label == 'LinearProgressIndicator') {
                final pre = snippet.substring(
                  (lm.start - 60).clamp(0, snippet.length),
                  lm.start,
                );
                if (!pre.contains('backgroundColor')) continue;
              }
              if (label == 'OutlinedButton') {
                final pre = snippet.substring(
                  (lm.start - 90).clamp(0, snippet.length),
                  lm.start,
                );
                if (!pre.contains('side:')) continue;
              }
              final absPos = start + lm.start;
              final lineNo = text.substring(0, absPos).split('\n').length;
              violations.add(
                '${file.path}:$lineNo [$label]: ${lines[lineNo - 1].trim()}',
              );
            }
          }
        }
      }

      expect(
        violations,
        isEmpty,
        reason:
            'Found low-contrast SC 1.4.11 override(s) (use '
            'AppTheme.inputBorderColor / outlinedButtonBorderColor / '
            'progressTrackColor on light surfaces, or '
            'SovereignColors.controlBorder / progressTrack on dark surfaces):\n'
            '${violations.join('\n')}',
      );
    },
  );
}
