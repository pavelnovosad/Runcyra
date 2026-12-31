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
      String? findBalancedCall(String src, int openIdx) {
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
            if (ch == '/' && i + 1 < src.length) {
              if (src[i + 1] == '/') {
                final nl = src.indexOf('\n', i + 2);
                if (nl == -1) return null;
                i = nl;
                continue;
              } else if (src[i + 1] == '*') {
                final end = src.indexOf('*/', i + 2);
                if (end == -1) return null;
                i = end + 1;
                continue;
              }
            }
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

      /// Extracts top-level named argument keys inside `callArgs` (starting at
      /// the opening `(` of `CyraCard(...)`), ignoring arguments on nested
      /// descendant widgets such as `CircularProgressIndicator(backgroundColor:)`.
      Set<String> topLevelNamedArgs(String callArgs) {
        final args = <String>{};
        var paren = 0;
        var brace = 0;
        var bracket = 0;
        String? inStr;
        final labelRe = RegExp(r'^([a-zA-Z_][a-zA-Z0-9_]*)\s*:(?!:)');
        for (var i = 0; i < callArgs.length; i++) {
          final ch = callArgs[i];
          if (inStr != null) {
            if (ch == r'\') {
              i++;
              continue;
            }
            if (ch == inStr) inStr = null;
            continue;
          }
          if (ch == '/' && i + 1 < callArgs.length) {
            if (callArgs[i + 1] == '/') {
              final nl = callArgs.indexOf('\n', i + 2);
              if (nl == -1) break;
              i = nl;
              continue;
            } else if (callArgs[i + 1] == '*') {
              final end = callArgs.indexOf('*/', i + 2);
              if (end == -1) break;
              i = end + 1;
              continue;
            }
          }
          if (ch == "'" || ch == '"') {
            inStr = ch;
            continue;
          }
          if (paren == 1 && brace == 0 && bracket == 0) {
            final prev = i > 0 ? callArgs[i - 1] : '';
            if (prev == '(' ||
                prev == ',' ||
                prev == ' ' ||
                prev == '\n' ||
                prev == '\t') {
              final m = labelRe.firstMatch(callArgs.substring(i));
              if (m != null) {
                args.add(m.group(1)!);
              }
            }
          }
          if (ch == '(') paren++;
          if (ch == ')') paren--;
          if (ch == '{') brace++;
          if (ch == '}') brace--;
          if (ch == '[') bracket++;
          if (ch == ']') bracket--;
        }
        return args;
      }

      /// Finds same-file declaration body (function/method or private widget
      /// class) starting at `name`.
      String? findSameFileBody(String src, String name) {
        final classMatch = RegExp(
          'class\\s+${RegExp.escape(name)}\\b[^{]*\\{',
        ).firstMatch(src);
        if (classMatch != null) {
          final openBrace = src.indexOf('{', classMatch.start);
          var depth = 0;
          String? inStr;
          for (var i = openBrace; i < src.length; i++) {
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
              } else if (ch == '{') {
                depth++;
              } else if (ch == '}') {
                depth--;
                if (depth == 0) return src.substring(openBrace, i + 1);
              }
            }
          }
        }
        final fnMatch = RegExp(
          '(?:Widget|List<Widget>)\\s+${RegExp.escape(name)}\\s*\\(',
        ).firstMatch(src);
        if (fnMatch != null) {
          final openParen = src.indexOf('(', fnMatch.start);
          final sig = findBalancedCall(src, openParen);
          if (sig == null) return null;
          final after = openParen + sig.length;
          final rest = src.substring(after);
          final arrowMatch = RegExp(r'^\s*=>').firstMatch(rest);
          final braceMatch = RegExp(r'^\s*\{').firstMatch(rest);
          if (arrowMatch != null) {
            var depthP = 0;
            var depthB = 0;
            var depthK = 0;
            String? inStr;
            for (var i = after + arrowMatch.end; i < src.length; i++) {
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
                  depthP++;
                } else if (ch == ')') {
                  depthP--;
                } else if (ch == '{') {
                  depthB++;
                } else if (ch == '}') {
                  depthB--;
                } else if (ch == '[') {
                  depthK++;
                } else if (ch == ']') {
                  depthK--;
                } else if (ch == ';' &&
                    depthP == 0 &&
                    depthB == 0 &&
                    depthK == 0) {
                  return src.substring(after + arrowMatch.end, i + 1);
                }
              }
            }
          } else if (braceMatch != null) {
            final openBrace = after + braceMatch.end - 1;
            var depth = 0;
            String? inStr;
            for (var i = openBrace; i < src.length; i++) {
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
                } else if (ch == '{') {
                  depth++;
                } else if (ch == '}') {
                  depth--;
                  if (depth == 0) return src.substring(openBrace, i + 1);
                }
              }
            }
          }
        }
        return null;
      }

      final darkAliasDefRe = RegExp(
        r'static\s+const\s+(?:Color\s+)?(_[a-zA-Z0-9_]+)\s*=\s*Color\(\s*0xFF(8E8E93|94A3B8|8A9BB5|E8EDF4|E2E8F0|FFFFFF|F8FAFC|00D1FA|00F0FF|30D158|FF9F0A|FF453A|0A84FF)\s*\)',
        caseSensitive: false,
      );

      RegExp buildDarkFgRe(String src) {
        final extraAliases = <String>{};
        for (final m in darkAliasDefRe.allMatches(src)) {
          extraAliases.add(RegExp.escape(m.group(1)!));
        }
        final parts = <String>[
          r'Colors\.white(?:70|60|54|38|30|24|12|10)?',
          r'0xFF(?:E8EDF4|E2E8F0)',
          r'_textWhite',
          r'_text\b',
          r'_sub\b',
          r'AppTheme\.textPrimary',
          r'AppTheme\.textSecondary',
          ...extraAliases,
        ];
        return RegExp('\\b(?:${parts.join('|')})\\b', caseSensitive: false);
      }

      final helperCallRe = RegExp(
        r'\b(_(?:build[A-Z][a-zA-Z0-9_]*|[A-Z][a-zA-Z0-9_]*))\s*\(',
      );

      bool hasDarkFgRecursive(
        String src,
        String body,
        RegExp darkFgRe,
        Set<String> visited,
      ) {
        // Strip comments, filled-button foregrounds, and selected-pill
        // ternary branches to avoid benign white-on-accent false positives.
        final cleaned = body
            .replaceAll(RegExp(r'//[^\n]*'), '')
            .replaceAll(RegExp(r'/\*[\s\S]*?\*/'), '')
            .replaceAll(RegExp(r'foregroundColor\s*:\s*Colors\.white\b'), '')
            .replaceAll(
              RegExp(r'BoxDecoration\(\s*color:\s*Colors\.white\b'),
              'BoxDecoration(',
            )
            .replaceAll(RegExp(r'\?\s*Colors\.white\s*:'), '? :');
        if (darkFgRe.hasMatch(cleaned)) return true;
        for (final m in helperCallRe.allMatches(cleaned)) {
          final name = m.group(1)!;
          if (name.endsWith('Image') || name.endsWith('Painter')) continue;
          if (!visited.add(name)) continue;
          final calleeBody = findSameFileBody(src, name);
          if (calleeBody != null &&
              hasDarkFgRecursive(src, calleeBody, darkFgRe, visited)) {
            return true;
          }
        }
        return false;
      }

      final offenders = <String>[];

      for (final entity in Directory('lib').listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final src = entity.readAsStringSync();
        if (!src.contains('CyraCard(')) continue;
        final darkFgRe = buildDarkFgRe(src);

        // Also detect wrapper helpers/widgets that return an un-toned CyraCard
        // and inspect all of their call sites in the same file.
        for (final match in RegExp(r'\bCyraCard\s*\(').allMatches(src)) {
          final openIdx = src.indexOf('(', match.start);
          final body = findBalancedCall(src, openIdx);
          if (body == null) continue;
          final args = topLevelNamedArgs(body);
          if (args.contains('tone') || args.contains('backgroundColor')) {
            continue;
          }

          var isOffender = hasDarkFgRecursive(src, body, darkFgRe, <String>{});
          if (!isOffender && RegExp(r'child\s*:\s*child\b').hasMatch(body)) {
            // Find enclosing helper method or private widget class name.
            final before = src.substring(0, match.start);
            final fnMatches = RegExp(
              r'(?:Widget\s+(_[a-zA-Z0-9_]+)\s*\(|class\s+(_[A-Z][a-zA-Z0-9_]*)\s+extends)',
            ).allMatches(before).toList();
            if (fnMatches.isNotEmpty) {
              final last = fnMatches.last;
              final wrapperName = last.group(1) ?? last.group(2);
              if (wrapperName != null) {
                for (final call in RegExp(
                  '\\b${RegExp.escape(wrapperName)}\\s*\\(',
                ).allMatches(src)) {
                  if (call.start == last.start) continue;
                  final callOpen = src.indexOf('(', call.start);
                  final callBody = findBalancedCall(src, callOpen);
                  if (callBody != null &&
                      hasDarkFgRecursive(src, callBody, darkFgRe, <String>{
                        wrapperName,
                      })) {
                    isOffender = true;
                    break;
                  }
                }
              }
            }
          }

          if (isOffender) {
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
