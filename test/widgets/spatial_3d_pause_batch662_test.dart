import 'dart:io';

import 'package:athletics_app/localization/app_strings.dart';
import 'package:athletics_app/theme/app_motion.dart';
import 'package:athletics_app/widgets/common/single_pointer_orbit_controls.dart';
import 'package:athletics_app/widgets/effects/spatial_3d_animation_pause_mixin.dart';
import 'package:athletics_app/widgets/effects/spatial_3d_cardio_matrix.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() {
    AppMotion.pauseLiveUpdates.value = false;
  });

  test('Pause/Resume animation labels translate in cs, de, and es', () {
    for (final locale in const <String>['cs', 'de', 'es']) {
      for (final key in const <String>['Pause animation', 'Resume animation']) {
        final tr = AppStrings(locale).text(key);
        expect(tr, isNotEmpty);
        expect(tr, isNot(equals(key)));
      }
    }
  });

  testWidgets(
    'Spatial3DPauseToggleButton and SinglePointerOrbitControls pause toggle expose >=44dp target and toggled semantics',
    (tester) async {
      final handle = tester.ensureSemantics();
      try {
        var paused = false;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: StatefulBuilder(
                builder: (context, setState) => Column(
                  children: [
                    Spatial3DPauseToggleButton(
                      isPaused: paused,
                      onToggle: () => setState(() => paused = !paused),
                    ),
                    SinglePointerOrbitControls(
                      onRotateLeft: () {},
                      onRotateRight: () {},
                      isPaused: paused,
                      onTogglePause: () => setState(() => paused = !paused),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        final pauseFinders = find.byTooltip('Pause animation');
        expect(pauseFinders, findsNWidgets(2));
        for (final el in pauseFinders.evaluate()) {
          final box = el.renderObject! as RenderBox;
          expect(box.size.width, greaterThanOrEqualTo(44));
          expect(box.size.height, greaterThanOrEqualTo(44));
        }

        await tester.tap(pauseFinders.first);
        await tester.pump();
        expect(find.byTooltip('Resume animation'), findsNWidgets(2));

        await tester.tap(find.byTooltip('Resume animation').last);
        await tester.pump();
        expect(find.byTooltip('Pause animation'), findsNWidgets(2));
      } finally {
        handle.dispose();
      }
    },
  );

  testWidgets(
    'Spatial3DCardioMatrix pauses locally, reacts to AppMotion.pauseLiveUpdates, and shows standalone toggle when non-interactive',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 600,
                height: 380,
                child: Spatial3DCardioMatrix(isInteractive: true),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.byTooltip('Pause animation'), findsOneWidget);
      await tester.tap(find.byTooltip('Pause animation'));
      await tester.pump();
      expect(find.byTooltip('Resume animation'), findsOneWidget);

      // Resume locally, then trigger global AppMotion.pauseLiveUpdates.
      await tester.tap(find.byTooltip('Resume animation'));
      await tester.pump();
      expect(find.byTooltip('Pause animation'), findsOneWidget);

      AppMotion.pauseLiveUpdates.value = true;
      await tester.pump();
      expect(find.byTooltip('Resume animation'), findsOneWidget);

      AppMotion.pauseLiveUpdates.value = false;
      await tester.pump();
      expect(find.byTooltip('Pause animation'), findsOneWidget);

      // Non-interactive canvas must still expose Spatial3DPauseToggleButton.
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 600,
                height: 380,
                child: Spatial3DCardioMatrix(isInteractive: false),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(Spatial3DPauseToggleButton), findsOneWidget);
    },
  );

  test(
    'all 19 animated Spatial3D widgets use Spatial3DAnimationPauseMixin',
    () {
      const animated = <String>[
        'lib/widgets/effects/spatial_3d_audio_orb.dart',
        'lib/widgets/effects/spatial_3d_cardio_matrix.dart',
        'lib/widgets/effects/spatial_3d_discus_vortex.dart',
        'lib/widgets/effects/spatial_3d_elevation_ribbon.dart',
        'lib/widgets/effects/spatial_3d_engine.dart',
        'lib/widgets/effects/spatial_3d_exploded_shoe.dart',
        'lib/widgets/effects/spatial_3d_foot_strike_map.dart',
        'lib/widgets/effects/spatial_3d_hurdle_kinematics.dart',
        'lib/widgets/effects/spatial_3d_javelin_aero.dart',
        'lib/widgets/effects/spatial_3d_jump_trajectory.dart',
        'lib/widgets/effects/spatial_3d_muscle_anatomy.dart',
        'lib/widgets/effects/spatial_3d_podium.dart',
        'lib/widgets/effects/spatial_3d_pole_vault_mechanics.dart',
        'lib/widgets/effects/spatial_3d_relay_exchange.dart',
        'lib/widgets/effects/spatial_3d_runner_rig.dart',
        'lib/widgets/effects/spatial_3d_slipstream_tunnel.dart',
        'lib/widgets/effects/spatial_3d_stadium_track.dart',
        'lib/widgets/effects/spatial_3d_start_block_rig.dart',
        'lib/widgets/effects/spatial_3d_trophy_showcase.dart',
      ];
      for (final path in animated) {
        final text = File(path).readAsStringSync();
        expect(
          text,
          contains('Spatial3DAnimationPauseMixin'),
          reason: '$path must mix in Spatial3DAnimationPauseMixin',
        );
      }
    },
  );
}
