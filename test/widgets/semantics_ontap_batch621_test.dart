import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('all 8 Batch 621 Semantics buttons expose explicit onTap', () {
    final checks = <String, int>{
      'lib/widgets/game_mode/shop/shop_bundle_card.dart': 1,
      'lib/widgets/game_mode/shop/shop_cards.dart': 1,
      'lib/widgets/game_mode/shop/shop_header.dart': 1,
      'lib/widgets/game_mode/shop/shop_navigation.dart': 2,
      'lib/widgets/game_mode/shop/shop_wishlist.dart': 1,
    };

    // game_world_safe_screen.dart now places ExcludeSemantics inside InkWell
    // so focus state survives in the semantics tree (Batch 669 / b46c6566).
    final gameSafe = File(
      'lib/screens/game_world_safe_screen.dart',
    ).readAsStringSync();
    expect(
      RegExp(
        r'Semantics\([\s\S]{0,200}?container:\s*true[\s\S]{0,200}?onTap:',
      ).allMatches(gameSafe).length,
      greaterThanOrEqualTo(2),
    );

    for (final entry in checks.entries) {
      final text = File(entry.key).readAsStringSync();
      // Batch 774 (f0cb2eb6): semantics moved directly onto CyraFocusableTap
      // (semanticLabel + excludeSemantics: true + onTap) to eliminate nested
      // duplicate button nodes while keeping focus state alive.
      final matches = RegExp(
        r'CyraFocusableTap\([\s\S]{0,450}?semanticLabel:[\s\S]{0,450}?excludeSemantics:\s*true[\s\S]{0,300}?onTap:',
      ).allMatches(text);
      expect(
        matches.length,
        greaterThanOrEqualTo(entry.value),
        reason:
            '${entry.key} missing semanticLabel + excludeSemantics + onTap on CyraFocusableTap',
      );
    }

    // Verify Unfollow IconButton in shop_wishlist.dart is outside excludeSemantics.
    final wishlist = File(
      'lib/widgets/game_mode/shop/shop_wishlist.dart',
    ).readAsStringSync();
    final exclIdx = wishlist.indexOf('excludeSemantics: true');
    final unfollowIdx = wishlist.indexOf("tooltip: 'Unfollow'.tr()");
    expect(exclIdx, greaterThan(0));
    expect(unfollowIdx, greaterThan(exclIdx));
    expect(
      wishlist.substring(unfollowIdx - 120, unfollowIdx),
      isNot(contains('excludeSemantics')),
    );
  });
}
