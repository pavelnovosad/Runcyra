import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

int _findMatchingParen(String source, int openIndex) {
  var depth = 0;
  var i = openIndex;
  while (i < source.length) {
    final ch = source[i];
    if (ch == '/' && i + 1 < source.length) {
      if (source[i + 1] == '/') {
        i += 2;
        while (i < source.length && source[i] != '\n') {
          i++;
        }
        continue;
      }
      if (source[i + 1] == '*') {
        i += 2;
        while (i + 1 < source.length &&
            !(source[i] == '*' && source[i + 1] == '/')) {
          i++;
        }
        i += 2;
        continue;
      }
    }
    if (ch == '\'' || ch == '"') {
      final triple =
          i + 2 < source.length && source[i + 1] == ch && source[i + 2] == ch;
      final quote = ch;
      i += triple ? 3 : 1;
      while (i < source.length) {
        if (source[i] == r'\') {
          i += 2;
          continue;
        }
        if (triple) {
          if (i + 2 < source.length &&
              source[i] == quote &&
              source[i + 1] == quote &&
              source[i + 2] == quote) {
            i += 3;
            break;
          }
        } else if (source[i] == quote) {
          i++;
          break;
        }
        i++;
      }
      continue;
    }
    if (ch == '(') {
      depth++;
    } else if (ch == ')') {
      depth--;
      if (depth == 0) return i;
    }
    i++;
  }
  return -1;
}

bool _hasTopLevelArg(String args, String name) {
  final re = RegExp('\\b$name\\s*:');
  var depth = 0;
  var i = 0;
  while (i < args.length) {
    final ch = args[i];
    if (ch == '/' && i + 1 < args.length) {
      if (args[i + 1] == '/') {
        i += 2;
        while (i < args.length && args[i] != '\n') {
          i++;
        }
        continue;
      }
      if (args[i + 1] == '*') {
        i += 2;
        while (i + 1 < args.length && !(args[i] == '*' && args[i + 1] == '/')) {
          i++;
        }
        i += 2;
        continue;
      }
    }
    if (ch == '\'' || ch == '"') {
      final triple =
          i + 2 < args.length && args[i + 1] == ch && args[i + 2] == ch;
      final quote = ch;
      i += triple ? 3 : 1;
      while (i < args.length) {
        if (args[i] == r'\') {
          i += 2;
          continue;
        }
        if (triple) {
          if (i + 2 < args.length &&
              args[i] == quote &&
              args[i + 1] == quote &&
              args[i + 2] == quote) {
            i += 3;
            break;
          }
        } else if (args[i] == quote) {
          i++;
          break;
        }
        i++;
      }
      continue;
    }
    if (ch == '(' || ch == '[' || ch == '{') {
      depth++;
    } else if (ch == ')' || ch == ']' || ch == '}') {
      depth--;
    } else if (depth == 0) {
      final m = re.matchAsPrefix(args, i);
      if (m != null &&
          (i == 0 || !RegExp(r'[A-Za-z0-9_]').hasMatch(args[i - 1]))) {
        return true;
      }
    }
    i++;
  }
  return false;
}

void main() {
  test(
    'every ElevatedButton/FilledButton styleFrom(shape:) and OutlinedButton/IconButton/TextButton styleFrom(side:) in lib/ preserves focus rings (4409ba36)',
    () {
      final violations = <String>[];
      final re = RegExp(
        r'\b(ElevatedButton|FilledButton|OutlinedButton|IconButton|TextButton)\.styleFrom\s*\(',
      );

      for (final entity in Directory('lib').listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final normalized = entity.path.replaceAll('\\', '/');
        if (normalized == 'lib/theme/app_theme.dart') continue;

        final source = entity.readAsStringSync();
        if (!source.contains('.styleFrom(')) continue;

        for (final match in re.allMatches(source)) {
          final buttonType = match.group(1)!;
          final openIdx = source.indexOf('(', match.start);
          if (openIdx == -1) continue;
          final closeIdx = _findMatchingParen(source, openIdx);
          if (closeIdx == -1) continue;
          final args = source.substring(openIdx + 1, closeIdx);
          final tail = source
              .substring(closeIdx + 1, (closeIdx + 120).clamp(0, source.length))
              .trimLeft();

          if (args.contains('focusableBorderSide') ||
              args.contains('WidgetStateProperty.resolveWith')) {
            continue;
          }

          final hasShape = _hasTopLevelArg(args, 'shape');
          final hasSide = _hasTopLevelArg(args, 'side');

          final line =
              '\n'.allMatches(source.substring(0, match.start)).length + 1;

          if (buttonType == 'ElevatedButton' || buttonType == 'FilledButton') {
            if (hasShape && !tail.contains('.withDualContrastFocus()')) {
              violations.add(
                '$normalized:$line ($buttonType missing shape focus)',
              );
            }
            if (hasSide && !tail.contains('.withFocusRingSide(')) {
              violations.add(
                '$normalized:$line ($buttonType missing side focus)',
              );
            }
          } else {
            if (hasSide && !tail.contains('.withFocusRingSide(')) {
              violations.add(
                '$normalized:$line ($buttonType missing side focus)',
              );
            }
          }
        }
      }

      expect(
        violations,
        isEmpty,
        reason:
            'Found *.styleFrom calls that drop keyboard focus rings:\n${violations.join('\n')}',
      );
    },
  );
}
