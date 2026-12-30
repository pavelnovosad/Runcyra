import 'dart:io';

import 'package:athletics_app/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppTheme SC 1.4.11 contrast helpers', () {
    test('inputBorder meets >= 3.0:1 on light and dark surfaces', () {
      final light = AppTheme.inputBorder();
      final dark = AppTheme.inputBorder(dark: true);
      expect(
        AppTheme.contrastRatio(light.borderSide.color, AppTheme.shellSurface),
        greaterThanOrEqualTo(3.0),
      );
      expect(
        AppTheme.contrastRatio(
          light.borderSide.color,
          AppTheme.shellBackground,
        ),
        greaterThanOrEqualTo(3.0),
      );
      expect(
        AppTheme.contrastRatio(dark.borderSide.color, AppTheme.primaryDarkBlue),
        greaterThanOrEqualTo(3.0),
      );
      expect(
        AppTheme.contrastRatio(dark.borderSide.color, const Color(0xFF1C1C1E)),
        greaterThanOrEqualTo(3.0),
      );
    });

    test('progressTrackFor meets >= 3.0:1 on light and dark surfaces', () {
      final lightTrack = AppTheme.progressTrackFor(dark: false);
      final darkTrack = AppTheme.progressTrackFor(dark: true);
      expect(
        AppTheme.contrastRatio(lightTrack, AppTheme.shellSurface),
        greaterThanOrEqualTo(3.0),
      );
      expect(
        AppTheme.contrastRatio(lightTrack, AppTheme.shellBackground),
        greaterThanOrEqualTo(3.0),
      );
      expect(
        AppTheme.contrastRatio(darkTrack, AppTheme.primaryDarkBlue),
        greaterThanOrEqualTo(3.0),
      );
      expect(
        AppTheme.contrastRatio(darkTrack, const Color(0xFF141416)),
        greaterThanOrEqualTo(3.0),
      );
    });

    test('accentBorderColor enforces >= 3.0:1 against surface', () {
      for (final accent in const [
        Color(0xFF34C759),
        Color(0xFF007AFF),
        Color(0xFFFF5E3A),
        Color(0xFF38BDF8),
      ]) {
        final lightBorder = AppTheme.accentBorderColor(
          accent,
          surface: AppTheme.shellSurface,
        );
        expect(
          AppTheme.contrastRatio(lightBorder, AppTheme.shellSurface),
          greaterThanOrEqualTo(3.0),
        );
        final darkBorder = AppTheme.accentBorderColor(
          accent,
          surface: AppTheme.primaryDarkBlue,
        );
        expect(
          AppTheme.contrastRatio(darkBorder, AppTheme.primaryDarkBlue),
          greaterThanOrEqualTo(3.0),
        );
      }
    });

    test('outlinedButtonStyle resolves >= 3.0:1 resting border', () {
      final lightStyle = AppTheme.outlinedButtonStyle(
        borderColor: const Color(0xFF34C759),
        surface: AppTheme.shellSurface,
      );
      final side = lightStyle.side!.resolve({})!;
      expect(
        AppTheme.contrastRatio(side.color, AppTheme.shellSurface),
        greaterThanOrEqualTo(3.0),
      );

      final darkStyle = AppTheme.outlinedButtonStyle(dark: true);
      final darkSide = darkStyle.side!.resolve({})!;
      expect(
        AppTheme.contrastRatio(darkSide.color, AppTheme.primaryDarkBlue),
        greaterThanOrEqualTo(3.0),
      );
    });
  });

  test(
    'lib/ contains zero low-contrast SC 1.4.11 overrides in borders or progress tracks',
    () {
      final libDir = Directory('lib');
      expect(libDir.existsSync(), isTrue);

      final lowPat = RegExp(
        r'(Colors\.(?:black|white)\.with(?:Values\s*\(\s*alpha:\s*(0?\.\d+)|Opacity\s*\(\s*(0?\.\d+))|Colors\.(?:white(?:10|12|24|30)|black12|black26)|Colors\.grey\.shade(?:100|200|300)|Color\(\s*0xFF(?:E5E5EA|ECECEF|2A3A50)\s*\)|AppTheme\.shellSurfaceAlt|AppTheme\.shellBorder)',
      );
      final lowAccentAlphaPat = RegExp(
        r'\.with(?:Values\s*\(\s*alpha:\s*(0?\.\d+)|Opacity\s*\(\s*(0?\.\d+))',
      );
      final rawFocusedAccentPat = RegExp(
        r'\bcolor\s*:\s*(?:AppTheme\.greenAccent|_categoryAccent|_accent)\b',
      );
      final blockSpecs = <String, RegExp>{
        'OutlineInputBorder': RegExp(r'OutlineInputBorder\s*\('),
        'UnderlineInputBorder': RegExp(r'UnderlineInputBorder\s*\('),
        'LinearProgressIndicator': RegExp(r'LinearProgressIndicator\s*\('),
        'CircularProgressIndicator': RegExp(r'CircularProgressIndicator\s*\('),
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
            final startLineNo = text.substring(0, start).split('\n').length;
            final startLineText = lines[startLineNo - 1];
            if (startLineText.contains('sc1.4.11-exempt')) continue;

            for (final lm in lowPat.allMatches(snippet)) {
              final alphaStr = lm.group(2) ?? lm.group(3);
              if (alphaStr != null) {
                final alpha = double.tryParse(alphaStr);
                if (alpha != null && alpha >= 0.42) continue;
              }
              if (label == 'LinearProgressIndicator' ||
                  label == 'CircularProgressIndicator') {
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
              if (lines[lineNo - 1].contains('sc1.4.11-exempt')) continue;
              violations.add(
                '${file.path}:$lineNo [$label]: ${lines[lineNo - 1].trim()}',
              );
            }

            // Detect low-alpha UnderlineInputBorder / OutlineInputBorder colors
            if (label == 'UnderlineInputBorder' ||
                label == 'OutlineInputBorder') {
              for (final am in lowAccentAlphaPat.allMatches(snippet)) {
                final alpha = double.tryParse(am.group(1) ?? am.group(2) ?? '');
                if (alpha != null && alpha < 0.70) {
                  final absPos = start + am.start;
                  final lineNo = text.substring(0, absPos).split('\n').length;
                  if (lines[lineNo - 1].contains('sc1.4.11-exempt')) continue;
                  violations.add(
                    '${file.path}:$lineNo [$label low-alpha border]: ${lines[lineNo - 1].trim()}',
                  );
                }
              }
              final preCtx = text.substring(
                (start - 40).clamp(0, start),
                start,
              );
              if (label == 'OutlineInputBorder' &&
                  preCtx.contains('focusedBorder:') &&
                  rawFocusedAccentPat.hasMatch(snippet)) {
                violations.add(
                  '${file.path}:$startLineNo [focusedBorder raw accent]: ${startLineText.trim()}',
                );
              }
            }

            // Detect stacked CircularProgressIndicator(value: 1.0) with low-alpha valueColor
            if (label == 'CircularProgressIndicator' &&
                RegExp(r'\bvalue\s*:\s*1(?:\.0)?\b').hasMatch(snippet) &&
                snippet.contains('valueColor')) {
              for (final am in lowAccentAlphaPat.allMatches(snippet)) {
                final alpha = double.tryParse(am.group(1) ?? am.group(2) ?? '');
                if (alpha != null && alpha < 0.70) {
                  final absPos = start + am.start;
                  final lineNo = text.substring(0, absPos).split('\n').length;
                  if (lines[lineNo - 1].contains('sc1.4.11-exempt')) continue;
                  violations.add(
                    '${file.path}:$lineNo [$label track valueColor]: ${lines[lineNo - 1].trim()}',
                  );
                }
              }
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
            'progressTrackColor / accentBorderColor on light surfaces, or '
            'SovereignColors.controlBorder / progressTrack on dark surfaces):\n'
            '${violations.join('\n')}',
      );
    },
  );
}
