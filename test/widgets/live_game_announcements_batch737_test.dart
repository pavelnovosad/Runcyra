import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Batch 737 live game announcements & non-blocking particles (deedee76)', () {
    test(
      'RaceSimulatorScreen decouples cue chip from button semantics and announces commentary',
      () {
        final src = File(
          'lib/widgets/game_mode/race_simulator_screen.dart',
        ).readAsStringSync();

        expect(
          src,
          contains("import '../../services/accessibility_announcer.dart';"),
        );
        expect(src, contains('void _announceCommentary('));
        expect(src, contains('AccessibilityAnnouncer.announce('));
        expect(src, contains('_commentaryCooldown'));

        // _buildCueChip wraps its chip in a liveRegion container.
        final cueIdx = src.indexOf('Widget _buildCueChip()');
        expect(cueIdx, isPositive);
        final cueBody = src.substring(cueIdx, cueIdx + 420);
        expect(cueBody, contains('liveRegion: true'));
        expect(cueBody, contains('container: true'));

        // _buildCueChip is rendered inside an IgnorePointer sibling outside Semantics(button: true).
        final buttonMatch = RegExp(
          r"label:\s*_running\s*\?\s*'Race arena stride control'\s*:\s*'Start race'",
        ).firstMatch(src);
        final cueUsageIdx = src.indexOf('_buildCueChip()');
        expect(buttonMatch, isNotNull);
        expect(cueUsageIdx, isPositive);
        final afterButton = RegExp(
          r'IgnorePointer\(\s*child:\s*ValueListenableBuilder<int>\(\s*valueListenable:\s*_frameNotifier,\s*builder:\s*\(context,\s*_,\s*_\)\s*=>\s*_buildCueChip\(\),',
        ).firstMatch(src);
        expect(afterButton, isNotNull);
        expect(afterButton!.start, greaterThan(buttonMatch!.start));
      },
    );

    test(
      'RhythmRunnerScreen removes celebration semantics lockout and adds throttled live regions',
      () {
        final src = File(
          'lib/screens/game_mode/rhythm_runner_screen.dart',
        ).readAsStringSync();

        expect(
          src,
          contains("import '../../services/accessibility_announcer.dart';"),
        );
        expect(src, contains('void _announceChaseThreshold(double distance)'));
        expect(src, contains('_judgmentAnnounceCooldown'));
        expect(src, contains('AccessibilityAnnouncer.announce('));

        // Celebration overlay must never lock out focus/semantics.
        expect(src, isNot(contains('excluding: _activeCelebration != null')));
        final particleIdx = src.indexOf('ParticleExplosionOverlay(');
        expect(particleIdx, isPositive);
        final beforeParticle = src.substring(
          (particleIdx - 220).clamp(0, src.length),
          particleIdx,
        );
        expect(beforeParticle, isNot(contains('BlockSemantics(')));
        expect(beforeParticle, isNot(contains('FocusScope(')));

        // Both chase status and beat judgment declare liveRegion: true.
        final chaseIdx = src.indexOf('CYBER-WOLVES IN RANGE!');
        expect(chaseIdx, isPositive);
        final beforeChase = src.substring(
          (chaseIdx - 320).clamp(0, src.length),
          chaseIdx,
        );
        expect(beforeChase, contains('liveRegion: true'));

        final judgmentIdx = src.indexOf('// Judgment Label Overlay');
        expect(judgmentIdx, isPositive);
        final afterJudgment = src.substring(judgmentIdx, judgmentIdx + 420);
        expect(afterJudgment, contains('liveRegion: true'));
        expect(afterJudgment, contains('container: true'));
      },
    );
  });
}
