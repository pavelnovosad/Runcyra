import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:athletics_app/widgets/cyra/cyra_grouped_list.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

SemanticsNode? _findDisabledButton(SemanticsNode node) {
  final flags = node.getSemanticsData().flagsCollection;
  if (flags.isButton && flags.isEnabled == Tristate.isFalse) {
    return node;
  }
  SemanticsNode? hit;
  node.visitChildren((child) {
    hit ??= _findDisabledButton(child);
    return hit == null;
  });
  return hit;
}

void main() {
  testWidgets(
    'CyraGroupedTile(exposeDisabledSemantics: true) exposes disabled button role when onTap is null',
    (tester) async {
      final handle = tester.ensureSemantics();
      try {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: CyraGroupedTile(
                title: 'Sync now',
                subtitle: 'Unavailable offline',
                exposeDisabledSemantics: true,
                onTap: null,
              ),
            ),
          ),
        );
        await tester.pump();

        final disabledNode = _findDisabledButton(
          tester.getSemantics(find.byType(MaterialApp)),
        );
        expect(disabledNode, isNotNull);
        expect(
          disabledNode!.getSemanticsData().flagsCollection.isEnabled,
          Tristate.isFalse,
        );
        expect(disabledNode.getSemanticsData().label, contains('Sync now'));
      } finally {
        handle.dispose();
      }
    },
  );

  test(
    'all 9 disabled controls (9d375f9a) and 3 multi-series painters (56be3c25) remain encoded',
    () {
      // 9d375f9a disabled controls
      expect(
        File('lib/widgets/cyra/cyra_grouped_list.dart').readAsStringSync(),
        contains('exposeDisabledSemantics: widget.exposeDisabledSemantics'),
      );
      final signInSrc = File(
        'lib/widgets/auth/apple_google_sign_in_card.dart',
      ).readAsStringSync();
      expect(
        RegExp(r'exposeDisabledSemantics:\s*true').allMatches(signInSrc).length,
        greaterThanOrEqualTo(3),
      );
      for (final file in const <String>[
        'lib/widgets/gamification/streak_wager_modal.dart',
        'lib/screens/profile/data_privacy_screen.dart',
        'lib/screens/unity_world_screen.dart',
        'lib/screens/training/training_log_screen.dart',
      ]) {
        expect(
          File(file).readAsStringSync(),
          contains('exposeDisabledSemantics: true'),
          reason: '$file must expose disabled control semantics',
        );
      }
      expect(
        File('lib/widgets/talent/talent_stat_console.dart').readAsStringSync(),
        contains('enabled: canSpend'),
      );
      expect(
        File(
          'lib/widgets/game_mode/race_simulator_screen.dart',
        ).readAsStringSync(),
        contains('enabled: !(_isPreStart || _running)'),
      );

      // 56be3c25 multi-series painters
      for (final file in const <String>[
        'lib/screens/training/race_predictor_screen.dart',
        'lib/screens/training/cardio_drift_screen.dart',
        'lib/screens/wellness/gym_anatomy/anatomical_body_painters.dart',
      ]) {
        expect(
          File(file).readAsStringSync(),
          contains('AccessibleChartSeriesStyle.forIndex'),
          reason: '$file must encode series via AccessibleChartSeriesStyle',
        );
      }
    },
  );
}
