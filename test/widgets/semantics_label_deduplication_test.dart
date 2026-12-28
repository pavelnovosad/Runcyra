import 'dart:ui' show Tristate;

import 'package:athletics_app/widgets/cyra/cyra_badge.dart';
import 'package:athletics_app/widgets/cyra/cyra_list_tile.dart';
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
      expect(data.label, contains('Kilometr 5'));
      expect(data.label, contains('4:30 /km'));
      expect(data.label, contains('162 bpm'));
      expect(data.label, isNot(contains('KM 5')));
      expect(node.childrenCount, 0);

      handle.dispose();
    },
  );
}
