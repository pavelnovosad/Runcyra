import 'dart:io';

import 'package:athletics_app/widgets/common/single_pointer_orbit_controls.dart';
import 'package:athletics_app/widgets/common/single_pointer_zoom_controls.dart';
import 'package:athletics_app/widgets/effects/spatial_3d_animation_pause_mixin.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// Returns the index of the matching closing `)` for the `(` at [openIndex],
/// ignoring parentheses inside comments or string literals.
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

/// Checks whether a top-level named argument [name]: appears inside [args]
/// (paren depth 0, brace depth 0).
String? _extractTopLevelChild(String tooltipArgs) {
  final match = RegExp(r'\bchild\s*:\s*').firstMatch(tooltipArgs);
  if (match == null) return null;
  var depth = 0;
  var i = 0;
  while (i < tooltipArgs.length) {
    final ch = tooltipArgs[i];
    if (ch == '(' || ch == '[' || ch == '{') {
      depth++;
    } else if (ch == ')' || ch == ']' || ch == '}') {
      depth--;
    } else if (depth == 0 &&
        tooltipArgs.startsWith('child:', i) &&
        (i == 0 || !RegExp(r'[A-Za-z0-9_]').hasMatch(tooltipArgs[i - 1]))) {
      return tooltipArgs.substring(i + 6).trimLeft();
    }
    i++;
  }
  return null;
}

bool _hasTopLevelNamedArg(String args, String pattern) {
  final re = RegExp(pattern);
  var depth = 0;
  var i = 0;
  while (i < args.length) {
    final ch = args[i];
    if (ch == '\'' || ch == '"') {
      final quote = ch;
      i++;
      while (i < args.length) {
        if (args[i] == r'\') {
          i += 2;
          continue;
        }
        if (args[i] == quote) {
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
      final match = re.matchAsPrefix(args, i);
      if (match != null &&
          (i == 0 || !RegExp(r'[A-Za-z0-9_]').hasMatch(args[i - 1]))) {
        return true;
      }
    }
    i++;
  }
  return false;
}

void main() {
  group('Tooltip + CyraFocusableTap semantics deduplication (9f47cd10)', () {
    testWidgets(
      'SinglePointerOrbitControls, SinglePointerZoomControls, and Spatial3DPauseToggleButton emit label without duplicate tooltip',
      (tester) async {
        final handle = tester.ensureSemantics();
        try {
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                backgroundColor: Colors.black,
                body: Column(
                  children: [
                    SinglePointerOrbitControls(
                      onRotateLeft: () {},
                      onRotateRight: () {},
                    ),
                    SinglePointerZoomControls(
                      onZoomIn: () {},
                      onZoomOut: () {},
                    ),
                    Spatial3DPauseToggleButton(
                      isPaused: false,
                      onToggle: () {},
                    ),
                  ],
                ),
              ),
            ),
          );
          await tester.pump();

          for (final label in const [
            'Rotate left',
            'Rotate right',
            'Zoom in',
            'Zoom out',
            'Pause animation',
          ]) {
            final node = tester.getSemantics(find.bySemanticsLabel(label));
            final data = node.getSemanticsData();
            expect(
              data.label,
              label,
              reason: '$label should preserve its SemanticsData.label',
            );
            expect(
              data.tooltip,
              isEmpty,
              reason:
                  '$label Tooltip must set excludeFromSemantics: true so screen readers do not double-announce',
            );
            expect(data.hasAction(SemanticsAction.focus), isTrue);
            expect(data.hasAction(SemanticsAction.tap), isTrue);
          }
        } finally {
          handle.dispose();
        }
      },
    );

    test(
      'every Tooltip wrapping CyraFocusableTap(semanticLabel: ...) in lib/ sets excludeFromSemantics: true',
      () {
        final violations = <String>[];
        final tooltipRe = RegExp(r'\bTooltip\s*\(');
        final libDir = Directory('lib');
        for (final entity in libDir.listSync(recursive: true)) {
          if (entity is! File || !entity.path.endsWith('.dart')) continue;
          final source = entity.readAsStringSync();
          if (!source.contains('Tooltip(') ||
              !source.contains('CyraFocusableTap(')) {
            continue;
          }
          for (final match in tooltipRe.allMatches(source)) {
            final openIdx = source.indexOf('(', match.start);
            if (openIdx == -1) continue;
            final closeIdx = _findMatchingParen(source, openIdx);
            if (closeIdx == -1) continue;
            final tooltipArgs = source.substring(openIdx + 1, closeIdx);
            final childSrc = _extractTopLevelChild(tooltipArgs);
            if (childSrc == null || !childSrc.startsWith('CyraFocusableTap(')) {
              continue;
            }
            final childOpen = childSrc.indexOf('(');
            final childClose = _findMatchingParen(childSrc, childOpen);
            if (childClose == -1) continue;
            final childArgs = childSrc.substring(childOpen + 1, childClose);
            if (!_hasTopLevelNamedArg(childArgs, r'semanticLabel\s*:')) {
              continue;
            }
            if (!_hasTopLevelNamedArg(
              tooltipArgs,
              r'excludeFromSemantics\s*:\s*true\b',
            )) {
              final line =
                  '\n'.allMatches(source.substring(0, match.start)).length + 1;
              violations.add('${entity.path}:$line');
            }
          }
        }
        expect(
          violations,
          isEmpty,
          reason:
              'Unguarded Tooltip -> CyraFocusableTap(semanticLabel: ...) wrappers found:\n${violations.join('\n')}',
        );
      },
    );

    test(
      'talent ascension and resonance strips include description in semanticLabel',
      () {
        final ascensionSrc = File(
          'lib/widgets/talent/talent_ascension_strip.dart',
        ).readAsStringSync();
        expect(ascensionSrc, contains('excludeFromSemantics: true'));
        expect(ascensionSrc, contains('cyraJoinSemanticParts'));
        expect(ascensionSrc, contains('ascension.description'));

        final resonanceSrc = File(
          'lib/widgets/talent/talent_resonance_bar.dart',
        ).readAsStringSync();
        expect(resonanceSrc, contains('excludeFromSemantics: true'));
        expect(resonanceSrc, contains('cyraJoinSemanticParts'));
        expect(resonanceSrc, contains('resonance.description'));
      },
    );
  });
}
