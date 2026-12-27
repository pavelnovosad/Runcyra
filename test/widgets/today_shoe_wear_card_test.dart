import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:athletics_app/models/user_profile.dart';
import 'package:athletics_app/widgets/today/today_shoe_wear_card.dart';

void main() {
  group('TodayShoeWearCard Tests', () {
    testWidgets('Renders empty state when profile has no shoes', (
      tester,
    ) async {
      final emptyProfile = UserProfile(
        name: 'Runner',
        createdAt: DateTime.now(),
        equipment: [],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TodayShoeWearCard(
              profile: emptyProfile,
              allSessions: const [],
            ),
          ),
        ),
      );

      expect(find.text('Sledování opotřebení obuvi'), findsOneWidget);
      expect(find.text('Přidat'), findsOneWidget);
    });

    testWidgets('Renders primary running shoe and wear indicators', (
      tester,
    ) async {
      final shoe = EquipmentItem(
        id: 'shoe_1',
        name: 'Nike Pegasus 41',
        category: EquipmentCategory.runningShoes,
        totalDistance: 320.0,
        maxDistanceKm: 700.0,
        shoeRole: 'daily',
        isDefault: true,
        defaultFor: EquipmentDefaultFor.running,
        addedAt: DateTime.now().subtract(const Duration(days: 60)),
      );

      final profile = UserProfile(
        name: 'Runner',
        createdAt: DateTime.now(),
        equipment: [shoe],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TodayShoeWearCard(profile: profile, allSessions: const []),
          ),
        ),
      );

      expect(find.text('ROTACE OBUVI & TLUMENÍ'), findsOneWidget);
      expect(find.text('Nike Pegasus 41'), findsOneWidget);
      expect(find.text('Denní objemový trénink'), findsOneWidget);
      expect(find.text('320 / 700 km'), findsOneWidget);
      expect(find.textContaining('Zbývá 380 km'), findsOneWidget);
      expect(find.text('TLUMENÍ'), findsOneWidget);
    });

    testWidgets('Tap opens rotation bottom sheet', (tester) async {
      final shoe1 = EquipmentItem(
        id: 'shoe_1',
        name: 'Nike Pegasus 41',
        category: EquipmentCategory.runningShoes,
        totalDistance: 320.0,
        maxDistanceKm: 700.0,
        isDefault: true,
        defaultFor: EquipmentDefaultFor.running,
        addedAt: DateTime.now().subtract(const Duration(days: 60)),
      );
      final shoe2 = EquipmentItem(
        id: 'shoe_2',
        name: 'Nike Vaporfly 3',
        category: EquipmentCategory.runningShoes,
        totalDistance: 85.0,
        maxDistanceKm: 350.0,
        isCarbonPlated: true,
        shoeRole: 'race',
        addedAt: DateTime.now().subtract(const Duration(days: 20)),
      );

      final profile = UserProfile(
        name: 'Runner',
        createdAt: DateTime.now(),
        equipment: [shoe1, shoe2],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TodayShoeWearCard(profile: profile, allSessions: const []),
          ),
        ),
      );

      expect(find.text('2 v rotaci'), findsOneWidget);

      await tester.tap(find.byType(TodayShoeWearCard));
      await tester.pumpAndSettle();

      expect(find.text('Rotace běžecké obuvi'), findsOneWidget);
      expect(find.text('Nike Vaporfly 3'), findsOneWidget);
      expect(find.text('VÝCHOZÍ'), findsOneWidget);
    });
  });
}
