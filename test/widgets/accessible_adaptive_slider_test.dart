import 'dart:io';

import 'package:athletics_app/widgets/common/accessible_adaptive_slider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'AccessibleAdaptiveSlider steps value with >=44dp single-pointer buttons',
    (tester) async {
      double value = 5.0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => AccessibleAdaptiveSlider(
                label: 'Intensity',
                value: value,
                min: 0.0,
                max: 10.0,
                divisions: 10,
                semanticFormatterCallback: (v) => '${v.round()}',
                onChanged: (v) => setState(() => value = v),
              ),
            ),
          ),
        ),
      );

      final decFinder = find.byTooltip('Decrease Intensity');
      final incFinder = find.byTooltip('Increase Intensity');
      expect(decFinder, findsOneWidget);
      expect(incFinder, findsOneWidget);
      expect(tester.getSize(decFinder).width, greaterThanOrEqualTo(44));
      expect(tester.getSize(incFinder).height, greaterThanOrEqualTo(44));

      await tester.tap(incFinder);
      await tester.pump();
      expect(value, 6.0);

      await tester.tap(decFinder);
      await tester.pump();
      expect(value, 5.0);
    },
  );

  testWidgets(
    'AccessibleAdaptiveSlider disables step buttons at min/max bounds',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AccessibleAdaptiveSlider(
              label: 'Load',
              value: 0.0,
              min: 0.0,
              max: 10.0,
              divisions: 10,
              semanticFormatterCallback: (v) => '${v.round()}',
              onChanged: (_) {},
            ),
          ),
        ),
      );

      final decButton = tester.widget<IconButton>(
        find.ancestor(
          of: find.byIcon(Icons.remove_circle_outline_rounded),
          matching: find.byType(IconButton),
        ),
      );
      expect(decButton.onPressed, isNull);
    },
  );

  test(
    'no bare Slider.adaptive remains outside AccessibleAdaptiveSlider and apple_today_screen',
    () {
      final offenders = <String>[];
      for (final entity in Directory('lib').listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final path = entity.path.replaceAll('\\', '/');
        if (path.endsWith('accessible_adaptive_slider.dart') ||
            path.endsWith('apple_today_screen.dart')) {
          continue;
        }
        if (entity.readAsStringSync().contains('Slider.adaptive(')) {
          offenders.add(path);
        }
      }
      expect(
        offenders,
        isEmpty,
        reason: 'Bare Slider.adaptive found in: $offenders',
      );
    },
  );
}
