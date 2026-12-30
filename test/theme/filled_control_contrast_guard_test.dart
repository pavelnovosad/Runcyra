import 'dart:io';

import 'package:athletics_app/theme/app_theme.dart';
import 'package:athletics_app/widgets/common/cyra_snack_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const auditedBackgrounds = <Color>[
    Color(0xFFFFFFFF),
    Color(0xFFE5E5EA),
    Color(0xFF39FF14),
    Color(0xFFFFC107),
    Color(0xFF00D1FA),
    Color(0xFFFFAB40),
    Color(0xFF5AC8FA),
    Color(0xFF30D158),
    Color(0xFFFF9F0A),
    Color(0xFFF59E0B),
    Color(0xFFFF9800),
    Color(0xFF34C759),
    Color(0xFF10B981),
    Color(0xFF9E9E9E),
    Color(0xFF4CAF50),
    Color(0xFFF97316),
    Color(0xFFFF5E3A),
    Color(0xFFFF5A36),
    Color(0xFF2196F3),
    Color(0xFFFF5722),
    Color(0xFFFF5252),
    Color(0xFFD97706),
    Color(0xFFE86A42),
    Color(0xFF00A300),
    Color(0xFFFF453A),
    Color(0xFFFF2A85),
    Color(0xFFFF3B30),
    Color(0xFF0A84FF),
    Color(0xFF1E88E5),
    Color(0xFFF44336),
    Color(0xFFEF4444),
    Color(0xFF007AFF),
    Color(0xFF0284C7),
    Color(0xFFE53935),
    Color(0xFFE1306C),
    Color(0xFF248A3D),
  ];

  group('AppTheme.onSurfaceForBackground (WCAG 2.2 SC 1.4.3)', () {
    test('achieves >= 4.5:1 across all audited bright and mid-tone fills', () {
      for (final bg in auditedBackgrounds) {
        final fg = AppTheme.onSurfaceForBackground(bg);
        final ratio = AppTheme.contrastRatio(fg, bg);
        expect(
          ratio,
          greaterThanOrEqualTo(4.5),
          reason:
              'bg=0x${bg.toARGB32().toRadixString(16)} fg=0x${fg.toARGB32().toRadixString(16)} ratio=$ratio',
        );
      }
    });

    test(
      'resolves key brand colors to exact expected obsidian/white pairs',
      () {
        expect(
          AppTheme.onSurfaceForBackground(const Color(0xFF007AFF)),
          const Color(0xFF05070B),
        );
        expect(
          AppTheme.onSurfaceForBackground(const Color(0xFFFFFFFF)),
          AppTheme.shellText,
        );
        expect(
          AppTheme.onSurfaceForBackground(const Color(0xFF005FC6)),
          Colors.white,
        );
        expect(
          AppTheme.onSurfaceForBackground(const Color(0xFF1C1C1E)),
          Colors.white,
        );
      },
    );

    test('maintains >= 4.5:1 across grayscale luminance sweep', () {
      for (var c = 0; c <= 255; c++) {
        final bg = Color.fromARGB(255, c, c, c);
        final fg = AppTheme.onSurfaceForBackground(bg);
        expect(
          AppTheme.contrastRatio(fg, bg),
          greaterThanOrEqualTo(4.5),
          reason: 'gray=$c',
        );
      }
    });
  });

  group('AppTheme filled widget theme defaults', () {
    test('elevated, filled, snackBar, and FAB themes meet >= 4.5:1', () {
      final theme = AppTheme.getTheme();

      final fabBg = theme.floatingActionButtonTheme.backgroundColor!;
      final fabFg = theme.floatingActionButtonTheme.foregroundColor!;
      expect(AppTheme.contrastRatio(fabFg, fabBg), greaterThanOrEqualTo(4.5));

      final sbBg = theme.snackBarTheme.backgroundColor!;
      final sbFg = theme.snackBarTheme.contentTextStyle!.color!;
      expect(AppTheme.contrastRatio(sbFg, sbBg), greaterThanOrEqualTo(4.5));

      final elevBg = theme.elevatedButtonTheme.style!.backgroundColor!.resolve(
        {},
      )!;
      final elevFg = theme.elevatedButtonTheme.style!.foregroundColor!.resolve(
        {},
      )!;
      expect(AppTheme.contrastRatio(elevFg, elevBg), greaterThanOrEqualTo(4.5));

      final filledBg = theme.filledButtonTheme.style!.backgroundColor!.resolve(
        {},
      )!;
      final filledFg = theme.filledButtonTheme.style!.foregroundColor!.resolve(
        {},
      )!;
      expect(
        AppTheme.contrastRatio(filledFg, filledBg),
        greaterThanOrEqualTo(4.5),
      );
    });
  });

  group('CyraSnackBar contrast rendering', () {
    for (final bg in <Color>[
      const Color(0xFFFFFFFF),
      const Color(0xFFE5E5EA),
      const Color(0xFFFFC107),
      const Color(0xFF007AFF),
      const Color(0xFF1C1C1E),
    ]) {
      testWidgets(
        'renders >= 4.5:1 text & icon on 0x${bg.toARGB32().toRadixString(16)}',
        (tester) async {
          final sb = CyraSnackBar.build(
            message: 'Saved',
            backgroundColor: bg,
            icon: Icons.check_circle_rounded,
            action: SnackBarAction(label: 'Undo', onPressed: () {}),
          );
          await tester.pumpWidget(
            MaterialApp(
              theme: AppTheme.getTheme(),
              home: Scaffold(
                body: Builder(
                  builder: (ctx) => TextButton(
                    onPressed: () => ScaffoldMessenger.of(ctx).showSnackBar(sb),
                    child: const Text('Show'),
                  ),
                ),
              ),
            ),
          );
          await tester.tap(find.text('Show'));
          await tester.pump();

          final text = tester.widget<Text>(find.text('Saved'));
          expect(
            AppTheme.contrastRatio(text.style!.color!, bg),
            greaterThanOrEqualTo(4.5),
          );
          final icon = tester.widget<Icon>(
            find.byIcon(Icons.check_circle_rounded),
          );
          expect(
            AppTheme.contrastRatio(icon.color!, bg),
            greaterThanOrEqualTo(4.5),
          );
          expect(
            AppTheme.contrastRatio(sb.action!.textColor!, bg),
            greaterThanOrEqualTo(4.5),
          );
        },
      );
    }
  });

  test(
    'AppTheme sets high-contrast inverseSurface, onInverseSurface, and SnackBar closeIconColor',
    () {
      final theme = AppTheme.getTheme();
      expect(theme.colorScheme.inverseSurface, AppTheme.shellText);
      expect(theme.colorScheme.onInverseSurface, AppTheme.primaryWhite);
      expect(theme.snackBarTheme.closeIconColor, AppTheme.primaryWhite);
      expect(
        AppTheme.contrastRatio(
          theme.snackBarTheme.closeIconColor!,
          theme.snackBarTheme.backgroundColor!,
        ),
        greaterThanOrEqualTo(4.5),
      );
    },
  );

  List<String> scanSourceForContrastViolations(String path, String txt) {
    final namedColors = <String, int>{
      'Colors.white': 0xFFFFFF,
      'Colors.red': 0xF44336,
      'Colors.green': 0x4CAF50,
      'Colors.blue': 0x2196F3,
      'Colors.orange': 0xFF9800,
      'Colors.amber': 0xFFC107,
      'Colors.cyan': 0x00BCD4,
      'Colors.grey': 0x9E9E9E,
      'Colors.yellow': 0xFFEB3B,
      'Colors.redAccent': 0xFF5252,
      'Colors.orangeAccent': 0xFFAB40,
      'Colors.deepOrange': 0xFF5722,
      'AppTheme.blueAccent': 0x007AFF,
      'AppTheme.accessibleBlue': 0x005FC6,
      'AppTheme.shellSurface': 0xFFFFFF,
      'AppTheme.shellSurfaceAlt': 0xE5E5EA,
      'AppTheme.trackOrange': 0xFF5E3A,
      'AppTheme.danger': 0xFF453A,
      'AppTheme.success': 0x30D158,
      'AppTheme.warning': 0xFF9F0A,
    };
    int compositeOver(int fgRgb, double alpha, int bgRgb) {
      int ch(int shift) {
        final f = (fgRgb >> shift) & 0xFF;
        final b = (bgRgb >> shift) & 0xFF;
        return (f * alpha + b * (1.0 - alpha)).round().clamp(0, 255);
      }

      return (ch(16) << 16) | (ch(8) << 8) | ch(0);
    }

    int? parseColorToken(String token) {
      final t = token.trim();
      final hexMatch = RegExp(
        r'^(?:const\s+)?Color\(0x([0-9A-Fa-f]{8})\)$',
      ).firstMatch(t);
      if (hexMatch != null) {
        final hx = hexMatch.group(1)!;
        if (int.parse(hx.substring(0, 2), radix: 16) < 230) return null;
        return int.parse(hx.substring(2), radix: 16);
      }
      return namedColors[t.replaceFirst(RegExp(r'^const\s+'), '')];
    }

    final callPat = RegExp(
      r'\b(SnackBar|ElevatedButton\.styleFrom|FilledButton\.styleFrom|FloatingActionButton(?:\.extended|\.small|\.large)?)\s*\(',
    );
    final bgPat = RegExp(
      r'\bbackgroundColor\s*:\s*(?:const\s+)?(?:Color\(0x([0-9A-Fa-f]{8})\)|([A-Za-z_][A-Za-z0-9_.]*))',
    );
    final bgTernaryPat = RegExp(
      r'\bbackgroundColor\s*:\s*[^,\n;]+\?\s*((?:const\s+)?(?:Color\(0x[0-9A-Fa-f]{8}\)|[A-Za-z_][A-Za-z0-9_.]*))\s*:\s*((?:const\s+)?(?:Color\(0x[0-9A-Fa-f]{8}\)|[A-Za-z_][A-Za-z0-9_.]*))',
    );
    final fgPat = RegExp(
      r'\bforegroundColor\s*:\s*(?:const\s+)?(?:Color\(0x([0-9A-Fa-f]{8})\)|([A-Za-z_][A-Za-z0-9_.]*))',
    );
    final closeIconCheckPat = RegExp(r'\bshowCloseIcon\s*:\s*true\b');
    final closeIconColorPat = RegExp(r'\bcloseIconColor\s*:');
    final transparentBgPat = RegExp(
      r'\bbackgroundColor\s*:\s*Colors\.transparent\b',
    );

    final violations = <String>[];
    for (final m in callPat.allMatches(txt)) {
      final kind = m.group(1)!;
      final openIdx = m.end - 1;
      var depth = 0;
      var endIdx = openIdx;
      for (var i = openIdx; i < txt.length && i < openIdx + 4000; i++) {
        if (txt[i] == '(') depth++;
        if (txt[i] == ')') {
          depth--;
          if (depth == 0) {
            endIdx = i;
            break;
          }
        }
      }
      final body = txt.substring(openIdx, endIdx + 1);
      final line = '\n'.allMatches(txt.substring(0, m.start)).length + 1;

      if (kind == 'SnackBar' &&
          closeIconCheckPat.hasMatch(body) &&
          !closeIconColorPat.hasMatch(body) &&
          !body.contains('onSurfaceForBackground')) {
        final bm = bgPat.firstMatch(body);
        final isTransparent = transparentBgPat.hasMatch(body);
        final bgRgb = bm?.group(1) != null
            ? (int.parse(bm!.group(1)!.substring(0, 2), radix: 16) >= 230
                  ? int.parse(bm.group(1)!.substring(2), radix: 16)
                  : null)
            : (bm?.group(2) != null ? namedColors[bm!.group(2)!] : null);
        if (isTransparent ||
            (bgRgb != null &&
                AppTheme.contrastRatio(
                      Colors.white,
                      Color(0xFF000000 | bgRgb),
                    ) <
                    3.0)) {
          violations.add(
            '$path:$line SnackBar showCloseIcon missing closeIconColor',
          );
        }
      }

      if (body.contains('onSurfaceForBackground')) continue;

      final btm = bgTernaryPat.firstMatch(body);
      final candidateBgs = <int>[];
      if (btm != null) {
        final c1 = parseColorToken(btm.group(1)!);
        final c2 = parseColorToken(btm.group(2)!);
        if (c1 != null) candidateBgs.add(c1);
        if (c2 != null) candidateBgs.add(c2);
      } else {
        final bm = bgPat.firstMatch(body);
        if (bm == null) continue;
        var rawAfterStart = bm.end;
        int? bgRgb;
        if (bm.group(1) != null) {
          final hx = bm.group(1)!;
          if (int.parse(hx.substring(0, 2), radix: 16) < 230) continue;
          bgRgb = int.parse(hx.substring(2), radix: 16);
        } else {
          var token = bm.group(2)!;
          final withIdx = RegExp(
            r'\.(?:withValues|withOpacity)$',
          ).firstMatch(token);
          if (withIdx != null) {
            rawAfterStart -= token.length - withIdx.start;
            token = token.substring(0, withIdx.start);
          }
          bgRgb = namedColors[token];
        }
        final after = body.substring(rawAfterStart).trimLeft();
        if (after.startsWith('?')) {
          continue;
        }
        final alphaMatch = RegExp(
          r'^\.(?:withValues\(\s*alpha\s*:\s*|withOpacity\(\s*)([0-9.]+)',
        ).firstMatch(after);
        if (alphaMatch != null) {
          final alpha = double.tryParse(alphaMatch.group(1)!);
          if (alpha != null && bgRgb != null) {
            if (alpha < 0.8 && alpha >= 0.05) {
              bgRgb = compositeOver(bgRgb, alpha, 0xFFFFFF);
            } else if (alpha < 0.05) {
              continue;
            }
          } else {
            continue;
          }
        } else if (after.startsWith('.withValues') ||
            after.startsWith('.withOpacity')) {
          continue;
        }
        if (bgRgb != null) candidateBgs.add(bgRgb);
      }
      if (candidateBgs.isEmpty) continue;

      Color fgColor = Colors.white;
      if (kind == 'SnackBar') {
        if (RegExp(
          r'color\s*:\s*(?:const\s+)?(?:Colors\.black|AppTheme\.shellText|Color\(0xFF0[0-9A-Fa-f]{5}\)|Color\(0xFF1[0-9A-Fa-f]{5}\))',
        ).hasMatch(body)) {
          continue;
        }
      } else {
        final fm = fgPat.firstMatch(body);
        if (fm != null) {
          if (fm.group(1) != null) {
            fgColor = Color(
              0xFF000000 | int.parse(fm.group(1)!.substring(2), radix: 16),
            );
          } else if (fm.group(2) == 'Colors.white' ||
              fm.group(2) == 'AppTheme.primaryWhite') {
            fgColor = Colors.white;
          } else if (namedColors.containsKey(fm.group(2)!)) {
            fgColor = Color(0xFF000000 | namedColors[fm.group(2)!]!);
          } else {
            continue;
          }
        }
      }

      for (final bgRgb in candidateBgs) {
        final bgColor = Color(0xFF000000 | bgRgb);
        final ratio = AppTheme.contrastRatio(fgColor, bgColor);
        if (ratio < 4.5) {
          violations.add(
            '$path:$line $kind bg=0x${bgRgb.toRadixString(16)} ratio=${ratio.toStringAsFixed(2)}',
          );
        }
      }
    }
    return violations;
  }

  test('static guard self-test catches danger, ternary, and closeIconColor gaps', () {
    expect(
      scanSourceForContrastViolations(
        'sample.dart',
        "SnackBar(content: Text('Err'), backgroundColor: AppTheme.danger)",
      ),
      isNotEmpty,
    );
    expect(
      scanSourceForContrastViolations(
        'sample.dart',
        'ElevatedButton.styleFrom(backgroundColor: ok ? const Color(0xFF30D158) : const Color(0xFFFF9F0A), foregroundColor: Colors.white)',
      ).length,
      2,
    );
    expect(
      scanSourceForContrastViolations(
        'sample.dart',
        "SnackBar(backgroundColor: Colors.white, showCloseIcon: true, content: Text('Hi', style: TextStyle(color: Colors.black)))",
      ),
      isNotEmpty,
    );
    expect(
      scanSourceForContrastViolations(
        'sample.dart',
        "SnackBar(backgroundColor: Colors.transparent, showCloseIcon: true, content: Text('Hi'))",
      ),
      isNotEmpty,
    );
    expect(
      scanSourceForContrastViolations(
        'sample.dart',
        'ElevatedButton.styleFrom(backgroundColor: AppTheme.blueAccent.withValues(alpha: 0.11), foregroundColor: AppTheme.blueAccent)',
      ),
      isNotEmpty,
    );
    expect(
      scanSourceForContrastViolations(
        'sample.dart',
        'FilledButton.styleFrom(backgroundColor: const Color(0xFF38BDF8).withValues(alpha: 0.9), foregroundColor: Colors.white)',
      ),
      isNotEmpty,
    );
  });

  test(
    'static guard: no unguarded bright filled SnackBar/button/FAB in lib/',
    () {
      final violations = <String>[];
      for (final entity in Directory('lib').listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        if (entity.path.endsWith('cyra_snack_bar.dart') ||
            entity.path.endsWith('app_theme.dart')) {
          continue;
        }
        violations.addAll(
          scanSourceForContrastViolations(
            entity.path,
            entity.readAsStringSync(),
          ),
        );
      }
      expect(violations, isEmpty, reason: violations.join('\n'));
    },
  );
}
