import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'all TextField/TextFormField widgets in lib/ declare persistent labelText (or vetted decoration helper)',
    () {
      final pat = RegExp(r'\b(TextField|TextFormField|CupertinoTextField)\(');
      final missing = <String>[];
      var total = 0;

      for (final entity in Directory('lib').listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final path = entity.path.replaceAll('\\', '/');
        final lines = entity.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          if (!pat.hasMatch(lines[i])) continue;
          total++;
          final end = (i + 55).clamp(0, lines.length);
          final block = lines.sublist(i, end).join('\n');

          final hasLabel =
              block.contains('labelText:') ||
              block.contains('_inputDecoration(') ||
              block.contains('_decoration(') ||
              block.contains('fieldDecoration(') ||
              (lines[i].contains('CupertinoTextField(') &&
                  block.contains('placeholder:'));

          if (!hasLabel) {
            missing.add('$path:${i + 1}');
          }
        }
      }

      expect(total, greaterThan(50));
      expect(
        missing,
        isEmpty,
        reason:
            'Text inputs missing persistent labelText:\n${missing.join('\n')}',
      );
    },
  );

  test(
    'personal-data and location input screens declare autofillHints and no redundant outer textField Semantics',
    () {
      const autofillExpectations = <String, String>{
        'lib/screens/setup/welcome_onboarding_screen.dart':
            'AutofillHints.name',
        'lib/screens/profile_screen.dart': 'AutofillHints.location',
        'lib/screens/social/athlete_search_screen.dart': 'AutofillHints.name',
        'lib/screens/map/map_screen.dart': 'AutofillHints.location',
        'lib/screens/map/mapy_route_planner_screen.dart':
            'AutofillHints.location',
      };
      for (final entry in autofillExpectations.entries) {
        final src = File(entry.key).readAsStringSync();
        expect(
          src.contains(entry.value),
          isTrue,
          reason: '${entry.key} must declare ${entry.value}',
        );
      }
      expect(
        File('lib/screens/profile_screen.dart').readAsStringSync(),
        contains('AutofillHints.name'),
      );

      final redundant = <String>[];
      for (final entity in Directory('lib').listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final src = entity.readAsStringSync();
        if (src.contains('textField: true')) {
          redundant.add(entity.path.replaceAll('\\', '/'));
        }
      }
      expect(
        redundant,
        isEmpty,
        reason:
            'Redundant outer Semantics(textField: true) wrappers:\n${redundant.join('\n')}',
      );
    },
  );
}
