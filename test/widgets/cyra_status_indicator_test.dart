import 'package:athletics_app/theme/app_motion.dart';
import 'package:athletics_app/widgets/common/accessible_visual_encoding.dart';
import 'package:athletics_app/widgets/cyra/cyra_status_indicator.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('CyraStatusIndicator asserts non-color cue and semantics contract', () {
    expect(
      () => CyraStatusIndicator(color: Colors.red, label: 'LIVE'),
      throwsAssertionError,
    );
    expect(
      () => CyraStatusIndicator(
        shape: VisualGlyphShape.circle,
        color: Colors.red,
      ),
      throwsAssertionError,
    );
  });

  testWidgets(
    'CyraStatusIndicator renders all glyph shapes and icons at 375x812 without overflow',
    (tester) async {
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  for (final shape in VisualGlyphShape.values)
                    CyraStatusIndicator(
                      shape: shape,
                      color: const Color(0xFF007AFF),
                      label: shape.name,
                      pill: true,
                    ),
                  const CyraStatusIndicator(
                    icon: Icons.pause_rounded,
                    color: Color(0xFFFF9500),
                    label: 'PAUZA',
                    pill: true,
                    liveRegion: true,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('PAUZA'), findsOneWidget);
    },
  );

  testWidgets(
    'CyraStatusIndicator exposes single semantic label and liveRegion flag',
    (tester) async {
      final handle = tester.ensureSemantics();
      try {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: Center(
                child: CyraStatusIndicator(
                  shape: VisualGlyphShape.circle,
                  color: Color(0xFFFF3B30),
                  label: 'LIVE',
                  semanticLabel: 'Recording live',
                  liveRegion: true,
                  pill: true,
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        final node = tester.getSemantics(find.byType(CyraStatusIndicator));
        final data = node.getSemanticsData();
        expect(data.label, 'Recording live');
        expect(data.flagsCollection.isLiveRegion, isTrue);
        // Verify child text wasn't duplicated into the label.
        expect(data.label.contains('LIVE'), isFalse);
      } finally {
        handle.dispose();
      }
    },
  );

  testWidgets(
    'CyraStatusIndicator excludeSemantics omits its own semantic node',
    (tester) async {
      final handle = tester.ensureSemantics();
      try {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Semantics(
                container: true,
                label: 'Primary muscle',
                child: const CyraStatusIndicator(
                  shape: VisualGlyphShape.diamond,
                  color: Color(0xFF007AFF),
                  label: 'IGNORED',
                  excludeSemantics: true,
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        final node = tester.getSemantics(
          find.bySemanticsLabel('Primary muscle'),
        );
        expect(node.getSemanticsData().label, 'Primary muscle');
      } finally {
        handle.dispose();
      }
    },
  );

  testWidgets(
    'CyraStatusIndicator pauses pulse when reduced motion or pauseLiveUpdates active',
    (tester) async {
      final prevPause = AppMotion.pauseLiveUpdates.value;
      addTearDown(() => AppMotion.pauseLiveUpdates.value = prevPause);

      await tester.pumpWidget(
        const MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: MaterialApp(
            home: Scaffold(
              body: CyraStatusIndicator(
                shape: VisualGlyphShape.circle,
                color: Color(0xFFFF3B30),
                label: 'LIVE',
                pulse: true,
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.takeException(), isNull);

      AppMotion.pauseLiveUpdates.value = true;
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: CyraStatusIndicator(
              shape: VisualGlyphShape.diamond,
              color: Color(0xFF248A3D),
              label: 'READY',
              pulse: true,
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.takeException(), isNull);
    },
  );
}
