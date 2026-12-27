import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'Batch 704 live timer-driven game-mode screens expose liveRegion and AccessibilityAnnouncer',
    () {
      const files = <String>[
        'lib/screens/game_mode/physio_rehab_screen.dart',
        'lib/screens/game_mode/p2p_wager_duels_screen.dart',
        'lib/screens/game_mode/ai_shadow_duel_screen.dart',
        'lib/screens/game_mode/ekg_guild_raid_screen.dart',
      ];
      for (final path in files) {
        final src = File(path).readAsStringSync();
        expect(
          src,
          contains('liveRegion: true'),
          reason:
              '$path must wrap live status text in Semantics(liveRegion: true)',
        );
        expect(
          src,
          contains('AccessibilityAnnouncer.announce('),
          reason: '$path must announce meaningful state transitions',
        );
      }

      // PhysioRehabScreen deduplicates 50ms ticks.
      expect(
        File(
          'lib/screens/game_mode/physio_rehab_screen.dart',
        ).readAsStringSync(),
        contains('_lastAnnouncedGuidance'),
      );
      // P2PWagerDuelsScreen throttles log announcements and announces completion.
      final p2p = File(
        'lib/screens/game_mode/p2p_wager_duels_screen.dart',
      ).readAsStringSync();
      expect(p2p, contains('logIndex % 4 == 0'));
      expect(p2p, contains("'DUEL VERIFIED SUCCESSFULLY'.tr()"));
      // EkgGuildRaidScreen throttles ambient guild crits locally.
      expect(
        File(
          'lib/screens/game_mode/ekg_guild_raid_screen.dart',
        ).readAsStringSync(),
        contains('_lastCritAnnouncement'),
      );
    },
  );
}
