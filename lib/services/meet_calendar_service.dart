import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/meet_data.dart';
import 'api/api_client.dart';
import 'offline/offline_mode_service.dart';

class MeetCalendarService {
  static const String _kAlertsKey = 'athletics_meet_alerts_v1';
  static const String _kMeetsCacheKey = 'athletics_meets_cache_v1';
  static const String _kMeetsCacheTimestamp = 'athletics_meets_cache_ts';
  static const int _cacheTtlMinutes = 60; // 1 hour cache TTL
  static ApiClient? _apiClientInstance;
  static List<MeetData>? _memoryCache;
  static String? _memoryCacheDayKey;
  static int? _memoryCacheAtMs;
  static Future<List<MeetData>>? _inFlightFetch;
  static int _cacheEpoch = 0;

  const MeetCalendarService();

  static void clearCache() {
    _cacheEpoch++;
    _memoryCache = null;
    _memoryCacheDayKey = null;
    _memoryCacheAtMs = null;
    _inFlightFetch = null;
  }

  static String _dayKey(DateTime dt) =>
      '${dt.year.toString().padLeft(4, '0')}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';

  ApiClient get _apiClient => _apiClientInstance ??= ApiClient.shared;

  @visibleForTesting
  static set mockApiClient(ApiClient? client) => _apiClientInstance = client;

  /// Fetch meets dynamically from the remote API (honoring the 60-minute cache
  /// even when online), falling back to cached data and local mock data.
  Future<List<MeetData>> fetchMeets(
    DateTime now, {
    bool forceRefresh = false,
  }) async {
    final dayKey = _dayKey(now);
    final nowMs = DateTime.now().millisecondsSinceEpoch;

    if (!forceRefresh) {
      if (_memoryCache != null &&
          _memoryCacheDayKey == dayKey &&
          _memoryCacheAtMs != null &&
          (nowMs - _memoryCacheAtMs!) <= _cacheTtlMinutes * 60 * 1000) {
        return _memoryCache!;
      }
      final cached = await _loadCachedMeets(expectedDayKey: dayKey);
      if (cached != null) {
        return cached;
      }
    }

    if (OfflineModeService.instance.isOfflineMode) {
      final cached = await _loadCachedMeets();
      return cached ?? getMeets(now);
    }

    final existing = _inFlightFetch;
    if (!forceRefresh && existing != null) {
      return existing;
    }

    final epoch = _cacheEpoch;
    final future = _fetchMeetsFromNetwork(now, dayKey: dayKey, epoch: epoch);
    _inFlightFetch = future;
    try {
      return await future;
    } finally {
      if (identical(_inFlightFetch, future)) {
        _inFlightFetch = null;
      }
    }
  }

  Future<List<MeetData>> _fetchMeetsFromNetwork(
    DateTime now, {
    required String dayKey,
    required int epoch,
  }) async {
    try {
      final response = await _apiClient.get(
        '/api/v1/meets',
        queryParams: {'date': now.toIso8601String()},
        requiresAuth: false,
      );

      if (response is List) {
        final meets = response
            .map((item) => MeetData.fromJson(item as Map<String, dynamic>))
            .toList();
        if (epoch == _cacheEpoch) {
          _memoryCache = meets;
          _memoryCacheDayKey = dayKey;
          _memoryCacheAtMs = DateTime.now().millisecondsSinceEpoch;
          // Cache the successful response off the UI isolate
          await _cacheMeets(response, dayKey: dayKey, expectedEpoch: epoch);
        }
        return meets;
      }
      throw Exception('Invalid remote meet response: $response');
    } catch (e) {
      debugPrint('[MeetCalendarService] API error: $e — trying cache');
      // Try cached data before falling back to mock
      final cached = await _loadCachedMeets();
      if (cached != null) {
        debugPrint(
          '[MeetCalendarService] Using cached data (${cached.length} meets)',
        );
        return cached;
      }
      // Final fallback: local mock data
      return getMeets(now);
    }
  }

  /// Cache API response to SharedPreferences.
  Future<void> _cacheMeets(
    List<dynamic> responseData, {
    String? dayKey,
    int? expectedEpoch,
  }) async {
    final epoch = expectedEpoch ?? _cacheEpoch;
    try {
      final prefs = await _prefs();
      if (epoch != _cacheEpoch) return;
      final encoded = await compute(jsonEncode, responseData);
      if (epoch != _cacheEpoch) return;
      await prefs.setString(_kMeetsCacheKey, encoded);
      if (epoch != _cacheEpoch) return;
      final ts = DateTime.now().millisecondsSinceEpoch;
      await prefs.setInt(_kMeetsCacheTimestamp, ts);
      if (dayKey != null && epoch == _cacheEpoch) {
        await prefs.setString('${_kMeetsCacheKey}_day', dayKey);
      }
    } catch (e) {
      debugPrint('[MeetCalendarService] Cache write error: $e');
    }
  }

  /// Load cached meets if they exist and are within TTL.
  Future<List<MeetData>?> _loadCachedMeets({String? expectedDayKey}) async {
    try {
      final epoch = _cacheEpoch;
      final prefs = await _prefs();
      final raw = prefs.getString(_kMeetsCacheKey);
      final ts = prefs.getInt(_kMeetsCacheTimestamp);
      if (raw == null || ts == null) return null;

      if (expectedDayKey != null) {
        final storedDay = prefs.getString('${_kMeetsCacheKey}_day');
        if (storedDay != null && storedDay != expectedDayKey) {
          return null;
        }
      }

      // Check TTL
      final cacheAge = DateTime.now().millisecondsSinceEpoch - ts;
      if (cacheAge > _cacheTtlMinutes * 60 * 1000) {
        debugPrint('[MeetCalendarService] Cache expired');
        return null;
      }

      final List<dynamic> data = jsonDecode(raw) as List<dynamic>;
      final meets = data
          .map((item) => MeetData.fromJson(item as Map<String, dynamic>))
          .toList();
      if (epoch == _cacheEpoch) {
        _memoryCache = meets;
        _memoryCacheDayKey = expectedDayKey ?? _dayKey(DateTime.now());
        _memoryCacheAtMs = ts;
      }
      return meets;
    } catch (e) {
      debugPrint('[MeetCalendarService] Cache read error: $e');
      return null;
    }
  }

  Future<SharedPreferences> _prefs() {
    return SharedPreferences.getInstance();
  }

  /// Load set alerts from SharedPreferences
  Future<List<String>> getAlerts() async {
    final prefs = await _prefs();
    return prefs.getStringList(_kAlertsKey) ?? <String>[];
  }

  /// Toggle reminder alert for a meet
  Future<bool> toggleAlert(String meetId) async {
    final prefs = await _prefs();
    final currentAlerts = prefs.getStringList(_kAlertsKey) ?? <String>[];
    final isSet = currentAlerts.contains(meetId);
    if (isSet) {
      currentAlerts.remove(meetId);
    } else {
      currentAlerts.add(meetId);
    }
    await prefs.setStringList(_kAlertsKey, currentAlerts);
    return !isSet; // Returns new alert state (true if now set, false if removed)
  }

  /// Check if a meet has an alert set
  Future<bool> hasAlert(String meetId) async {
    final alerts = await getAlerts();
    return alerts.contains(meetId);
  }

  /// Clear all alerts
  Future<void> clearAlerts() async {
    final prefs = await _prefs();
    await prefs.remove(_kAlertsKey);
  }

  /// Get list of meets resolved relative to a pivot date [now]
  List<MeetData> getMeets(DateTime now) {
    final startOfToday = DateTime(now.year, now.month, now.day);

    return [
      MeetData(
        id: 'meet_czech_championships',
        name: 'Czech National Championships',
        venue: 'Tábor Arena',
        countryCode: 'CZE',
        date: startOfToday.subtract(const Duration(days: 15)),
        tier: MeetTier.nationalChampionship,
        events: const [
          '100m',
          '400m',
          '1500m',
          'Long Jump',
          'Javelin Throw',
          'Decathlon',
        ],
        schedule: const {
          '100m': '15:30',
          '400m': '16:15',
          '1500m': '17:00',
          'Long Jump': '14:45',
          'Javelin Throw': '15:00',
          'Decathlon': '09:30',
        },
        weather: 'Cloudy, 19°C, Wind: 1.8 m/s',
        results: const {
          '100m': [
            MeetResultEntry(
              rank: 1,
              athleteName: 'Jan Veleba',
              mark: '10.28',
              countryCode: 'CZE',
            ),
            MeetResultEntry(
              rank: 2,
              athleteName: 'Zdeněk Stromšík',
              mark: '10.36',
              countryCode: 'CZE',
            ),
            MeetResultEntry(
              rank: 3,
              athleteName: 'Dominik Záleský',
              mark: '10.42',
              countryCode: 'CZE',
            ),
          ],
          'Javelin Throw': [
            MeetResultEntry(
              rank: 1,
              athleteName: 'Jakub Vadlejch',
              mark: '86.15m',
              countryCode: 'CZE',
            ),
            MeetResultEntry(
              rank: 2,
              athleteName: 'Jaroslav Jílek',
              mark: '78.42m',
              countryCode: 'CZE',
            ),
            MeetResultEntry(
              rank: 3,
              athleteName: 'Martin Konečný',
              mark: '74.12m',
              countryCode: 'CZE',
            ),
          ],
          'Long Jump': [
            MeetResultEntry(
              rank: 1,
              athleteName: 'Radek Juška',
              mark: '8.12m',
              countryCode: 'CZE',
            ),
            MeetResultEntry(
              rank: 2,
              athleteName: 'Petr Meindlschmid',
              mark: '7.92m',
              countryCode: 'CZE',
            ),
            MeetResultEntry(
              rank: 3,
              athleteName: 'Jakub Bystroň',
              mark: '7.65m',
              countryCode: 'CZE',
            ),
          ],
        },
      ),
      MeetData(
        id: 'meet_ostrava_golden_spike',
        name: 'Zlatá Tretra Ostrava',
        venue: 'Městský Stadion Vítkovice',
        countryCode: 'CZE',
        date: startOfToday.subtract(const Duration(days: 4)),
        tier: MeetTier.continentalTourGold,
        events: const [
          '100m',
          '800m',
          '1500m',
          'Pole Vault',
          'Long Jump',
          'Javelin Throw',
        ],
        schedule: const {
          '100m': '18:15',
          '800m': '19:00',
          '1500m': '19:30',
          'Pole Vault': '17:00',
          'Long Jump': '17:30',
          'Javelin Throw': '18:30',
        },
        weather: 'Sunny, 24°C, Wind: 0.5 m/s',
        results: const {
          '100m': [
            MeetResultEntry(
              rank: 1,
              athleteName: 'Akani Simbine',
              mark: '9.93',
              countryCode: 'RSA',
            ),
            MeetResultEntry(
              rank: 2,
              athleteName: 'Ferdinand Omanyala',
              mark: '9.98',
              countryCode: 'KEN',
            ),
            MeetResultEntry(
              rank: 3,
              athleteName: 'Zdeněk Stromšík',
              mark: '10.25',
              countryCode: 'CZE',
            ),
          ],
          'Javelin Throw': [
            MeetResultEntry(
              rank: 1,
              athleteName: 'Jakub Vadlejch',
              mark: '88.36m',
              countryCode: 'CZE',
            ),
            MeetResultEntry(
              rank: 2,
              athleteName: 'Neeraj Chopra',
              mark: '87.82m',
              countryCode: 'IND',
            ),
            MeetResultEntry(
              rank: 3,
              athleteName: 'Julian Weber',
              mark: '86.42m',
              countryCode: 'GER',
            ),
          ],
        },
      ),
      MeetData(
        id: 'meet_prague_odlozil',
        name: 'Memorial Josefa Odložila',
        venue: 'Juliška Stadium, Prague',
        countryCode: 'CZE',
        date: startOfToday, // Live today!
        tier: MeetTier.regional,
        events: const ['100m', '400m', '1500m', 'Long Jump', 'Javelin Throw'],
        schedule: const {
          '100m': '19:30',
          '400m': '19:55',
          '1500m': '20:15',
          'Long Jump': '18:45',
          'Javelin Throw': '19:00',
        },
        weather: 'Clear dusk, 21°C, Wind: 1.1 m/s',
        results: const {
          '100m': [
            MeetResultEntry(
              rank: 1,
              athleteName: 'Dominik Záleský',
              mark: '10.31',
              countryCode: 'CZE',
            ),
            MeetResultEntry(
              rank: 2,
              athleteName: 'Zdeněk Stromšík',
              mark: '10.34',
              countryCode: 'CZE',
            ),
            MeetResultEntry(
              rank: 3,
              athleteName: 'Jan Veleba',
              mark: '10.39',
              countryCode: 'CZE',
            ),
          ],
        },
      ),
      MeetData(
        id: 'meet_monaco_herculis',
        name: 'Monaco Herculis',
        venue: 'Stade Louis II',
        countryCode: 'MON',
        date: startOfToday.add(const Duration(days: 5)), // Upcoming
        tier: MeetTier.diamondLeague,
        events: const [
          '100m',
          '400m',
          '800m',
          '1500m',
          'High Jump',
          'Triple Jump',
          'Javelin Throw',
        ],
        schedule: const {
          '100m': '20:15',
          '400m': '20:30',
          '800m': '20:45',
          '1500m': '21:05',
          'High Jump': '19:30',
          'Triple Jump': '19:40',
          'Javelin Throw': '19:45',
        },
        weather: 'Warm coastal night, 26°C, Wind: 0.2 m/s',
      ),
      MeetData(
        id: 'meet_london_gp',
        name: 'London Grand Prix',
        venue: 'London Stadium',
        countryCode: 'GBR',
        date: startOfToday.add(const Duration(days: 12)), // Upcoming
        tier: MeetTier.diamondLeague,
        events: const [
          '100m',
          '200m',
          '400m',
          '800m',
          'Pole Vault',
          'Long Jump',
          'Shot Put',
        ],
        schedule: const {
          '100m': '15:10',
          '200m': '16:05',
          '400m': '15:40',
          '800m': '16:35',
          'Pole Vault': '14:00',
          'Long Jump': '14:15',
          'Shot Put': '14:30',
        },
        weather: 'Partly Cloudy, 18°C, Wind: 2.5 m/s',
      ),
      MeetData(
        id: 'meet_zurich_weltklasse',
        name: 'Weltklasse Zürich',
        venue: 'Letzigrund Stadium',
        countryCode: 'SUI',
        date: startOfToday.add(const Duration(days: 25)), // Upcoming
        tier: MeetTier.diamondLeague,
        events: const [
          '100m',
          '400m',
          '1500m',
          '3000m Steeplechase',
          'Long Jump',
          'Pole Vault',
          'Javelin Throw',
        ],
        schedule: const {
          '100m': '20:05',
          '400m': '20:25',
          '1500m': '21:15',
          '3000m Steeplechase': '20:40',
          'Long Jump': '19:00',
          'Pole Vault': '18:30',
          'Javelin Throw': '19:45',
        },
        weather: 'Clear evening, 20°C, Wind: 0.8 m/s',
      ),
      MeetData(
        id: 'meet_brussels_memorial',
        name: 'Memorial Van Damme (DL Final)',
        venue: 'King Baudouin Stadium, Brussels',
        countryCode: 'BEL',
        date: startOfToday.add(const Duration(days: 40)), // Upcoming
        tier: MeetTier.diamondLeague,
        events: const [
          '100m',
          '200m',
          '400m',
          '800m',
          '1500m',
          'High Jump',
          'Triple Jump',
          'Long Jump',
          'Javelin Throw',
        ],
        schedule: const {
          '100m': '20:45',
          '200m': '21:25',
          '400m': '20:15',
          '800m': '20:30',
          '1500m': '21:05',
          'High Jump': '19:00',
          'Triple Jump': '19:15',
          'Long Jump': '19:30',
          'Javelin Throw': '19:45',
        },
        weather: 'Mild evening, 17°C, Wind: 1.2 m/s',
      ),
    ];
  }
}
