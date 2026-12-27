import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'user_context, workout_comparison, training_plan_review, digital_wellness, and virtual_gear_analyzer contain zero raw Czech UI literals',
    () {
      final cz = RegExp(r'[ěščřžýáíéůúňďťóĚŠČŘŽÝÁÍÉŮÚŇĎŤÓ]');
      for (final path in <String>[
        'lib/screens/profile/user_context_screen.dart',
        'lib/screens/training/workout_comparison_screen.dart',
        'lib/screens/training/training_plan_review_screen.dart',
        'lib/screens/wellness/digital_wellness_screen.dart',
        'lib/screens/wellness/virtual_gear_analyzer_screen.dart',
        'lib/screens/wellness/circadian_optimizer_screen.dart',
        'lib/screens/wellness/cryo_thermal_recovery_screen.dart',
        'lib/screens/wellness/lactate_cortisol_screen.dart',
        'lib/screens/wellness/cgm_glucose_screen.dart',
        'lib/screens/wellness/leg_stiffness_optimizer_screen.dart',
        'lib/screens/wellness/muscle_oxygen_simulator_screen.dart',
        'lib/screens/wellness/shoe_insole_telemetry_screen.dart',
        'lib/screens/wellness/altitude_acclimatization_screen.dart',
        'lib/screens/wellness/sweat_sodium_screen.dart',
        'lib/screens/wellness/hydration_optimizer_screen.dart',
        'lib/screens/training/chronic_load_screen.dart',
        'lib/screens/training/aero_wind_radar_screen.dart',
        'lib/screens/wellness/sensor_fusion_screen.dart',
        'lib/screens/social/weekly_aura_share_screen.dart',
      ]) {
        final lines = File(path).readAsLinesSync();
        final hits = <String>[];
        for (var i = 0; i < lines.length; i++) {
          final code = lines[i].split('//').first;
          if (cz.hasMatch(code)) {
            hits.add('$path:${i + 1}: ${lines[i].trim()}');
          }
        }
        expect(
          hits,
          isEmpty,
          reason: 'Hardcoded Czech literals remaining:\n${hits.join('\n')}',
        );
      }
    },
  );
}
