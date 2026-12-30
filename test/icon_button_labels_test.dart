import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Every icon-only control needs a name, or a screen reader announces nothing
/// but "button".
///
/// This app had 152 of them: 118 `IconButton`s with neither `tooltip` nor
/// `semanticLabel`, and 34 `GestureDetector`/`InkWell` wrappers around a bare
/// `Icon`. Flutter's `labeledTapTargetGuideline` confirms an `IconButton`
/// without a tooltip fails, and one with a tooltip passes — but that guideline
/// only sees widgets a test actually pumps, and pumping all 220 screens is not
/// practical. So this walks the source instead.
///
/// It is a lint, not a semantics check: passing here means a label exists, and
/// the guideline tests cover whether it reaches the semantics tree.
void main() {
  final libDir = Directory('lib');

  /// The substring of `source` for the balanced parenthesis group that starts
  /// at the first '(' at or after [from].
  String? callBody(String source, int from) {
    final open = source.indexOf('(', from);
    if (open < 0) return null;
    var depth = 0;
    for (var i = open; i < source.length; i++) {
      if (source[i] == '(') depth++;
      if (source[i] == ')') {
        depth--;
        if (depth == 0) return source.substring(open, i + 1);
      }
    }
    return null;
  }

  final labelled = RegExp(
    r'\btooltip\s*:|\bsemanticLabel\s*:|\bSemantics\(|\bTooltip\(',
  );
  final hasIcon = RegExp(r'\bIcon\(|Icons\.');
  final hasText = RegExp(r'\bText\(');

  List<File> dartFiles() => libDir
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'))
      .toList();

  test('every IconButton carries a tooltip or a semantic label', () {
    final offenders = <String>[];
    // A source lint that inspects nothing reports the same "no offenders" as one
    // that inspects everything. This scan's pattern has already been wrong once:
    // `\bIconButton\s*\(` could not see `IconButton.filledTonal(`, so seven
    // unlabeled buttons sat behind a green test. Counting what was actually
    // examined is what turns a passing test into evidence.
    var examined = 0;

    for (final file in dartFiles()) {
      final source = file.readAsStringSync();
      // Named constructors count too. `IconButton.filledTonal(` never matched a
      // bare `IconButton\s*\(` pattern, so seven unlabeled buttons sat behind a
      // green test — and the tooltip sweep passed over them for the same reason.
      // `styleFrom` is a static style helper, not a call site.
      for (final match in RegExp(
        r'\bIconButton(\.[a-zA-Z]+)?\s*\(',
      ).allMatches(source)) {
        if (match.group(1) == '.styleFrom') continue;
        final body = callBody(source, match.start);
        // A body this large is a false read of the balance scan, not a button.
        if (body == null || body.length > 3000) continue;
        examined++;
        if (labelled.hasMatch(body)) continue;
        final line =
            '\n'.allMatches(source.substring(0, match.start)).length + 1;
        offenders.add('${file.path}:$line');
      }
    }

    expect(
      examined,
      greaterThan(100),
      reason:
          'the scan inspected only $examined IconButton calls; its pattern has '
          'stopped matching and this test is no longer evidence',
    );
    expect(
      offenders.length,
      equals(0),
      reason:
          'IconButton without tooltip or semanticLabel — a screen reader '
          'announces these as an unnamed button:\n${offenders.join('\n')}',
    );
  });

  test(
    'route share, paywall close, and map pan avoid missing labels or nested button semantics',
    () {
      final itinerary = File(
        'lib/screens/map/widgets/route_itinerary_sheet.dart',
      ).readAsStringSync();
      expect(
        itinerary,
        contains("Tooltip(\n            message: 'Share'.tr(context),"),
      );

      final paywall = File(
        'lib/widgets/premium/pro_paywall_sheet.dart',
      ).readAsStringSync();
      expect(
        paywall,
        contains(
          "IconButton(\n                                tooltip: 'Close'.tr(context),",
        ),
      );
      expect(
        paywall,
        isNot(
          contains(
            "Semantics(\n                                button: true,\n                                label: 'Close'.tr(context),",
          ),
        ),
      );

      final pan = File(
        'lib/widgets/common/map_directional_pan_overlay.dart',
      ).readAsStringSync();
      expect(
        pan,
        isNot(
          contains(
            "Semantics(\n        button: true,\n        label: 'Pan map'.tr(context),",
          ),
        ),
      );

      final planner = File(
        'lib/screens/map/mapy_route_planner_screen.dart',
      ).readAsStringSync();
      expect(planner, contains("tooltip: 'Map layers'.tr(context),"));
      expect(planner, contains("tooltip: 'Mapy menu'.tr(context),"));
      expect(planner, contains('message: tooltip,'));
      expect(planner, contains('semanticLabel: tooltip,'));
      expect(planner, isNot(contains("message: 'Map controls'.tr(context),")));
      expect(planner, contains("message: 'Align north'.tr(context),"));
      expect(planner, contains("semanticLabel: 'Align north'.tr(context),"));
      expect(
        planner,
        contains(
          "ExcludeSemantics(\n                          child: Text(\n                            'N',",
        ),
      );
    },
  );

  test('no tappable wrapper holds only an icon', () {
    final offenders = <String>[];
    var examined = 0;

    for (final file in dartFiles()) {
      final source = file.readAsStringSync();
      for (final match in RegExp(
        r'\b(GestureDetector|InkWell|CyraFocusableTap)\s*\(',
      ).allMatches(source)) {
        final body = callBody(source, match.start);
        if (body == null || body.length > 4000) continue;
        if (!body.contains('onTap')) continue;
        // Counted here: every tappable wrapper the scan actually reached. The
        // filters below decide whether it is an offender; this decides whether
        // the scan looked at anything at all.
        examined++;
        if (labelled.hasMatch(body)) continue;
        // A wrapping Semantics or Tooltip sits *above* the call, so it never
        // appears inside the body. Look back a few lines rather than a fixed
        // number of characters — these trees nest deeply, and the indentation
        // alone eats a character window before it reaches the wrapper.
        //
        // Comment and blank lines are dropped first: adding a two-line comment
        // above a wrapper used to push it out of the window and report an
        // already-labelled target as broken.
        final preceding = source.substring(0, match.start).split('\n').where((
          l,
        ) {
          final t = l.trim();
          return t.isNotEmpty && !t.startsWith('//');
        }).toList();
        final lookback = preceding
            .sublist(preceding.length < 7 ? 0 : preceding.length - 7)
            .join('\n');
        if (labelled.hasMatch(lookback)) continue;
        // Text inside the target names it well enough for a screen reader.
        if (hasText.hasMatch(body)) continue;
        if (!hasIcon.hasMatch(body)) continue;
        final line =
            '\n'.allMatches(source.substring(0, match.start)).length + 1;
        offenders.add('${file.path}:$line');
      }
    }

    // The remainder are game-canvas elements and shared helpers that take
    // their icon from a caller, so the label has to be threaded through as a
    // parameter or derived from context rather than guessed from the icon
    // name. Each one fixed lowers this number; it must never rise.
    expect(
      examined,
      greaterThan(200),
      reason: 'the scan inspected only $examined tappable wrappers',
    );
    expect(
      offenders.length,
      lessThanOrEqualTo(35),
      reason: 'unnamed icon-only tap targets:\n${offenders.join('\n')}',
    );
  });
}
