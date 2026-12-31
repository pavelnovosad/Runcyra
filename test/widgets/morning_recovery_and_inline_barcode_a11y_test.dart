import 'package:athletics_app/models/nutrition_models.dart';
import 'package:athletics_app/screens/nutrition/barcode_scanner_screen.dart';
import 'package:athletics_app/utils/numeric_form_validators.dart';
import 'package:athletics_app/widgets/cyra/cyra_accessible_slider_row.dart';
import 'package:athletics_app/widgets/wellness/morning_recovery_check_in_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('NumericFormValidators.optionalBoundedDecimal', () {
    test('allows blank and valid decimal/comma values; rejects invalid', () {
      expect(
        NumericFormValidators.optionalBoundedDecimal(
          '',
          fieldLabel: 'Resting HR',
          min: 30,
          max: 140,
          unit: 'bpm',
        ),
        isNull,
      );
      expect(
        NumericFormValidators.optionalBoundedDecimal(
          '58,5',
          fieldLabel: 'Resting HR',
          min: 30,
          max: 140,
          unit: 'bpm',
        ),
        isNull,
      );
      expect(
        NumericFormValidators.optionalBoundedDecimal(
          '25',
          fieldLabel: 'Resting HR',
          min: 30,
          max: 140,
          unit: 'bpm',
        ),
        contains('30'),
      );
      expect(
        NumericFormValidators.optionalBoundedDecimal(
          '141',
          fieldLabel: 'Resting HR',
          min: 30,
          max: 140,
          unit: 'bpm',
        ),
        contains('140'),
      );
      expect(
        NumericFormValidators.optionalBoundedDecimal(
          'abc',
          fieldLabel: 'Resting HR',
          min: 30,
          max: 140,
          unit: 'bpm',
        ),
        isNotNull,
      );
    });
  });

  group('CyraAccessibleSliderRow', () {
    testWidgets('exposes semantics and avoids overflow at 200% text scale', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      double current = 3;
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 640),
              textScaler: TextScaler.linear(2.0),
            ),
            child: Scaffold(
              body: StatefulBuilder(
                builder: (context, setState) => CyraAccessibleSliderRow(
                  label: 'Sleep quality',
                  valueText: '${current.round()} / 5',
                  value: current,
                  min: 1,
                  max: 5,
                  divisions: 4,
                  semanticFormatterCallback: (v) => '${v.round()} out of 5',
                  onChanged: (v) => setState(() => current = v),
                ),
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      final slider = tester.widget<Slider>(find.byType(Slider));
      expect(slider.semanticFormatterCallback?.call(4), '4 out of 5');
      expect(find.bySemanticsLabel('Sleep quality'), findsWidgets);
      handle.dispose();
    });
  });

  group('MorningRecoveryCheckInSheet a11y (a068a250)', () {
    testWidgets(
      'reflows at 200% text scale with sleep duration on and validates RHR',
      (tester) async {
        final handle = tester.ensureSemantics();
        await tester.pumpWidget(
          const MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(
                size: Size(320, 740),
                textScaler: TextScaler.linear(2.0),
              ),
              child: Scaffold(body: MorningRecoveryCheckInSheet()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(CyraAccessibleSliderRow), findsNWidgets(5));
        await tester.ensureVisible(find.byType(SwitchListTile));
        await tester.pumpAndSettle();
        await tester.tap(find.byType(SwitchListTile));
        await tester.pumpAndSettle();
        expect(find.byType(CyraAccessibleSliderRow), findsNWidgets(6));
        expect(tester.takeException(), isNull);

        await tester.ensureVisible(find.byType(TextField));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), '25');
        await tester.ensureVisible(find.widgetWithText(FilledButton, 'Save'));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, 'Save'));
        await tester.pumpAndSettle();
        expect(find.textContaining('30'), findsWidgets);
        handle.dispose();
      },
    );
  });

  group('InlineBarcodeLogConfirmSheet a11y (a068a250)', () {
    testWidgets('renders level-2 heading and blocks invalid amounts', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final food = Food(
        id: 'test_bar',
        name: 'Energy Bar',
        calories: 400,
        protein: 15,
        carbs: 55,
        fat: 12,
        servingSize: 60,
        servingUnit: 'g',
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: InlineBarcodeLogConfirmSheet(food: food)),
        ),
      );
      await tester.pumpAndSettle();

      final heading = tester.getSemantics(find.text('Energy Bar'));
      expect(heading.headingLevel, 2);

      for (final invalid in const ['', 'abc', '0', '-10']) {
        await tester.enterText(find.byType(TextField), invalid);
        await tester.tap(find.widgetWithText(FilledButton, 'Log food'));
        await tester.pumpAndSettle();
        expect(
          find.textContaining('greater than 0'),
          findsOneWidget,
          reason: 'Invalid input "$invalid" should show validation error',
        );
      }
      handle.dispose();
    });
  });
}
