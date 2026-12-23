import 'dart:async';
import '../crash_reporting_service.dart';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../offline/offline_mode_service.dart';
import '../privacy/privacy_geofence_service.dart';

class WeatherData {
  const WeatherData({
    required this.temperature,
    required this.windSpeed,
    required this.humidity,
    required this.weatherCode,
    required this.condition,
    required this.fetchedAt,
    required this.isLive,
    this.aqi = 42, // Default healthy air quality index
  });

  final double temperature;
  final double windSpeed; // in km/h
  final int humidity; // in %
  final int weatherCode;
  final String condition;
  final DateTime fetchedAt;
  final bool isLive;
  final int aqi;

  factory WeatherData.fromJson(Map<String, dynamic> json) {
    return WeatherData(
      temperature: (json['temperature'] as num).toDouble(),
      windSpeed: (json['windSpeed'] as num).toDouble(),
      humidity: (json['humidity'] as num).toInt(),
      weatherCode: (json['weatherCode'] as num).toInt(),
      condition: json['condition'] as String? ?? 'Jasno',
      fetchedAt: DateTime.parse(
        json['fetchedAt'] as String? ?? DateTime.now().toIso8601String(),
      ),
      isLive: json['isLive'] as bool? ?? false,
      aqi: (json['aqi'] as num?)?.toInt() ?? 42,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'temperature': temperature,
      'windSpeed': windSpeed,
      'humidity': humidity,
      'weatherCode': weatherCode,
      'condition': condition,
      'fetchedAt': fetchedAt.toIso8601String(),
      'isLive': isLive,
      'aqi': aqi,
    };
  }

  bool get isExpired => DateTime.now().difference(fetchedAt).inMinutes >= 15;

  /// Vypočítá pacing delta v sekundách na kilometr na základě teploty, větru a vlhkosti.
  double calculatePacingDelta() {
    double delta = 0.0;

    // Vliv teploty (ideál je 10°C - 15°C)
    if (temperature > 20) {
      // Zpomalení o ~1.8s/km za každý stupeň nad 20°C
      delta += (temperature - 20) * 1.8;
    } else if (temperature < 5) {
      // Zpomalení v mrazu
      delta += (5 - temperature) * 1.2;
    }

    // Vliv větru (vítr nad 15 km/h zpomaluje)
    if (windSpeed > 15) {
      delta += (windSpeed - 15) * 0.6;
    }

    // Vliv vlhkosti při vysokých teplotách
    if (temperature > 22 && humidity > 70) {
      delta += (humidity - 70) * 0.15;
    }

    return delta;
  }

  /// Doporučený objem hydratace v ml/hodinu tréninku
  int getRecommendedHydrationMlPerHour() {
    int base = 500;

    // Zvýšení u vysokých teplot
    if (temperature > 18) {
      base += ((temperature - 18) * 22).round();
    }

    // Zvýšení při vysoké vlhkosti u tepla
    if (temperature > 20 && humidity > 60) {
      base += ((humidity - 60) * 4).round();
    }

    return base.clamp(400, 1200);
  }
}

class WeatherService {
  WeatherService._();
  static final WeatherService instance = WeatherService._();
  static final http.Client _sharedClient = http.Client();

  static const String _weatherCacheKey = 'weather_data_cache';
  static const Duration _fallbackBackoff = Duration(seconds: 60);
  WeatherData? _memoryCache;
  WeatherData? _fallbackCache;
  DateTime? _fallbackCachedAt;
  Future<WeatherData>? _inFlightFetch;

  @visibleForTesting
  Future<Position?> Function()? positionProviderOverride;

  @visibleForTesting
  http.Client? httpClientOverride;

  @visibleForTesting
  void setMockWeatherData(WeatherData? data) {
    _memoryCache = data;
    _fallbackCache = null;
    _fallbackCachedAt = null;
    _inFlightFetch = null;
  }

  /// Retrieves the current weather, checking geolocator permissions
  /// and querying the free, key-less Open-Meteo API.
  Future<WeatherData> getCurrentWeather() {
    // 1. Check memory cache first
    if (_memoryCache != null && !_memoryCache!.isExpired) {
      return Future<WeatherData>.value(_memoryCache!);
    }

    // 2. Coalesce concurrent cold/expired requests so GPS and HTTP run once.
    final inFlight = _inFlightFetch;
    if (inFlight != null) {
      return inFlight;
    }

    final future = _fetchCurrentWeather();
    _inFlightFetch = future;
    future.whenComplete(() {
      if (identical(_inFlightFetch, future)) {
        _inFlightFetch = null;
      }
    });
    return future;
  }

  Future<WeatherData> _fetchCurrentWeather() async {
    final prefs = await SharedPreferences.getInstance();
    WeatherData? expiredDiskData;

    // 3. Check disk cache (read and decode at most once).
    final cachedJson = prefs.getString(_weatherCacheKey);
    if (cachedJson != null) {
      try {
        final decoded = jsonDecode(cachedJson) as Map<String, dynamic>;
        final data = WeatherData.fromJson(decoded);
        if (!data.isExpired) {
          _memoryCache = data;
          _fallbackCache = null;
          _fallbackCachedAt = null;
          return data;
        }
        expiredDiskData = data;
      } catch (e, st) {
        unawaited(
          CrashReportingService.instance.recordError(
            e,
            st,
            reason: 'weather_cache_decode_error',
          ),
        );
      }
    }

    // If offline mode is active, immediately return cached or offline stadium climate model
    if (OfflineModeService.instance.isOfflineMode) {
      if (_memoryCache != null) return _memoryCache!;
      if (expiredDiskData != null) {
        _memoryCache = expiredDiskData;
        return expiredDiskData;
      }
      return _getOfflineFallback('Offline klimatický model stadionu.');
    }

    // Avoid repeated sequential GPS/HTTP timeout cycles after a recent failure.
    final fallbackCache = _fallbackCache;
    final fallbackCachedAt = _fallbackCachedAt;
    if (fallbackCache != null &&
        fallbackCachedAt != null &&
        DateTime.now().difference(fallbackCachedAt) < _fallbackBackoff) {
      return fallbackCache;
    }

    try {
      // 4. Request location permissions and get location
      final position = await _determinePosition();
      if (position == null) {
        return _recordFallback(
          'Nepodařilo se zaměřit GPS lokaci. Použit sezónní průměr.',
        );
      }

      // 5. Quantize coordinates (1 decimal inside privacy zones, 2 decimals outside)
      //    so Open-Meteo Forecast / Air Quality APIs never receive exact home GPS.
      await PrivacyGeofenceService.instance.init();
      final isInsidePrivacyZone = PrivacyGeofenceService.instance
          .isPointInsideAnyZone(position.latitude, position.longitude);
      final precision = isInsidePrivacyZone ? 1 : 2;
      final latStr = position.latitude.toStringAsFixed(precision);
      final lonStr = position.longitude.toStringAsFixed(precision);

      final forecastUrl = Uri.parse(
        'https://api.open-meteo.com/v1/forecast'
        '?latitude=$latStr'
        '&longitude=$lonStr'
        '&current=temperature_2m,relative_humidity_2m,weather_code,wind_speed_10m',
      );

      final aqiUrl = Uri.parse(
        'https://air-quality-api.open-meteo.com/v1/air-quality'
        '?latitude=$latStr'
        '&longitude=$lonStr'
        '&current=european_aqi',
      );

      final client = httpClientOverride ?? _sharedClient;
      final responses = await Future.wait([
        client.get(forecastUrl).timeout(const Duration(seconds: 4)),
        client.get(aqiUrl).timeout(const Duration(seconds: 4)),
      ]);

      final forecastRes = responses[0];
      final aqiRes = responses[1];

      if (forecastRes.statusCode != 200) {
        return _recordFallback(
          'Chyba spojení se serverem počasí. Použit offline model.',
        );
      }

      final data = jsonDecode(forecastRes.body) as Map<String, dynamic>;
      final current = data['current'] as Map<String, dynamic>?;
      if (current == null) {
        return _recordFallback('Neplatná data ze serveru počasí.');
      }

      final double temp = (current['temperature_2m'] as num).toDouble();
      final double wind = (current['wind_speed_10m'] as num).toDouble();
      final int hum = (current['relative_humidity_2m'] as num).toInt();
      final int code = (current['weather_code'] as num).toInt();
      final String cond = _interpretWeatherCode(code);

      // Extract AQI if available, otherwise default to 42
      int fetchedAqi = 42;
      if (aqiRes.statusCode == 200) {
        try {
          final aqiData = jsonDecode(aqiRes.body) as Map<String, dynamic>;
          final aqiCurrent = aqiData['current'] as Map<String, dynamic>?;
          if (aqiCurrent != null && aqiCurrent['european_aqi'] != null) {
            fetchedAqi = (aqiCurrent['european_aqi'] as num).toInt();
          }
        } catch (e, st) {
          unawaited(
            CrashReportingService.instance.recordError(
              e,
              st,
              reason: 'weather_aqi_decode_error',
            ),
          );
        }
      }

      final weather = WeatherData(
        temperature: temp,
        windSpeed: wind,
        humidity: hum,
        weatherCode: code,
        condition: cond,
        fetchedAt: DateTime.now(),
        isLive: true,
        aqi: fetchedAqi,
      );

      // Save to cache and clear any prior negative fallback cache.
      _memoryCache = weather;
      _fallbackCache = null;
      _fallbackCachedAt = null;
      await prefs.setString(_weatherCacheKey, jsonEncode(weather.toJson()));
      return weather;
    } catch (e, st) {
      unawaited(
        CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'weather_fetch_error',
        ),
      );
      return _recordFallback('Offline režim. Použit klimatický odhad.');
    }
  }

  WeatherData _recordFallback(String debugMsg) {
    final fallback = _getOfflineFallback(debugMsg);
    _fallbackCache = fallback;
    _fallbackCachedAt = DateTime.now();
    return fallback;
  }

  Future<Position?> _determinePosition() async {
    final override = positionProviderOverride;
    if (override != null) {
      return override();
    }
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) return null;

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          return null;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        return null;
      }

      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          timeLimit: Duration(seconds: 4),
        ),
      );
    } catch (_) {
      return null;
    }
  }

  WeatherData _getOfflineFallback(String debugMsg) {
    // Keep diagnostics out of the user-facing condition string — log instead.
    debugPrint('WeatherService offline fallback: $debugMsg');
    final now = DateTime.now();
    final month = now.month;

    // Realistic offline weather defaults based on the season of Central Europe
    final double temp = switch (month) {
      12 || 1 || 2 => 1.5,
      6 || 7 || 8 => 22.8,
      3 || 4 || 5 => 12.5,
      _ => 8.2,
    };

    // Realistic offline AQI based on season (slightly higher in winter due to heating/smog)
    final int seasonalAqi = switch (month) {
      12 || 1 || 2 => 65,
      6 || 7 || 8 => 32,
      _ => 45,
    };

    final weather = WeatherData(
      temperature: temp,
      windSpeed: 12.0,
      humidity: 65,
      weatherCode: 3, // Partly cloudy
      condition: 'Polooblačno',
      fetchedAt: now,
      isLive: false,
      aqi: seasonalAqi,
    );

    return weather;
  }

  String _interpretWeatherCode(int code) {
    // Standard WMO weather interpretation codes
    if (code == 0) return 'Jasno';
    if (code == 1 || code == 2) return 'Skoro jasno';
    if (code == 3) return 'Polooblačno';
    if (code >= 45 && code <= 48) return 'Mlha';
    if (code >= 51 && code <= 55) return 'Mholení';
    if (code >= 61 && code <= 65) return 'Déšť';
    if (code >= 71 && code <= 77) return 'Sněžení';
    if (code >= 80 && code <= 82) return 'Přeháňky';
    if (code >= 95 && code <= 99) return 'Bouřka';
    return 'Oblačno';
  }
}
