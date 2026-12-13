import 'dart:io';

import 'package:athletics_app/localization/app_strings.dart';
import 'package:flutter_test/flutter_test.dart';

/// Tests for the template and plural translation helpers.
///
/// Interpolation and translation do not mix. `'$count picks'.tr()` hands the
/// already-rendered sentence to the lookup, which cannot match (the number is
/// baked into the key), so it falls through to substring replacement and
/// produces half-Czech: "Training load 245" came out as "Trénink load 245".
///
/// `trWith` keeps `{name}` placeholders in the key so one stable key covers
/// every value, and `trPlural` handles the part English cannot express: Czech
/// agrees the noun with the number in three groups, not two.
void main() {
  // `.tr()` with no BuildContext resolves the locale through
  // AppLocaleController, which reads WidgetsBinding — so the binding has to
  // exist even for these pure-string helpers.
  TestWidgetsFlutterBinding.ensureInitialized();

  group('trWith', () {
    test('substitutes every placeholder', () {
      const template = 'Level {from} to level {to}';

      expect(
        template.trWith({'from': 3, 'to': 4}),
        // No entry exists for this key, so text() returns it unchanged and only
        // the substitution runs — which is the behaviour a missing translation
        // should have.
        'Level 3 to level 4',
      );
    });

    test('a placeholder used twice is replaced everywhere', () {
      expect('Repeat {x} and {x}'.trWith({'x': 'a'}), 'Repeat a and a');
    });

    test('an unused argument changes nothing', () {
      expect('Only {a}'.trWith({'a': 1, 'unused': 2}), 'Only 1');
    });

    test('a missing argument leaves the placeholder visible', () {
      // Visible beats silently empty: a stray "{to}" on screen is a bug report,
      // an empty gap is not.
      expect('From {from} to {to}'.trWith({'from': 1}), 'From 1 to {to}');
    });

    test('null and non-string values are rendered, not dropped', () {
      expect('Value {v}'.trWith({'v': null}), 'Value null');
      expect('Value {v}'.trWith({'v': 12.5}), 'Value 12.5');
      expect('Value {v}'.trWith({'v': true}), 'Value true');
    });
  });

  group('pluralIndex', () {
    test('follows Czech agreement: 1 / 2-4 / everything else', () {
      expect(AppStrings.pluralIndex(1), 0);

      for (final n in <int>[2, 3, 4]) {
        expect(
          AppStrings.pluralIndex(n),
          1,
          reason: 'n=$n should be the few form',
        );
      }

      for (final n in <int>[0, 5, 11, 21, 100]) {
        expect(
          AppStrings.pluralIndex(n),
          2,
          reason: 'n=$n should be the many form',
        );
      }
    });

    test('a negative count uses its magnitude', () {
      expect(AppStrings.pluralIndex(-1), 0);
      expect(AppStrings.pluralIndex(-3), 1);
      expect(AppStrings.pluralIndex(-7), 2);
    });
  });

  group('trPlural', () {
    const template = '{n} trénink|{n} tréninky|{n} tréninků';

    test('picks the form the count requires', () {
      expect(template.trPlural(1), '1 trénink');
      expect(template.trPlural(3), '3 tréninky');
      expect(template.trPlural(7), '7 tréninků');
      expect(template.trPlural(0), '0 tréninků');
    });

    test('a template with no alternatives still renders', () {
      // A language that does not need three forms may supply one.
      expect('{n} items'.trPlural(5), '5 items');
    });

    test('a custom placeholder name is honoured', () {
      expect(
        '{count} den|{count} dny|{count} dní'.trPlural(2, null, 'count'),
        '2 dny',
      );
    });
  });

  group('call sites match their templates', () {
    test('every trWith supplies exactly the placeholders its template names', () {
      // A bulk pass extracted literals with a regex that stops at the first
      // inner quote, so `'Still missing: ${x.join(', ')}'` came out truncated
      // and the replacement left a dangling `')}',` in the source. One of those
      // tails still COMPILED — it was a valid string concatenation, so the
      // analyzer reported only an info-level lint while the user would have
      // seen a mangled sentence.
      //
      // A clean analyze is therefore not proof for this kind of edit. Comparing
      // the placeholders in the template against the keys actually passed is.
      // The argument map only — not "anything up to the next closing brace".
      // With `dotAll` and a lazy `.*?` the previous pattern ran past the end of
      // one call and swallowed a placeholder from a `trWith` 150 lines later,
      // reporting `supplied={seconds, number}` for a site that supplies only
      // `seconds`. It also required the call to end at `)` immediately after the
      // map, so every `trWith({...}, context)` was skipped entirely — the two
      // failure modes cancelled into a plausible-looking report.
      //
      // `[^{}]*` keeps the match inside a single, brace-free argument list,
      // and the optional `, context` tail lets the two-argument form be seen.
      final call = RegExp(
        r"'((?:[^'\\\n]|\\.)*)'\s*\.trWith\(\s*(?:<String,\s*Object\?>)?\s*"
        r'\{([^{}]*)\}\s*(?:,\s*[A-Za-z_][\w.]*\s*)?\)',
      );
      final placeholder = RegExp(r'\{([A-Za-z_]\w*)\}');
      final argKey = RegExp(r"'([A-Za-z_]\w*)'\s*:");
      final offenders = <String>[];
      var checked = 0;

      for (final file
          in Directory('lib')
              .listSync(recursive: true)
              .whereType<File>()
              .where((f) => f.path.endsWith('.dart'))) {
        final source = file.readAsStringSync();
        for (final match in call.allMatches(source)) {
          checked++;
          final template = placeholder
              .allMatches(match.group(1)!)
              .map((m) => m.group(1)!)
              .toSet();
          final supplied = argKey
              .allMatches(match.group(2)!)
              .map((m) => m.group(1)!)
              .toSet();
          if (template.difference(supplied).isEmpty &&
              supplied.difference(template).isEmpty) {
            continue;
          }
          final line =
              '\n'.allMatches(source.substring(0, match.start)).length + 1;
          offenders.add(
            '${file.path}:$line template=$template supplied=$supplied',
          );
        }
      }

      expect(checked, greaterThan(50), reason: 'the scan found almost nothing');
      expect(
        offenders,
        isEmpty,
        reason: 'placeholder/argument mismatch:\n${offenders.join('\n')}',
      );
    });
  });

  group('placeholder integrity', () {
    test('a translation that drops a placeholder is detectable', () {
      // The failure mode this guards: a translator writes "Úroveň {from}" for
      // "Level {from} to level {to}" and the second value vanishes at runtime
      // with no error anywhere.
      const intact = 'Level {from} to level {to}';

      // Untranslated keys pass through unchanged, so nothing is missing.
      expect(AppStrings.debugMissingPlaceholders(intact, 'cs'), isEmpty);
    });

    test('every template key in the Czech map keeps its placeholders', () {
      final offenders = <String>[];

      for (final source in AppStrings.debugTranslatedSources('cs')) {
        if (!source.contains('{')) continue;
        final missing = AppStrings.debugMissingPlaceholders(source, 'cs');
        if (missing.isNotEmpty) {
          offenders.add('"$source" loses ${missing.join(', ')}');
        }
      }

      expect(
        offenders,
        isEmpty,
        reason:
            'these translations drop a value at runtime:\n'
            '${offenders.join('\n')}',
      );
    });
  });
}
