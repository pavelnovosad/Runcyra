import 'dart:io';

import 'package:athletics_app/widgets/common/single_pointer_zoom_controls.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'SinglePointerZoomControls exposes 44x44 accessible buttons and callbacks',
    (tester) async {
      var zoomInCount = 0;
      var zoomOutCount = 0;
      var resetCount = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SinglePointerZoomControls(
                onZoomIn: () => zoomInCount++,
                onZoomOut: () => zoomOutCount++,
                onReset: () => resetCount++,
              ),
            ),
          ),
        ),
      );

      final zoomInFinder = find.byIcon(Icons.add_rounded);
      final zoomOutFinder = find.byIcon(Icons.remove_rounded);
      final resetFinder = find.byIcon(Icons.restart_alt_rounded);

      expect(zoomInFinder, findsOneWidget);
      expect(zoomOutFinder, findsOneWidget);
      expect(resetFinder, findsOneWidget);

      await tester.tap(zoomInFinder);
      await tester.tap(zoomOutFinder);
      await tester.tap(resetFinder);
      await tester.pump();

      expect(zoomInCount, 1);
      expect(zoomOutCount, 1);
      expect(resetCount, 1);

      final buttonBoxes = tester.widgetList<SizedBox>(
        find.descendant(
          of: find.byType(SinglePointerZoomControls),
          matching: find.byType(SizedBox),
        ),
      );
      expect(
        buttonBoxes
            .where((box) => (box.width ?? 0) >= 44 && (box.height ?? 0) >= 44)
            .length,
        3,
      );
    },
  );

  test(
    'zoomTransformBy scales within bounds and resets cleanly to identity',
    () {
      final controller = TransformationController();
      addTearDown(controller.dispose);

      SinglePointerZoomControls.zoomTransformBy(
        controller,
        1.5,
        minScale: 1.0,
        maxScale: 2.8,
      );
      expect(controller.value.getMaxScaleOnAxis(), closeTo(1.5, 0.001));

      SinglePointerZoomControls.zoomTransformBy(
        controller,
        5.0,
        minScale: 1.0,
        maxScale: 2.8,
      );
      expect(controller.value.getMaxScaleOnAxis(), closeTo(2.8, 0.001));

      SinglePointerZoomControls.zoomTransformBy(
        controller,
        0.1,
        minScale: 1.0,
        maxScale: 2.8,
      );
      expect(controller.value.isIdentity(), isTrue);
    },
  );

  test('Overlay Studio masks route polylines with PrivacyGeofenceService', () {
    final detailSource = File(
      'lib/screens/training/training_session_detail_screen.dart',
    ).readAsStringSync();
    expect(detailSource, contains('PrivacyGeofenceService.instance'));
    expect(detailSource, contains('maskPolylineForExport('));
  });

  test('SC 1.4.1 status chips use distinct icons beyond color', () {
    final settingsSource = File(
      'lib/screens/profile/settings_screen.dart',
    ).readAsStringSync();
    final wellnessSource = File(
      'lib/screens/profile/wellness_detail_screen.dart',
    ).readAsStringSync();
    final profileSource = File(
      'lib/screens/profile_screen.dart',
    ).readAsStringSync();
    final habitsSource = File(
      'lib/screens/profile/habits_command_screen.dart',
    ).readAsStringSync();

    expect(settingsSource, contains('Icons.check_circle_rounded'));
    expect(settingsSource, contains('Icons.radio_button_unchecked_rounded'));
    expect(wellnessSource, contains('Icons.sensors_rounded'));
    expect(wellnessSource, contains('Icons.sensors_off_rounded'));
    expect(profileSource, contains('Apple Health: Connected'));
    expect(habitsSource, contains('_signalIcon(preview.readinessSignal)'));
  });
}
