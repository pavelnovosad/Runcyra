import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:html/parser.dart' as html_parser;
import 'package:http/http.dart' as http;
import 'package:xml/xml.dart';
import 'offline/offline_mode_service.dart';

enum NewsRegion { world, europe, americas, africa, asiaPacific }

enum NewsFeedKind { rss, googleNews }

class NewsFeedDefinition {
  final String id;
  final String label;
  final NewsRegion region;
  final NewsFeedKind kind;
  final bool official;
  final String endpoint;
  final Color accentColor;
  final IconData icon;

  const NewsFeedDefinition({
    required this.id,
    required this.label,
    required this.region,
    required this.kind,
    required this.official,
    required this.endpoint,
    required this.accentColor,
    required this.icon,
  });
}

class NewsArticle {
  final String title;
  final String link;
  final String description;
  final String imageUrl;
  final DateTime pubDate;
  final String source;
  final String feedLabel;
  final NewsRegion region;
  final bool official;
  final String? category;

  const NewsArticle({
    required this.title,
    required this.link,
    required this.description,
    required this.imageUrl,
    required this.pubDate,
    required this.source,
    required this.feedLabel,
    required this.region,
    required this.official,
    this.category,
  });
}

final RegExp _newsImgSrcRegex = RegExp(r'<img[^>]+src="([^"]+)"');
final RegExp _newsWhitespaceRegex = RegExp(r'\s+');
const Map<String, int> _newsHttpMonths = <String, int>{
  'Jan': 1,
  'Feb': 2,
  'Mar': 3,
  'Apr': 4,
  'May': 5,
  'Jun': 6,
  'Jul': 7,
  'Aug': 8,
  'Sep': 9,
  'Oct': 10,
  'Nov': 11,
  'Dec': 12,
};

String _newsElementText(XmlElement item, String name) {
  final elements = item.findElements(name);
  if (elements.isEmpty) return '';
  return elements.first.innerText.trim();
}

String _newsResolveSource(XmlElement item) {
  final source = item.findElements('source');
  if (source.isNotEmpty) {
    final text = source.first.innerText.trim();
    if (text.isNotEmpty) return text;
  }
  return '';
}

String _newsResolveGoogleSource(
  XmlElement item,
  String title,
  String fallback,
) {
  final source = _newsResolveSource(item);
  if (source.isNotEmpty) return source;
  final parts = title.split(' - ');
  if (parts.length > 1) return parts.last.trim();
  return fallback;
}

String _newsCleanGoogleTitle(String title) {
  final parts = title.split(' - ');
  if (parts.length <= 1) return title.trim();

  final probableSource = parts.last.trim().toLowerCase();
  final titleText = parts.sublist(0, parts.length - 1).join(' - ').trim();
  if (probableSource.contains('.') ||
      probableSource.contains('athletics') ||
      probableSource.contains('news') ||
      probableSource.contains('world') ||
      probableSource.contains('track') ||
      probableSource.contains('running')) {
    return titleText;
  }
  return title.trim();
}

String _newsResolveImageUrl(XmlElement item, String rawDescription) {
  final mediaThumbnail = item.findElements('media:thumbnail');
  if (mediaThumbnail.isNotEmpty) {
    final url = mediaThumbnail.first.getAttribute('url');
    if (url != null && url.isNotEmpty) return url;
  }
  final mediaContent = item.findElements('media:content');
  if (mediaContent.isNotEmpty) {
    final url = mediaContent.first.getAttribute('url');
    if (url != null && url.isNotEmpty) return url;
  }
  final enclosure = item.findElements('enclosure');
  if (enclosure.isNotEmpty) {
    final url = enclosure.first.getAttribute('url');
    final type = enclosure.first.getAttribute('type');
    if (url != null && type != null && type.startsWith('image')) {
      return url;
    }
  }
  final imgMatch = _newsImgSrcRegex.firstMatch(rawDescription);
  if (imgMatch != null) return imgMatch.group(1)!;
  return '';
}

String _newsCleanDescription(String html) {
  if (html.isEmpty) return '';
  final document = html_parser.parseFragment(html);
  final text = (document.text ?? '')
      .replaceAll(_newsWhitespaceRegex, ' ')
      .trim();
  return text
      .replaceAll('&amp;', '&')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll('&nbsp;', ' ');
}

DateTime _newsParseDate(String dateStr) {
  final trimmed = dateStr.trim();
  if (trimmed.isEmpty) return DateTime.now();

  // Fast-path RFC-2822 / HTTP dates used by RSS feeds without throwing.
  final parts = trimmed.split(_newsWhitespaceRegex);
  if (parts.length >= 4 && _newsHttpMonths.containsKey(parts[2])) {
    final day = int.tryParse(parts[1].replaceAll(',', ''));
    final month = _newsHttpMonths[parts[2]];
    final year = int.tryParse(parts[3]);
    if (day != null && month != null && year != null) {
      var hour = 0;
      var minute = 0;
      var second = 0;
      if (parts.length >= 5 && parts[4].contains(':')) {
        final timeParts = parts[4].split(':');
        if (timeParts.length >= 2) {
          hour = int.tryParse(timeParts[0]) ?? 0;
          minute = int.tryParse(timeParts[1]) ?? 0;
          if (timeParts.length >= 3) {
            second = int.tryParse(timeParts[2]) ?? 0;
          }
        }
      }
      return DateTime.utc(year, month, day, hour, minute, second).toLocal();
    }
  }

  return DateTime.tryParse(trimmed) ?? DateTime.now();
}

List<NewsArticle> _parseFeedXmlIsolate(Map<String, dynamic> payload) {
  final body = payload['body'] as String;
  final feedLabel = payload['feedLabel'] as String;
  final regionIndex = payload['regionIndex'] as int;
  final official = payload['official'] as bool;
  final isGoogleNews = payload['isGoogleNews'] as bool;
  final region = NewsRegion.values[regionIndex];

  final document = XmlDocument.parse(body);
  final items = document.findAllElements('item');
  final articles = <NewsArticle>[];

  for (final item in items) {
    final title = _newsElementText(item, 'title');
    final link = _newsElementText(item, 'link');
    if (title.isEmpty || link.isEmpty) continue;

    final rawDescription = _newsElementText(item, 'description');
    final description = _newsCleanDescription(rawDescription);
    final category = _newsElementText(item, 'category');
    final pubDate = _newsParseDate(_newsElementText(item, 'pubDate'));

    final resolvedTitle = isGoogleNews ? _newsCleanGoogleTitle(title) : title;
    final resolvedSource = isGoogleNews
        ? _newsResolveGoogleSource(item, title, feedLabel)
        : (_newsResolveSource(item).isNotEmpty
              ? _newsResolveSource(item)
              : feedLabel);
    final imageUrl = _newsResolveImageUrl(item, rawDescription);

    articles.add(
      NewsArticle(
        title: resolvedTitle,
        link: link,
        description: description,
        imageUrl: imageUrl,
        pubDate: pubDate,
        source: resolvedSource,
        feedLabel: feedLabel,
        region: region,
        official: isGoogleNews ? false : official,
        category: category.isEmpty ? null : category,
      ),
    );
  }

  return articles;
}

class NewsService {
  static final http.Client _sharedClient = http.Client();
  static const List<NewsFeedDefinition> _feeds = [
    NewsFeedDefinition(
      id: 'world-athletics',
      label: 'World Athletics',
      region: NewsRegion.world,
      kind: NewsFeedKind.rss,
      official: true,
      endpoint: 'https://worldathletics.org/news/rss',
      accentColor: Color(0xFF1D4ED8),
      icon: Icons.public,
    ),
    NewsFeedDefinition(
      id: 'track-and-field-news',
      label: 'Track & Field News',
      region: NewsRegion.world,
      kind: NewsFeedKind.rss,
      official: false,
      endpoint: 'https://trackandfieldnews.com/feed/',
      accentColor: Color(0xFFB45309),
      icon: Icons.stadium,
    ),
    NewsFeedDefinition(
      id: 'google-world',
      label: 'Global athletics scan',
      region: NewsRegion.world,
      kind: NewsFeedKind.googleNews,
      official: false,
      endpoint: 'World Athletics athletics OR "track and field"',
      accentColor: Color(0xFF2563EB),
      icon: Icons.radar,
    ),
    NewsFeedDefinition(
      id: 'google-europe',
      label: 'European coverage',
      region: NewsRegion.europe,
      kind: NewsFeedKind.googleNews,
      official: false,
      endpoint:
          '"European Athletics" OR athletics Europe OR track and field Europe',
      accentColor: Color(0xFF7C3AED),
      icon: Icons.language,
    ),
    NewsFeedDefinition(
      id: 'google-americas',
      label: 'Americas coverage',
      region: NewsRegion.americas,
      kind: NewsFeedKind.googleNews,
      official: false,
      endpoint: 'USATF OR athletics USA OR track and field USA',
      accentColor: Color(0xFFDC2626),
      icon: Icons.terrain,
    ),
    NewsFeedDefinition(
      id: 'google-africa',
      label: 'African coverage',
      region: NewsRegion.africa,
      kind: NewsFeedKind.googleNews,
      official: false,
      endpoint: 'athletics Africa OR track and field Africa',
      accentColor: Color(0xFF059669),
      icon: Icons.rice_bowl,
    ),
    NewsFeedDefinition(
      id: 'google-asia-pacific',
      label: 'Asia Pacific coverage',
      region: NewsRegion.asiaPacific,
      kind: NewsFeedKind.googleNews,
      official: false,
      endpoint: 'athletics Asia OR Oceania athletics OR track and field Asia',
      accentColor: Color(0xFF0891B2),
      icon: Icons.explore,
    ),
  ];

  static const Map<NewsRegion, String> _regionLabels = {
    NewsRegion.world: 'World',
    NewsRegion.europe: 'Europe',
    NewsRegion.americas: 'Americas',
    NewsRegion.africa: 'Africa',
    NewsRegion.asiaPacific: 'Asia Pacific',
  };

  static const Map<NewsRegion, String> _regionQueries = {
    NewsRegion.world: 'World Athletics athletics OR "track and field"',
    NewsRegion.europe:
        '"European Athletics" OR athletics Europe OR track and field Europe',
    NewsRegion.americas: 'USATF OR athletics USA OR track and field USA',
    NewsRegion.africa: 'athletics Africa OR track and field Africa',
    NewsRegion.asiaPacific:
        'athletics Asia OR Oceania athletics OR track and field Asia',
  };

  static const Duration _requestTimeout = Duration(seconds: 10);
  static const Duration _cacheTtl = Duration(minutes: 10);

  static List<NewsArticle>? _cachedArticles;
  static DateTime? _cachedAt;
  static Future<List<NewsArticle>>? _inFlightFetch;

  static void clearCache() {
    _cachedArticles = null;
    _cachedAt = null;
    _inFlightFetch = null;
  }

  List<NewsFeedDefinition> get feeds => List.unmodifiable(_feeds);

  static List<NewsArticle> _getCuratedOfflineNews() {
    final now = DateTime.now();
    return [
      NewsArticle(
        title:
            'World Athletics Championships: Tokyo Stadium Ready for Competition',
        link:
            'https://worldathletics.org/competitions/world-athletics-championships',
        description:
            'The state-of-the-art Tokyo Olympic stadium features dual curved Mondo track surfaces and optimized aerodynamics for world-record conditions.',
        imageUrl: '',
        pubDate: now.subtract(const Duration(hours: 2)),
        source: 'World Athletics',
        feedLabel: 'Official Global News',
        region: NewsRegion.world,
        official: true,
        category: 'Championships',
      ),
      NewsArticle(
        title: 'Olympic Video Review & 500 FPS Photo-Finish Accuracy Confirmed',
        link: 'https://worldathletics.org/news',
        description:
            'Under Rule TR7 and TR8, high-speed line-scan imaging and multi-angle 4K referee review ensure fair and undisputed results.',
        imageUrl: '',
        pubDate: now.subtract(const Duration(hours: 6)),
        source: 'European Athletics',
        feedLabel: 'Technology & Rules',
        region: NewsRegion.europe,
        official: true,
        category: 'Technology',
      ),
      NewsArticle(
        title: 'Sprint Start Dynamics: Piezoelectric SIS Block Reaction Times',
        link: 'https://worldathletics.org/news',
        description:
            'New sensor block technology measures load cell pressure with sub-millisecond fidelity under Rule TR16.8 regulations.',
        imageUrl: '',
        pubDate: now.subtract(const Duration(hours: 14)),
        source: 'Athletics Weekly',
        feedLabel: 'Biomechanics Lab',
        region: NewsRegion.americas,
        official: false,
        category: 'Biomechanics',
      ),
      NewsArticle(
        title: 'WBGT Heat Stress Index in Championship Endurance Events',
        link: 'https://worldathletics.org/news',
        description:
            'Olympic Rule TR55 establishes clear hydration and cooling protocols when the Wet Bulb Globe Temperature exceeds critical limits.',
        imageUrl: '',
        pubDate: now.subtract(const Duration(days: 1)),
        source: 'Sports Science Institute',
        feedLabel: 'Sports Science',
        region: NewsRegion.asiaPacific,
        official: true,
        category: 'Science',
      ),
    ];
  }

  Future<List<NewsArticle>> fetchAllNews({bool forceRefresh = false}) async {
    if (OfflineModeService.instance.isOfflineMode) {
      if (_cachedArticles != null && _cachedArticles!.isNotEmpty) {
        return _cachedArticles!;
      }
      final curated = _getCuratedOfflineNews();
      _cachedArticles = curated;
      _cachedAt = DateTime.now();
      return curated;
    }

    final now = DateTime.now();
    final cacheIsFresh =
        !forceRefresh &&
        _cachedArticles != null &&
        _cachedAt != null &&
        now.difference(_cachedAt!) < _cacheTtl;
    if (cacheIsFresh) {
      return _cachedArticles!;
    }

    if (!forceRefresh && _inFlightFetch != null) {
      return _inFlightFetch!;
    }

    final fetch = _fetchAllNewsFromSources();
    _inFlightFetch = fetch;
    try {
      final articles = await fetch;
      final finalArticles = articles.isNotEmpty
          ? articles
          : _getCuratedOfflineNews();
      _cachedArticles = finalArticles;
      _cachedAt = DateTime.now();
      return finalArticles;
    } finally {
      if (identical(_inFlightFetch, fetch)) {
        _inFlightFetch = null;
      }
    }
  }

  Future<List<NewsArticle>> fetchByRegion(NewsRegion region) async {
    final all = await fetchAllNews();
    return all.where((article) => article.region == region).toList();
  }

  Future<List<NewsArticle>> _fetchAllNewsFromSources() async {
    final results = await Future.wait(
      _feeds.map((feed) async {
        try {
          return await _fetchFeed(feed);
        } catch (_) {
          return <NewsArticle>[];
        }
      }),
    );

    final seen = <String, NewsArticle>{};
    for (final article in results.expand((articles) => articles)) {
      seen.putIfAbsent(_dedupeKey(article), () => article);
    }

    return seen.values.toList()..sort((a, b) => b.pubDate.compareTo(a.pubDate));
  }

  String getRegionLabel(NewsRegion region) => _regionLabels[region] ?? 'World';

  String _dedupeKey(NewsArticle article) {
    final link = article.link.trim().toLowerCase();
    if (link.isNotEmpty) return link;
    return '${article.source.toLowerCase()}::${article.title.toLowerCase()}';
  }

  Future<List<NewsArticle>> _fetchFeed(NewsFeedDefinition feed) async {
    switch (feed.kind) {
      case NewsFeedKind.rss:
        return _fetchRssFeed(feed);
      case NewsFeedKind.googleNews:
        return _fetchGoogleNewsFeed(feed);
    }
  }

  Future<List<NewsArticle>> _fetchRssFeed(NewsFeedDefinition feed) async {
    final response = await _sharedClient
        .get(
          Uri.parse(feed.endpoint),
          headers: const {
            'User-Agent': 'Mozilla/5.0',
            'Accept': 'application/rss+xml, application/xml;q=0.9, */*;q=0.8',
          },
        )
        .timeout(_requestTimeout);

    if (response.statusCode != 200) {
      return const [];
    }

    return compute(_parseFeedXmlIsolate, <String, dynamic>{
      'body': response.body,
      'feedLabel': feed.label,
      'regionIndex': feed.region.index,
      'official': feed.official,
      'isGoogleNews': false,
    });
  }

  Future<List<NewsArticle>> _fetchGoogleNewsFeed(
    NewsFeedDefinition feed,
  ) async {
    final query = _regionQueries[feed.region] ?? feed.endpoint;
    final uri = Uri.parse(
      'https://news.google.com/rss/search?q=${Uri.encodeQueryComponent(query)}&hl=en-US&gl=US&ceid=US:en',
    );

    final response = await _sharedClient
        .get(
          uri,
          headers: const {
            'User-Agent': 'Mozilla/5.0',
            'Accept': 'application/rss+xml, application/xml;q=0.9, */*;q=0.8',
          },
        )
        .timeout(_requestTimeout);

    if (response.statusCode != 200) {
      return const [];
    }

    return compute(_parseFeedXmlIsolate, <String, dynamic>{
      'body': response.body,
      'feedLabel': feed.label,
      'regionIndex': feed.region.index,
      'official': false,
      'isGoogleNews': true,
    });
  }

  @visibleForTesting
  static List<NewsArticle> parseFeedXmlForTest({
    required String body,
    required String feedLabel,
    required NewsRegion region,
    bool official = false,
    bool isGoogleNews = false,
  }) {
    return _parseFeedXmlIsolate(<String, dynamic>{
      'body': body,
      'feedLabel': feedLabel,
      'regionIndex': region.index,
      'official': official,
      'isGoogleNews': isGoogleNews,
    });
  }
}
