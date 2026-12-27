import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:athletics_app/widgets/cyra/cyra_focusable_tap.dart';

void main() {
  testWidgets(
    'CyraFocusableTap with onActivate only registers SemanticsAction.tap and invokes onActivate',
    (tester) async {
      final handle = tester.ensureSemantics();
      var activated = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: CyraFocusableTap(
                semanticLabel: 'Hold to finish',
                onActivate: () => activated++,
                onTapDown: (_) {},
                onTapUp: (_) {},
                onTapCancel: () {},
                child: const Text('Hold to finish'),
              ),
            ),
          ),
        ),
      );

      final node = tester.getSemantics(find.byType(CyraFocusableTap));
      final data = node.getSemanticsData();
      expect(data.hasAction(SemanticsAction.tap), isTrue);

      node.owner!.performAction(node.id, SemanticsAction.tap);
      await tester.pump();
      expect(activated, 1);

      handle.dispose();
    },
  );

  testWidgets(
    'CyraFocusableTap with onTapUp only registers SemanticsAction.tap and invokes callbacks',
    (tester) async {
      final handle = tester.ensureSemantics();
      var down = 0;
      var up = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: CyraFocusableTap(
                semanticLabel: '3D button',
                onTapDown: (_) => down++,
                onTapUp: (_) => up++,
                child: const Text('3D button'),
              ),
            ),
          ),
        ),
      );

      final node = tester.getSemantics(find.byType(CyraFocusableTap));
      expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);

      node.owner!.performAction(node.id, SemanticsAction.tap);
      await tester.pump();
      expect(down, 1);
      expect(up, 1);

      handle.dispose();
    },
  );

  test(
    'Batch 641 fixes live regions, nested excludeSemantics icons, and decorative cards',
    () {
      final tapSrc = File(
        'lib/widgets/cyra/cyra_focusable_tap.dart',
      ).readAsStringSync();
      expect(tapSrc, contains('onTap: _handleActivate,'));

      final idHub = File(
        'lib/screens/command_deck/athlete_identity_hub.dart',
      ).readAsStringSync();
      final bioHub = File(
        'lib/screens/command_deck/biofeedback_system_hub.dart',
      ).readAsStringSync();
      expect(idHub, isNot(contains('CyraFocusableTap(')));
      expect(bioHub, isNot(contains('CyraFocusableTap(')));

      final equipSrc = File(
        'lib/widgets/profile/profile_equipment_section.dart',
      ).readAsStringSync();
      expect(
        equipSrc,
        contains(
          "liveRegion: true,\n            container: true,\n            child: const Text(\n              'Žádná výbava neodpovídá filtru'",
        ),
      );

      final mapySrc = File(
        'lib/screens/map/mapy_route_planner_screen.dart',
      ).readAsStringSync();
      expect(
        mapySrc,
        contains(
          "liveRegion: true,\n                                        container: true,\n                                        child: Text(\n                                          'No results found'.tr(context)",
        ),
      );

      final recSrc = File(
        'lib/screens/training/activity_recording_screen.dart',
      ).readAsStringSync();
      final recIdx = recSrc.indexOf('Widget _buildGuidedRoutePickerPill()');
      final recEnd = recSrc.indexOf('void _clearGuidedRoute()', recIdx);
      final recMethod = recSrc.substring(recIdx, recEnd);
      expect(
        recMethod.indexOf('excludeSemantics: true'),
        lessThan(recMethod.indexOf('Clear route')),
      );
      expect(recMethod, contains('Expanded('));

      final loadoutSrc = File(
        'lib/widgets/game_mode/shop/shop_loadout_sheet.dart',
      ).readAsStringSync();
      final slotIdx = loadoutSrc.indexOf('class _PresetSlot');
      final slotEnd = loadoutSrc.indexOf('class _ImpactLine', slotIdx);
      final slotMethod = loadoutSrc.substring(slotIdx, slotEnd);
      expect(
        slotMethod,
        contains('child: Row(\n        children: [\n          Expanded('),
      );
    },
  );
}
