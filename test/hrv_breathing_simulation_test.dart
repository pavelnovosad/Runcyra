import 'package:athletics_app/screens/wellness/hrv_breathing_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('HRV Breathing Simulation & Biofeedback Tests', () {
    testWidgets(
      'renders HrvBreathingScreen and shows initial breathing state',
      (tester) async {
        await tester.pumpWidget(const MaterialApp(home: HrvBreathingScreen()));

        // Verify page titles and captions
        expect(find.text('HRV Biofeedback Coach'), findsOneWidget);
        expect(find.text('RESPIRATORY HRV BIOFEEDBACK'), findsOneWidget);

        // Verify sinus arrhythmia curve subtitle is shown
        expect(
          find.text('LIVE RESPIRATORY SINUS ARRHYTHMIA (RSA)'),
          findsOneWidget,
        );

        // Verify default state starts with INHALE
        expect(find.text('INHALE'), findsOneWidget);
      },
    );

    testWidgets(
      'simulates sinus arrhythmia response and transitions breathing phases',
      (tester) async {
        await tester.pumpWidget(const MaterialApp(home: HrvBreathingScreen()));

        // Verify heart rate is at baseline
        expect(find.textContaining('bpm'), findsOneWidget);
        expect(find.text('HRV Index'), findsOneWidget);

        // Fast forward 6 seconds to trigger first phase transition
        await tester.pump(const Duration(seconds: 6));
        await tester.pump(const Duration(milliseconds: 500));

        // Verify phase transitioned to HOLD BREATH
        expect(find.text('HOLD BREATH'), findsOneWidget);
      },
    );
  });
}
