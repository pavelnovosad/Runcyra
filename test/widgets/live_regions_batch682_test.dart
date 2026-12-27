import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'all 5 active Batch 682 (67cdecb2) files expose live regions or polite announcements',
    () {
      const announcerChecks = <String, List<String>>{
        'lib/screens/social/weekly_aura_share_screen.dart': [
          'AccessibilityAnnouncer.announce',
          'liveRegion: true',
        ],
        'lib/screens/wellness/hrv_breathing_screen.dart': [
          'AccessibilityAnnouncer.announce',
          'pauseLiveUpdates',
        ],
        'lib/screens/training/live_gym_workout_screen.dart': [
          'AccessibilityAnnouncer.announce',
          'Pauza dokončena',
          'Pauza přeskočena',
        ],
        'lib/widgets/training/gps_route_recording_card.dart': [
          'liveRegion: true',
        ],
        'lib/screens/training/gym_workout_review_screen.dart': [
          'liveRegion: true',
          'Nalezeno cviků:',
          'Žádné odpovídající cviky',
        ],
      };

      for (final entry in announcerChecks.entries) {
        final src = File(entry.key).readAsStringSync();
        for (final token in entry.value) {
          expect(src, contains(token), reason: '${entry.key} missing $token');
        }
      }
    },
  );
}
