import 'dart:io';

import 'package:athletics_app/widgets/cyra/cyra_focusable_tap.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'Batch 651 target-size fixes wrap all 5 files with CyraFocusableTap or 24x24 min',
    () {
      final atlas = File(
        'lib/screens/wellness/gym_anatomy_atlas_screen.dart',
      ).readAsStringSync();
      for (final helper in <String>[
        'Widget _buildFascialSlingPill(',
        'Widget _buildGenderButton(',
        'Widget _buildContractionModeButton(',
        'Widget _buildTogglePill(',
        'Widget _buildPresetPill(',
        'Widget _buildPresetButton(',
        'Widget _buildLayerFilterButton(',
      ]) {
        final idx = atlas.indexOf(helper);
        expect(idx, greaterThan(-1), reason: 'Missing $helper');
        final snippet = atlas.substring(idx, idx + 450);
        expect(
          snippet,
          contains('CyraFocusableTap('),
          reason: '$helper should use CyraFocusableTap for >=24x24 target size',
        );
      }

      final academy = File(
        'lib/screens/wellness/gym_anatomy_academy_part.dart',
      ).readAsStringSync();
      expect(academy, contains('const SizedBox(height: 6),'));
      expect(
        academy,
        contains(
          'CyraFocusableTap(\n                onTap: _showCustomExerciseSheet',
        ),
      );

      final pb = File(
        'lib/widgets/personal_bests/personal_bests_progression_hub.dart',
      ).readAsStringSync();
      expect(pb, contains('minimumSize: const Size(24, 24)'));
      expect(pb, isNot(contains('minimumSize: Size.zero')));

      final aero = File(
        'lib/screens/training/aero_wind_radar_screen.dart',
      ).readAsStringSync();
      expect(
        aero,
        contains('CyraFocusableTap(\n                onTap: _toggleTour'),
      );

      final ramp = File(
        'lib/widgets/analytics/metabolic_ramp_test_modal.dart',
      ).readAsStringSync();
      expect(ramp, contains('return CyraFocusableTap(\n      onTap: onTap,'));
    },
  );

  testWidgets('CyraFocusableTap enforces at least 24x24 hit target', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CyraFocusableTap(
            onTap: () {},
            child: const SizedBox(width: 8, height: 8),
          ),
        ),
      ),
    );
    final size = tester.getSize(find.byType(CyraFocusableTap));
    expect(size.width, greaterThanOrEqualTo(24.0));
    expect(size.height, greaterThanOrEqualTo(24.0));
  });
}
