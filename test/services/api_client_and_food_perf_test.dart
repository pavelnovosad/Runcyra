import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:athletics_app/services/api/api_client.dart';
import 'package:athletics_app/services/nutrition/food_api_service.dart';
import 'package:athletics_app/services/offline/offline_mode_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ApiClient shared pool', () {
    test('ApiClient.shared returns singleton instance', () {
      expect(identical(ApiClient.shared, ApiClient.shared), isTrue);
    });

    test('dispose on default ApiClient does not close shared client', () {
      final first = ApiClient();
      first.dispose();
      // Calling dispose again or using ApiClient.shared must not throw.
      expect(() => ApiClient.shared.dispose(), returnsNormally);
    });

    test('dispose on injected ApiClient closes only the injected client', () {
      var closed = false;
      final custom = _TrackingClient(() => closed = true);
      final client = ApiClient(client: custom);
      client.dispose();
      expect(closed, isTrue);
    });
  });

  group('FoodApiService optimizations', () {
    test('levenshteinDistance computes exact edit distances', () {
      expect(FoodApiService.levenshteinDistance('', ''), 0);
      expect(FoodApiService.levenshteinDistance('abc', ''), 3);
      expect(FoodApiService.levenshteinDistance('', 'xyz'), 3);
      expect(FoodApiService.levenshteinDistance('protein', 'protein'), 0);
      expect(FoodApiService.levenshteinDistance('creatin', 'creatine'), 1);
      expect(FoodApiService.levenshteinDistance('kitten', 'sitting'), 3);
      expect(FoodApiService.levenshteinDistance('banan', 'banana'), 1);
    });

    test('searchFoods fetches variants via injected pooled client', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final prevOffline = OfflineModeService.instance.isOfflineMode;
      await OfflineModeService.instance.setOfflineMode(false);
      try {
        final requestedUrls = <String>[];
        final mockClient = MockClient((request) async {
          requestedUrls.add(request.url.toString());
          return http.Response(
            jsonEncode({
              'products': [
                {
                  '_id': 'p1',
                  'product_name': 'Greek Yogurt Plain',
                  'brands': 'TestDairy',
                  'nutriments': {
                    'energy-kcal_100g': 59,
                    'proteins_100g': 10,
                    'carbohydrates_100g': 3.6,
                    'fat_100g': 0.4,
                  },
                },
                {
                  '_id': 'p2',
                  'product_name': 'Yogurt',
                  'brands': 'ExactBrand',
                  'nutriments': {
                    'energy-kcal_100g': 62,
                    'proteins_100g': 5,
                    'carbohydrates_100g': 4.5,
                    'fat_100g': 3,
                  },
                },
              ],
            }),
            200,
          );
        });

        final service = FoodApiService(prefs, client: mockClient);
        final results = await service.searchFoods('yogurt');
        expect(requestedUrls, isNotEmpty);
        expect(results.any((f) => f.name == 'Greek Yogurt Plain'), isTrue);
        // Repeat search should hit memoized SharedPreferences cache without extra HTTP calls
        final callsBeforeCache = requestedUrls.length;
        final cachedResults = await service.searchFoods('yogurt');
        expect(requestedUrls.length, callsBeforeCache);
        expect(cachedResults, isNotEmpty);
      } finally {
        await OfflineModeService.instance.setOfflineMode(prevOffline);
      }
    });
  });
}

class _TrackingClient extends http.BaseClient {
  final void Function() onClose;
  _TrackingClient(this.onClose);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    return http.StreamedResponse(const Stream.empty(), 200);
  }

  @override
  void close() {
    onClose();
  }
}
