import 'dart:async';
import 'crash_reporting_service.dart';
import 'dart:isolate';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:html/parser.dart' as parser;
import 'package:html/dom.dart';
import '../models/top_list_entry.dart';
import 'package:intl/intl.dart';

class WorldAthleticsScraper {
  static const String baseUrl = 'https://worldathletics.org/records/toplists';
  static final http.Client _httpClient = http.Client();
  static const Duration _requestTimeout = Duration(seconds: 10);

  /// Maps internal discipline names to World Athletics URL slugs
  static const Map<String, String> disciplineMapping = {
    '100m': 'sprints/100-metres',
    '200m': 'sprints/200-metres',
    '400m': 'sprints/400-metres',
    '800m': 'middlelong/800-metres',
    '1500m': 'middlelong/1500-metres',
    '5000m': 'middlelong/5000-metres',
    '10000m': 'middlelong/10000-metres',
    'Marathon': 'roadrunning/marathon',
    '110m Hurdles': 'hurdles/110-metres-hurdles',
    '100m Hurdles': 'hurdles/100-metres-hurdles',
    '400m Hurdles': 'hurdles/400-metres-hurdles',
    '3000m Steeplechase': 'middlelong/3000-metres-steeplechase',
    'High Jump': 'jumps/high-jump',
    'Pole Vault': 'jumps/pole-vault',
    'Long Jump': 'jumps/long-jump',
    'Triple Jump': 'jumps/triple-jump',
    'Shot Put': 'throws/shot-put',
    'Discus Throw': 'throws/discus-throw',
    'Hammer Throw': 'throws/hammer-throw',
    'Javelin Throw': 'throws/javelin-throw',
    'Decathlon': 'combined-events/decathlon',
    'Heptathlon': 'combined-events/heptathlon',
  };

  /// Fetches top 200 entries for a given discipline, gender, year, etc.
  Future<List<TopListEntry>> fetchTopList({
    required String discipline,
    required String gender, // 'men' or 'women'
    required String year,
    String ageCategory = 'senior', // 'senior', 'u20', 'u18'
    String environment = 'outdoor', // 'outdoor', 'indoor'
  }) async {
    // Fetch Page 1 (Ranks 1-100) and Page 2 (Ranks 101-200) concurrently.
    final pages = await Future.wait([
      _fetchPage(
        discipline: discipline,
        gender: gender,
        year: year,
        ageCategory: ageCategory,
        environment: environment,
        page: 1,
      ),
      _fetchPage(
        discipline: discipline,
        gender: gender,
        year: year,
        ageCategory: ageCategory,
        environment: environment,
        page: 2,
      ),
    ]);
    final List<TopListEntry> allEntries = <TopListEntry>[
      ...pages[0],
      if (pages[0].isNotEmpty) ...pages[1],
    ];

    return allEntries;
  }

  Future<List<TopListEntry>> _fetchPage({
    required String discipline,
    required String gender,
    required String year,
    required String ageCategory,
    required String environment,
    required int page,
  }) async {
    final slug = disciplineMapping[discipline] ?? 'sprints/100-metres';
    final envPath = environment == 'all' ? 'all' : environment;
    final url =
        '$baseUrl/$slug/$envPath/$gender/$ageCategory/$year?regionType=world&page=$page&bestResultsOnly=true';

    try {
      final response = await _httpClient
          .get(
            Uri.parse(url),
            headers: {
              'User-Agent':
                  'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
            },
          )
          .timeout(_requestTimeout);
      if (response.statusCode != 200) {
        debugPrint(
          '[WorldAthleticsScraper] WA Fetch Error: ${response.statusCode} for $url',
        );
        return [];
      }

      // Offload the heavy HTML parsing and mapping tasks to a background isolate!
      final String htmlBody = response.body;
      final entries = await Isolate.run(() {
        return _parseHtmlBody(
          htmlBody: htmlBody,
          discipline: discipline,
          ageCategory: ageCategory,
          environment: environment,
          year: year,
        );
      });

      return entries;
    } catch (e) {
      debugPrint('[WorldAthleticsScraper] Error fetching WA toplist: $e');
      return [];
    }
  }

  /// Parses the HTML body in a static context, safe to execute on background isolates
  static List<TopListEntry> _parseHtmlBody({
    required String htmlBody,
    required String discipline,
    required String ageCategory,
    required String environment,
    required String year,
  }) {
    final document = parser.parse(htmlBody);
    final table = document.querySelector('table.records-table');
    if (table == null) {
      debugPrint(
        '[WorldAthleticsScraper] WA Table Error: Could not find table.records-table in HTML',
      );
      return [];
    }

    final rows = table.querySelectorAll('tbody tr');
    final List<TopListEntry> entries = [];

    for (var row in rows) {
      final entry = _parseRow(
        row: row,
        discipline: discipline,
        ageCategory: ageCategory,
        environment: environment,
        year: year,
      );
      if (entry != null) {
        entries.add(entry);
      }
    }

    return entries;
  }

  /// Parses a single HTML row. Static method called safely inside the isolate.
  static TopListEntry? _parseRow({
    required Element row,
    required String discipline,
    required String ageCategory,
    required String environment,
    required String year,
  }) {
    final cells = row.querySelectorAll('td');
    if (cells.length < 9) return null;

    try {
      // Columns: Rank, Mark, Wind, Competitor (Name + Link), DOB, Nat, Pos, Venue, Date
      final rankStr = cells[0].text.trim();
      final mark = cells[1].text.trim();
      final wind = cells[2].text.trim();

      final competitorCell = cells[3];
      final athleteName = competitorCell.text.trim();
      final athleteLink =
          competitorCell.querySelector('a')?.attributes['href'] ?? '';

      // Extract athlete ID from link (e.g., /athletes/athlete=14714092 or /athletes/.../id)
      String athleteId = athleteLink.split('/').last;
      if (athleteId.contains('=')) {
        athleteId = athleteId.split('=').last;
      }

      final dobStr = cells[4].text.trim();
      final countryCode = cells[5].text.trim();
      // Skip cells[6] (Pos)
      final venue = cells[7].text.trim();
      final dateStr = cells[8].text.trim();

      // Date parsing
      DateTime? dob;
      if (dobStr.isNotEmpty && dobStr != '-') {
        try {
          dob = DateFormat('d MMM yyyy').parse(dobStr);
        } catch (e, st) {
          unawaited(
            CrashReportingService.instance.recordError(
              e,
              st,
              reason: 'wa_scraper_error',
            ),
          );
        }
      }

      DateTime date;
      try {
        date = DateFormat('d MMM yyyy').parse(dateStr);
      } catch (e) {
        date = DateTime.now();
      }

      return TopListEntry(
        rank: int.parse(rankStr),
        mark: mark,
        wind: wind.isNotEmpty && wind != '-' ? wind : null,
        athleteName: athleteName,
        athleteId: athleteId,
        countryCode: countryCode,
        dob: dob,
        venue: venue,
        date: date,
        discipline: discipline,
        ageCategory: ageCategory,
        environment: environment,
        year: year,
      );
    } catch (e) {
      debugPrint('[WorldAthleticsScraper] Error parsing row: $e');
      return null;
    }
  }
}
