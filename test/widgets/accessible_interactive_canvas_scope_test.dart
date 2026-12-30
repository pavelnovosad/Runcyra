import 'dart:io';

import 'package:athletics_app/widgets/common/accessible_interactive_canvas_scope.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'AccessibleInteractiveCanvasScope wires tap, increase, decrease and announces value changes (581b9f6d)',
    (tester) async {
      final handle = tester.ensureSemantics();
      final announcements = <String>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockDecodedMessageHandler<dynamic>(SystemChannels.accessibility, (
            message,
          ) async {
            if (message is Map && message['type'] == 'announce') {
              final data = message['data'];
              if (data is Map && data['message'] is String) {
                announcements.add(data['message'] as String);
              }
            }
            return null;
          });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockDecodedMessageHandler<dynamic>(
              SystemChannels.accessibility,
              null,
            );
      });

      var activates = 0;
      var index = 0;
      const items = <String>['Alpha', 'Beta', 'Gamma'];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                return AccessibleInteractiveCanvasScope(
                  label: 'Interactive canvas',
                  value: items[index],
                  onActivate: () => activates++,
                  onNext: () =>
                      setState(() => index = (index + 1) % items.length),
                  onPrevious: () => setState(
                    () => index = (index - 1 + items.length) % items.length,
                  ),
                  child: const SizedBox(width: 200, height: 200),
                );
              },
            ),
          ),
        ),
      );

      final semanticsFinder = find.bySemanticsLabel('Interactive canvas');
      expect(semanticsFinder, findsOneWidget);

      final node = tester.getSemantics(semanticsFinder);
      final owner = node.owner!;
      owner.performAction(node.id, SemanticsAction.tap);
      expect(activates, 1);

      owner.performAction(node.id, SemanticsAction.increase);
      await tester.pump();
      expect(index, 1);
      expect(announcements, contains('Beta'));

      owner.performAction(node.id, SemanticsAction.decrease);
      await tester.pump();
      expect(index, 0);
      expect(announcements, contains('Alpha'));

      handle.dispose();
    },
  );

  testWidgets(
    'AccessibleInteractiveCanvasScope excludes semantics when disabled',
    (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: AccessibleInteractiveCanvasScope(
              enabled: false,
              label: 'Inactive canvas',
              child: SizedBox(width: 100, height: 100),
            ),
          ),
        ),
      );
      expect(find.bySemanticsLabel('Inactive canvas'), findsNothing);
      handle.dispose();
    },
  );

  test(
    'all 3 canvas screens adopt AccessibleInteractiveCanvasScope and isolate siblings (581b9f6d)',
    () {
      final raceSrc = File(
        'lib/widgets/game_mode/race_simulator_screen.dart',
      ).readAsStringSync();
      expect(raceSrc, contains('AccessibleInteractiveCanvasScope('));
      expect(raceSrc, contains('onActivate: _handleArenaActivate'));
      final scopeIdx = raceSrc.indexOf('AccessibleInteractiveCanvasScope(');
      final orbitIdx = raceSrc.indexOf('SinglePointerOrbitControls(');
      final overlayIdx = raceSrc.indexOf('_buildArenaOverlay(');
      expect(scopeIdx, greaterThan(0));
      expect(orbitIdx, greaterThan(scopeIdx));
      expect(overlayIdx, greaterThan(orbitIdx));

      final anatomySrc = File(
        'lib/screens/wellness/gym_anatomy_atlas_screen.dart',
      ).readAsStringSync();
      expect(anatomySrc, contains('AccessibleInteractiveCanvasScope('));
      expect(anatomySrc, contains('onActivate: _flipMuscleViewSide'));
      expect(anatomySrc, contains('_cycleSelectedMuscle(1, activeLandmarks)'));
      expect(anatomySrc, contains('_cycleSelectedMuscle(-1, activeLandmarks)'));

      final auraSrc = File(
        'lib/screens/social/weekly_aura_share_screen.dart',
      ).readAsStringSync();
      expect(auraSrc, contains('AccessibleInteractiveCanvasScope('));
      expect(auraSrc, contains('onActivate: _triggerAuraPulse'));
      expect(auraSrc, contains('_cycleAuraProfile(1)'));
      expect(auraSrc, contains('_cycleAuraProfile(-1)'));
    },
  );
}
