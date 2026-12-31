import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'All 6 WCAG 2.2.2 screens subscribe to pauseLiveUpdates and reduceMotionOverride',
    () {
      const files = [
        'lib/screens/game_mode/ekg_guild_raid_screen.dart',
        'lib/screens/game_mode/ai_shadow_duel_screen.dart',
        'lib/screens/wellness/hrv_breathing_screen.dart',
        'lib/screens/nutrition/barcode_scanner_screen.dart',
        'lib/screens/social/athlete_qr_scanner_screen.dart',
        'lib/screens/game_mode/rhythm_runner_screen.dart',
      ];
      for (final path in files) {
        final src = File(path).readAsStringSync();
        expect(
          src,
          contains(
            'AppMotion.pauseLiveUpdates.addListener(_syncContinuousMotion)',
          ),
          reason: '$path must subscribe to pauseLiveUpdates',
        );
        expect(
          src,
          contains(
            'AppMotion.pauseLiveUpdates.removeListener(_syncContinuousMotion)',
          ),
          reason: '$path must unsubscribe from pauseLiveUpdates',
        );
        expect(
          src,
          contains(
            'AppMotion.reduceMotionOverride.addListener(_syncContinuousMotion)',
          ),
          reason: '$path must subscribe to reduceMotionOverride',
        );
        expect(
          src,
          contains(
            'AppMotion.reduceMotionOverride.removeListener(_syncContinuousMotion)',
          ),
          reason: '$path must unsubscribe from reduceMotionOverride',
        );
        expect(
          src,
          contains('AppMotion.shouldPauseContinuous(context)'),
          reason: '$path must check shouldPauseContinuous(context)',
        );
      }
    },
  );

  test('RhythmRunnerScreen exposes pause/resume control and timer guards', () {
    final src = File(
      'lib/screens/game_mode/rhythm_runner_screen.dart',
    ).readAsStringSync();
    expect(src, contains('bool _isPaused = false;'));
    expect(src, contains('void _togglePause()'));
    expect(src, contains("'PAUSE'.tr(context)"));
    expect(src, contains("'RESUME'.tr(context)"));
    expect(
      'AppMotion.pauseLiveUpdates.value'.allMatches(src).length,
      greaterThanOrEqualTo(4),
    );
  });
}
