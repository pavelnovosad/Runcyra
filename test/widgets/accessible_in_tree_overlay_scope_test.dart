import 'dart:io';

import 'package:athletics_app/widgets/cyra/cyra.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'AccessibleInTreeOverlayScope modal exposes dialog semantics, traps focus, dismisses on Escape, and restores focus',
    (tester) async {
      final handle = tester.ensureSemantics();
      final triggerFocus = FocusNode();
      var open = false;
      var dismissedCount = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                return Stack(
                  children: [
                    InertBackgroundScope(
                      inert: open,
                      child: Center(
                        child: ElevatedButton(
                          focusNode: triggerFocus,
                          onPressed: () => setState(() => open = true),
                          child: const Text('Open overlay'),
                        ),
                      ),
                    ),
                    if (open)
                      AccessibleInTreeOverlayScope(
                        semanticLabel: 'Test modal',
                        isModal: true,
                        onDismiss: () {
                          dismissedCount++;
                          setState(() => open = false);
                        },
                        child: Center(
                          child: ElevatedButton(
                            onPressed: () => setState(() => open = false),
                            child: const Text('Close overlay'),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      );
      await tester.pump();

      triggerFocus.requestFocus();
      await tester.pump();
      expect(triggerFocus.hasFocus, isTrue);

      await tester.tap(find.text('Open overlay'));
      await tester.pumpAndSettle();

      // Background trigger should not keep focus while modal is open.
      expect(triggerFocus.hasFocus, isFalse);

      // Modal exposes SemanticsRole.dialog, scopesRoute, and namesRoute.
      final node = tester.getSemantics(find.byType(ModalSemanticsScope));
      final data = node.getSemanticsData();
      expect(data.role, SemanticsRole.dialog);
      expect(data.flagsCollection.scopesRoute, isTrue);
      expect(data.flagsCollection.namesRoute, isTrue);
      expect(data.label, 'Test modal');

      // Pressing Escape dismisses and restores focus to triggerFocus.
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();

      expect(dismissedCount, 1);
      expect(find.text('Close overlay'), findsNothing);
      expect(triggerFocus.hasFocus, isTrue);

      triggerFocus.dispose();
      handle.dispose();
    },
  );

  testWidgets(
    'AccessibleInTreeOverlayScope non-modal uses labeled container and handles Escape',
    (tester) async {
      final handle = tester.ensureSemantics();
      var open = true;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => open
                  ? AccessibleInTreeOverlayScope(
                      semanticLabel: 'Route callout',
                      isModal: false,
                      onDismiss: () => setState(() => open = false),
                      child: ElevatedButton(
                        onPressed: () => setState(() => open = false),
                        child: const Text('Dismiss'),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(ModalSemanticsScope), findsNothing);
      expect(find.bySemanticsLabel('Route callout'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(open, isFalse);

      handle.dispose();
    },
  );

  test('all 4 Batch 686 (254fe0d7) screens adopt shared overlay scopes', () {
    final careerSrc = File(
      'lib/screens/game_mode/career_hub_screen.dart',
    ).readAsStringSync();
    expect(
      careerSrc,
      contains('InertBackgroundScope(\n                inert: _showResultCard'),
    );
    expect(careerSrc, contains('onDismiss: _dismissResultOverlay'));
    expect(careerSrc, contains('isModal: false'));

    final raceSrc = File(
      'lib/widgets/game_mode/race_simulator_screen.dart',
    ).readAsStringSync();
    expect(raceSrc, contains('InertBackgroundScope('));
    expect(raceSrc, contains('AccessibleInTreeOverlayScope('));
    expect(raceSrc, contains('onDismiss: _acceptResult'));

    final auraSrc = File(
      'lib/screens/social/weekly_aura_share_screen.dart',
    ).readAsStringSync();
    expect(auraSrc, contains('inert: _showSuccessDialog'));
    expect(auraSrc, contains('inert: _isExporting'));
    expect(
      auraSrc,
      contains("semanticLabel: 'BIO-AURA EXPORTED TO MATRIX!'.tr()"),
    );

    final mapSrc = File(
      'lib/screens/map/mapy_route_planner_screen.dart',
    ).readAsStringSync();
    expect(mapSrc, contains('onDismiss: _dismissInteractiveTapCallout'));
    expect(mapSrc, contains('semanticLabel: _interactiveTappedName'));

    expect(
      File('lib/widgets/cyra/cyra.dart').readAsStringSync(),
      contains("export 'accessible_in_tree_overlay_scope.dart';"),
    );
  });

  testWidgets(
    'AccessibleInTreeOverlayScope active false -> true -> false manages focus and inert exclusions',
    (tester) async {
      final handle = tester.ensureSemantics();
      final triggerFocus = FocusNode();
      var active = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => Stack(
                children: [
                  InertBackgroundScope(
                    inert: active,
                    child: ElevatedButton(
                      focusNode: triggerFocus,
                      onPressed: () => setState(() => active = true),
                      child: const Text('Trigger'),
                    ),
                  ),
                  AccessibleInTreeOverlayScope(
                    active: active,
                    semanticLabel: 'Shield dialog',
                    child: ElevatedButton(
                      onPressed: () => setState(() => active = false),
                      child: const Text('Unlock'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      triggerFocus.requestFocus();
      await tester.pump();
      expect(triggerFocus.hasFocus, isTrue);
      expect(find.byType(ModalSemanticsScope), findsNothing);
      expect(find.byType(InertBackgroundScope), findsNWidgets(2));

      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();
      expect(triggerFocus.hasFocus, isFalse);
      expect(find.byType(ModalSemanticsScope), findsOneWidget);

      await tester.tap(find.text('Unlock'));
      await tester.pumpAndSettle();
      expect(find.byType(ModalSemanticsScope), findsNothing);
      expect(triggerFocus.hasFocus, isTrue);

      triggerFocus.dispose();
      handle.dispose();
    },
  );

  testWidgets(
    'showCyraLoadingDialog exposes dialog role and a single liveRegion',
    (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => showCyraLoadingDialog<void>(
                  context: context,
                  semanticLabel: 'Loading route',
                ),
                child: const Text('Load'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Load'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      final node = tester.getSemantics(find.byType(ModalSemanticsScope));
      final data = node.getSemanticsData();
      expect(data.role, SemanticsRole.dialog);
      expect(data.flagsCollection.scopesRoute, isTrue);
      expect(data.flagsCollection.namesRoute, isTrue);
      expect(data.label, 'Loading route');

      final liveRegions = find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.liveRegion == true,
      );
      expect(liveRegions, findsOneWidget);
      handle.dispose();
    },
  );

  test(
    'raw BlockSemantics( only appears in AccessibleInTreeOverlayScope and explicit allowlist (Batch 766 / deb7c0df)',
    () {
      const allowlist = <String>{
        'lib/widgets/cyra/accessible_in_tree_overlay_scope.dart',
        'lib/screens/game_mode/rhythm_runner_screen.dart',
      };
      final violations = <String>[];
      for (final entity in Directory('lib').listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final path = entity.path.replaceAll('\\', '/');
        if (allowlist.contains(path)) continue;
        if (entity.readAsStringSync().contains('BlockSemantics(')) {
          violations.add(path);
        }
      }
      expect(
        violations,
        isEmpty,
        reason:
            'Use AccessibleInTreeOverlayScope instead of raw BlockSemantics:\n${violations.join('\n')}',
      );
    },
  );
}
