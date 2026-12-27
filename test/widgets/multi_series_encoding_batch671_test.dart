import 'dart:io';

import 'package:athletics_app/widgets/common/accessible_visual_encoding.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'AccessibleChartSeriesStyle.forIndex produces unique (pattern, glyph) pairs',
    () {
      final seen = <(VisualStrokePattern, VisualGlyphShape)>{};
      for (var i = 0; i < 8; i++) {
        final style = AccessibleChartSeriesStyle.forIndex(
          i,
          color: Colors.blue,
        );
        expect(
          seen.add((style.pattern, style.glyph)),
          isTrue,
          reason: 'Duplicate (pattern, glyph) pairing at index $i',
        );
      }
      expect(
        AccessibleChartSeriesStyle.forIndex(0, color: Colors.blue).dashArray,
        isNull,
      );
      expect(
        AccessibleChartSeriesStyle.forIndex(1, color: Colors.red).dashArray,
        isNotNull,
      );
    },
  );

  testWidgets('AccessibleMultiSeriesLegend renders cleanly at 375x812', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AccessibleMultiSeriesLegend(
            entries: [
              AccessibleLegendEntry(
                label: 'HRV',
                style: AccessibleChartSeriesStyle.forIndex(
                  0,
                  color: Colors.purple,
                ),
              ),
              AccessibleLegendEntry(
                label: 'Resting HR',
                style: AccessibleChartSeriesStyle.forIndex(
                  1,
                  color: Colors.orange,
                ),
              ),
              AccessibleLegendEntry(
                label: 'Strain',
                style: AccessibleChartSeriesStyle.forIndex(
                  2,
                  color: Colors.cyan,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('HRV'), findsOneWidget);
    expect(find.text('Resting HR'), findsOneWidget);
    expect(find.text('Strain'), findsOneWidget);
  });

  test(
    'all 8 multi-series files adopt AccessibleMultiSeriesLegend without dot helpers',
    () {
      const files = <String>[
        'lib/widgets/wellness/wellness_dashboard_section.dart',
        'lib/widgets/analytics/threshold_curve_chart.dart',
        'lib/screens/wellness/digital_wellness_screen.dart',
        'lib/screens/wellness/muscle_oxygen_simulator_screen.dart',
        'lib/screens/wellness/gym_anatomy_atlas_screen.dart',
        'lib/screens/wellness/circadian_optimizer_screen.dart',
        'lib/screens/training/race_predictor_screen.dart',
        'lib/screens/training/aero_wind_radar_screen.dart',
      ];
      for (final path in files) {
        final src = File(path).readAsStringSync();
        expect(
          src,
          contains('AccessibleMultiSeriesLegend'),
          reason: '$path must use AccessibleMultiSeriesLegend',
        );
        expect(
          src,
          isNot(contains('Widget _legendDot(')),
          reason: '$path must remove ad-hoc _legendDot helper',
        );
        expect(
          src,
          isNot(contains('Widget _buildLegendDot(')),
          reason: '$path must remove ad-hoc _buildLegendDot helper',
        );
        expect(
          src,
          isNot(contains('Widget _buildChartLegendItem(')),
          reason: '$path must remove ad-hoc _buildChartLegendItem helper',
        );
      }
    },
  );
}
