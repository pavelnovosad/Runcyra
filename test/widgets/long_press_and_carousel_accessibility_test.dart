import 'dart:io';

import 'package:athletics_app/localization/app_strings.dart';
import 'package:athletics_app/theme/sovereign_design_system.dart';
import 'package:athletics_app/widgets/cyra/cyra_card.dart';
import 'package:athletics_app/widgets/cyra/cyra_focusable_tap.dart';
import 'package:athletics_app/widgets/effects/spatial_3d_coverflow.dart';
import 'package:athletics_app/widgets/effects/tactile_spring_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

SemanticsNode? _findNodeWithLongPress(SemanticsNode node) {
  if (node.getSemanticsData().hasAction(SemanticsAction.longPress)) {
    return node;
  }
  SemanticsNode? found;
  node.visitChildren((child) {
    found ??= _findNodeWithLongPress(child);
    return found == null;
  });
  return found;
}

int _countLabels(SemanticsNode node, String label) {
  var count = node.getSemanticsData().label == label ? 1 : 0;
  node.visitChildren((child) {
    count += _countLabels(child, label);
    return true;
  });
  return count;
}

void main() {
  testWidgets(
    'CyraFocusableTap dispatches onLongPress via keyboard and Semantics',
    (tester) async {
      final handle = tester.ensureSemantics();
      var taps = 0;
      var longPresses = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: CyraFocusableTap(
                semanticLabel: 'Tile',
                excludeSemantics: true,
                onTap: () => taps++,
                onLongPress: () => longPresses++,
                child: const Text('Tile'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final root = tester.getSemantics(find.byType(MaterialApp));
      expect(_findNodeWithLongPress(root), isNotNull);

      // Focus the detector
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();

      // Enter triggers primary onTap
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(taps, 1);
      expect(longPresses, 0);

      // Shift+F10, Alt+Enter, ContextMenu trigger onLongPress
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.f10);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pump();
      expect(longPresses, 1);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
      await tester.pump();
      expect(longPresses, 2);

      await tester.sendKeyEvent(LogicalKeyboardKey.contextMenu);
      await tester.pump();
      expect(longPresses, 3);

      // Long-press-only fallback via Enter
      var soloLongPress = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: CyraFocusableTap(
                semanticLabel: 'Solo',
                onLongPress: () => soloLongPress++,
                child: const Text('Solo'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(soloLongPress, 1);

      handle.dispose();
    },
  );

  testWidgets(
    'CyraCard, TactileSpringCard, and SovereignTouchCard expose keyboard onLongPress',
    (tester) async {
      final handle = tester.ensureSemantics();
      for (final builder
          in <
            (
              String,
              Widget Function(VoidCallback onTap, VoidCallback onLongPress),
            )
          >[
            (
              'CyraCard',
              (t, lp) =>
                  CyraCard(onTap: t, onLongPress: lp, child: const Text('C')),
            ),
            (
              'TactileSpringCard',
              (t, lp) => TactileSpringCard(
                onTap: t,
                onLongPress: lp,
                child: const Text('T'),
              ),
            ),
            (
              'SovereignTouchCard',
              (t, lp) => SovereignTouchCard(
                onTap: t,
                onLongPress: lp,
                child: const Text('S'),
              ),
            ),
          ]) {
        var longPresses = 0;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(child: builder.$2(() {}, () => longPresses++)),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final root = tester.getSemantics(find.byType(MaterialApp));
        expect(
          _findNodeWithLongPress(root),
          isNotNull,
          reason: '${builder.$1} must expose SemanticsAction.longPress',
        );

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.f10);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        await tester.pump();
        expect(
          longPresses,
          1,
          reason: '${builder.$1} must dispatch onLongPress on Shift+F10',
        );

        await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
        await tester.pump();
        expect(
          longPresses,
          2,
          reason: '${builder.$1} must dispatch onLongPress on Alt+Enter',
        );
      }
      handle.dispose();
    },
  );

  testWidgets(
    'Spatial3DCoverflow excludes reflection semantics and supports button and arrow navigation',
    (tester) async {
      final handle = tester.ensureSemantics();
      var currentIndex = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 400,
                height: 560,
                child: Spatial3DCoverflow(
                  itemCount: 3,
                  itemWidth: 200,
                  itemHeight: 260,
                  enableReflection: true,
                  enableHaptics: false,
                  onIndexChanged: (i) => currentIndex = i,
                  itemBuilder: (context, index, isCurrent) => Semantics(
                    label: 'Card $index',
                    excludeSemantics: true,
                    child: Text('Card $index'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Floor reflection must be excluded so 'Card 0' appears only once.
      final root = tester.getSemantics(find.byType(MaterialApp));
      expect(_countLabels(root, 'Card 0'), 1);

      // Next button moves to page 1.
      await tester.tap(find.byTooltip('Next'));
      await tester.pumpAndSettle();
      expect(currentIndex, 1);

      // Previous button moves back to page 0.
      await tester.tap(find.byTooltip('Previous'));
      await tester.pumpAndSettle();
      expect(currentIndex, 0);

      // ArrowRight / ArrowLeft keyboard navigation.
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(currentIndex, 1);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pumpAndSettle();
      expect(currentIndex, 0);

      handle.dispose();
    },
  );

  test('EN/CS/DE/ES translations exist for all new Batch 585 keys', () {
    const keys = <String>[
      'Cycle focus discipline',
      'Pin',
      'Unpin',
      'Previous workout',
      'Next workout',
      'Decrease hours',
      'Increase hours',
      'Decrease minutes',
      'Increase minutes',
    ];
    for (final lang in const <String>['cs', 'de', 'es']) {
      for (final key in keys) {
        final translated = AppStrings(lang).text(key);
        expect(
          translated,
          isNotEmpty,
          reason: 'Empty $lang translation for "$key"',
        );
        expect(
          translated,
          isNot(key),
          reason: 'Missing $lang translation for "$key"',
        );
      }
    }
  });

  test('screen-level long-press and duration/deck alternatives exist', () {
    expect(
      File('lib/screens/game_world_safe_screen.dart').readAsStringSync(),
      contains("tooltip: 'Cycle focus discipline'"),
    );
    expect(
      File(
        'lib/screens/wellness/gym_anatomy_atlas_screen.dart',
      ).readAsStringSync(),
      contains("semanticLabel: '\${'Remove'.tr()} \$shortName'"),
    );
    expect(
      File('lib/screens/command_deck_screen.dart').readAsStringSync(),
      contains("widget.isPinned ? 'Unpin'.tr(context) : 'Pin'.tr(context)"),
    );
    final addEdit = File(
      'lib/screens/training/add_edit_training_session_screen.dart',
    ).readAsStringSync();
    expect(addEdit, contains("tooltip: 'Decrease hours'"));
    expect(addEdit, contains("tooltip: 'Increase minutes'"));
    expect(addEdit, contains('onIncrease:'));
    expect(addEdit, contains('onDecrease:'));

    final plan = File(
      'lib/screens/training/training_plan_screen.dart',
    ).readAsStringSync();
    expect(plan, contains("tooltip: 'Previous workout'"));
    expect(plan, contains("tooltip: 'Next workout'"));
    expect(plan, contains('_goToCoachDeckPage'));
  });
}
