import 'dart:io';

import 'package:athletics_app/widgets/common/feedback_history_sheet.dart';
import 'package:athletics_app/widgets/cyra/cyra_focus_visibility_scope.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Batch 783 Feedback FAB focus clearance & boundary contrast (84621999)', () {
    testWidgets(
      'FeedbackHistoryButton renders >= 3:1 boundary border and elevation when backed by a fill',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: Center(
                child: FeedbackHistoryButton(
                  backgroundColor: Colors.white,
                  iconColor: Color(0xFF1C1C1E),
                  compact: true,
                ),
              ),
            ),
          ),
        );

        final mat = tester.widget<Material>(
          find
              .ancestor(
                of: find.byType(IconButton),
                matching: find.byType(Material),
              )
              .first,
        );

        expect(mat.color, Colors.white);
        expect(mat.elevation, greaterThanOrEqualTo(2.0));
        expect(mat.shape, isA<CircleBorder>());
        final border = (mat.shape as CircleBorder).side;
        expect(border.style, BorderStyle.solid);
        expect(border.width, greaterThanOrEqualTo(1.0));
        expect(border.color, isNot(Colors.transparent));
        // #767676 on #FFFFFF has contrast ratio ~4.54:1 (>= WCAG 1.4.11 3:1).
        expect(border.color, const Color(0xFF767676));
      },
    );

    test(
      'MainShell reserves full narrow-viewport FAB focus clearance unconditionally across all tabs',
      () {
        final src = File('lib/screens/main_shell.dart').readAsStringSync();
        expect(
          src,
          contains(
            'bottomObscuredHeight: isWide\n'
            '                        ? 0.0\n'
            '                        : 88.0 + MediaQuery.paddingOf(context).bottom + 64.0,',
          ),
          reason:
              'FeedbackHistoryButton is rendered on every narrow tab, so bottomObscuredHeight must always include the +64.0 FAB clearance.',
        );
      },
    );

    testWidgets(
      'CyraFocusVisibilityScope scrolls focused control above 152dp bottom FAB clearance',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final bottomFocus = FocusNode();
        addTearDown(bottomFocus.dispose);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: CyraFocusVisibilityScope(
                bottomObscuredHeight: 152.0,
                child: ListView(
                  children: [
                    const SizedBox(height: 760),
                    Focus(
                      focusNode: bottomFocus,
                      child: const SizedBox(
                        height: 48,
                        width: double.infinity,
                        child: Text('Bottom action'),
                      ),
                    ),
                    const SizedBox(height: 240),
                  ],
                ),
              ),
            ),
          ),
        );

        bottomFocus.requestFocus();
        await tester.pumpAndSettle();

        final rect = tester.getRect(find.text('Bottom action'));
        expect(
          rect.bottom,
          lessThanOrEqualTo(844.0 - 152.0 + 1.0),
          reason: 'Focused element must clear the bottom nav + FAB region.',
        );
      },
    );
  });
}
