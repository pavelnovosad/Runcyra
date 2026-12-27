import 'dart:io';

import 'package:athletics_app/utils/numeric_form_validators.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('NumericFormValidators', () {
    test(
      'parseDecimal normalizes comma decimal separators and rejects bad input',
      () {
        expect(NumericFormValidators.parseDecimal('42,5'), 42.5);
        expect(NumericFormValidators.parseDecimal(' 10.25 '), 10.25);
        expect(NumericFormValidators.parseDecimal(''), isNull);
        expect(NumericFormValidators.parseDecimal('abc'), isNull);
        expect(NumericFormValidators.parseDecimal('NaN'), isNull);
        expect(NumericFormValidators.parseDecimal('Infinity'), isNull);
      },
    );

    test(
      'positiveDecimal and nonNegativeDecimal enforce bounds and messages',
      () {
        expect(
          NumericFormValidators.positiveDecimal('5,5', fieldLabel: 'Distance'),
          isNull,
        );
        expect(
          NumericFormValidators.positiveDecimal('0', fieldLabel: 'Distance'),
          isNotNull,
        );
        expect(
          NumericFormValidators.positiveDecimal('-3', fieldLabel: 'Distance'),
          isNotNull,
        );
        expect(
          NumericFormValidators.nonNegativeDecimal('0', fieldLabel: 'Drop'),
          isNull,
        );
        expect(
          NumericFormValidators.nonNegativeDecimal('-1', fieldLabel: 'Drop'),
          isNotNull,
        );
        expect(
          NumericFormValidators.optionalPositiveDecimal(
            '',
            fieldLabel: 'Weight',
          ),
          isNull,
        );
        expect(
          NumericFormValidators.optionalPositiveDecimal(
            '0',
            fieldLabel: 'Weight',
          ),
          isNotNull,
        );
        expect(
          NumericFormValidators.optionalNonNegativeDecimal(
            '',
            fieldLabel: 'Drop',
          ),
          isNull,
        );
        expect(
          NumericFormValidators.optionalNonNegativeDecimal(
            '-2',
            fieldLabel: 'Drop',
          ),
          isNotNull,
        );
      },
    );

    test('boundedInt validates ranges and optional empty values', () {
      expect(
        NumericFormValidators.boundedInt(
          '150',
          fieldLabel: 'HR',
          min: 30,
          max: 240,
        ),
        isNull,
      );
      expect(
        NumericFormValidators.boundedInt(
          '29',
          fieldLabel: 'HR',
          min: 30,
          max: 240,
        ),
        isNotNull,
      );
      expect(
        NumericFormValidators.boundedInt(
          '241',
          fieldLabel: 'HR',
          min: 30,
          max: 240,
        ),
        isNotNull,
      );
      expect(
        NumericFormValidators.optionalBoundedInt(
          '',
          fieldLabel: 'HR',
          min: 30,
          max: 240,
        ),
        isNull,
      );
      expect(
        NumericFormValidators.optionalBoundedInt(
          'abc',
          fieldLabel: 'HR',
          min: 30,
          max: 240,
        ),
        isNotNull,
      );
    });

    test('paceMmSs enforces mm:ss format between 1:00 and 10:00', () {
      expect(NumericFormValidators.parsePaceSeconds('4:30'), 270);
      expect(NumericFormValidators.paceMmSs('1:00'), isNull);
      expect(NumericFormValidators.paceMmSs('10:00'), isNull);
      expect(NumericFormValidators.paceMmSs('0:59'), isNotNull);
      expect(NumericFormValidators.paceMmSs('10:01'), isNotNull);
      expect(NumericFormValidators.paceMmSs('4:75'), isNotNull);
      expect(NumericFormValidators.paceMmSs('fast'), isNotNull);
    });

    test(
      'decathlonMark supports ss.cc and m:ss.cc and blocks invalid/zero',
      () {
        expect(
          NumericFormValidators.parseDecathlonMark('10,45', isTime: true),
          10.45,
        );
        expect(
          NumericFormValidators.parseDecathlonMark('4:18.20', isTime: true),
          closeTo(258.20, 0.001),
        );
        expect(
          NumericFormValidators.decathlonMark('7.85', isTime: false, unit: 'm'),
          isNull,
        );
        expect(
          NumericFormValidators.decathlonMark('0', isTime: false, unit: 'm'),
          isNotNull,
        );
        expect(
          NumericFormValidators.decathlonMark('4:70', isTime: true, unit: 's'),
          isNotNull,
        );
        expect(
          NumericFormValidators.decathlonMark('', isTime: true, unit: 's'),
          isNotNull,
        );
      },
    );

    test('all 10 remediated 756b6ce8 files use NumericFormValidators', () {
      const files = <String>[
        'lib/screens/training/training_log_screen.dart',
        'lib/widgets/profile/profile_zones_section.dart',
        'lib/widgets/profile/profile_equipment_section.dart',
        'lib/screens/game_mode/decathlon_hub_screen.dart',
        'lib/screens/nutrition/nutrition_screen.dart',
        'lib/screens/training/add_edit_training_session_screen.dart',
        'lib/screens/nutrition/add_food_screen.dart',
        'lib/screens/training/activity_recording_screen.dart',
        'lib/screens/nutrition/custom_food_screen.dart',
        'lib/screens/profile/user_context_screen.dart',
      ];
      for (final path in files) {
        expect(
          File(path).readAsStringSync(),
          contains('NumericFormValidators.'),
          reason: '$path missing NumericFormValidators usage',
        );
      }
      // Stateful zone editors must not instantiate TextEditingController in build.
      final zonesSrc = File(
        'lib/widgets/profile/profile_zones_section.dart',
      ).readAsStringSync();
      expect(
        zonesSrc,
        contains('class _PaceZoneTextField extends StatefulWidget'),
      );
      expect(
        zonesSrc,
        contains('class _PositiveIntZoneTextField extends StatefulWidget'),
      );
      // Batch 705 screens must announce validation errors and avoid silent fallbacks.
      final addFoodSrc = File(
        'lib/screens/nutrition/add_food_screen.dart',
      ).readAsStringSync();
      expect(addFoodSrc, contains('NumericFormValidators.positiveDecimal'));
      expect(addFoodSrc, contains('NumericFormValidators.reportError'));

      final recSrc = File(
        'lib/screens/training/activity_recording_screen.dart',
      ).readAsStringSync();
      expect(recSrc, contains('NumericFormValidators.parseDecimal'));
      expect(recSrc, contains('NumericFormValidators.reportError'));
      expect(
        recSrc,
        isNot(contains('double.tryParse(_limitController.text.trim()) ??')),
      );

      final customFoodSrc = File(
        'lib/screens/nutrition/custom_food_screen.dart',
      ).readAsStringSync();
      expect(customFoodSrc, contains('NumericFormValidators.positiveDecimal'));
      expect(
        customFoodSrc,
        contains('NumericFormValidators.nonNegativeDecimal'),
      );
      expect(customFoodSrc, contains('NumericFormValidators.reportError'));

      final userContextSrc = File(
        'lib/screens/profile/user_context_screen.dart',
      ).readAsStringSync();
      expect(userContextSrc, contains('_numericErrors'));
      expect(userContextSrc, contains('NumericFormValidators.reportError'));
    });
  });
}
