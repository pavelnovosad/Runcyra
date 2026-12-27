import 'dart:io';

import 'package:athletics_app/theme/app_motion.dart';
import 'package:athletics_app/widgets/cyra/cyra_badge.dart';
import 'package:athletics_app/widgets/effects/ambient_loops.dart';
import 'package:athletics_app/widgets/effects/biometric_status_aura.dart';
import 'package:athletics_app/widgets/effects/glow_effect.dart';
import 'package:athletics_app/widgets/effects/liquid_wave_progress.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() {
    AppMotion.pauseLiveUpdates.value = false;
  });

  testWidgets('AmbientLoops honors AppMotion.pauseLiveUpdates', (tester) async {
    final loops = AmbientLoops();
    final controller = AnimationController(
      vsync: tester,
      duration: const Duration(seconds: 1),
    );
    loops.add(controller);
    expect(controller.isAnimating, isTrue);

    AppMotion.pauseLiveUpdates.value = true;
    expect(controller.isAnimating, isFalse);

    AppMotion.pauseLiveUpdates.value = false;
    expect(controller.isAnimating, isTrue);

    loops.dispose();
    controller.dispose();
  });

  testWidgets(
    'LiquidWaveProgressIndicator and live CyraBadge stop immediately on pauseLiveUpdates',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                LiquidWaveProgressIndicator(value: 0.6),
                CyraBadge(label: 'Live', isLive: true),
              ],
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));

      AppMotion.pauseLiveUpdates.value = true;
      await tester.pump();
      // pumpAndSettle completes immediately when no infinite repeat ticks remain.
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
    },
  );

  testWidgets(
    'Decorative PulsingGlow and BiometricStatusAura settle within 5 seconds (WCAG G11)',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                PulsingGlow(glowColor: Colors.blue, child: Text('Glow')),
                BiometricStatusAura(readinessScore: 80, child: Text('Aura')),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle(
        const Duration(milliseconds: 100),
        EnginePhase.sendSemanticsUpdate,
        const Duration(seconds: 5),
      );
      expect(find.text('Glow'), findsOneWidget);
      expect(find.text('Aura'), findsOneWidget);
    },
  );

  test(
    'all 17 live-status/telemetry files honor AppMotion pauseLiveUpdates / shouldPauseContinuous',
    () {
      const files = <String>[
        'lib/widgets/effects/liquid_wave_progress.dart',
        'lib/widgets/cyra/cyra_badge.dart',
        'lib/widgets/gear/shoe_plate_fatigue_painter.dart',
        'lib/widgets/live/live_training_bar.dart',
        'lib/widgets/nutrition/premium_hydration_card.dart',
        'lib/screens/wellness/hydration_optimizer_screen.dart',
        'lib/screens/wellness/hrv_trend_analysis_screen.dart',
        'lib/screens/wellness/sweat_sodium_screen.dart',
        'lib/screens/wellness/virtual_gear_analyzer_screen.dart',
        'lib/screens/wellness/biochemical_lab_screen.dart',
        'lib/screens/wellness/gym_anatomy/anatomical_body_painters.dart',
        'lib/screens/training/ai_autopilot_screen.dart',
        'lib/screens/training/interactive_pacing_screen.dart',
        'lib/screens/training/live_spectator_screen.dart',
        'lib/screens/social/team_roster_screen.dart',
        'lib/screens/social/weekly_aura_share_screen.dart',
        'lib/screens/unity_world_screen.dart',
      ];
      for (final path in files) {
        final txt = File(path).readAsStringSync();
        expect(
          txt.contains('pauseLiveUpdates') ||
              txt.contains('shouldPauseContinuous'),
          isTrue,
          reason:
              '$path must honor AppMotion.pauseLiveUpdates / shouldPauseContinuous',
        );
      }
    },
  );
}
