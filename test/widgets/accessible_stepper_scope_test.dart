import 'dart:io';

import 'package:athletics_app/widgets/common/accessible_stepper_scope.dart';
import 'package:athletics_app/widgets/training/pace_and_split_calculator_modal.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void _collectNodes(SemanticsNode node, List<SemanticsNode> out) {
  out.add(node);
  node.visitChildren((child) {
    _collectNodes(child, out);
    return true;
  });
}

void main() {
  testWidgets(
    'AccessibleStepperScope exposes adjustable SemanticsData and invokes actions',
    (tester) async {
      final handle = tester.ensureSemantics();
      var value = 2;
      const min = 0;
      const max = 4;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => AccessibleStepperScope(
                label: 'Run days',
                valueText: '$value',
                decreasedValueText: value > min ? '${value - 1}' : null,
                increasedValueText: value < max ? '${value + 1}' : null,
                onDecrease: value > min ? () => setState(() => value--) : null,
                onIncrease: value < max ? () => setState(() => value++) : null,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [Text('$value')],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      var node = tester.getSemantics(find.byType(AccessibleStepperScope));
      var data = node.getSemanticsData();
      expect(data.label, 'Run days');
      expect(data.value, '2');
      expect(data.decreasedValue, '1');
      expect(data.increasedValue, '3');
      expect(data.hasAction(SemanticsAction.increase), isTrue);
      expect(data.hasAction(SemanticsAction.decrease), isTrue);

      node.owner!.performAction(node.id, SemanticsAction.increase);
      await tester.pump();
      expect(value, 3);

      node = tester.getSemantics(find.byType(AccessibleStepperScope));
      node.owner!.performAction(node.id, SemanticsAction.increase);
      await tester.pump();
      expect(value, 4);

      node = tester.getSemantics(find.byType(AccessibleStepperScope));
      data = node.getSemanticsData();
      expect(data.value, '4');
      expect(data.increasedValue, isEmpty);
      expect(data.hasAction(SemanticsAction.increase), isFalse);
      expect(data.hasAction(SemanticsAction.decrease), isTrue);

      node.owner!.performAction(node.id, SemanticsAction.decrease);
      await tester.pump();
      expect(value, 3);

      handle.dispose();
    },
  );

  testWidgets(
    'PaceAndSplitCalculatorModal exposes adjustable steppers and disables min bounds',
    (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(child: PaceAndSplitCalculatorModal()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final nodes = <SemanticsNode>[];
      _collectNodes(
        tester.getSemantics(find.byType(PaceAndSplitCalculatorModal)),
        nodes,
      );
      final hod = nodes
          .map((n) => n.getSemanticsData())
          .where((d) => d.label == 'HOD')
          .toList();
      expect(hod, isNotEmpty);
      expect(hod.first.hasAction(SemanticsAction.decrease), isFalse);
      expect(hod.first.hasAction(SemanticsAction.increase), isTrue);

      handle.dispose();
    },
  );

  test(
    'all 8 Batch 685 (4a4ab44a) implementation files adopt AccessibleStepperScope',
    () {
      const files = <String>[
        'lib/screens/training/gym_workout_review_screen.dart',
        'lib/screens/training/live_gym_workout_screen.dart',
        'lib/screens/training/training_plan_review_screen.dart',
        'lib/screens/training/training_plan_insights_part.dart',
        'lib/widgets/training/pace_and_split_calculator_modal.dart',
        'lib/screens/wellness/gym_anatomy_atlas_screen.dart',
        'lib/screens/profile/habits_command_screen.dart',
        'lib/widgets/profile/profile_zones_section.dart',
      ];
      for (final path in files) {
        expect(
          File(path).readAsStringSync(),
          contains('AccessibleStepperScope('),
          reason: '$path missing AccessibleStepperScope',
        );
      }

      expect(
        File(
          'lib/screens/training/live_gym_workout_screen.dart',
        ).readAsStringSync(),
        contains('final VoidCallback? onTap;'),
      );
      expect(
        File(
          'lib/widgets/training/pace_and_split_calculator_modal.dart',
        ).readAsStringSync(),
        contains('required VoidCallback? onPressed,'),
      );
      expect(
        File(
          'lib/screens/wellness/gym_anatomy_atlas_screen.dart',
        ).readAsStringSync(),
        contains('required VoidCallback? onDecrement,'),
      );
      expect(
        File(
          'lib/screens/wellness/gym_anatomy/gym_strength_section_part.dart',
        ).readAsStringSync(),
        contains('onDecrement: sets > 1'),
      );
      expect(
        File(
          'lib/screens/profile/habits_command_screen.dart',
        ).readAsStringSync(),
        contains('onPressed: progress.completedToday > 0'),
      );
      expect(
        File(
          'lib/widgets/profile/profile_zones_section.dart',
        ).readAsStringSync(),
        contains('announceOnChange: false'),
      );
    },
  );
}
