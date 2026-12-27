import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('all 8 Batch 621 excludeSemantics buttons expose explicit onTap', () {
    final checks = <String, int>{
      'lib/screens/game_world_safe_screen.dart': 2,
      'lib/widgets/game_mode/shop/shop_bundle_card.dart': 1,
      'lib/widgets/game_mode/shop/shop_cards.dart': 1,
      'lib/widgets/game_mode/shop/shop_header.dart': 1,
      'lib/widgets/game_mode/shop/shop_navigation.dart': 2,
      'lib/widgets/game_mode/shop/shop_wishlist.dart': 1,
    };

    for (final entry in checks.entries) {
      final text = File(entry.key).readAsStringSync();
      final matches = RegExp(
        r'Semantics\([\s\S]{0,400}?excludeSemantics:\s*true[\s\S]{0,300}?onTap:',
      ).allMatches(text);
      expect(
        matches.length,
        greaterThanOrEqualTo(entry.value),
        reason:
            '${entry.key} missing explicit onTap on excludeSemantics wrapper',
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
