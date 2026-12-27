import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:athletics_app/localization/app_strings.dart';

void main() {
  test(
    'ff8c42b0 training core screens contain zero leaked Czech diacritic UI code lines',
    () {
      final cz = RegExp(r'[ěščřžýáíéůúďťňĚŠČŘŽÝÁÍÉŮÚĎŤŇ]');
      const zeroLeakFiles = <String>[
        'lib/screens/training/training_session_detail_screen.dart',
        'lib/screens/training/training_calendar_screen.dart',
        'lib/screens/training/live_spectator_screen.dart',
        'lib/screens/training/training_plan_insights_part.dart',
      ];
      for (final path in zeroLeakFiles) {
        final lines = File(path).readAsLinesSync();
        final leaks = <String>[];
        for (var i = 0; i < lines.length; i++) {
          final trimmed = lines[i].trim();
          if (trimmed.startsWith('//') || trimmed.startsWith('///')) continue;
          if (cz.hasMatch(lines[i])) {
            leaks.add('$path:${i + 1}: $trimmed');
          }
        }
        expect(
          leaks,
          isEmpty,
          reason: 'Unexpected Czech UI literals:\n${leaks.join('\n')}',
        );
      }

      // Guard non-diacritic Czech regression spotted in training_session_detail_screen.dart.
      final detailSrc = File(
        'lib/screens/training/training_session_detail_screen.dart',
      ).readAsStringSync();
      expect(detailSrc, isNot(contains("'PATA (Heel)'")));
    },
  );

  test(
    'ff8c42b0 core keys and localized training detail keys exist in cs/de/es',
    () {
      const requiredKeys = <String>[
        'Loading',
        'Interval phase progress',
        'month',
        'Runner started workout (waiting to exit privacy zone)...',
        'Privacy protection active',
        '{label} sent!',
        'Live tracking actions',
        'Compare with another workout',
        'COMPLETED DISTANCE',
        'BIOMECHANICS & GAIT ANALYSIS',
        'HEEL',
        'MIDFOOT',
        'FOREFOOT',
        'METABOLIC PROFILE & VENTILATION',
        'TIME IN VENTILATORY ZONES',
      ];
      for (final lang in const <String>['cs', 'de', 'es']) {
        final keys = AppStrings.debugTranslatedSources(lang).toSet();
        for (final key in requiredKeys) {
          expect(
            keys.contains(key),
            isTrue,
            reason: 'Locale $lang missing key "$key"',
          );
        }
      }
    },
  );
}
