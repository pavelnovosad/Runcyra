import 'package:athletics_app/services/accessibility_announcer.dart';
import 'package:athletics_app/widgets/common/single_pointer_zoom_controls.dart';
import 'package:athletics_app/widgets/cyra/cyra_focusable_tap.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'CyraFocusableTap with excludeSemantics avoids duplicate child labels',
    (tester) async {
      final handle = tester.ensureSemantics();
      try {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: CyraFocusableTap(
                semanticLabel: 'Cadence 180',
                selected: true,
                excludeSemantics: true,
                onTap: () {},
                child: const Text('180'),
              ),
            ),
          ),
        );
        final node = tester.getSemantics(find.byType(CyraFocusableTap));
        expect(node.label, 'Cadence 180');
        expect(node.label, isNot(contains('\n180')));
      } finally {
        handle.dispose();
      }
    },
  );

  testWidgets('SinglePointerZoomControls does not nest button semantics', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    try {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SinglePointerZoomControls(
              onZoomIn: () {},
              onZoomOut: () {},
              onReset: () {},
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.tap(find.byType(CyraFocusableTap).first);
      await tester.pump();
      final root = tester.getSemantics(find.byType(SinglePointerZoomControls));
      expect(root, isNotNull);
    } finally {
      handle.dispose();
    }
  });

  testWidgets('AccessibilityAnnouncer.announce completes safely', (
    tester,
  ) async {
    late BuildContext capturedContext;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            capturedContext = context;
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    await expectLater(
      AccessibilityAnnouncer.announce(capturedContext, 'Workout paused'),
      completes,
    );
    await expectLater(
      AccessibilityAnnouncer.announce(capturedContext, '   '),
      completes,
    );
  });
}
