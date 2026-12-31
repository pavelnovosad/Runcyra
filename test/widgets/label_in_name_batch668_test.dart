import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Batch 668 core controls satisfy Label in Name (WCAG 2.2 SC 2.5.3)', () {
    final today = File(
      'lib/screens/today/apple_today_screen.dart',
    ).readAsStringSync();
    expect(today, isNot(contains("semanticLabel: 'Command Deck'")));
    expect(today, isNot(contains("'Metronome off'")));
    expect(today, contains("'\${'Off'.tr(ctx)} — metronome'"));

    final rec = File(
      'lib/screens/training/activity_recording_screen.dart',
    ).readAsStringSync();
    expect(rec, contains('final visibleGearLabel = isEmpty'));
    expect(rec, contains("'\${'Select route / GPX'.tr(context)} —"));
    expect(rec, contains("\${preset?.name ?? 'Intervals'.tr(context)} —"));

    final shop = File(
      'lib/widgets/game_mode/shop/shop_loadout_sheet.dart',
    ).readAsStringSync();
    expect(shop, contains("'Loadout {n} — save current loadout'"));
    expect(shop, contains("'{name} — equip loadout'"));
  });
}
