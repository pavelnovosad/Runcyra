import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/models/user_profile.dart';
import 'package:athletics_app/models/xp_transaction.dart';
import 'package:athletics_app/services/map_service.dart';
import 'package:athletics_app/services/nutrition/food_api_service.dart';
import 'package:athletics_app/services/offline/offline_mode_service.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';
import 'package:athletics_app/services/training/training_service.dart';
import 'package:athletics_app/services/xp_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('FoodApiService field projection & caching', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      FoodApiService.clearCache();
    });

    test('openFoodFactsFields projects all mapped keys', () {
      final fields = FoodApiService.openFoodFactsFields.split(',').toSet();
      for (final key in [
        '_id',
        'id',
        'code',
        'product_name',
        'brands',
        'generic_name',
        'ingredients_text',
        'categories_tags',
        'serving_quantity',
        'quantity',
        'serving_size',
        'nutriments',
      ]) {
        expect(fields, contains(key));
      }
    });

    test(
      'getFoodByBarcode sends fields param and serves repeat from cache',
      () async {
        final prefs = await SharedPreferences.getInstance();
        final requestedUrls = <Uri>[];
        final mockClient = MockClient((request) async {
          requestedUrls.add(request.url);
          return http.Response(
            jsonEncode({
              'status': 1,
              'product': {
                'code': '1234567890123',
                'product_name': 'Greek Yogurt',
                'brands': 'TestDairy',
                'nutriments': {
                  'energy-kcal_100g': 97,
                  'proteins_100g': 9,
                  'carbohydrates_100g': 4,
                  'fat_100g': 5,
                },
              },
            }),
            200,
          );
        });

        final prevOffline = OfflineModeService.instance.isOfflineMode;
        await OfflineModeService.instance.setOfflineMode(false);
        try {
          final api = FoodApiService(prefs, client: mockClient);
          final first = await api.getFoodByBarcode('1234567890123');
          expect(first, isNotNull);
          expect(first!.name, contains('Greek Yogurt'));
          expect(requestedUrls, hasLength(1));
          expect(
            requestedUrls.first.queryParameters['fields'],
            FoodApiService.openFoodFactsFields,
          );

          // Fresh instance should hit static shared cache without HTTP request.
          final api2 = FoodApiService(prefs, client: mockClient);
          final second = await api2.getFoodByBarcode('1234567890123');
          expect(second, isNotNull);
          expect(second!.id, first.id);
          expect(requestedUrls, hasLength(1));
        } finally {
          await OfflineModeService.instance.setOfflineMode(prevOffline);
        }
      },
    );
  });

  group('UserProfileService.applyXpBatch & XpService batch processing', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      SecureStorageService.instance.setMockInitialized(healthy: true);
    });

    test(
      'applyXpBatch deduplicates transactions and unlocks atomically',
      () async {
        final profileService = UserProfileService();
        await profileService.saveProfile(
          UserProfile(
            name: 'Batch Runner',
            createdAt: DateTime.utc(2026, 1, 1),
          ),
        );

        final now = DateTime.utc(2026, 12, 18, 10, 0);
        await profileService.applyXpBatch(
          transactions: [
            XpTransaction(
              id: 'tx_1',
              amount: 10,
              title: 'Workout 1',
              timestamp: now,
              type: XpTransactionType.workout,
            ),
            XpTransaction(
              id: 'tx_2',
              amount: 25,
              title: 'Bonus',
              timestamp: now,
              type: XpTransactionType.other,
            ),
            XpTransaction(
              id: 'tx_1',
              amount: 10,
              title: 'Duplicate Workout 1',
              timestamp: now,
              type: XpTransactionType.workout,
            ),
          ],
          unlockedChallenges: ['badge_a', 'badge_a', 'badge_b'],
        );

        final updated = await profileService.getProfile();
        expect(updated.totalXp, 35);
        expect(updated.xpHistory.map((t) => t.id).toList(), ['tx_2', 'tx_1']);
        expect(updated.unlockedChallenges, ['badge_a', 'badge_b']);
      },
    );

    test(
      'processNewWorkoutsBatch awards XP for all sessions in batch',
      () async {
        final profileService = UserProfileService();
        final trainingService = TrainingService();
        await profileService.saveProfile(
          UserProfile(
            name: 'Multi Runner',
            createdAt: DateTime.utc(2026, 1, 1),
          ),
        );

        final sessions = [
          TrainingSession(
            id: 's1',
            dateTime: DateTime.utc(2026, 12, 18, 7, 0),
            activityType: ActivityType.running,
            duration: const Duration(minutes: 30),
            distance: 5.0,
            perceivedExertion: 5,
            heartRateZone: 2,
            paceZone: 2,
          ),
          TrainingSession(
            id: 's2',
            dateTime: DateTime.utc(2026, 12, 18, 17, 0),
            activityType: ActivityType.running,
            duration: const Duration(minutes: 40),
            distance: 7.0,
            perceivedExertion: 6,
            heartRateZone: 3,
            paceZone: 3,
          ),
        ];

        final xpService = XpService(profileService, trainingService);
        await xpService.processNewWorkoutsBatch(
          sessions,
          allSessionsOverride: sessions,
        );

        final updated = await profileService.getProfile();
        final workoutTxCount = updated.xpHistory
            .where((t) => t.type == XpTransactionType.workout)
            .length;
        expect(workoutTxCount, 2);
        expect(updated.totalXp, greaterThanOrEqualTo(20));
      },
    );
  });

  group('MapService.upsertRouteFromSession', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      SecureStorageService.instance.setMockInitialized(healthy: true);
      MapService.clearCache();
    });

    test('inserts and updates single session route incrementally', () async {
      final mapService = MapService();
      final s1 = TrainingSession(
        id: 'route_s1',
        dateTime: DateTime.utc(2026, 12, 18, 8, 0),
        activityType: ActivityType.running,
        duration: const Duration(minutes: 25),
        distance: 5.0,
        perceivedExertion: 5,
        heartRateZone: 2,
        paceZone: 2,
        route: [
          LatLng(latitude: 50.08, longitude: 14.42),
          LatLng(latitude: 50.09, longitude: 14.43),
        ],
      );

      await mapService.upsertRouteFromSession(s1);
      var routes = await mapService.getAllRoutes();
      expect(routes, hasLength(1));
      expect(routes.first.points, hasLength(2));

      final s1Updated = s1.copyWith(
        route: [
          LatLng(latitude: 50.08, longitude: 14.42),
          LatLng(latitude: 50.09, longitude: 14.43),
          LatLng(latitude: 50.0801, longitude: 14.4201),
        ],
      );
      await mapService.upsertRouteFromSession(s1Updated);
      routes = await mapService.getAllRoutes();
      expect(routes, hasLength(1));
      expect(routes.first.points, hasLength(3));
      expect(routes.first.isClosedLoop, isTrue);
    });
  });
}
