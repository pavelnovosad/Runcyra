import 'dart:io';

import 'package:athletics_app/localization/app_strings.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final czechDiacritics = RegExp(r'[ěščřžýáíéůúďťňĚŠČŘŽÝÁÍÉŮÚĎŤŇ]');

  group('Batch 781 Strength tab & anatomy atlas localization', () {
    test(
      'translates presets, exercises, and muscle data across en/cs/de/es',
      () {
        final en = AppStrings('en');
        final cs = AppStrings('cs');
        final de = AppStrings('de');
        final es = AppStrings('es');

        const keys = <String>[
          'Legs & Power',
          'Posterior Chain',
          'Upper Body & Strength',
          'Running Stability & Core',
          'Full Body',
          'Deep Squats',
          'Deadlifts',
          'Bulgarian Split Squats',
          'Calf Raises on Step',
          'Copenhagen Adductor Plank',
          'Quadriceps Femoris',
          'Gluteus Maximus',
          'Triceps Surae (Calves)',
          'Strength training & recovery',
          '3 sets',
          '3–4 sets',
        ];

        for (final key in keys) {
          expect(
            en.text(key),
            key,
            reason: 'EN should keep canonical key: $key',
          );
          expect(
            cs.text(key),
            isNot(key),
            reason: 'CS should translate key: $key',
          );
          expect(
            de.text(key),
            isNot(key),
            reason: 'DE should translate key: $key',
          );
          expect(
            es.text(key),
            isNot(key),
            reason: 'ES should translate key: $key',
          );
        }
      },
    );

    test('preserves placeholders in templates and translates exercise guides', () {
      final cs = AppStrings('cs');
      final de = AppStrings('de');
      final es = AppStrings('es');

      for (final strings in [cs, de, es]) {
        expect(
          strings.text('Custom routine ({count} exercises)'),
          contains('{count}'),
        );
        expect(
          strings.text('Full workout ({count} exercises)'),
          contains('{count}'),
        );
        expect(strings.text('Innervation: {val}'), contains('{val}'));
        expect(strings.text('{sets} sets'), contains('{sets}'));
      }

      const benefit =
          'Builds explosive quadriceps power for uphill push-off and strengthens knee tendon attachments.';
      expect(cs.text(benefit), isNot(benefit));
      expect(de.text(benefit), isNot(benefit));
      expect(es.text(benefit), isNot(benefit));

      const guide =
          '1. Stand with feet shoulder-width apart.\n2. Slowly lower your hips as if sitting on a chair, keeping your back flat.\n3. Descend as deep as mobility allows (ideally thighs parallel to the floor).\n4. Drive through your heels back to standing.';
      expect(cs.text(guide), contains('\n'));
      expect(cs.text(guide), isNot(guide));
      expect(de.text(guide), isNot(guide));
      expect(es.text(guide), isNot(guide));
    });

    test(
      'keeps locked anatomy and strength files free of Czech code literals',
      () {
        const files = <String>[
          'lib/screens/wellness/gym_anatomy/anatomical_body_painters.dart',
          'lib/screens/wellness/gym_anatomy/gym_strength_section_part.dart',
          'lib/screens/wellness/gym_anatomy_atlas_screen.dart',
        ];

        for (final relPath in files) {
          final file = File(relPath);
          expect(file.existsSync(), isTrue, reason: 'Missing $relPath');
          final lines = file.readAsLinesSync();
          for (var i = 0; i < lines.length; i++) {
            final trimmed = lines[i].trimLeft();
            if (trimmed.startsWith('//') || trimmed.startsWith('///')) {
              continue;
            }
            final code = lines[i].split('//').first;
            expect(
              czechDiacritics.hasMatch(code),
              isFalse,
              reason: 'Czech diacritic leak in $relPath:${i + 1}: $trimmed',
            );
          }
        }
      },
    );
  });
}
