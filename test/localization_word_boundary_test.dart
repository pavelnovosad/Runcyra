import 'package:athletics_app/localization/app_strings.dart';
import 'package:flutter_test/flutter_test.dart';

/// `text()` falls through to a substring-replacement table of ~300 entries, and
/// 165 of the Czech keys are eight characters or shorter — 'Fat', 'day', 'Men',
/// 'All', 'Run', 'Add'. With a plain `replaceAll` those keys rewrote the inside
/// of ordinary words, so a Czech user saw 'Fatigue' as 'Tukyigue', 'Monday' as
/// 'Monden' and 'Runner' as 'Behner'.
///
/// The point of these tests is that an untranslated string must come back
/// intact. A missing translation is a gap; a mangled word is a defect.
/// Lowercased, plural-insensitive form, for spotting a "translation" that only
/// changes an English word's inflection.
String _stem(String word) {
  final lower = word.toLowerCase();
  return lower.endsWith('s') ? lower.substring(0, lower.length - 1) : lower;
}

/// The source keys in [language] whose replacement value is [value].
///
/// `debugDynamicReplacements` exposes values only, so the keys are recovered by
/// asking what each candidate translates to.
Iterable<String> _keysMappingTo(String language, String value) {
  final strings = AppStrings(language);
  return AppStrings.debugDynamicReplacementKeys(
    language,
  ).where((key) => strings.text(key) == value);
}

void main() {
  const languages = <String>['cs', 'de', 'es'];

  group('substring replacement respects word boundaries', () {
    // Each of these contains a short replacement key as an inner substring.
    const wordsThatMustSurvive = <String>[
      'Fatigue', // 'Fat'
      'Monday', // 'day'
      'Sunday', // 'day'
      'Runner', // 'Run'
      'Running', // 'Run'
      'Address', // 'Add'
      'Menu', // 'Men'
      'Allergens', // 'All'
      'Yourself', // 'You'
      'Goalkeeper', // 'Goal'
      'Planner', // 'Plan'
      'Timeline', // 'Time'
      'Zoned out', // 'Zone'
      'Download', // 'Load'
      'Levelling', // 'Level'
      'Closeness', // 'Close'
      'Speedometer', // 'Speed'
    ];

    for (final language in languages) {
      final strings = AppStrings(language);

      test('$language leaves longer words that merely contain a key alone', () {
        // A sentinel only proves anything while the word is NOT itself a
        // translatable string. 'Timeline' was a good sentinel for the key 'Time'
        // until a localisation pass made "Timeline" a real UI label with its own
        // exact-match entry — at which point translating it is correct, and the
        // test was asserting the opposite. Filtering here keeps the property
        // under test without breaking every time the UI gains a word.
        final exactKeys = AppStrings.debugTranslatedSources(language).toSet();
        final sentinels = wordsThatMustSurvive
            .where((w) => !exactKeys.contains(w))
            .toList();

        expect(
          sentinels,
          isNotEmpty,
          reason: 'every sentinel became a translatable string; pick new ones',
        );

        final mangled = <String>[];
        for (final word in sentinels) {
          final result = strings.text(word);
          if (result != word) {
            mangled.add('"$word" became "$result"');
          }
        }

        expect(
          mangled,
          isEmpty,
          reason: 'inner-substring rewrites:\n${mangled.join('\n')}',
        );
      });

      test('$language leaves a whole sentence of such words alone', () {
        const sentence = 'Your fatigue level today after Monday running';

        expect(strings.text(sentence), sentence);
      });
    }
  });

  group('the replacement table translates rather than mangles', () {
    // Czech only. German legitimately differs from English by capitalisation
    // alone ('phase' -> 'Phase', 'protein' -> 'Protein') and forms plurals that
    // look like the English singular ('Filters' -> 'Filter'), so the same check
    // there flags correct translations. Czech shares no such forms.
    for (final language in const <String>['cs']) {
      test('$language has no entry that only inflects an English word', () {
        // `MapEntry('sessions', 'session')` sat in the Czech table: it did not
        // translate anything, it stripped the plural 's'. So "5 sessions this
        // week" rendered as "5 session this week" — worse than leaving it in
        // English, because it reads as a typo rather than as an untranslated
        // string. German had it right ('sessions' -> 'Einheiten').
        final offenders = <String>[];

        for (final value in AppStrings.debugDynamicReplacements(language)) {
          // Only ASCII values can be an un-translated English variant; anything
          // carrying accents is a real translation.
          if (value.codeUnits.any((c) => c > 127)) continue;
          offenders.addAll(
            _keysMappingTo(language, value)
                .where((key) {
                  // A deliberate "leave this alone" entry, not a mangling.
                  if (key == value) return false;
                  return _stem(key) == _stem(value);
                })
                .map((key) => "'$key' -> '$value'"),
          );
        }

        expect(
          offenders,
          isEmpty,
          reason:
              'these inflect an English word instead of translating it:\n'
              '${offenders.join('\n')}',
        );
      });
    }
  });

  group('whole-word keys still translate', () {
    final czech = AppStrings('cs');

    test('a standalone key is replaced', () {
      expect(czech.text('Run'), 'Běh');
      expect(czech.text('Add'), 'Přidat');
      expect(czech.text('All'), 'Vše');
      expect(czech.text('Water'), 'Voda');
    });

    test('a key surrounded by punctuation is replaced', () {
      expect(czech.text('Level: 5'), 'Úroveň: 5');
      expect(czech.text('(Share)'), '(Sdílet)');
    });

    test('multi-word keys win over their shorter prefixes', () {
      // 'Save PNG' and 'Save' are both keys; the longer one must apply first.
      expect(czech.text('Save PNG'), 'Uložit PNG');
    });

    test('a key ending in punctuation still matches', () {
      // 'each.' ends in a full stop, so it must not be anchored on that side.
      expect(
        czech.text('Divide into 4 servings, about 180 g each.'),
        'Rozděl do 4 porce, asi 180 g každá.',
      );
    });
  });
}
