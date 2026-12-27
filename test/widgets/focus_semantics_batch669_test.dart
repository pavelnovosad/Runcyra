import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:athletics_app/widgets/common/accessible_adaptive_slider.dart';
import 'package:athletics_app/widgets/common/single_pointer_orbit_controls.dart';
import 'package:athletics_app/widgets/common/single_pointer_zoom_controls.dart';
import 'package:athletics_app/widgets/cyra/cyra_focusable_tap.dart';
import 'package:athletics_app/widgets/effects/spatial_3d_animation_pause_mixin.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'CyraFocusableTap, Spatial3DPauseToggleButton, orbit, and zoom controls preserve focusable semantics',
    (tester) async {
      final handle = tester.ensureSemantics();
      try {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Column(
                children: [
                  CyraFocusableTap(
                    semanticLabel: 'Custom Action',
                    excludeSemantics: true,
                    onTap: () {},
                    child: const Text('Ignored inner text'),
                  ),
                  Spatial3DPauseToggleButton(isPaused: false, onToggle: () {}),
                  SinglePointerOrbitControls(
                    onRotateLeft: () {},
                    onRotateRight: () {},
                  ),
                  SinglePointerZoomControls(onZoomIn: () {}, onZoomOut: () {}),
                ],
              ),
            ),
          ),
        );
        await tester.pump();

        for (final label in const <String>[
          'Custom Action',
          'Pause animation',
          'Rotate left',
          'Zoom in',
        ]) {
          final node = tester.getSemantics(find.bySemanticsLabel(label));
          final data = node.getSemanticsData();
          expect(
            data.flagsCollection.isFocused,
            isNot(Tristate.none),
            reason: '$label must remain focusable in the semantics tree',
          );
          expect(
            data.hasAction(SemanticsAction.focus),
            isTrue,
            reason: '$label must expose SemanticsAction.focus',
          );
          expect(
            data.hasAction(SemanticsAction.tap),
            isTrue,
            reason: '$label must expose SemanticsAction.tap',
          );
        }
      } finally {
        handle.dispose();
      }
    },
  );

  testWidgets(
    'outer Semantics(container: true) over CyraFocusableTap(excludeSemantics: true) preserves focus and hides child text',
    (tester) async {
      final handle = tester.ensureSemantics();
      try {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Semantics(
                container: true,
                button: true,
                label: 'Wrapped Card',
                onTap: () {},
                child: CyraFocusableTap(
                  excludeSemantics: true,
                  onTap: () {},
                  child: const Text('Hidden decorative text'),
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        expect(find.bySemanticsLabel('Hidden decorative text'), findsNothing);
        final root = tester.getSemantics(find.byType(CyraFocusableTap));
        var foundFocusable = false;
        void walk(SemanticsNode node) {
          final data = node.getSemanticsData();
          if (data.flagsCollection.isFocused != Tristate.none &&
              data.hasAction(SemanticsAction.focus)) {
            foundFocusable = true;
          }
          node.visitChildren((child) {
            walk(child);
            return true;
          });
        }

        walk(root);
        expect(foundFocusable, isTrue);
      } finally {
        handle.dispose();
      }
    },
  );

  testWidgets(
    'AccessibleAdaptiveSlider preserves focus, enabled, slider role, and formatted value',
    (tester) async {
      final handle = tester.ensureSemantics();
      try {
        double v = 1200;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: StatefulBuilder(
                builder: (context, setState) => AccessibleAdaptiveSlider(
                  label: 'Altitude',
                  value: v,
                  min: 0,
                  max: 3000,
                  divisions: 30,
                  semanticFormatterCallback: (x) => '${x.round()} m',
                  onChanged: (next) => setState(() => v = next),
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        final sliderNode = tester.getSemantics(find.byType(Slider));
        final data = sliderNode.getSemanticsData();
        expect(data.flagsCollection.isSlider, isTrue);
        expect(data.flagsCollection.isFocused != Tristate.none, isTrue);
        expect(data.hasAction(SemanticsAction.focus), isTrue);
        expect(data.hasAction(SemanticsAction.increase), isTrue);
        expect(data.hasAction(SemanticsAction.decrease), isTrue);
        expect(data.label, contains('Altitude'));
        expect(data.value, '1200 m');
      } finally {
        handle.dispose();
      }
    },
  );

  test(
    'Batch 703 removes standalone ExcludeSemantics around TrainingShell tabs and AccessibleAdaptiveSlider',
    () {
      final trainingShell = File(
        'lib/screens/training/training_shell.dart',
      ).readAsStringSync();
      expect(
        RegExp(
          r'ExcludeSemantics\s*\(\s*child:\s*CyraFocusableTap',
        ).hasMatch(trainingShell),
        isFalse,
      );
      expect(trainingShell, contains('semanticRole: SemanticsRole.tab'));

      final adaptiveSlider = File(
        'lib/widgets/common/accessible_adaptive_slider.dart',
      ).readAsStringSync();
      expect(adaptiveSlider, isNot(contains('ExcludeSemantics(')));
      expect(adaptiveSlider, contains('MergeSemantics('));
    },
  );
}
