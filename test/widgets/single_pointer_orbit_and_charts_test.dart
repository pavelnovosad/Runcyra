import 'dart:io';

import 'package:athletics_app/localization/app_strings.dart';
import 'package:athletics_app/widgets/activity/elevation_chart.dart';
import 'package:athletics_app/widgets/common/single_pointer_orbit_controls.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('orbit control labels translate in cs, de, and es', () {
    for (final locale in const <String>['cs', 'de', 'es']) {
      for (final key in const <String>[
        'Rotate left',
        'Rotate right',
        'Tilt up',
        'Tilt down',
        'Reset view',
      ]) {
        final tr = AppStrings(locale).text(key);
        expect(tr, isNotEmpty);
        expect(tr, isNot(equals(key)));
      }
    }
  });

  testWidgets(
    'SinglePointerOrbitControls invokes all actions with >=44dp targets',
    (tester) async {
      int left = 0,
          right = 0,
          tiltUp = 0,
          tiltDown = 0,
          zoomIn = 0,
          zoomOut = 0,
          reset = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SinglePointerOrbitControls(
                onRotateLeft: () => left++,
                onRotateRight: () => right++,
                onTiltUp: () => tiltUp++,
                onTiltDown: () => tiltDown++,
                onZoomIn: () => zoomIn++,
                onZoomOut: () => zoomOut++,
                onReset: () => reset++,
              ),
            ),
          ),
        ),
      );

      for (final label in const <String>[
        'Rotate left',
        'Rotate right',
        'Tilt up',
        'Tilt down',
        'Zoom in',
        'Zoom out',
        'Reset view',
      ]) {
        final finder = find.byTooltip(label);
        expect(finder, findsOneWidget);
        final size = tester.getSize(finder);
        expect(size.width, greaterThanOrEqualTo(44));
        expect(size.height, greaterThanOrEqualTo(44));
        await tester.tap(finder);
        await tester.pump();
      }

      expect(left, 1);
      expect(right, 1);
      expect(tiltUp, 1);
      expect(tiltDown, 1);
      expect(zoomIn, 1);
      expect(zoomOut, 1);
      expect(reset, 1);
    },
  );

  testWidgets('ElevationChart responds to single-pointer tapDown', (
    tester,
  ) async {
    double? scrubbed;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 320,
            child: ElevationChart(
              elevationBySecond: const <double>[100, 120, 140, 130, 150],
              onScrubProgressChanged: (p) => scrubbed = p,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tapAt(
      tester.getCenter(
        find.descendant(
          of: find.byType(ElevationChart),
          matching: find.byType(CustomPaint),
        ),
      ),
    );
    await tester.pump();
    expect(scrubbed, isNotNull);
  });

  test(
    'all 17 spatial_3d widgets and chart widgets expose single-pointer alternatives',
    () {
      final effectsDir = Directory('lib/widgets/effects');
      final spatialFiles = effectsDir
          .listSync()
          .whereType<File>()
          .where(
            (f) => f.path.contains('spatial_3d_') && f.path.endsWith('.dart'),
          )
          .toList();
      int checked = 0;
      for (final file in spatialFiles) {
        final text = file.readAsStringSync();
        if (text.contains('onPanUpdate') || text.contains('onScaleUpdate')) {
          checked++;
          expect(
            text,
            contains('SinglePointerOrbitControls'),
            reason: '${file.path} must include SinglePointerOrbitControls',
          );
          expect(
            text,
            contains('onTiltUp:'),
            reason: '${file.path} must wire onTiltUp',
          );
          expect(
            text,
            contains('onTiltDown:'),
            reason: '${file.path} must wire onTiltDown',
          );
        }
      }
      expect(checked, greaterThanOrEqualTo(17));

      for (final chartPath in const <String>[
        'lib/widgets/activity/elevation_chart.dart',
        'lib/widgets/training_graphs.dart',
      ]) {
        final text = File(chartPath).readAsStringSync();
        expect(
          text,
          contains('onTapDown:'),
          reason: '$chartPath needs onTapDown',
        );
      }

      for (final vp in const <String>[
        'lib/screens/wellness/gym_anatomy_atlas_screen.dart',
        'lib/screens/wellness/gym_anatomy_academy_part.dart',
        'lib/screens/wellness/muscle_oxygen_simulator_screen.dart',
        'lib/widgets/game_mode/race_simulator_screen.dart',
      ]) {
        expect(
          File(vp).readAsStringSync(),
          contains('SinglePointerOrbitControls'),
          reason: '$vp must include SinglePointerOrbitControls',
        );
      }
    },
  );
}
