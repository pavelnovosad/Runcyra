import 'dart:io';

import 'package:athletics_app/widgets/cyra/cyra_focusable_tap.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('cyraJoinSemanticParts trims, drops empty, and dedupes adjacent', () {
    expect(
      cyraJoinSemanticParts(['  Readiness  ', '', null, 'Readiness', '86%']),
      'Readiness, 86%',
    );
    expect(cyraJoinSemanticParts(['', '   ', null]), '');
  });

  test(
    'no ExcludeSemantics or CyraFocusableTap(excludeSemantics: true) wraps liveRegion: true',
    () {
      final violations = <String>[];
      final libDir = Directory('lib');
      for (final entity in libDir.listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final path = entity.path.replaceAll('\\', '/');
        final text = entity.readAsStringSync();
        if (!text.contains('liveRegion: true')) continue;

        final excludePattern = RegExp(r'ExcludeSemantics\s*\(');
        for (final match in excludePattern.allMatches(text)) {
          final end = _findBalancedParen(text, match.end - 1);
          if (end == -1) continue;
          final block = text.substring(match.start, end + 1);
          // Conditional inert wrappers (`excluding: _isBusy`) intentionally
          // mute background content while a separate active overlay announces.
          final isUnconditional =
              !RegExp(r'excluding\s*:').hasMatch(block) ||
              RegExp(r'excluding\s*:\s*true\b').hasMatch(block);
          if (isUnconditional && block.contains('liveRegion: true')) {
            violations.add('$path (ExcludeSemantics)');
          }
        }

        final tapPattern = RegExp(r'CyraFocusableTap\s*\(');
        for (final match in tapPattern.allMatches(text)) {
          final end = _findBalancedParen(text, match.end - 1);
          if (end == -1) continue;
          final block = text.substring(match.start, end + 1);
          final excludesChild =
              block.contains('excludeSemantics: true') ||
              RegExp(r'\bsemanticLabel\s*:').hasMatch(block);
          if (excludesChild && block.contains('liveRegion: true')) {
            violations.add('$path (CyraFocusableTap)');
          }
        }
      }
      expect(
        violations,
        isEmpty,
        reason:
            'liveRegion: true must never sit inside ExcludeSemantics:\n${violations.join('\n')}',
      );
    },
  );

  test(
    'all 7 audited summary/action sites expose complete composite labels (Batch 765 / 13abb84a)',
    () {
      final checks = <String, List<String>>{
        'lib/screens/profile/data_privacy_screen.dart': [
          'cyraJoinSemanticParts([title, warning])',
          'liveRegion: true',
        ],
        'lib/screens/profile_screen.dart': [
          'cyraJoinSemanticParts([',
          "'Readiness'",
          "'Workouts'",
          "'Active Shoes'",
          "'Resting HR'",
        ],
        'lib/screens/nutrition/nutrition_screen.dart': [
          'cyraJoinSemanticParts([',
          "'SGLT1+GLUT5'",
          "'TARGET INTAKE'",
          "'SWEAT SODIUM'",
          "'CARB LOADING'",
        ],
        'lib/screens/game_world_safe_screen.dart': [
          "'Launch Arena Race'.tr(context)",
          "'Race Simulator'.tr(context)",
          'cyraJoinSemanticParts([title, body])',
        ],
        'lib/screens/command_deck_screen.dart': [
          'cyraJoinSemanticParts([',
          'widget.title,',
          'widget.subtitle,',
        ],
        'lib/screens/today/apple_today_screen.dart': [
          'cyraJoinSemanticParts([',
          "'More metrics & recent activity'",
          "'Load • Predictor • Shoes • Smartwatch'",
        ],
        'lib/screens/training/ai_coach_chat_screen.dart': [
          "liveStatusLabel: _isSending ? 'Sending'.tr(context) : null",
        ],
        'lib/screens/training/training_log_screen.dart': [
          "liveStatusLabel: isLoading ? 'Loading'.tr(context) : null",
          'units.distanceInPreferredUnit(_totalDistance).toStringAsFixed(1)',
        ],
        'lib/screens/training/activity_recording_screen.dart': [
          'gearWearSummary',
          'activeTracker.totalKm',
        ],
        'lib/widgets/game_mode/shop/shop_header.dart': [
          'widget.discount',
          '_countdown',
          'item.desc',
          'item.rarity',
          "'not enough coins yet'.tr()",
        ],
      };

      for (final entry in checks.entries) {
        final src = File(entry.key).readAsStringSync();
        for (final needle in entry.value) {
          expect(
            src.contains(needle),
            isTrue,
            reason: '${entry.key} missing $needle',
          );
        }
      }
    },
  );
}

int _findBalancedParen(String text, int openIndex) {
  var depth = 0;
  for (var i = openIndex; i < text.length; i++) {
    final c = text.codeUnitAt(i);
    if (c == 40) {
      depth++;
    } else if (c == 41) {
      depth--;
      if (depth == 0) return i;
    }
  }
  return -1;
}
