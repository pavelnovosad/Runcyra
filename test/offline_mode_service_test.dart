import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:athletics_app/services/offline/offline_mode_service.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';
import 'package:athletics_app/services/api/api_client.dart';
import 'package:athletics_app/services/weather/weather_service.dart';
import 'package:athletics_app/services/ai/ai_coach_intelligence_service.dart';
import 'package:athletics_app/services/ai/ai_recovery_coach_service.dart';
import 'package:athletics_app/services/nutrition/food_api_service.dart';
import 'package:athletics_app/services/meet_calendar_service.dart';
import 'package:athletics_app/services/news_service.dart';
import 'package:athletics_app/services/athletics_service.dart';
import 'package:athletics_app/models/neuro_biometrics.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    SecureStorageService.instance.setMockInitialized();
    await OfflineModeService.instance.init();
    await OfflineModeService.instance.setOfflineMode(true);
  });

  group('OfflineModeService Core Tests', () {
    test('Defaults to pure offline mode', () {
      expect(OfflineModeService.instance.isOfflineMode, isTrue);
      expect(OfflineModeService.instance.isOffline, isTrue);
      expect(OfflineModeService.instance.isOnline, isFalse);
    });

    test('Can toggle to online mode and back to offline mode', () async {
      final service = OfflineModeService.instance;
      bool notifiedValue = false;
      service.offlineModeNotifier.addListener(() {
        notifiedValue = service.offlineModeNotifier.value;
      });

      await service.setOfflineMode(false);
      expect(service.isOfflineMode, isFalse);
      expect(service.isOnline, isTrue);
      expect(notifiedValue, isFalse);

      await service.setOfflineMode(true);
      expect(service.isOfflineMode, isTrue);
      expect(service.isOffline, isTrue);
      expect(notifiedValue, isTrue);
    });

    test('Provides clear status title and descriptions', () async {
      final service = OfflineModeService.instance;
      await service.setOfflineMode(true);
      expect(service.statusTitle, contains('Offline'));
      expect(service.statusDescription, contains('100% offline'));

      await service.setOfflineMode(false);
      expect(service.statusTitle, contains('Online'));
      expect(service.statusDescription, contains('cloud services'));
      expect(service.statusDescription, isNot(contains('localhost')));
    });
  });

  group('Offline-First Services Verification', () {
    test(
      'ApiClient immediately rejects HTTP calls when in offline mode',
      () async {
        await OfflineModeService.instance.setOfflineMode(true);
        final client = ApiClient();

        expect(
          () => client.get('/test'),
          throwsA(
            isA<ApiException>().having(
              (e) => e.message,
              'message',
              contains('Offline mode active'),
            ),
          ),
        );

        expect(
          () => client.post('/test', body: {'data': 'value'}),
          throwsA(
            isA<ApiException>().having(
              (e) => e.message,
              'message',
              contains('Offline mode active'),
            ),
          ),
        );
      },
    );

    test(
      'WeatherService returns instant offline stadium climate model',
      () async {
        await OfflineModeService.instance.setOfflineMode(true);
        final weatherService = WeatherService.instance;
        final weather = await weatherService.getCurrentWeather();

        expect(weather, isNotNull);
        expect(weather.temperature, greaterThan(0));
        expect(weather.humidity, greaterThan(0));
        expect(weather.isLive, isFalse);
      },
    );

    test(
      'AiCoachIntelligenceService generates instant on-device feedback',
      () async {
        await OfflineModeService.instance.setOfflineMode(true);
        final aiCoach = AiCoachIntelligenceService.instance;

        final feedback = await aiCoach.generateWorkoutFeedback(
          athleteName: 'Pavel',
          activityType: '100m Sprint',
          distanceKm: 0.1,
          duration: const Duration(seconds: 11),
          perceivedExertion: 9,
          athleteFeedback: 'Vynikající reakce na startovní pistoli!',
        );

        expect(feedback, isNotEmpty);
        expect(feedback, contains('intenzitou'));
      },
    );

    test(
      'AiRecoveryCoachService computes instant on-device readiness heuristics',
      () async {
        await OfflineModeService.instance.setOfflineMode(true);
        final recoveryCoach = AiRecoveryCoachService.instance;

        final result = await recoveryCoach.analyzeMorningReadiness(
          athleteName: 'Pavel',
          sleepScore: 88,
          hrvStatus: 65,
          yesterdayStrain: 12.5,
          subjectiveFeeling: 'Cítím se skvěle a odpočatě',
          neuroData: NeuroBiometrics.initial(),
        );

        expect(result['strain_multiplier'], isNotNull);
        expect(result['coach_advice'], isNotNull);
        expect(result['coach_advice'], contains('biometriky'));
      },
    );

    test(
      'FoodApiService searches on-device database without network pings',
      () async {
        await OfflineModeService.instance.setOfflineMode(true);
        final prefs = await SharedPreferences.getInstance();
        final foodService = FoodApiService(prefs);

        final results = await foodService.searchFoods('banan');
        expect(results, isNotEmpty);
        expect(results.first.name.toLowerCase(), contains('banana'));
      },
    );

    test('MeetCalendarService returns calendar data offline', () async {
      await OfflineModeService.instance.setOfflineMode(true);
      const calendarService = MeetCalendarService();

      final meets = await calendarService.fetchMeets(DateTime.now());
      expect(meets, isNotEmpty);
    });

    test('NewsService returns curated Olympic & track news offline', () async {
      await OfflineModeService.instance.setOfflineMode(true);
      final newsService = NewsService();

      final news = await newsService.fetchAllNews();
      expect(news, isNotEmpty);
      expect(news.first.title, contains('World Athletics'));
    });

    test(
      'AthleticsService returns built-in benchmark top list offline',
      () async {
        await OfflineModeService.instance.setOfflineMode(true);
        final athleticsService = AthleticsService();

        final toplist = await athleticsService.getTopList(
          discipline: '100-metres',
          gender: 'men',
          year: '2026',
        );

        expect(toplist, isNotEmpty);
        expect(toplist.first.athleteName, equals('Usain Bolt'));
        expect(toplist.first.mark, equals('9.58'));
      },
    );
  });
}
