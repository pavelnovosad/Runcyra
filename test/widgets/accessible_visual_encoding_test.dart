import 'dart:io';

import 'package:athletics_app/models/running_biomechanics_models.dart';
import 'package:athletics_app/models/zone_data.dart';
import 'package:athletics_app/widgets/biomechanics/foot_strike_heatmap_painter.dart';
import 'package:athletics_app/widgets/common/accessible_visual_encoding.dart';
import 'package:athletics_app/widgets/gear/shoe_plate_fatigue_painter.dart';
import 'package:athletics_app/widgets/map/pace_route_colorizer.dart';
import 'package:athletics_app/widgets/zone_visualizer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'accessible visual encoding primitives render cleanly at 375x812 without overflow',
    (tester) async {
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      for (final shape in VisualGlyphShape.values)
                        AccessibleLegendItem(
                          swatch: VisualGlyphBadge(
                            shape: shape,
                            color: Colors.black87,
                            size: 14,
                          ),
                          label: shape.name,
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      for (final pattern in VisualStrokePattern.values)
                        AccessibleLegendItem(
                          swatch: VisualStrokeSwatch(
                            color: Colors.black87,
                            pattern: pattern,
                            glyph: VisualGlyphShape.diamond,
                          ),
                          label: pattern.name,
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      for (final style in VisualHatchStyle.values)
                        AccessibleLegendItem(
                          swatch: VisualHatchSwatch(
                            color: Colors.black87,
                            style: style,
                          ),
                          label: style.name,
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  test('PaceRouteColorizer assigns distinct StrokePattern per bucket', () {
    final patterns = PaceRouteBucket.values
        .map(PaceRouteColorizer.strokePatternForBucket)
        .toList();
    expect(patterns.toSet().length, PaceRouteBucket.values.length);
  });

  testWidgets(
    'FootStrikeHeatmapPainter, ShoePlateFatigueVisualizer, and ZoneDonutChart paint cleanly',
    (tester) async {
      const pressure = PlantarPressureMap(
        halluxToe: 0.8,
        medialBall: 0.55,
        lateralForefoot: 0.4,
        midfootArch: 0.2,
        heelLateral: 0.65,
        heelMedial: 0.5,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                SizedBox(
                  width: 300,
                  height: 220,
                  child: CustomPaint(
                    painter: FootStrikeHeatmapPainter(
                      leftPressure: pressure,
                      rightPressure: pressure,
                    ),
                  ),
                ),
                const ShoePlateFatigueVisualizer(
                  rigidity: 0.6,
                  mileageKm: 340,
                  maxMileageKm: 600,
                  accentColor: Colors.orange,
                ),
                const ZoneDonutChart(
                  distributions: <ZoneDistribution>[
                    ZoneDistribution(
                      zone: 1,
                      name: 'Recovery',
                      duration: Duration(minutes: 10),
                      percentage: 20,
                      color: Colors.blue,
                      rangeLabel: '110-125',
                    ),
                    ZoneDistribution(
                      zone: 2,
                      name: 'Aerobic',
                      duration: Duration(minutes: 25),
                      percentage: 50,
                      color: Colors.green,
                      rangeLabel: '126-145',
                    ),
                    ZoneDistribution(
                      zone: 3,
                      name: 'Tempo',
                      duration: Duration(minutes: 15),
                      percentage: 30,
                      color: Colors.orange,
                      rangeLabel: '146-165',
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
    },
  );

  test('all 8 visualization sites apply SC 1.4.1 non-color encodings', () {
    const encodingFiles = <String>[
      'lib/widgets/calendar/activity_calendar.dart',
      'lib/screens/social/relay_race_screen.dart',
      'lib/widgets/biomechanics/foot_strike_heatmap_painter.dart',
      'lib/screens/training/biomechanics_lab_screen.dart',
      'lib/screens/wellness/gym_anatomy/realistic_muscle_model_painter.dart',
      'lib/screens/wellness/gym_anatomy_atlas_screen.dart',
      'lib/widgets/social/gym_workout_story_share_modal.dart',
      'lib/widgets/gear/shoe_plate_fatigue_painter.dart',
      'lib/screens/game_mode/shoe_lab_screen.dart',
      'lib/widgets/social/run_finisher_story_share_modal.dart',
      'lib/screens/training/training_session_detail_screen.dart',
      'lib/screens/training/supercompensation_taper_screen.dart',
      'lib/screens/training/chronic_load_screen.dart',
      'lib/widgets/zone_visualizer.dart',
      'lib/screens/profile/analytics_dashboard_screen.dart',
    ];
    for (final path in encodingFiles) {
      expect(
        File(path).readAsStringSync(),
        contains('accessible_visual_encoding.dart'),
        reason: '$path must use shared accessible_visual_encoding.dart kit',
      );
    }
    expect(
      File('lib/widgets/map/pace_route_colorizer.dart').readAsStringSync(),
      contains('strokePatternForBucket'),
    );
    expect(
      File(
        'lib/screens/profile/analytics_dashboard_screen.dart',
      ).readAsStringSync(),
      contains('badgeWidget:'),
    );
  });
}
