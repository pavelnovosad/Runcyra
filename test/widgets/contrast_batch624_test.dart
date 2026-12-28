import 'dart:io';

import 'package:athletics_app/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Batch 624 WCAG contrast tracks, defaults, and non-color cues', () {
    final theme = AppTheme.getTheme();
    expect(theme.progressIndicatorTheme.color, const Color(0xFF003380));
    expect(
      theme.progressIndicatorTheme.linearTrackColor,
      const Color(0xFF8A8A8E),
    );
    expect(
      theme.progressIndicatorTheme.circularTrackColor,
      const Color(0xFF8A8A8E),
    );
    expect(theme.sliderTheme.inactiveTrackColor, const Color(0xFFE5E5EA));
    expect(AppTheme.sliderTrackBorderColor, const Color(0xFF76767A));

    expect(
      File('lib/widgets/cyra/cyra_badge.dart').readAsStringSync(),
      contains('AppTheme.shellBackground'),
    );
    expect(
      File('lib/widgets/cyra/cyra_switch.dart').readAsStringSync(),
      contains('0xFF76767A'),
    );
    expect(
      File('lib/widgets/cyra/cyra_progress.dart').readAsStringSync(),
      contains('0xFF005F8F'),
    );
    expect(
      File('lib/widgets/cyra/cyra_metric_pill.dart').readAsStringSync(),
      contains('0xFF005F8F'),
    );
    expect(
      File(
        'lib/screens/setup/welcome_onboarding_screen.dart',
      ).readAsStringSync(),
      contains('0xFF76767A'),
    );
    final muscle = File(
      'lib/widgets/today/unified_muscle_readiness_card.dart',
    ).readAsStringSync();
    expect(muscle, contains('0xFFB91C1C'));
    expect(muscle, contains('0xFF92400E'));
    expect(muscle, contains('0xFF166534'));
    expect(muscle, contains('statusLabel'));

    final shoe = File(
      'lib/widgets/today/today_shoe_wear_card.dart',
    ).readAsStringSync();
    expect(shoe, contains('0xFF76767A'));
    expect(shoe, contains('0xFF98989F'));
    expect(shoe, contains(r"'$statusLabel · Zbývá"));
  });
}
