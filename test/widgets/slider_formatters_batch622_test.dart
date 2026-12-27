import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'Batch 622 fixes all 7 slider semanticFormatterCallback units/ranges',
    () {
      final pacing = File(
        'lib/screens/training/interactive_pacing_screen.dart',
      ).readAsStringSync();
      expect(pacing, isNot(contains("v <= 1.0")));
      expect(pacing, contains("v.toStringAsFixed(1)}%"));

      final hydration = File(
        'lib/screens/wellness/hydration_optimizer_screen.dart',
      ).readAsStringSync();
      expect(hydration, isNot(contains("v <= 1.0")));
      expect(hydration, contains("v.toStringAsFixed(1)} / 10"));

      final taper = File(
        'lib/screens/training/supercompensation_taper_screen.dart',
      ).readAsStringSync();
      expect(taper, isNot(contains("v <= 1.0")));
      expect(taper, contains("v.round()} TSS/d"));

      final race = File(
        'lib/screens/game_mode/race_result_screen.dart',
      ).readAsStringSync();
      expect(race, isNot(contains(r"'${v.round()} min'")));
      expect(race, contains('_formatTimelineOffsetMs'));
      expect(race, contains("0.0 ms"));

      for (final p in <String>[
        'lib/widgets/effects/spatial_3d_discus_vortex.dart',
        'lib/widgets/effects/spatial_3d_pole_vault_mechanics.dart',
      ]) {
        final t = File(p).readAsStringSync();
        expect(t, isNot(contains(r"'${v.round()} min'")), reason: p);
        expect(t, contains(r"'${(v * 100).round()}%'"), reason: p);
      }
    },
  );
}
