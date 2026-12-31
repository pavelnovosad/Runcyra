import 'dart:ui' show Tristate;

import 'package:athletics_app/widgets/command_center/command_screen_chrome.dart';
import 'package:athletics_app/widgets/cyra/cyra_badge.dart';
import 'package:athletics_app/widgets/cyra/cyra_card.dart';
import 'package:athletics_app/widgets/cyra/cyra_focusable_tap.dart';
import 'package:athletics_app/widgets/cyra/cyra_list_tile.dart';
import 'package:athletics_app/widgets/effects/tactile_spring_card.dart';
import 'package:athletics_app/widgets/training/live_split_hud_banner.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('static CyraBadge exposes a single non-duplicated label', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(child: CyraBadge(label: 'Live')),
        ),
      ),
    );
    await tester.pump();

    final node = tester.getSemantics(find.byType(CyraBadge));
    expect(node.getSemanticsData().label, 'Live');

    handle.dispose();
  });

  testWidgets(
    'interactive CyraBadge exposes single label, tap/focus actions, and no nested tappable child',
    (tester) async {
      final handle = tester.ensureSemantics();
      var taps = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: CyraBadge(label: 'Filter', onTap: () => taps++),
            ),
          ),
        ),
      );
      await tester.pump();

      final node = tester.getSemantics(find.byType(CyraBadge));
      final data = node.getSemanticsData();
      expect(data.label, 'Filter');
      expect(data.hasAction(SemanticsAction.tap), isTrue);
      expect(data.hasAction(SemanticsAction.focus), isTrue);
      expect(data.flagsCollection.isFocused, isNot(Tristate.none));
      expect(node.childrenCount, 0);

      node.owner!.performAction(node.id, SemanticsAction.tap);
      await tester.pump();
      expect(taps, 1);

      handle.dispose();
    },
  );

  testWidgets(
    'interactive CyraListTile combines title and subtitle once with preserved focus/tap actions',
    (tester) async {
      final handle = tester.ensureSemantics();
      var taps = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CyraListTile(
              title: 'Strava Sync',
              subtitle: 'Connected',
              onTap: () => taps++,
            ),
          ),
        ),
      );
      await tester.pump();

      final node = tester.getSemantics(find.byType(CyraListTile));
      final data = node.getSemanticsData();
      expect(data.label, 'Strava Sync, Connected');
      expect(data.hasAction(SemanticsAction.tap), isTrue);
      expect(data.hasAction(SemanticsAction.focus), isTrue);
      expect(data.flagsCollection.isFocused, isNot(Tristate.none));
      expect(node.childrenCount, 0);

      node.owner!.performAction(node.id, SemanticsAction.tap);
      await tester.pump();
      expect(taps, 1);

      handle.dispose();
    },
  );

  testWidgets(
    'LiveSplitHudBanner exposes one live-region summary including heart rate without duplicating child text',
    (tester) async {
      final handle = tester.ensureSemantics();

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: LiveSplitHudBanner(
                data: LiveSplitBannerData(
                  kilometerNumber: 5,
                  splitPaceText: '4:30 /km',
                  deltaSecondsVsAverage: -4,
                  avgHeartRateBpm: 162,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final node = tester.getSemantics(find.byType(LiveSplitHudBanner));
      final data = node.getSemanticsData();
      expect(data.flagsCollection.isLiveRegion, isTrue);
      expect(data.label, contains('Kilometer 5'));
      expect(data.label, contains('4:30 /km'));
      expect(data.label, contains('162 bpm'));
      expect(data.label, isNot(contains('KM 5')));
      expect(node.childrenCount, 0);

      handle.dispose();
    },
  );

  testWidgets(
    'CommandGhostButton (labeled and icon-only) exposes non-duplicated label',
    (tester) async {
      final handle = tester.ensureSemantics();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                CommandGhostButton(
                  icon: Icons.refresh_rounded,
                  label: 'Refresh',
                  onTap: () {},
                ),
                CommandGhostButton(
                  icon: Icons.arrow_back_rounded,
                  label: '',
                  semanticLabel: 'Back',
                  onTap: () {},
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();

      final refreshNodes = find.descendant(
        of: find.widgetWithText(CommandGhostButton, 'Refresh'),
        matching: find.bySemanticsLabel('Refresh'),
      );
      expect(refreshNodes, findsOneWidget);
      final labeledNode = tester.getSemantics(refreshNodes);
      expect(labeledNode.getSemanticsData().label, 'Refresh');

      final iconOnlyNode = tester.getSemantics(find.bySemanticsLabel('Back'));
      expect(iconOnlyNode.getSemanticsData().label, 'Back');
      expect(iconOnlyNode.childrenCount, 0);

      handle.dispose();
    },
  );

  testWidgets(
    'CyraFocusableTap auto-excludes child Text when semanticLabel is provided',
    (tester) async {
      final handle = tester.ensureSemantics();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: CyraFocusableTap(
                semanticLabel: 'Search workouts',
                onTap: () {},
                child: const Text('Search workouts'),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final node = tester.getSemantics(find.byType(CyraFocusableTap));
      expect(node.getSemanticsData().label, 'Search workouts');
      expect(node.childrenCount, 0);

      handle.dispose();
    },
  );

  testWidgets(
    'Batch 802 (f0cb2eb6): default CyraFocusableTap (GestureDetector and useMaterialInk) emits single merged button node',
    (tester) async {
      final handle = tester.ensureSemantics();
      var gestureTaps = 0;
      var inkTaps = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                CyraFocusableTap(
                  key: const Key('default_gesture'),
                  onTap: () => gestureTaps++,
                  child: const Text('Gesture Action'),
                ),
                CyraFocusableTap(
                  key: const Key('default_ink'),
                  useMaterialInk: true,
                  onTap: () => inkTaps++,
                  child: const Text('Ink Action'),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();

      final gNode = tester.getSemantics(
        find.byKey(const Key('default_gesture')),
      );
      expect(gNode.getSemanticsData().label, 'Gesture Action');
      expect(gNode.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
      expect(gNode.childrenCount, 0);
      gNode.owner!.performAction(gNode.id, SemanticsAction.tap);

      final iNode = tester.getSemantics(find.byKey(const Key('default_ink')));
      expect(iNode.getSemanticsData().label, 'Ink Action');
      expect(iNode.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
      expect(iNode.childrenCount, 0);
      iNode.owner!.performAction(iNode.id, SemanticsAction.tap);

      await tester.pump();
      expect(gestureTaps, 1);
      expect(inkTaps, 1);

      handle.dispose();
    },
  );

  testWidgets(
    'Batch 802 (f0cb2eb6): interactive CyraCard and TactileSpringCard collapse inner gesture semantics',
    (tester) async {
      final handle = tester.ensureSemantics();
      var cardTaps = 0;
      var springTaps = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                CyraCard(
                  onTap: () => cardTaps++,
                  child: const Text('Weekly Load'),
                ),
                TactileSpringCard(
                  onTap: () => springTaps++,
                  child: const Text('Give Kudos'),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();

      final cardNode = tester.getSemantics(find.byType(CyraCard));
      expect(cardNode.getSemanticsData().label, 'Weekly Load');
      expect(
        cardNode.getSemanticsData().hasAction(SemanticsAction.tap),
        isTrue,
      );
      expect(cardNode.childrenCount, 0);
      cardNode.owner!.performAction(cardNode.id, SemanticsAction.tap);

      final springNode = tester.getSemantics(find.byType(TactileSpringCard));
      expect(springNode.getSemanticsData().label, 'Give Kudos');
      expect(
        springNode.getSemanticsData().hasAction(SemanticsAction.tap),
        isTrue,
      );
      expect(springNode.childrenCount, 0);
      springNode.owner!.performAction(springNode.id, SemanticsAction.tap);

      await tester.pump();
      expect(cardTaps, 1);
      expect(springTaps, 1);

      handle.dispose();
    },
  );

  testWidgets(
    'Batch 802 (f0cb2eb6): Performance Lab Back button pattern emits a single Back button node',
    (tester) async {
      final handle = tester.ensureSemantics();
      var pops = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Semantics(
              button: true,
              container: true,
              label: 'Back',
              onTap: () => pops++,
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  excludeFromSemantics: true,
                  onTap: () => pops++,
                  child: const ExcludeSemantics(
                    child: Icon(Icons.arrow_back_ios_new_rounded),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final node = tester.getSemantics(find.bySemanticsLabel('Back'));
      expect(node.getSemanticsData().label, 'Back');
      expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
      expect(node.childrenCount, 0);
      node.owner!.performAction(node.id, SemanticsAction.tap);
      await tester.pump();
      expect(pops, 1);

      handle.dispose();
    },
  );

  testWidgets(
    'Batch 804 (13abb84a): CyraFocusableTap exposes liveStatusLabel outside ExcludeSemantics even when disabled',
    (tester) async {
      final handle = tester.ensureSemantics();

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: CyraFocusableTap(
                semanticLabel: 'Send',
                liveStatusLabel: 'Sending',
                exposeDisabledSemantics: true,
                onTap: null,
                child: CircularProgressIndicator(),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final liveNode = tester.getSemantics(find.bySemanticsLabel('Sending'));
      expect(liveNode.getSemanticsData().flagsCollection.isLiveRegion, isTrue);
      expect(liveNode.getSemanticsData().label, 'Sending');

      final buttonNode = tester.getSemantics(find.bySemanticsLabel('Send'));
      expect(buttonNode.getSemanticsData().label, 'Send');
      expect(
        buttonNode.getSemanticsData().flagsCollection.isEnabled,
        Tristate.isFalse,
      );

      handle.dispose();
    },
  );
}
