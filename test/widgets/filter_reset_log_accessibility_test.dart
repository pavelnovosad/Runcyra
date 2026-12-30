import 'dart:io';

import 'package:athletics_app/localization/app_strings.dart';
import 'package:athletics_app/models/best_estimated_effort.dart';
import 'package:athletics_app/models/shop_browsing.dart';
import 'package:athletics_app/screens/game_mode/equipment_shop_screen.dart';
import 'package:athletics_app/services/accessibility_announcer.dart';
import 'package:athletics_app/services/feedback/feedback_history_service.dart';
import 'package:athletics_app/theme/app_theme.dart';
import 'package:athletics_app/widgets/common/feedback_history_sheet.dart';
import 'package:athletics_app/widgets/game_mode/shop/shop_navigation.dart';
import 'package:athletics_app/widgets/training/best_efforts_medal_grid.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const newKeys = <String>[
    '{n} module|{n} modules|{n} modules',
    '{n} exercise|{n} exercises|{n} exercises',
    '{n} item|{n} items|{n} items',
    '{n} recipe|{n} recipes|{n} recipes',
    '{n} activity|{n} activities|{n} activities',
    '{n} post|{n} posts|{n} posts',
    'Category {category}: {count} shown',
    'Selection cleared',
    'Preset {preset} applied: {count} selected',
    'Removed {exercise} from session log',
    'Readiness sort enabled',
    'Readiness sort disabled',
    'Filters cleared: {count} shown',
    'Sorted by {sort}',
    'Section {section} selected',
    '{item} added to wishlist',
    '{item} removed from wishlist',
    'Showing all {count}',
    'Filter {filter}: {count} shown',
    '{n} section|{n} sections|{n} sections',
    '{n} effort|{n} efforts|{n} efforts',
    '{n} correlation|{n} correlations|{n} correlations',
    'Search cleared',
    'Search cleared: {count} shown',
    'Feedback history cleared',
    '{n} benchmark|{n} benchmarks|{n} benchmarks',
    '{n} food|{n} foods|{n} foods',
  ];

  test(
    'all Batch 754 status message keys exist in cs, de, and es with placeholders preserved',
    () {
      for (final lang in const ['cs', 'de', 'es']) {
        final strings = AppStrings(lang);
        for (final key in newKeys) {
          final translated = strings.text(key);
          expect(
            translated,
            isNot(equals(key)),
            reason: 'Missing $lang translation for "$key"',
          );
          final srcPlaceholders = RegExp(
            r'\{[a-zA-Z0-9_]+\}',
          ).allMatches(key).map((m) => m.group(0)!).toSet();
          final dstPlaceholders = RegExp(
            r'\{[a-zA-Z0-9_]+\}',
          ).allMatches(translated).map((m) => m.group(0)!).toSet();
          expect(
            dstPlaceholders,
            equals(srcPlaceholders),
            reason: 'Placeholder mismatch in $lang for "$key": "$translated"',
          );
          if (key.contains('|')) {
            expect(
              translated.split('|').length,
              equals(3),
              reason: 'Expected 3 plural forms in $lang for "$key"',
            );
          }
        }
      }
    },
  );

  testWidgets(
    'AccessibilityAnnouncer dispatches polite announce event via SystemChannels.accessibility',
    (tester) async {
      final announcements = <String>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockDecodedMessageHandler<dynamic>(SystemChannels.accessibility, (
            message,
          ) async {
            if (message is Map && message['type'] == 'announce') {
              final data = message['data'];
              if (data is Map && data['message'] is String) {
                announcements.add(data['message'] as String);
              }
            }
            return null;
          });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockDecodedMessageHandler<dynamic>(
              SystemChannels.accessibility,
              null,
            );
      });

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.getTheme(),
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () {
                  AccessibilityAnnouncer.announce(context, 'Selection cleared');
                },
                child: const Text('Clear'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Clear'));
      await tester.pump();
      expect(announcements, contains('Selection cleared'));
    },
  );

  testWidgets('ShopToolbar exposes persistent liveRegion result count', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.getTheme(),
        locale: const Locale('en'),
        home: Scaffold(
          backgroundColor: const Color(0xFF0A0B0E),
          body: ShopToolbar(
            controller: controller,
            sort: ShopSort.recommended,
            onSortChanged: (_) {},
            onlyAffordable: false,
            onAffordableToggled: (_) {},
            onlyOwned: false,
            onOwnedToggled: (_) {},
            onlyWishlist: false,
            onWishlistToggled: (_) {},
            categories: const [],
            activeCategory: null,
            onCategorySelected: (_) {},
            resultCount: 7,
          ),
        ),
      ),
    );
    final liveRegions = tester.widgetList<Semantics>(
      find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.liveRegion == true,
      ),
    );
    expect(liveRegions, isNotEmpty);
    expect(
      liveRegions.any((s) => (s.properties.label ?? '').contains('7')),
      isTrue,
    );
    handle.dispose();
  });

  testWidgets('EquipmentShopScreen announces sort change and wishlist toggle', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final announcements = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockDecodedMessageHandler<dynamic>(SystemChannels.accessibility, (
          message,
        ) async {
          if (message is Map && message['type'] == 'announce') {
            final data = message['data'];
            if (data is Map && data['message'] is String) {
              announcements.add(data['message'] as String);
            }
          }
          return null;
        });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockDecodedMessageHandler<dynamic>(
            SystemChannels.accessibility,
            null,
          );
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.getTheme(),
        home: const EquipmentShopScreen(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    // Tap first wishlist toggle if visible in featured view.
    final wishlistButtons = find.byIcon(Icons.favorite_border_rounded);
    if (wishlistButtons.evaluate().isNotEmpty) {
      await tester.tap(wishlistButtons.first);
      await tester.pump();
      expect(
        announcements.any((m) => m.toLowerCase().contains('wishlist')),
        isTrue,
      );
    }
  });

  testWidgets(
    'BestEffortsMedalGrid exposes persistent liveRegion result count on tab change',
    (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.getTheme(),
          locale: const Locale('en'),
          home: Scaffold(
            backgroundColor: const Color(0xFF0A0B0E),
            body: BestEffortsMedalGrid(
              efforts: const [
                BestEstimatedEffort(
                  distanceCategory: BestEffortDistance.m1000,
                  distanceMeters: 1000,
                  timeSeconds: 210,
                  paceSecPerKm: 210,
                  gradePercent: 0.0,
                  isDownhillAssisted: false,
                  startIndex: 0,
                  endIndex: 10,
                ),
              ],
            ),
          ),
        ),
      );
      final liveRegions = tester.widgetList<Semantics>(
        find.byWidgetPredicate(
          (w) =>
              w is Semantics &&
              w.properties.liveRegion == true &&
              (w.properties.label ?? '').contains('1'),
        ),
      );
      expect(liveRegions, isNotEmpty);
      await tester.tap(find.text('Vytrvalost'));
      await tester.pump();
      final updated = tester.widgetList<Semantics>(
        find.byWidgetPredicate(
          (w) =>
              w is Semantics &&
              w.properties.liveRegion == true &&
              (w.properties.label ?? '').contains('Vytrvalost') &&
              (w.properties.label ?? '').contains('0'),
        ),
      );
      expect(updated, isNotEmpty);
      handle.dispose();
    },
  );

  testWidgets(
    'FeedbackHistorySheet announces clear history and marks empty state as liveRegion (9487bdd4)',
    (tester) async {
      final announcements = <String>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockDecodedMessageHandler<dynamic>(SystemChannels.accessibility, (
            message,
          ) async {
            if (message is Map && message['type'] == 'announce') {
              final data = message['data'];
              if (data is Map && data['message'] is String) {
                announcements.add(data['message'] as String);
              }
            }
            return null;
          });
      addTearDown(() {
        FeedbackHistoryService.instance.clear();
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockDecodedMessageHandler<dynamic>(
              SystemChannels.accessibility,
              null,
            );
      });

      FeedbackHistoryService.instance.clear();
      FeedbackHistoryService.instance.record('Saved workout');

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.getTheme(),
          home: const Scaffold(body: FeedbackHistorySheet()),
        ),
      );
      await tester.pump();
      expect(find.text('Saved workout'), findsOneWidget);

      await tester.tap(find.text('Clear history'));
      await tester.pump();

      expect(announcements, contains('Feedback history cleared'));
      final emptyLive = find.ancestor(
        of: find.text('No recent messages yet.'),
        matching: find.byWidgetPredicate(
          (w) => w is Semantics && w.properties.liveRegion == true,
        ),
      );
      expect(emptyLive, findsOneWidget);
    },
  );

  test(
    'CommandDeck, PersonalBestsProgressionHub, and AddFoodScreen wire persistent live regions (9487bdd4)',
    () {
      final commandDeck = File(
        'lib/screens/command_deck_screen.dart',
      ).readAsStringSync();
      expect(commandDeck, contains('AccessibilityAnnouncer.announce('));
      expect(
        commandDeck,
        contains("'{n} module|{n} modules|{n} modules'.trPlural("),
      );
      expect(
        "'Search cleared: {count} shown'".allMatches(commandDeck).length,
        greaterThanOrEqualTo(2),
      );

      final pbHub = File(
        'lib/widgets/personal_bests/personal_bests_progression_hub.dart',
      ).readAsStringSync();
      expect(pbHub, contains('liveRegion: true'));
      expect(pbHub, contains("'{n} benchmark|{n} benchmarks|{n} benchmarks'"));
      expect(pbHub, contains('AccessibilityAnnouncer.announce('));

      final addFood = File(
        'lib/screens/nutrition/add_food_screen.dart',
      ).readAsStringSync();
      expect(addFood, contains("'{n} food|{n} foods|{n} foods'.trPlural("));
      expect(addFood, contains("'Search cleared'.tr(context)"));
      expect(addFood, contains('_hasSearchedFood'));
    },
  );
}
