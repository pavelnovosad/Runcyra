import 'dart:io';

import 'package:athletics_app/widgets/common/accessible_adaptive_slider.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

SemanticsNode? _findNode(
  SemanticsNode node,
  bool Function(SemanticsNode) predicate,
) {
  if (predicate(node)) return node;
  SemanticsNode? hit;
  node.visitChildren((child) {
    hit ??= _findNode(child, predicate);
    return hit == null;
  });
  return hit;
}

void main() {
  testWidgets(
    'AccessibleAdaptiveSlider announces formatted domain value and supports semantic increase/decrease',
    (tester) async {
      final handle = tester.ensureSemantics();
      double value = 1200.0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => AccessibleAdaptiveSlider(
                label: 'Altitude',
                value: value,
                min: 0.0,
                max: 5000.0,
                divisions: 50,
                semanticFormatterCallback: (v) => '${v.round()} m',
                onChanged: (v) => setState(() => value = v),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final root = tester
          .binding
          .renderViews
          .first
          .owner!
          .semanticsOwner!
          .rootSemanticsNode!;
      final sliderNode = _findNode(
        root,
        (n) =>
            n.getSemanticsData().label == 'Altitude' &&
            n.getSemanticsData().value == '1200 m',
      );
      expect(sliderNode, isNotNull);
      expect(
        sliderNode!.getSemanticsData().hasAction(SemanticsAction.increase),
        isTrue,
      );
      expect(
        sliderNode.getSemanticsData().hasAction(SemanticsAction.decrease),
        isTrue,
      );
      handle.dispose();
    },
  );

  test('all PopupMenuButton controls in lib/ declare tooltip', () {
    final offenders = <String>[];
    var total = 0;
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final lines = entity.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (!lines[i].contains('PopupMenuButton<') &&
            !lines[i].contains('PopupMenuButton(')) {
          continue;
        }
        total++;
        final end = (i + 18).clamp(0, lines.length);
        final block = lines.sublist(i, end).join('\n');
        if (!block.contains('tooltip:')) {
          offenders.add('${entity.path}:${i + 1}');
        }
      }
    }
    expect(total, greaterThanOrEqualTo(12));
    expect(
      offenders,
      isEmpty,
      reason: 'PopupMenuButton missing tooltip:\n${offenders.join('\n')}',
    );
  });

  test('e9079313 Semantics.onTap preserved on both excludeSemantics sites', () {
    final perf = File(
      'lib/screens/profile/performance_lab_screen.dart',
    ).readAsStringSync();
    expect(perf, contains("label: 'Back'.tr(context)"));
    expect(perf, contains('container: true,'));
    expect(perf, contains('child: ExcludeSemantics('));
    expect(perf, contains('onTap: () {'));

    final bar = File(
      'lib/widgets/talent/talent_loadout_bar.dart',
    ).readAsStringSync();
    expect(
      bar,
      contains(
        'onTap: filled == null ? onTapEmpty : () => onTapFilled(filled)',
      ),
    );
  });
}
