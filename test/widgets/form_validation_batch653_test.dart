import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'Batch 653 inline errorText and FocusNode validation across 5 forms',
    () {
      final zones = File(
        'lib/widgets/profile/profile_zones_section.dart',
      ).readAsStringSync();
      expect(zones, contains('_maxHRError'));
      expect(zones, contains('_restHRError'));
      expect(zones, contains('errorText: _maxHRError'));
      expect(zones, contains('errorText: _restHRError'));
      expect(zones, contains('_maxHRFocus.requestFocus()'));
      expect(zones, contains('Enter a whole number between 101 and 249 bpm.'));

      final glucose = File(
        'lib/screens/nutrition/glucose_command_center_screen.dart',
      ).readAsStringSync();
      expect(glucose, contains('_readingError'));
      expect(glucose, contains('errorText: _readingError'));
      expect(glucose, contains('_valueFocus.requestFocus()'));
      expect(
        glucose,
        contains('Enter a whole number between 40 and 400 mg/dL.'),
      );

      final recipe = File(
        'lib/screens/nutrition/recipe_builder_screen.dart',
      ).readAsStringSync();
      expect(recipe, contains('errorText: amountError'));
      expect(recipe, contains('amountFocus.requestFocus()'));
      expect(recipe, contains('errorText: _nameError'));
      expect(recipe, contains('_ingredientsError'));
      expect(recipe, contains('Add at least one ingredient before saving.'));

      final equip = File(
        'lib/widgets/profile/profile_equipment_section.dart',
      ).readAsStringSync();
      expect(equip, contains('errorText: nameError'));
      expect(equip, contains('nameFocus.requestFocus()'));
      expect(equip, contains('Enter a model name (e.g., Vaporfly 3).'));
      expect(equip, isNot(contains('Zadejte prosím název modelu.')));

      final academy = File(
        'lib/screens/wellness/gym_anatomy_academy_part.dart',
      ).readAsStringSync();
      expect(academy, contains('errorText: nameError'));
      expect(academy, contains('nameFocus.requestFocus()'));
      expect(
        academy,
        contains('Enter an exercise name (e.g., Romanian deadlift).'),
      );
      expect(academy, isNot(contains('⚠️ Zadejte prosím název cviku!')));
    },
  );
}
