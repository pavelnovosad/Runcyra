import 'dart:io';

import 'package:athletics_app/widgets/cyra/cyra_focusable_tap.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Batch 676: InkWell button role regression guard (322d81b5)', () {
    test(
      'every InkWell outside Cyra primitives has explicit enclosing Semantics',
      () {
        const excludedFiles = <String>{
          'lib/widgets/cyra/cyra_focusable_tap.dart',
          'lib/widgets/cyra/cyra_disclosure_toggle.dart',
        };
        final inkWellPattern = RegExp(r'\bInkWell\s*\(');
        final semanticsPattern = RegExp(
          r'Semantics\s*\([^)]*'
          r'(button\s*:\s*true|role\s*:|toggled\s*:|selected\s*:|checked\s*:|onTap\s*:|label\s*:)',
          dotAll: true,
        );

        final violations = <String>[];
        final libDir = Directory('lib');
        final files =
            libDir
                .listSync(recursive: true)
                .whereType<File>()
                .where((f) => f.path.endsWith('.dart'))
                .toList()
              ..sort((a, b) => a.path.compareTo(b.path));

        for (final file in files) {
          final relPath = file.path.replaceAll('\\', '/');
          if (excludedFiles.contains(relPath)) continue;
          final content = file.readAsStringSync();
          for (final match in inkWellPattern.allMatches(content)) {
            final start = (match.start - 600).clamp(0, content.length);
            final prefix = content.substring(start, match.start);
            if (!semanticsPattern.hasMatch(prefix)) {
              final line =
                  '\n'.allMatches(content.substring(0, match.start)).length + 1;
              violations.add('$relPath:$line');
            }
          }
        }

        expect(
          violations,
          isEmpty,
          reason:
              'Bare InkWell controls must use CyraFocusableTap(useMaterialInk: true, ...) '
              'or be wrapped in an explicit Semantics role. Found:\n'
              '${violations.join('\n')}',
        );
      },
    );

    testWidgets(
      'CyraFocusableTap(useMaterialInk: true) exposes button role and single Tab focus stop',
      (tester) async {
        final handle = tester.ensureSemantics();
        try {
          var taps = 0;
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CyraFocusableTap(
                        useMaterialInk: true,
                        semanticLabel: 'Primary ink action',
                        onTap: () => taps++,
                        child: const Padding(
                          padding: EdgeInsets.all(12),
                          child: Text('Tap me'),
                        ),
                      ),
                      const SizedBox(height: 16),
                      const TextField(
                        decoration: InputDecoration(labelText: 'Next input'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );

          final semanticsNode = tester.getSemantics(
            find.bySemanticsLabel('Primary ink action'),
          );
          expect(
            semanticsNode.flagsCollection.isButton,
            isTrue,
            reason: 'useMaterialInk InkWell must expose button semantics',
          );

          // Single Tab focuses the button, second Tab moves directly to TextField.
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump();
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await tester.pump();
          expect(taps, 1);

          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump();
          final textField = tester.widget<TextField>(find.byType(TextField));
          expect(
            tester
                .state<EditableTextState>(find.byType(EditableText))
                .widget
                .focusNode
                .hasFocus,
            isTrue,
            reason:
                'InkWell inside CyraFocusableTap must not create a second Tab stop (for ${textField.decoration?.labelText})',
          );

          // Also verify SemanticsAction.tap works directly.
          final target = find.semantics.byLabel('Primary ink action');
          tester.semantics.performAction(target, SemanticsAction.tap);
          await tester.pump();
          expect(taps, 2);
        } finally {
          handle.dispose();
        }
      },
    );
  });
}
