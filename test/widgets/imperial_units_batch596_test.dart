import 'package:athletics_app/services/preferences/unit_preferences_service.dart';
import 'package:athletics_app/widgets/gear/shoe_plate_fatigue_painter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() => UnitPreferencesService.instance.clearCache());

  testWidgets(
    'ShoePlateFatigueGraph announces miles when imperial preference is active',
    (tester) async {
      final handle = tester.ensureSemantics();
      UnitPreferencesService.instance.isImperialNotifier.value = true;

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: ShoePlateFatigueVisualizer(
              rigidity: 0.72,
              mileageKm: 300,
              maxMileageKm: 600,
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);

      expect(find.bySemanticsLabel(RegExp(r'186 of 373 mi')), findsOneWidget);

      handle.dispose();
    },
  );
}
