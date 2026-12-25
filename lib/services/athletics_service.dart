import 'crash_reporting_service.dart';
import 'dart:async';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';
import '../models/athlete.dart';
import '../models/top_list_entry.dart';
import 'wa_scraper.dart';
import 'app_refresh_service.dart';
import 'offline/offline_mode_service.dart';

/// Service for loading and syncing athletics data
class AthleticsService {
  static const String _kLastSyncKey = 'wa_toplist_last_sync';
  static const String _kTopListPrefix = 'wa_toplist_';
  static final Map<String, List<TopListEntry>> _topListCache =
      <String, List<TopListEntry>>{};
  static String? _lastSyncCache;
  static final Set<String> _activeBgScrapes = <String>{};
  static final Map<String, Future<List<TopListEntry>>> _inFlightLiveScrapes =
      <String, Future<List<TopListEntry>>>{};

  final WorldAthleticsScraper _scraper = WorldAthleticsScraper();

  Future<SharedPreferences> _prefs() {
    return SharedPreferences.getInstance();
  }

  /// Get all continents
  static List<String> getContinents() {
    return [
      'Africa',
      'Asia',
      'Europe',
      'North America',
      'Oceania',
      'South America',
    ];
  }

  /// Get countries by continent
  static List<String> getCountriesByContinent(String continent) {
    final Map<String, List<String>> countriesByContinent = {
      'Africa': ['ETH', 'KEN', 'NGR', 'RSA', 'UGA', 'MAR', 'ALG', 'BOT', 'CIV'],
      'Asia': ['CHN', 'JPN', 'IND', 'QAT', 'BRN', 'KOR', 'UZB', 'KAZ', 'THA'],
      'Europe': [
        'GBR',
        'GER',
        'FRA',
        'ITA',
        'ESP',
        'NED',
        'NOR',
        'SWE',
        'POL',
        'CZE',
        'SUI',
      ],
      'North America': ['USA', 'JAM', 'CAN', 'BAH', 'CUB', 'TTO', 'GRN', 'MEX'],
      'Oceania': ['AUS', 'NZL', 'FIJ'],
      'South America': ['BRA', 'COL', 'VEN', 'ECU', 'PER', 'ARG', 'CHI'],
    };

    return countriesByContinent[continent] ?? [];
  }

  /// Get all disciplines
  static List<String> getAllDisciplines() {
    return WorldAthleticsScraper.disciplineMapping.keys.toList();
  }

  /// Checks if a sync is needed and performs it for the given filters.
  /// This implements a cache-first non-blocking background update strategy.
  Future<List<TopListEntry>> getTopList({
    required String discipline,
    required String gender,
    required String year,
    String ageCategory = 'senior',
    String environment = 'outdoor',
    bool forceRefresh = false,
  }) async {
    final prefs = await _prefs();
    final cacheKey =
        '$_kTopListPrefix${discipline}_${gender}_${year}_${ageCategory}_$environment';

    // Check last sync date
    final lastSyncStr = _lastSyncCache ?? prefs.getString(_kLastSyncKey);
    final now = DateTime.now();
    bool isStale = true;

    if (lastSyncStr != null) {
      final lastSync = DateTime.tryParse(lastSyncStr);
      // If it's the same day, we consider it fresh unless forceRefresh is true
      if (lastSync != null &&
          lastSync.year == now.year &&
          lastSync.month == now.month &&
          lastSync.day == now.day) {
        isStale = false;
      }
    }

    // Always try to load from memory cache first
    List<TopListEntry>? cachedEntries = _topListCache[cacheKey];

    // If not in memory, try to load from SharedPreferences
    if (cachedEntries == null) {
      final cachedData = prefs.getString(cacheKey);
      if (cachedData != null) {
        try {
          final List<dynamic> jsonList = jsonDecode(cachedData);
          final entries = jsonList
              .map((j) => TopListEntry.fromJson(j))
              .toList();
          _topListCache[cacheKey] = List<TopListEntry>.from(
            entries,
            growable: false,
          );
          cachedEntries = entries;
        } catch (e, st) {
          unawaited(
            CrashReportingService.instance.recordError(
              e,
              st,
              reason: 'athletics_service_error',
            ),
          );
        }
      }
    }

    // In offline mode, return cache or built-in historical benchmarks immediately
    if (OfflineModeService.instance.isOfflineMode) {
      if (cachedEntries != null && cachedEntries.isNotEmpty) {
        return List<TopListEntry>.from(cachedEntries, growable: false);
      }
      final offlineEntries = _generateOfflineTopList(
        discipline: discipline,
        gender: gender,
        year: year,
      );
      _topListCache[cacheKey] = offlineEntries;
      return offlineEntries;
    }

    // If cache is fresh and we don't forceRefresh, return it instantly
    if (cachedEntries != null && !isStale && !forceRefresh) {
      return List<TopListEntry>.from(cachedEntries, growable: false);
    }

    // If we have cached entries but they are stale or forceRefresh is true,
    // trigger a live scrape asynchronously in the background and return cache INSTANTLY!
    if (cachedEntries != null) {
      unawaited(
        _bgScrapeAndUpdateCache(
          discipline: discipline,
          gender: gender,
          year: year,
          ageCategory: ageCategory,
          environment: environment,
          cacheKey: cacheKey,
        ),
      );
      return List<TopListEntry>.from(cachedEntries, growable: false);
    }

    // If we have absolutely NO cached entries, we must perform a blocking live scrape
    final live = await _liveScrape(
      discipline: discipline,
      gender: gender,
      year: year,
      ageCategory: ageCategory,
      environment: environment,
      cacheKey: cacheKey,
    );
    if (live.isNotEmpty) return live;
    return _generateOfflineTopList(
      discipline: discipline,
      gender: gender,
      year: year,
    );
  }

  /// Performs a blocking live scrape when no cache is available.
  Future<List<TopListEntry>> _liveScrape({
    required String discipline,
    required String gender,
    required String year,
    required String ageCategory,
    required String environment,
    required String cacheKey,
  }) {
    final existing = _inFlightLiveScrapes[cacheKey];
    if (existing != null) return existing;
    final future =
        _runLiveScrape(
          discipline: discipline,
          gender: gender,
          year: year,
          ageCategory: ageCategory,
          environment: environment,
          cacheKey: cacheKey,
        ).whenComplete(() {
          _inFlightLiveScrapes.remove(cacheKey);
        });
    _inFlightLiveScrapes[cacheKey] = future;
    return future;
  }

  Future<List<TopListEntry>> _runLiveScrape({
    required String discipline,
    required String gender,
    required String year,
    required String ageCategory,
    required String environment,
    required String cacheKey,
  }) async {
    final prefs = await _prefs();
    final now = DateTime.now();

    final entries = await _scraper.fetchTopList(
      discipline: discipline,
      gender: gender,
      year: year,
      ageCategory: ageCategory,
      environment: environment,
    );

    if (entries.isNotEmpty) {
      _topListCache[cacheKey] = List<TopListEntry>.from(
        entries,
        growable: false,
      );
      _lastSyncCache = now.toIso8601String();
      await prefs.setString(
        cacheKey,
        jsonEncode(entries.map((e) => e.toJson()).toList()),
      );
      await prefs.setString(_kLastSyncKey, now.toIso8601String());
    }
    return entries;
  }

  /// Runs the scraper in the background, updates local cache, and triggers a UI update.
  Future<void> _bgScrapeAndUpdateCache({
    required String discipline,
    required String gender,
    required String year,
    required String ageCategory,
    required String environment,
    required String cacheKey,
  }) async {
    if (_activeBgScrapes.contains(cacheKey)) return;
    _activeBgScrapes.add(cacheKey);

    try {
      final entries = await _scraper.fetchTopList(
        discipline: discipline,
        gender: gender,
        year: year,
        ageCategory: ageCategory,
        environment: environment,
      );

      if (entries.isNotEmpty) {
        final prefs = await _prefs();
        final now = DateTime.now();

        _topListCache[cacheKey] = List<TopListEntry>.from(
          entries,
          growable: false,
        );
        _lastSyncCache = now.toIso8601String();

        await prefs.setString(
          cacheKey,
          jsonEncode(entries.map((e) => e.toJson()).toList()),
        );
        await prefs.setString(_kLastSyncKey, now.toIso8601String());

        // Notify UI to refresh and draw the newly scraped records!
        AppRefreshService.instance.bump(
          domains: const {RefreshDomain.athletics},
        );
      }
    } catch (_) {
      // Failures in the background should be completely silent to keep app smooth
    } finally {
      _activeBgScrapes.remove(cacheKey);
    }
  }

  /// Get formatted sync status
  Future<String> getLastSyncInfo() async {
    final prefs = await _prefs();
    final lastSyncStr = _lastSyncCache ?? prefs.getString(_kLastSyncKey);
    if (lastSyncStr == null) return 'Never synced';

    final lastSync = DateTime.parse(lastSyncStr);
    final format = DateFormat('d. MMMM yyyy HH:mm');
    return 'Last updated: ${format.format(lastSync)}';
  }

  /// Legacy method for sample athletes (if needed by other UI)
  static List<Athlete> getSampleAthletes() {
    return [
      Athlete(
        id: '1',
        name: 'Usain Bolt',
        country: 'Jamaica',
        continent: 'North America',
        disciplines: ['100m', '200m'],
        age: 37,
        gender: Gender.male,
        personalRecords: {'100m': '9.58', '200m': '19.19'},
      ),
    ];
  }

  static List<TopListEntry> _generateOfflineTopList({
    required String discipline,
    required String gender,
    required String year,
  }) {
    final isMen = gender == 'men' || gender == 'male';
    return [
      TopListEntry(
        rank: 1,
        mark: discipline.contains('100')
            ? (isMen ? '9.58' : '10.49')
            : discipline.contains('200')
            ? (isMen ? '19.19' : '21.34')
            : discipline.contains('400')
            ? (isMen ? '43.03' : '47.60')
            : discipline.contains('pole')
            ? (isMen ? '6.26m' : '5.06m')
            : discipline.contains('long')
            ? (isMen ? '8.95m' : '7.52m')
            : 'WR',
        wind: '+0.9',
        athleteName: isMen
            ? (discipline.contains('pole') ? 'Armand Duplantis' : 'Usain Bolt')
            : 'Florence Griffith-Joyner',
        athleteId: isMen ? 'wa_bolt_958' : 'wa_flojo_1049',
        countryCode: isMen
            ? (discipline.contains('pole') ? 'SWE' : 'JAM')
            : 'USA',
        dob: DateTime(1986, 8, 21),
        venue: 'Berlin Olympic Stadium',
        date: DateTime(2009, 8, 16),
        discipline: discipline,
        ageCategory: 'senior',
        environment: 'outdoor',
        year: year,
      ),
      TopListEntry(
        rank: 2,
        mark: discipline.contains('100')
            ? (isMen ? '9.69' : '10.54')
            : discipline.contains('200')
            ? (isMen ? '19.26' : '21.53')
            : discipline.contains('400')
            ? (isMen ? '43.18' : '48.14')
            : discipline.contains('pole')
            ? (isMen ? '6.16m' : '5.01m')
            : discipline.contains('long')
            ? (isMen ? '8.90m' : '7.48m')
            : 'OR',
        wind: '+0.1',
        athleteName: isMen
            ? (discipline.contains('pole') ? 'Renaud Lavillenie' : 'Tyson Gay')
            : 'Elaine Thompson-Herah',
        athleteId: isMen ? 'wa_gay_969' : 'wa_elaine_1054',
        countryCode: isMen
            ? (discipline.contains('pole') ? 'FRA' : 'USA')
            : 'JAM',
        dob: DateTime(1982, 8, 9),
        venue: 'Shanghai',
        date: DateTime(2009, 9, 20),
        discipline: discipline,
        ageCategory: 'senior',
        environment: 'outdoor',
        year: year,
      ),
    ];
  }
}
