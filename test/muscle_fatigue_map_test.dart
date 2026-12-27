import 'package:athletics_app/screens/wellness/muscle_oxygen_simulator_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Interactive Muscle Fatigue Map Tests', () {
    testWidgets('renders MuscleOxygenSimulatorScreen and defaults to 3D view', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(home: MuscleOxygenSimulatorScreen()),
      );

      // Verify page title is present
      expect(find.text('Muscle Oxygen Telemetry'), findsOneWidget);

      // Verify fatigue map header
      expect(find.text('MUSCLE FATIGUE TELEMETRY MAP'), findsOneWidget);

      // Verify toggle button 3D view is selected/present
      expect(find.text('3D'), findsOneWidget);
      expect(find.text('2D'), findsOneWidget);

      // Verify 3D instruction text is shown
      expect(
        find.textContaining('Drag to orbit the 3D anatomy model.'),
        findsOneWidget,
      );
    });

    testWidgets('can toggle between 3D and 2D layouts', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: MuscleOxygenSimulatorScreen()),
      );

      // Click on 2D
      await tester.tap(find.text('2D'));
      await tester.pump(const Duration(milliseconds: 500));

      // Verify 2D instruction text is shown
      expect(
        find.textContaining('Front and back muscle load views.'),
        findsOneWidget,
      );
      expect(find.text('FRONT'), findsOneWidget);
      expect(find.text('BACK'), findsOneWidget);

      // Toggle back to 3D
      await tester.tap(find.text('3D'));
      await tester.pump(const Duration(milliseconds: 500));
      expect(
        find.textContaining('Drag to orbit the 3D anatomy model.'),
        findsOneWidget,
      );
    });
  });
}
