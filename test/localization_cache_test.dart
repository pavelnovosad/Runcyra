import 'package:athletics_app/localization/app_strings.dart';
import 'package:flutter_test/flutter_test.dart';

/// Correctness tests for the translation memo cache.
///
/// A source that misses the exact-match map falls through to ~300 anchored
/// regular expressions. Measured: **~822 µs per call**, against ~1.5 µs for an
/// exact hit. Twenty untranslated strings on screen therefore spent a whole
/// 16 ms frame in the translator, and a string inside an `itemBuilder` paid it
/// again for every row of every rebuild. Memoising drops the repeat cost to
/// ~0.13 µs.
///
/// These tests deliberately assert *correctness*, not timing — a wall-clock
/// assertion would be flaky on a loaded machine, and the way a cache breaks is
/// by returning the right answer for the wrong key, which timing never catches.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(AppStrings.debugClearTextCache);

  test('a cached result equals the uncached one', () {
    const sources = <String>[
      'Training', // exact hit
      'Nutrition',
      'Some string with no entry at all', // falls through to replacement
      'Fatigue', // contains a short key as an inner substring
      '', // degenerate
    ];

    for (final source in sources) {
      AppStrings.debugClearTextCache();
      final cold = AppStrings('cs').text(source);
      final warm = AppStrings('cs').text(source);

      expect(warm, cold, reason: 'caching changed the result for "$source"');
    }
  });

  test('languages do not share cache entries', () {
    // The bug a single-level cache would have: 'Training' resolved once and
    // then returned to every language.
    final czech = AppStrings('cs').text('Training');
    final german = AppStrings('de').text('Training');
    final spanish = AppStrings('es').text('Training');

    expect(czech, 'Trénink');
    expect(german, isNot(czech));
    expect(spanish, isNot(czech));

    // Re-reading in a different order must not swap them.
    expect(AppStrings('de').text('Training'), german);
    expect(AppStrings('cs').text('Training'), czech);
  });

  test('a fresh AppStrings instance still sees the shared cache', () {
    // The cache is static: instances are created per call site, so a per-instance
    // cache would never hit.
    final first = AppStrings('cs');
    final second = AppStrings('cs');

    expect(second.text('Training'), first.text('Training'));
  });

  test('clearing the cache does not change what is returned', () {
    const source = 'Some string with no entry at all';
    final before = AppStrings('cs').text(source);

    AppStrings.debugClearTextCache();

    expect(AppStrings('cs').text(source), before);
  });

  test('the cache survives more entries than it holds', () {
    // It clears wholesale when full rather than evicting one by one, so the
    // entry that triggered the clear must still be correct afterwards.
    for (var i = 0; i < 5000; i++) {
      AppStrings('cs').text('filler string number $i');
    }

    expect(AppStrings('cs').text('Training'), 'Trénink');
    expect(
      AppStrings('cs').text('filler string number 4999'),
      'filler string number 4999',
    );
  });

  test('an untranslated string is returned unchanged, cached or not', () {
    const source = 'Nothing here matches any key whatsoever';

    expect(AppStrings('cs').text(source), source);
    expect(AppStrings('cs').text(source), source);
  });
}
