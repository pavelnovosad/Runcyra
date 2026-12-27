import 'package:athletics_app/theme/app_theme.dart';
import 'package:athletics_app/widgets/activity/elevation_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'ElevationChart supports focus ring, arrow/Home/End/Escape scrubbing, and 44x44 fullscreen button',
    (tester) async {
      final progressLog = <double?>[];
      final samples = List<double>.generate(41, (i) => 200.0 + i * 2.0);
      final times = List<DateTime>.generate(
        41,
        (i) => DateTime(2026, 1, 1, 8, 0, i),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                const TextField(decoration: InputDecoration(labelText: 'Pre')),
                SizedBox(
                  width: 360,
                  child: ElevationChart(
                    elevationBySecond: samples,
                    timestamps: times,
                    minElevation: 200,
                    maxElevation: 280,
                    elevationGain: 80,
                    onFullscreen: () {},
                    onScrubProgressChanged: progressLog.add,
                  ),
                ),
              ],
            ),
          ),
        ),
      );

      // Verify fullscreen button meets 44x44 touch target
      final fsSize = tester.getSize(find.byType(IconButton));
      expect(fsSize.width, greaterThanOrEqualTo(44.0));
      expect(fsSize.height, greaterThanOrEqualTo(44.0));

      // Focus ElevationChart via Tab (after TextField and fullscreen IconButton)
      await tester.tap(find.byType(TextField));
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();

      final boxes = tester.widgetList<DecoratedBox>(
        find.descendant(
          of: find.byType(ElevationChart),
          matching: find.byType(DecoratedBox),
        ),
      );
      final hasFocusBorder = boxes.any((box) {
        if (box.position != DecorationPosition.foreground) return false;
        final dec = box.decoration;
        if (dec is! BoxDecoration) return false;
        final border = dec.border;
        return border is Border &&
            border.top.color == AppTheme.focusRingColor &&
            border.top.width >= 2.0;
      });
      expect(hasFocusBorder, isTrue);

      // ArrowRight steps forward
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(progressLog.last, closeTo(0.0, 0.01));

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(progressLog.last, closeTo(2 / 40, 0.01));

      // ArrowLeft steps back
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      expect(progressLog.last, closeTo(0.0, 0.01));

      // End jumps to 1.0, Home jumps to 0.0, Escape clears
      await tester.sendKeyEvent(LogicalKeyboardKey.end);
      await tester.pump();
      expect(progressLog.last, closeTo(1.0, 0.01));

      await tester.sendKeyEvent(LogicalKeyboardKey.home);
      await tester.pump();
      expect(progressLog.last, closeTo(0.0, 0.01));

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(progressLog.last, isNull);
    },
  );
}
