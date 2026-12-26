import 'package:athletics_app/localization/app_strings.dart';
import 'package:athletics_app/widgets/cyra/cyra_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('CyraButton uses semanticLabel override over visible label', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    try {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CyraButton(
              label: 'Remove',
              semanticLabel: 'Remove Usain Bolt',
              onPressed: () {},
            ),
          ),
        ),
      );
      expect(find.text('Remove'), findsOneWidget);
      final node = tester.getSemantics(find.byType(CyraButton));
      expect(node.label, 'Remove Usain Bolt');
    } finally {
      handle.dispose();
    }
  });

  test('Parameterized stepper and row action keys format safely', () {
    expect(
      'Decrease {label}'.trWith({'label': 'Carbohydrates'}),
      'Decrease Carbohydrates',
    );
    expect('Increase {label}'.trWith({'label': 'Water'}), 'Increase Water');
    expect('Delete {name}'.trWith({'name': 'Oats'}), 'Delete Oats');
    expect(
      'Remove {name}'.trWith({'name': 'Sample Article'}),
      'Remove Sample Article',
    );
  });
}
