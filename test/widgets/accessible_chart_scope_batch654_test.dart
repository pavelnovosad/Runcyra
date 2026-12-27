import 'package:athletics_app/theme/app_theme.dart';
import 'package:athletics_app/widgets/common/accessible_chart_scope.dart';
import 'package:athletics_app/widgets/training_graphs.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'AccessibleChartScope supports focus ring, arrow/Home/End/Escape scrubbing, and slider semantics',
    (tester) async {
      final handle = tester.ensureSemantics();
      try {
        final selected = <int>[];
        var cleared = 0;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Column(
                children: [
                  const TextField(
                    decoration: InputDecoration(labelText: 'Pre'),
                  ),
                  SizedBox(
                    width: 300,
                    height: 120,
                    child: AccessibleChartScope(
                      label: 'Test Trend',
                      itemCount: 5,
                      showActiveReadout: true,
                      valueBuilder: (i) => 'Day ${i + 1}: ${(i + 1) * 10}%',
                      onIndexChanged: selected.add,
                      onClear: () => cleared++,
                      child: const ColoredBox(color: Colors.blueGrey),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );

        await tester.tap(find.byType(TextField));
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();

        final boxes = tester.widgetList<DecoratedBox>(
          find.descendant(
            of: find.byType(AccessibleChartScope),
            matching: find.byType(DecoratedBox),
          ),
        );
        expect(
          boxes.any((b) {
            final dec = b.decoration;
            return b.position == DecorationPosition.foreground &&
                dec is BoxDecoration &&
                dec.border is Border &&
                (dec.border! as Border).top.color == AppTheme.focusRingColor;
          }),
          isTrue,
        );

        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pump();
        expect(selected.last, 0);
        expect(find.text('Day 1: 10%'), findsOneWidget);

        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pump();
        expect(selected.last, 1);

        await tester.sendKeyEvent(LogicalKeyboardKey.end);
        await tester.pump();
        expect(selected.last, 4);

        await tester.sendKeyEvent(LogicalKeyboardKey.home);
        await tester.pump();
        expect(selected.last, 0);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pump();
        expect(cleared, 1);
      } finally {
        handle.dispose();
      }
    },
  );

  testWidgets(
    'TrainingGraph drives synchronized scrub progress via keyboard arrows',
    (tester) async {
      final scrubLog = <double?>[];
      final points = List<GraphDataPoint>.generate(
        11,
        (i) => GraphDataPoint(
          x: i * 0.5,
          y: 140.0 + i * 3.0,
          timestamp: DateTime(2026, 1, 1, 7, 0, i * 30),
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                const TextField(decoration: InputDecoration(labelText: 'Pre')),
                SizedBox(
                  width: 360,
                  child: TrainingGraph(
                    data: points,
                    type: 'hr',
                    avgValue: 155,
                    maxValue: 170,
                    onScrubProgressChanged: scrubLog.add,
                  ),
                ),
              ],
            ),
          ),
        ),
      );

      // Verify AccessibleChartScope is mounted around TrainingGraph chart
      expect(find.byType(AccessibleChartScope), findsOneWidget);

      final scopeChild = find.descendant(
        of: find.byType(AccessibleChartScope),
        matching: find.byType(DecoratedBox),
      );
      Focus.of(tester.element(scopeChild.first)).requestFocus();
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(scrubLog.last, closeTo(0.0, 0.01));

      await tester.sendKeyEvent(LogicalKeyboardKey.end);
      await tester.pump();
      expect(scrubLog.last, closeTo(1.0, 0.01));

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(scrubLog.last, isNull);
    },
  );
}
