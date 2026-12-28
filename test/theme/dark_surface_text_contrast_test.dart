import 'dart:io';

import 'package:athletics_app/theme/app_theme.dart';
import 'package:athletics_app/widgets/live/live_training_bar.dart';
import 'package:athletics_app/widgets/social/athlete_connections_sheet.dart';
import 'package:athletics_app/widgets/space_command_surfaces.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SovereignColors dark typography token contrast (WCAG 2.2 SC 1.4.3)', () {
    const tokens = <String, Color>{
      'textPrimary': SovereignColors.textPrimary,
      'textSecondary': SovereignColors.textSecondary,
      'textMuted': SovereignColors.textMuted,
      'textTertiary': SovereignColors.textTertiary,
    };

    const solidSurfaces = <String, Color>{
      '#000000': Color(0xFF000000),
      '#0A0B0E': Color(0xFF0A0B0E),
      '#0F1219': Color(0xFF0F1219),
      '#0F172A': Color(0xFF0F172A),
      '#141416': Color(0xFF141416),
      '#1C1C1E': Color(0xFF1C1C1E),
      '#1E1E22': Color(0xFF1E1E22),
    };

    final compositedInputFills = <String, Color>{
      '5% white over #0F172A': Color.alphaBlend(
        Colors.white.withValues(alpha: 0.05),
        const Color(0xFF0F172A),
      ),
      '6% white over #0F172A': Color.alphaBlend(
        Colors.white.withValues(alpha: 0.06),
        const Color(0xFF0F172A),
      ),
      '5% white over #141416': Color.alphaBlend(
        Colors.white.withValues(alpha: 0.05),
        const Color(0xFF141416),
      ),
      '6% white over #141416': Color.alphaBlend(
        Colors.white.withValues(alpha: 0.06),
        const Color(0xFF141416),
      ),
      '5% white over #1C1C1E': Color.alphaBlend(
        Colors.white.withValues(alpha: 0.05),
        const Color(0xFF1C1C1E),
      ),
      '6% white over #1C1C1E': Color.alphaBlend(
        Colors.white.withValues(alpha: 0.06),
        const Color(0xFF1C1C1E),
      ),
    };

    test(
      'all four SovereignColors tokens achieve >= 4.5:1 across dark canvases and input fills',
      () {
        for (final tokenEntry in tokens.entries) {
          final surfaceMap = tokenEntry.key == 'textTertiary'
              ? <String, Color>{
                  ...solidSurfaces,
                  '5% white over #0F172A':
                      compositedInputFills['5% white over #0F172A']!,
                  '6% white over #0F172A':
                      compositedInputFills['6% white over #0F172A']!,
                  '5% white over #141416':
                      compositedInputFills['5% white over #141416']!,
                  '6% white over #141416':
                      compositedInputFills['6% white over #141416']!,
                  '5% white over #1C1C1E':
                      compositedInputFills['5% white over #1C1C1E']!,
                }
              : <String, Color>{...solidSurfaces, ...compositedInputFills};
          for (final surfaceEntry in surfaceMap.entries) {
            final ratio = AppTheme.contrastRatio(
              tokenEntry.value,
              surfaceEntry.value,
            );
            expect(
              ratio,
              greaterThanOrEqualTo(4.5),
              reason:
                  'SovereignColors.${tokenEntry.key} on ${surfaceEntry.key} '
                  'measured ${ratio.toStringAsFixed(2)}:1 (< 4.5:1)',
            );
          }
        }
      },
    );
  });

  group('Static source-scan guard for low-opacity white text styles', () {
    final lowOpacityWhiteRe = RegExp(
      r'Colors\.(white(?:38|30|24|12|10)\b|white\.with(?:Values\s*\(\s*alpha:|Opacity\s*\()\s*(0?\.\d+|0|1(?:\.0+)?)\b)',
    );
    final textContextRe = RegExp(
      r'\b(TextStyle|hintStyle|labelStyle|AppType|style:|counterStyle|errorStyle|helperStyle|floatingLabelStyle|prefixStyle|suffixStyle|titleTextStyle|contentTextStyle|subtitleTextStyle|bodyTextStyle|textStyle|labelTextStyle|captionStyle|headlineStyle|displayStyle)\b',
    );
    final nonTextLineRe = RegExp(
      r'(fillColor:|backgroundColor:|Divider\(|BorderSide\()',
    );

    test(
      'lib/ contains zero unexempted low-opacity white text styles (alpha <= 0.45)',
      () {
        final libDir = Directory('lib');
        expect(libDir.existsSync(), isTrue);

        final violations = <String>[];
        final dartFiles =
            libDir
                .listSync(recursive: true)
                .whereType<File>()
                .where((f) => f.path.endsWith('.dart'))
                .toList()
              ..sort((a, b) => a.path.compareTo(b.path));

        for (final file in dartFiles) {
          final lines = file.readAsLinesSync();
          for (var i = 0; i < lines.length; i++) {
            final line = lines[i];
            final hasExemption = lines
                .sublist(i, (i + 3).clamp(0, lines.length))
                .any((l) => l.contains('wcag-inactive'));
            if (hasExemption || nonTextLineRe.hasMatch(line)) {
              continue;
            }
            final match = lowOpacityWhiteRe.firstMatch(line);
            if (match == null) continue;
            final token = match.group(1)!;
            if (token.startsWith('white.with')) {
              final alpha = double.tryParse(match.group(2) ?? '');
              if (alpha == null || alpha > 0.45) continue;
            }
            final start = (i - 3).clamp(0, lines.length);
            final end = (i + 3).clamp(0, lines.length);
            final window = lines.sublist(start, end).join('\n');
            if (textContextRe.hasMatch(window)) {
              violations.add('${file.path}:${i + 1}: ${line.trim()}');
            }
          }
        }

        expect(
          violations,
          isEmpty,
          reason:
              'Found unexempted low-opacity white text style(s) (use '
              'SovereignColors.textSecondary/textMuted/textTertiary, or annotate '
              'disabled controls with `// wcag-inactive: ...`):\n'
              '${violations.join('\n')}',
        );
      },
    );
  });

  group('Widget textContrastGuideline checks on dark surfaces', () {
    testWidgets('SpaceHeroOrb meets textContrastGuideline on #1C1C1E', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.getTheme(),
          home: const Scaffold(
            backgroundColor: SovereignColors.cardElevated,
            body: Center(
              child: SpaceHeroOrb(
                score: 84,
                label: 'Readiness',
                accent: SovereignColors.recoveryEmerald,
                size: 140,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      handle.dispose();
    });

    testWidgets('LiveTrainingBar meets textContrastGuideline on #1C1C1E', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.getTheme(),
          home: const Scaffold(
            backgroundColor: SovereignColors.cardElevated,
            body: Padding(
              padding: EdgeInsets.all(16),
              child: LiveTrainingBar(),
            ),
          ),
        ),
      );
      await tester.pump();
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      handle.dispose();
    });

    testWidgets(
      'AthleteConnectionsSheet meets textContrastGuideline on dark sheet',
      (tester) async {
        final handle = tester.ensureSemantics();
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.getTheme(),
            home: const Scaffold(
              backgroundColor: SovereignColors.cardElevated,
              body: AthleteConnectionsSheet(currentUserId: 'test-user-1'),
            ),
          ),
        );
        await tester.pump();
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        handle.dispose();
      },
    );
  });
}
