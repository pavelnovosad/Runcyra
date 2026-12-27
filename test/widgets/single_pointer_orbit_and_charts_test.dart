import 'dart:io';

import 'package:athletics_app/localization/app_strings.dart';
import 'package:athletics_app/widgets/activity/elevation_chart.dart';
import 'package:athletics_app/widgets/common/single_pointer_orbit_controls.dart';
import 'package:athletics_app/widgets/common/single_pointer_zoom_controls.dart';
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
        'Pan up',
        'Pan down',
        'Pan left',
        'Pan right',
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
    'all 13 remaining spatial_3d widgets and chart widgets expose single-pointer alternatives',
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
      expect(checked, greaterThanOrEqualTo(13));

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
        'lib/widgets/game_mode/race_simulator_screen.dart',
      ]) {
        expect(
          File(vp).readAsStringSync(),
          contains('SinglePointerOrbitControls'),
          reason: '$vp must include SinglePointerOrbitControls',
        );
      }

      // Batch 706 (e4348a44): JS orbit bridge, unconditional 3D orbit controls,
      // and inline zoom-pan wiring on charts & 2D anatomy map.
      final atlasSrc = File(
        'lib/screens/wellness/gym_anatomy_atlas_screen.dart',
      ).readAsStringSync();
      expect(atlasSrc, contains('window.__runcyraAdjustOrbit'));
      expect(atlasSrc, contains('showPanControls:'));
      expect(
        RegExp(
          r'if\s*\(\s*!_supportsEmbeddedModels\s*\)\s*Positioned\(',
        ).hasMatch(atlasSrc),
        isFalse,
        reason:
            'gym_anatomy_atlas_screen.dart must not gate SinglePointerOrbitControls on !_supportsEmbeddedModels',
      );
      final academySrc = File(
        'lib/screens/wellness/gym_anatomy_academy_part.dart',
      ).readAsStringSync();
      expect(
        RegExp(
          r'if\s*\(\s*!_supportsEmbeddedModels\s*\)\s*Positioned\(',
        ).hasMatch(academySrc),
        isFalse,
        reason:
            'gym_anatomy_academy_part.dart must not gate SinglePointerOrbitControls on !_supportsEmbeddedModels',
      );
      expect(
        File('lib/widgets/training_graphs.dart').readAsStringSync(),
        contains('showPanControls:'),
      );
    },
  );

  test(
    'SinglePointerZoomControls.panTransformBy no-ops at 1.0x and clamps when zoomed',
    () {
      final controller = TransformationController();
      const viewport = Size(300, 200);

      SinglePointerZoomControls.panTransformBy(
        controller,
        dx: -40,
        dy: -30,
        viewportSize: viewport,
      );
      expect(controller.value.storage[12], 0.0);
      expect(controller.value.storage[13], 0.0);

      SinglePointerZoomControls.zoomTransformBy(
        controller,
        2.0,
        minScale: 1.0,
        maxScale: 5.0,
      );
      SinglePointerZoomControls.panTransformBy(
        controller,
        dx: -120,
        dy: -80,
        viewportSize: viewport,
      );
      expect(controller.value.storage[12], closeTo(-120.0, 0.01));
      expect(controller.value.storage[13], closeTo(-80.0, 0.01));

      // Clamps to minTx = 300 * (1 - 2) = -300, minTy = 200 * (1 - 2) = -200
      SinglePointerZoomControls.panTransformBy(
        controller,
        dx: -999,
        dy: -999,
        viewportSize: viewport,
      );
      expect(controller.value.storage[12], closeTo(-300.0, 0.01));
      expect(controller.value.storage[13], closeTo(-200.0, 0.01));

      // Clamps positive overshoot back to 0.0
      SinglePointerZoomControls.panTransformBy(
        controller,
        dx: 999,
        dy: 999,
        viewportSize: viewport,
      );
      expect(controller.value.storage[12], 0.0);
      expect(controller.value.storage[13], 0.0);
      controller.dispose();
    },
  );

  testWidgets(
    'SinglePointerZoomControls renders inline pan buttons >=44dp with no overflow at 320px',
    (tester) async {
      final controller = TransformationController();
      addTearDown(controller.dispose);
      int left = 0, right = 0, up = 0, down = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 320,
              child: ValueListenableBuilder<Matrix4>(
                valueListenable: controller,
                builder: (context, matrix, _) {
                  final zoomed = matrix.getMaxScaleOnAxis() > 1.01;
                  return SinglePointerZoomControls(
                    axis: Axis.horizontal,
                    visualSize: 28,
                    showPanControls: zoomed,
                    onZoomIn: () => SinglePointerZoomControls.zoomTransformBy(
                      controller,
                      2.0,
                    ),
                    onZoomOut: () => SinglePointerZoomControls.zoomTransformBy(
                      controller,
                      0.5,
                    ),
                    onPanLeft: () => left++,
                    onPanRight: () => right++,
                    onPanUp: () => up++,
                    onPanDown: () => down++,
                    onReset: () => controller.value = Matrix4.identity(),
                  );
                },
              ),
            ),
          ),
        ),
      );

      // Hidden at 1.0x
      expect(find.byTooltip('Pan left'), findsNothing);
      expect(find.byTooltip('Pan right'), findsNothing);
      expect(find.byTooltip('Pan up'), findsNothing);
      expect(find.byTooltip('Pan down'), findsNothing);

      // Zoom past 1.0x reveals all 4 inline pan controls without overflow
      await tester.tap(find.byTooltip('Zoom in'));
      await tester.pump();
      expect(tester.takeException(), isNull);

      for (final label in const <String>[
        'Pan left',
        'Pan right',
        'Pan up',
        'Pan down',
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
      expect(up, 1);
      expect(down, 1);

      // Reset hides pan buttons again
      await tester.tap(find.byTooltip('Reset'));
      await tester.pump();
      expect(find.byTooltip('Pan left'), findsNothing);
      expect(controller.value, Matrix4.identity());
    },
  );
}
