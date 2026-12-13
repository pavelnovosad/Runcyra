import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Source-level guards for the `.tr()` wrapping itself.
///
/// A bulk pass over 206 files wrapped every English `Text('...')` literal in
/// `.tr()`. Its "is this already wrapped?" check looked only a few characters
/// past the closing quote, but `dart format` puts a long chain on the next line
/// with deep indentation — so 166 strings that were already wrapped got wrapped
/// a second time and became `'...'.tr().tr()`.
///
/// That is not just untidy. The second call looks the *Czech* result up in a map
/// keyed by English, misses, and falls through to the substring-replacement
/// table — running translation machinery over already-translated text.
void main() {
  List<File> dartFiles() => Directory('lib')
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'))
      .toList();

  test('no string is translated twice', () {
    // Matches `.tr()` followed by another, across newlines and indentation.
    // Every shape of double translation, not just `.tr().tr()`. Applying a
    // template plan re-wrote the literal but left the original `.tr(context)`
    // trailing, producing `'…'.trWith({…}, context).tr(context)` at seven sites:
    // trWith translates and substitutes, then tr translates the result again.
    final chained = RegExp(
      r'\.(?:tr|trWith|trPlural)\([^()]*(?:\([^()]*\)[^()]*)*\)\s*\.tr\(',
    );
    final offenders = <String>[];
    // A scan that reads no files reports the same "no offenders" as one that
    // reads every file. Counting is what separates the two.
    var filesScanned = 0;

    for (final file in dartFiles()) {
      final source = file.readAsStringSync();
      filesScanned++;
      for (final match in chained.allMatches(source)) {
        final line =
            '\n'.allMatches(source.substring(0, match.start)).length + 1;
        offenders.add('${file.path}:$line');
      }
    }

    expect(
      filesScanned,
      greaterThan(400),
      reason:
          'only $filesScanned files were read; the scan is not covering lib/',
    );
    expect(
      offenders,
      isEmpty,
      reason:
          'chained .tr() calls translate an already-translated string:\n'
          '${offenders.join('\n')}',
    );
  });

  test('no .tr() is injected into an embedded script payload', () {
    // Several screens build a WebView canvas by embedding JavaScript in a
    // triple-quoted Dart string. A bulk wrapping pass matched the JS string
    // literals inside them and produced `ctx.fillText('CNS: '.tr() + ...)` —
    // `.tr` is not a JavaScript function, so the canvas threw a TypeError at
    // runtime and five screens stopped drawing. Nothing in Dart's analyzer sees
    // this: to the compiler it is just text.
    final tripleQuoted = RegExp("('''|\"\"\")(.*?)\\1", dotAll: true);
    final offenders = <String>[];

    for (final file in dartFiles()) {
      final source = file.readAsStringSync();
      for (final block in tripleQuoted.allMatches(source)) {
        final body = block.group(2)!;
        if (!body.contains('.tr()')) continue;
        final line =
            '\n'.allMatches(source.substring(0, block.start)).length + 1;
        offenders.add('${file.path}:$line');
      }
    }

    expect(
      offenders,
      isEmpty,
      reason:
          'a .tr() call sits inside an embedded script or markup payload:\n'
          '${offenders.join('\n')}',
    );
  });

  test('user data is never sent through the translator', () {
    // `Text('${athlete.name} • ${athlete.event}'.tr())` has no text of its own —
    // the only thing `.tr()` can do there is rewrite the interpolated values,
    // which are user data. It did: with the athlete named "Ready Johnson" a
    // Czech reader saw "Připraveno Johnson", "Sarah Power" became "Sarah Výkon"
    // and "Marcus Sweet" became "Marcus Sladké". 101 strings were affected
    // across the leaderboard, rankings and social screens.
    //
    // The rule: if removing every interpolation leaves no word behind, the
    // literal must not be wrapped.
    final interpolation = RegExp(r'\$\{[^}]*\}|\$[A-Za-z_][A-Za-z0-9_]*');
    final word = RegExp(r'[A-Za-z]{3}');
    final wrapped = RegExp(r"Text\(\s*'((?:[^'\\]|\\.){2,})'\s*\.tr\(\)");
    final offenders = <String>[];

    for (final file in dartFiles()) {
      final source = file.readAsStringSync();
      for (final match in wrapped.allMatches(source)) {
        final literal = match.group(1)!;
        if (!literal.contains(r'$')) continue;
        if (word.hasMatch(literal.replaceAll(interpolation, ''))) continue;
        final line =
            '\n'.allMatches(source.substring(0, match.start)).length + 1;
        offenders.add('${file.path}:$line  $literal');
      }
    }

    expect(
      offenders,
      isEmpty,
      reason:
          'these translate interpolated user data:\n${offenders.join('\n')}',
    );
  });

  test('no Czech literal is passed through the translator', () {
    // `.tr()` on a literal that is already Czech is a no-op at best: the map is
    // keyed by English. It also means the string will stay Czech for a German
    // or Spanish user, which is the opposite of what wrapping it implies.
    // Both call shapes. An earlier version of this guard matched only `.tr()`
    // and so reported zero while 140 literals were still going through
    // `.tr(context)` — the same blind spot that once let seven unlabeled
    // `IconButton.filledTonal` calls sit behind a green accessibility test.
    final czechLiteral = RegExp(
      r"'[^'\n]*[áčďéěíňóřšťúůýžÁČĎÉĚÍŇÓŘŠŤÚŮÝŽ][^'\n]*'\s*\.tr\((?:context)?\)",
    );
    final offenders = <String>[];

    for (final file in dartFiles()) {
      if (file.path.contains('localization/')) continue;
      final source = file.readAsStringSync();
      for (final match in czechLiteral.allMatches(source)) {
        final line =
            '\n'.allMatches(source.substring(0, match.start)).length + 1;
        offenders.add('${file.path}:$line  ${match.group(0)}');
      }
    }

    // The app was written Czech-first with an English translation layer bolted
    // on, so 213 literals were Czech in the source yet still wrapped. `.tr()`
    // there is a no-op — the map is keyed by English — so all of them have been
    // unwrapped and the count is now zero. It must stay zero: a Czech literal
    // reaching the translator is either dead weight or, if it happens to match
    // an English key, a corruption waiting to happen.
    //
    // Making these strings actually multilingual is a separate job: replace the
    // literal with its English source and translate back.
    expect(
      offenders.length,
      isZero,
      reason:
          'Czech literals sent through .tr():\n${offenders.take(40).join('\n')}',
    );
  });
}
