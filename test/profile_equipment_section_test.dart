import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:athletics_app/models/user_profile.dart';
import 'package:athletics_app/models/equipment_intelligence_models.dart';
import 'package:athletics_app/widgets/profile/profile_equipment_section.dart';
import 'package:athletics_app/services/equipment_intelligence_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initializeDateFormatting('en', null);
    await initializeDateFormatting('cs', null);
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('EquipmentItem Model & Serialization', () {
    test('supports new fields with defaults and serializes correctly', () {
      final item = EquipmentItem(
        id: 'shoe_1',
        name: 'Nike Vaporfly 3',
        category: EquipmentCategory.runningShoes,
        brand: EquipmentBrand.nike,
        addedAt: DateTime(2026, 3, 1),
        totalDistance: 120.5,
        initialDistance: 50.0,
        maxDistanceKm: 350.0,
        isCarbonPlated: true,
        weightGrams: 198.0,
        heelToeDropMm: 8.0,
        shoeRole: 'race',
        notes: 'Marathon racing special',
      );

      expect(item.effectiveMaxDistanceKm, 350.0);
      expect(item.roleDisplayName, 'Závodní speciál');

      final json = item.toJson();
      expect(json['initialDistance'], 50.0);
      expect(json['maxDistanceKm'], 350.0);
      expect(json['isCarbonPlated'], true);
      expect(json['weightGrams'], 198.0);
      expect(json['heelToeDropMm'], 8.0);
      expect(json['shoeRole'], 'race');
      expect(json['notes'], 'Marathon racing special');

      final deserialized = EquipmentItem.fromJson(json);
      expect(deserialized.name, 'Nike Vaporfly 3');
      expect(deserialized.initialDistance, 50.0);
      expect(deserialized.maxDistanceKm, 350.0);
      expect(deserialized.isCarbonPlated, isTrue);
      expect(deserialized.weightGrams, 198.0);
      expect(deserialized.heelToeDropMm, 8.0);
      expect(deserialized.shoeRole, 'race');
      expect(deserialized.notes, 'Marathon racing special');
    });

    test('backward compatibility with older JSON without new fields', () {
      final oldJson = {
        'id': 'legacy_shoe',
        'name': 'Pegasus 39',
        'category': EquipmentCategory.runningShoes.index,
        'brand': EquipmentBrand.nike.index,
        'totalDistance': 340.0,
        'addedAt': '2026-01-01T00:00:00.000',
        'retiredAt': null,
        'isRetired': false,
        'isDefault': false,
        'defaultFor': EquipmentDefaultFor.none.index,
      };

      final item = EquipmentItem.fromJson(oldJson);
      expect(item.id, 'legacy_shoe');
      expect(item.initialDistance, 0.0);
      expect(item.maxDistanceKm, isNull);
      expect(item.isCarbonPlated, isNull);
      expect(item.effectiveMaxDistanceKm, 700.0); // Default road shoe threshold
      expect(item.weightGrams, isNull);
      expect(item.shoeRole, isNull);
    });
  });

  group('UserProfileService Equipment Operations', () {
    test(
      'reactivateEquipment, deleteEquipment, and setEquipmentTotalDistance',
      () async {
        final service = UserProfileService();
        final initialProfile = UserProfile(
          name: 'Runner',
          createdAt: DateTime(2026, 1, 1),
          equipment: [
            EquipmentItem(
              id: 'shoe_ret',
              name: 'Old Shoe',
              category: EquipmentCategory.runningShoes,
              addedAt: DateTime(2026, 1, 1),
              isRetired: true,
              totalDistance: 600.0,
            ),
            EquipmentItem(
              id: 'shoe_del',
              name: 'To Delete',
              category: EquipmentCategory.runningShoes,
              addedAt: DateTime(2026, 1, 1),
            ),
          ],
        );

        await service.saveProfile(initialProfile);

        // 1. Reactivate
        await service.reactivateEquipment('shoe_ret');
        var profile = await service.getProfile();
        final reactivated = profile.equipment.firstWhere(
          (e) => e.id == 'shoe_ret',
        );
        expect(reactivated.isRetired, isFalse);
        expect(reactivated.retiredAt, isNull);

        // 2. Calibrate distance
        await service.setEquipmentTotalDistance('shoe_ret', 750.0);
        profile = await service.getProfile();
        final calibrated = profile.equipment.firstWhere(
          (e) => e.id == 'shoe_ret',
        );
        expect(calibrated.totalDistance, 750.0);

        // 3. Delete
        await service.deleteEquipment('shoe_del');
        profile = await service.getProfile();
        expect(profile.equipment.any((e) => e.id == 'shoe_del'), isFalse);
        expect(profile.equipment.length, 1);
      },
    );
  });

  group('EquipmentIntelligenceService Enhancements', () {
    test('respects explicit isCarbonPlated and custom maxDistanceKm', () {
      const service = EquipmentIntelligenceService();
      final shoe = EquipmentItem(
        id: 'custom_racer',
        name: 'My Special Prototype', // name doesn't have vaporfly/alphafly
        category: EquipmentCategory.runningShoes,
        addedAt: DateTime(2026, 1, 1),
        totalDistance: 200.0,
        initialDistance: 50.0,
        maxDistanceKm: 400.0,
        isCarbonPlated: true, // explicit override
      );

      final snapshot = service.build(
        equipment: [shoe],
        sessions: const [],
        now: DateTime(2026, 5, 1),
      );

      final usage = snapshot.usageByEquipmentId['custom_racer'];
      expect(usage, isNotNull);
      expect(usage!.isCarbonPlated, isTrue);
      expect(usage.displayDistanceKm, 200.0);
    });
  });

  group('ProfileEquipmentSection Widget UI Tests', () {
    testWidgets('renders overview metrics, cards, and filters properly', (
      tester,
    ) async {
      final shoe1 = EquipmentItem(
        id: 'shoe_1',
        name: 'Nike Vaporfly 3',
        category: EquipmentCategory.runningShoes,
        brand: EquipmentBrand.nike,
        addedAt: DateTime(2026, 1, 1),
        totalDistance: 150.0,
        maxDistanceKm: 350.0,
        isCarbonPlated: true,
        shoeRole: 'race',
        isDefault: true,
        defaultFor: EquipmentDefaultFor.running,
      );

      final shoe2 = EquipmentItem(
        id: 'shoe_2',
        name: 'Asics Novablast 4',
        category: EquipmentCategory.runningShoes,
        brand: EquipmentBrand.asics,
        addedAt: DateTime(2026, 1, 10),
        totalDistance: 320.0,
        shoeRole: 'daily',
      );

      final profile = UserProfile(
        name: 'Test Runner',
        createdAt: DateTime(2026, 1, 1),
        equipment: [shoe1, shoe2],
      );

      final snapshot = const EquipmentIntelligenceService().build(
        equipment: [shoe1, shoe2],
        sessions: const [],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: ProfileEquipmentSection(
                profile: profile,
                equipmentSnapshot: snapshot,
                equipmentStats: snapshot.usageByEquipmentId,
                onReloadProfile: () {},
                onOpenGameShop: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Verify overview title and metrics
      expect(find.text('Aktivní páry'), findsOneWidget);
      expect(find.text('Celkem km'), findsOneWidget);
      expect(find.text('Přidat výbavu'), findsOneWidget);

      // Verify shoe cards rendered
      expect(find.text('Nike Vaporfly 3'), findsOneWidget);
      expect(find.text('Asics Novablast 4'), findsOneWidget);

      // Verify brand monograms / labels
      expect(find.text('NIKE'), findsOneWidget);
      expect(find.text('ASICS'), findsAtLeastNWidgets(1));

      // Verify badges
      expect(find.text('Výchozí'), findsAtLeastNWidgets(1));
      expect(find.text('⚡ Karbon'), findsOneWidget);

      // Verify quick buttons
      expect(find.text('+ km'), findsNWidgets(2));
    });

    testWidgets('renders empty state when no equipment exists', (tester) async {
      final profile = UserProfile(
        name: 'Empty Runner',
        createdAt: DateTime(2026, 1, 1),
        equipment: const [],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ProfileEquipmentSection(
              profile: profile,
              equipmentSnapshot: const EquipmentIntelligenceSnapshot.empty(),
              equipmentStats: const {},
              onReloadProfile: () {},
              onOpenGameShop: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Přidat první boty'), findsOneWidget);
    });
  });
}
