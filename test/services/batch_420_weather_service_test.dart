import 'dart:async';
import 'dart:convert';
import 'package:athletics_app/services/offline/offline_mode_service.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';
import 'package:athletics_app/services/weather/weather_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

Position _fakePosition() => Position(
  latitude: 50.08,
  longitude: 14.43,
  timestamp: DateTime.now(),
  accuracy: 10,
  altitude: 200,
  altitudeAccuracy: 5,
  heading: 0,
  headingAccuracy: 1,
  speed: 0,
  speedAccuracy: 0,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    SecureStorageService.instance.setMockInitialized();
    await OfflineModeService.instance.init();
    WeatherService.instance.setMockWeatherData(null);
    WeatherService.instance.positionProviderOverride = null;
    WeatherService.instance.httpClientOverride = null;
  });

  tearDown(() {
    WeatherService.instance.positionProviderOverride = null;
    WeatherService.instance.httpClientOverride = null;
    WeatherService.instance.setMockWeatherData(null);
  });

  test(
    'concurrent getCurrentWeather calls share one GPS and HTTP cycle',
    () async {
      await OfflineModeService.instance.setOfflineMode(false);
      int positionCalls = 0;
      int httpCalls = 0;
      final gate = Completer<Position?>();

      WeatherService.instance.positionProviderOverride = () {
        positionCalls++;
        return gate.future;
      };
      WeatherService.instance.httpClientOverride = MockClient((req) async {
        httpCalls++;
        if (req.url.host.contains('air-quality')) {
          return http.Response(
            jsonEncode({
              'current': {'european_aqi': 27},
            }),
            200,
          );
        }
        return http.Response(
          jsonEncode({
            'current': {
              'temperature_2m': 16.5,
              'relative_humidity_2m': 55,
              'weather_code': 1,
              'wind_speed_10m': 9.2,
            },
          }),
          200,
        );
      });

      final f1 = WeatherService.instance.getCurrentWeather();
      final f2 = WeatherService.instance.getCurrentWeather();
      gate.complete(_fakePosition());

      final results = await Future.wait([f1, f2]);
      expect(positionCalls, 1);
      expect(httpCalls, 2); // 1 forecast + 1 aqi, NOT 4
      expect(results[0].isLive, isTrue);
      expect(results[0].temperature, 16.5);
      expect(results[1].aqi, 27);
    },
  );

  test(
    'sequential call after GPS failure reuses fallback backoff cache',
    () async {
      await OfflineModeService.instance.setOfflineMode(false);
      int positionCalls = 0;
      WeatherService.instance.positionProviderOverride = () async {
        positionCalls++;
        return null;
      };

      final first = await WeatherService.instance.getCurrentWeather();
      final second = await WeatherService.instance.getCurrentWeather();

      expect(positionCalls, 1);
      expect(first.isLive, isFalse);
      expect(identical(first, second), isTrue);
    },
  );

  test(
    'offline mode returns expired disk cache without double decode',
    () async {
      final expired = WeatherData(
        temperature: 11.2,
        windSpeed: 6.4,
        humidity: 72,
        weatherCode: 3,
        condition: 'Polooblačno',
        fetchedAt: DateTime.now().subtract(const Duration(hours: 2)),
        isLive: true,
        aqi: 38,
      );
      SharedPreferences.setMockInitialValues({
        'weather_data_cache': jsonEncode(expired.toJson()),
      });
      await OfflineModeService.instance.setOfflineMode(true);

      final result = await WeatherService.instance.getCurrentWeather();
      expect(result.temperature, 11.2);
      expect(result.aqi, 38);
    },
  );
}
