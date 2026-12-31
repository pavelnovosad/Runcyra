import 'dart:io';

import 'package:athletics_app/theme/app_theme.dart';
import 'package:athletics_app/widgets/cyra/cyra_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Batch 928-929 CyraCard surface & contrast guard (35ec0f34)', () {
    testWidgets(
      'CyraCard renders #FFFFFF in light mode and #1C1C1E with darkCommandTheme in dark mode / CyraCardTone.dark',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: Column(
                children: [
                  CyraCard(key: Key('light_card'), child: Text('Light')),
                  CyraCard(
                    key: Key('dark_card'),
                    tone: CyraCardTone.dark,
                    child: Text('Dark'),
                  ),
                ],
              ),
            ),
          ),
        );

        final lightDec =
            tester
                    .widget<Container>(
                      find.descendant(
                        of: find.byKey(const Key('light_card')),
                        matching: find.byType(Container),
                      ),
                    )
                    .decoration
                as BoxDecoration;
        expect(lightDec.color, Colors.white);

        final darkDec =
            tester
                    .widget<Container>(
                      find.descendant(
                        of: find.byKey(const Key('dark_card')),
                        matching: find.byType(Container),
                      ),
                    )
                    .decoration
                as BoxDecoration;
        expect(darkDec.color, AppTheme.cardElevated);

        final darkTextContext = tester.element(find.text('Dark'));
        expect(Theme.of(darkTextContext).brightness, Brightness.dark);
        expect(
          DefaultTextStyle.of(darkTextContext).style.color,
          AppTheme.textPrimary,
        );
        expect(
          AppTheme.contrastRatio(AppTheme.textPrimary, AppTheme.cardElevated),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          AppTheme.contrastRatio(AppTheme.progressTrack, AppTheme.cardElevated),
          greaterThanOrEqualTo(3.0),
        );
      },
    );

    test('No pure-dark CyraCard usage omits CyraCardTone.dark across lib/', () {
      String? findBody(String src, int openIdx) {
        var depth = 0;
        String? inStr;
        for (var i = openIdx; i < src.length; i++) {
          final ch = src[i];
          if (inStr != null) {
            if (ch == r'\') {
              i++;
              continue;
            }
            if (ch == inStr) inStr = null;
          } else {
            if (ch == "'" || ch == '"') {
              inStr = ch;
            } else if (ch == '(') {
              depth++;
            } else if (ch == ')') {
              depth--;
              if (depth == 0) return src.substring(openIdx, i + 1);
            }
          }
        }
        return null;
      }

      final darkFgRe = RegExp(
        r'\b(Colors\.white(?:70|60|54|38|30|24|12|10)?|_textWhite|_text\b|AppTheme\.textPrimary|AppTheme\.textSecondary)\b',
      );
      final lightFgRe = RegExp(
        r'\b(AppTheme\.shellText|AppTheme\.shellMuted|Color\(0xFF1C1C1E\)|Color\(0xFF6C6C70\))\b',
      );
      final offenders = <String>[];

      for (final entity in Directory('lib').listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final src = entity.readAsStringSync();
        if (!src.contains('CyraCard(')) continue;
        for (final match in RegExp(r'\bCyraCard\s*\(').allMatches(src)) {
          final openIdx = src.indexOf('(', match.start);
          final body = findBody(src, openIdx);
          if (body == null) continue;
          if (body.contains('CyraCardTone.') ||
              body.contains('backgroundColor:')) {
            continue;
          }
          if (darkFgRe.hasMatch(body) && !lightFgRe.hasMatch(body)) {
            final line =
                '\n'.allMatches(src.substring(0, match.start)).length + 1;
            offenders.add('${entity.path}:$line');
          }
        }
      }

      expect(
        offenders,
        isEmpty,
        reason:
            'Dark-foreground CyraCard usages must pass tone: CyraCardTone.dark: $offenders',
      );
    });
  });
}
