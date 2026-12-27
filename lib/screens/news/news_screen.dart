import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:share_plus/share_plus.dart';
import '../../utils/safe_url_launcher.dart';

import '../../services/news_service.dart';
import '../../localization/app_strings.dart';
import '../../widgets/app_cinematic_background.dart';
import '../../widgets/cyra/cyra.dart';
import '../../widgets/app_mode_icon.dart';
import 'news_watchlist_screen.dart';

class NewsScreen extends StatefulWidget {
  const NewsScreen({super.key});

  @override
  State<NewsScreen> createState() => _NewsScreenState();
}

class _NewsScreenState extends State<NewsScreen> {
  final NewsService _newsService = NewsService();
  final TextEditingController _searchController = TextEditingController();
  static const String _allSourcesLabel = 'All sources';
  static const String _savedArticlesKey = 'news_saved_articles_v1';
  static final DateFormat _shortDateFormat = DateFormat('MMM d, yyyy');
  static final DateFormat _eyebrowDateFormat = DateFormat('EEEE, d MMMM');

  Timer? _searchDebounce;
  List<NewsArticle> _articles = [];
  List<String> _searchIndex = const <String>[];
  List<NewsArticle> _filteredArticles = const <NewsArticle>[];
  List<NewsArticle> _savedArticles = const <NewsArticle>[];
  Map<NewsRegion, int> _regionCounts = const <NewsRegion, int>{};
  Map<String, int> _sourceCounts = const <String, int>{};
  NewsRegion? _dominantRegion;
  MapEntry<String, int>? _topSourceEntry;
  int _filteredOfficialCount = 0;
  int _filteredImageCount = 0;
  int _filteredUniqueSourceCount = 0;
  int _filteredSavedCount = 0;
  Set<String> _savedArticleLinks = <String>{};
  bool _isLoading = true;
  String? _error;
  NewsRegion? _selectedRegion;
  String _selectedFeedLabel = _allSourcesLabel;
  bool _officialOnly = false;
  bool _withImagesOnly = false;
  bool _savedOnly = false;
  String _sortMode = 'latest';
  String _searchQuery = '';
  DateTime? _lastLoadedAt;
  int _baseFilteredCount = 0;
  int _officialCount = 0;
  int _imageCount = 0;

  @override
  void initState() {
    super.initState();
    _restoreSavedArticles();
    _loadNews();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadNews({bool forceRefresh = false}) async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final articles = await _newsService.fetchAllNews(
        forceRefresh: forceRefresh,
      );
      if (!mounted) return;
      setState(() {
        _articles = articles;
        _rebuildArticleCaches();
        _lastLoadedAt = DateTime.now();
        _recomputeDerivedData();
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Failed to load news feeds';
        _isLoading = false;
      });
    }
  }

  Future<void> _openArticle(String url) async {
    await SafeUrlLauncher.launch(url);
  }

  Future<void> _restoreSavedArticles() async {
    final prefs = await SharedPreferences.getInstance();
    final savedLinks = prefs.getStringList(_savedArticlesKey) ?? <String>[];
    if (!mounted) return;
    setState(() {
      _savedArticleLinks = savedLinks.toSet();
      _rebuildSavedArticlesCache();
    });
  }

  Future<void> _toggleSavedArticle(NewsArticle article) async {
    final updated = Set<String>.from(_savedArticleLinks);
    final articleKey = article.link.trim();
    final wasSaved = updated.contains(articleKey);

    if (wasSaved) {
      updated.remove(articleKey);
    } else {
      updated.add(articleKey);
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_savedArticlesKey, updated.toList()..sort());
    if (!mounted) return;

    setState(() {
      _savedArticleLinks = updated;
      _rebuildSavedArticlesCache();
      _recomputeDerivedData();
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          wasSaved
              ? 'Removed from saved stories'.tr()
              : 'Saved to your watchlist'.tr(),
        ),
      ),
    );
  }

  Future<void> _shareArticle(NewsArticle article) async {
    await Share.share(
      '${article.title}\n${article.link}',
      subject: article.title,
    );
  }

  void _rebuildArticleCaches() {
    final regionCounts = <NewsRegion, int>{
      for (final region in NewsRegion.values) region: 0,
    };
    var officialCount = 0;
    var imageCount = 0;
    final searchIndex = List<String>.generate(_articles.length, (i) {
      final article = _articles[i];
      regionCounts[article.region] = (regionCounts[article.region] ?? 0) + 1;
      if (article.official) officialCount++;
      if (article.imageUrl.isNotEmpty) imageCount++;
      return '${article.title}\n${article.description}\n${article.source}\n${article.feedLabel}'
          .toLowerCase();
    }, growable: false);

    NewsRegion? dominantRegion;
    var maxRegionCount = -1;
    for (final region in NewsRegion.values) {
      final count = regionCounts[region] ?? 0;
      if (count > maxRegionCount) {
        maxRegionCount = count;
        dominantRegion = region;
      }
    }

    _regionCounts = regionCounts;
    _dominantRegion = dominantRegion;
    _officialCount = officialCount;
    _imageCount = imageCount;
    _searchIndex = searchIndex;
    _rebuildSavedArticlesCache();
  }

  void _rebuildSavedArticlesCache() {
    final saved = _articles
        .where((article) => _savedArticleLinks.contains(article.link.trim()))
        .toList();
    saved.sort((a, b) => b.pubDate.compareTo(a.pubDate));
    _savedArticles = saved;
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    if (value.isEmpty) {
      _applyFilterChange(() => _searchQuery = '');
      return;
    }
    _searchDebounce = Timer(const Duration(milliseconds: 200), () {
      if (!mounted) return;
      _applyFilterChange(() => _searchQuery = value);
    });
  }

  void _applyFilterChange(VoidCallback updates) {
    setState(() {
      updates();
      _recomputeDerivedData();
    });
  }

  void _recomputeDerivedData() {
    final query = _searchQuery.trim().toLowerCase();
    final hasQuery = query.isNotEmpty;
    final baseList = <NewsArticle>[];
    final sourceCounts = <String, int>{
      for (final feed in _newsService.feeds) feed.label: 0,
    };

    for (var i = 0; i < _articles.length; i++) {
      final article = _articles[i];
      if (_selectedRegion != null && article.region != _selectedRegion) {
        continue;
      }
      if (_officialOnly && !article.official) continue;
      if (_withImagesOnly && article.imageUrl.isEmpty) continue;
      if (_savedOnly && !_savedArticleLinks.contains(article.link.trim())) {
        continue;
      }
      if (hasQuery &&
          (i >= _searchIndex.length || !_searchIndex[i].contains(query))) {
        continue;
      }
      baseList.add(article);
      if (sourceCounts.containsKey(article.feedLabel)) {
        sourceCounts[article.feedLabel] =
            (sourceCounts[article.feedLabel] ?? 0) + 1;
      }
    }

    if (_selectedFeedLabel != _allSourcesLabel &&
        (sourceCounts[_selectedFeedLabel] ?? 0) == 0) {
      _selectedFeedLabel = _allSourcesLabel;
    }

    final filteredList = _selectedFeedLabel == _allSourcesLabel
        ? List<NewsArticle>.of(baseList)
        : baseList
              .where((article) => article.feedLabel == _selectedFeedLabel)
              .toList();

    switch (_sortMode) {
      case 'official':
        filteredList.sort((a, b) {
          final officialCompare = (b.official ? 1 : 0).compareTo(
            a.official ? 1 : 0,
          );
          if (officialCompare != 0) return officialCompare;
          return b.pubDate.compareTo(a.pubDate);
        });
        break;
      case 'featured':
        final now = DateTime.now();
        final scores = <NewsArticle, int>{
          for (final article in filteredList)
            article: _featuredScore(article, now),
        };
        filteredList.sort((a, b) => (scores[b] ?? 0).compareTo(scores[a] ?? 0));
        break;
      default:
        filteredList.sort((a, b) => b.pubDate.compareTo(a.pubDate));
    }

    MapEntry<String, int>? topSource;
    for (final entry in sourceCounts.entries) {
      if (topSource == null || entry.value > topSource.value) {
        topSource = entry;
      }
    }

    var filteredOfficial = 0;
    var filteredImages = 0;
    var filteredSaved = 0;
    final uniqueSources = <String>{};
    for (final article in filteredList) {
      if (article.official) filteredOfficial++;
      if (article.imageUrl.isNotEmpty) filteredImages++;
      if (_savedArticleLinks.contains(article.link.trim())) filteredSaved++;
      uniqueSources.add(article.source);
    }

    _filteredArticles = filteredList;
    _sourceCounts = sourceCounts;
    _topSourceEntry = topSource;
    _baseFilteredCount = baseList.length;
    _filteredOfficialCount = filteredOfficial;
    _filteredImageCount = filteredImages;
    _filteredUniqueSourceCount = uniqueSources.length;
    _filteredSavedCount = filteredSaved;
  }

  int _featuredScore(NewsArticle article, DateTime now) {
    var score = 0;
    if (article.official) score += 4;
    if (article.imageUrl.isNotEmpty) score += 3;
    if (article.description.isNotEmpty) score += 1;
    score += max(0, 72 - now.difference(article.pubDate).inHours);
    return score;
  }

  String _formatDate(DateTime date) => _shortDateFormat.format(date);

  String _relativeTime(DateTime date) {
    final diff = DateTime.now().difference(date);
    if (diff.inMinutes < 1) return 'just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return _formatDate(date);
  }

  String _regionLabel(NewsRegion? region) {
    if (region == null) return 'All regions';
    return _newsService.getRegionLabel(region);
  }

  Color _regionColor(NewsRegion region) {
    switch (region) {
      case NewsRegion.world:
        return const Color(0xFF2563EB);
      case NewsRegion.europe:
        return const Color(0xFF7C3AED);
      case NewsRegion.americas:
        return const Color(0xFFDC2626);
      case NewsRegion.africa:
        return const Color(0xFF059669);
      case NewsRegion.asiaPacific:
        return const Color(0xFF0891B2);
    }
  }

  NewsFeedDefinition? _feedByLabel(String label) {
    for (final feed in _newsService.feeds) {
      if (feed.label == label) return feed;
    }
    return null;
  }

  void _clearAllFilters() {
    _searchDebounce?.cancel();
    _applyFilterChange(() {
      _selectedRegion = null;
      _selectedFeedLabel = _allSourcesLabel;
      _officialOnly = false;
      _withImagesOnly = false;
      _savedOnly = false;
      _searchQuery = '';
      _searchController.clear();
      _sortMode = 'latest';
    });
  }

  bool get _hasActiveFilters =>
      _selectedRegion != null ||
      _selectedFeedLabel != _allSourcesLabel ||
      _officialOnly ||
      _withImagesOnly ||
      _savedOnly ||
      _searchQuery.trim().isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final eyebrowDate = _eyebrowDateFormat.format(now).toUpperCase();

    return CyraScaffold(
      variant: AppBackgroundVariant.social,
      body: RefreshIndicator(
        onRefresh: () => _loadNews(forceRefresh: true),
        color: const Color(0xFF1D4ED8),
        edgeOffset: MediaQuery.paddingOf(context).top + 108.0,
        child: CustomScrollView(
          physics: AppMotion.bouncingScroll,
          slivers: [
            CyraSliverNavigationBar(
              largeTitle: 'News'.tr(),
              eyebrow: eyebrowDate,
              actions: [
                if (_savedArticles.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: PremiumIconButton(
                      icon: Icons.bookmark_rounded,
                      accent: const Color(0xFF38BDF8),
                      background: Colors.white.withValues(alpha: 0.08),
                      tooltip: 'Saved watchlist'.tr(),
                      onPressed: _openSavedWatchlist,
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: PremiumIconButton(
                    icon: Icons.refresh_rounded,
                    accent: const Color(0xFF60A5FA),
                    background: Colors.white.withValues(alpha: 0.08),
                    tooltip: 'Refresh news'.tr(),
                    onPressed: () => _loadNews(forceRefresh: true),
                  ),
                ),
              ],
            ),
            SliverToBoxAdapter(child: _buildHero()),
            SliverToBoxAdapter(child: _buildActiveFiltersBar()),
            SliverToBoxAdapter(child: _buildRegionRail(_regionCounts)),
            SliverToBoxAdapter(child: _buildSourceRail(_sourceCounts)),
            SliverToBoxAdapter(child: _buildMetricsStrip(_filteredArticles)),
            SliverToBoxAdapter(child: _buildStorylineRadar()),
            if (_isLoading)
              SliverFillRemaining(
                child: Center(
                  child: Semantics(
                    liveRegion: true,
                    child: CircularProgressIndicator(
                      semanticsLabel: 'Loading'.tr(),
                    ),
                  ),
                ),
              )
            else if (_error != null)
              SliverFillRemaining(child: _buildErrorState())
            else if (_filteredArticles.isEmpty)
              SliverFillRemaining(child: _buildEmptyState())
            else ...[
              if (_savedArticles.isNotEmpty) ...[
                SliverToBoxAdapter(
                  child: _buildSectionHeader(
                    'Saved watchlist',
                    '${_savedArticles.length} kept for later',
                  ),
                ),
                SliverToBoxAdapter(
                  child: _buildFeaturedCarousel(
                    _savedArticles.take(5).toList(),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: _openSavedWatchlist,
                        icon: const Icon(Icons.bookmark_rounded),
                        label: const Text('Open saved watchlist'),
                      ),
                    ),
                  ),
                ),
              ],
              SliverToBoxAdapter(
                child: _buildSectionHeader(
                  'Top stories',
                  '${_filteredArticles.length} articles',
                ),
              ),
              SliverToBoxAdapter(
                child: _buildFeaturedCarousel(
                  _filteredArticles.take(4).toList(),
                ),
              ),
              SliverToBoxAdapter(
                child: _buildSectionHeader(
                  'Latest coverage',
                  'Sorted by ${_sortLabel()}',
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                sliver: SliverList.separated(
                  itemCount: _filteredArticles.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 14),
                  itemBuilder: (context, index) =>
                      _buildArticleCard(_filteredArticles[index]),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildHero() {
    final loadedAt = _lastLoadedAt == null
        ? 'Waiting for the first update'
        : 'Updated ${_relativeTime(_lastLoadedAt!)}';

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppTheme.shellText, Color(0xFF1D4ED8), AppTheme.shellText],
          ),
          boxShadow: [
            BoxShadow(
              color: AppTheme.shellText.withValues(alpha: 0.24),
              blurRadius: 30,
              offset: const Offset(0, 18),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  height: 44,
                  width: 44,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.12),
                    ),
                  ),
                  child: const Icon(Icons.sports, color: Colors.white),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Athletics Newsroom'.tr(),
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'World, European, and regional news in one place'.tr(),
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.78),
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => _loadNews(forceRefresh: true),
                  icon: const Icon(Icons.refresh_rounded, color: Colors.white),
                  tooltip: 'Refresh'.tr(),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: _buildHeroMetric(
                    value: _articles.length.toString(),
                    label: 'stories',
                    icon: Icons.auto_stories_outlined,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildHeroMetric(
                    value: _officialCount.toString(),
                    label: 'official',
                    icon: Icons.verified_outlined,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildHeroMetric(
                    value: _imageCount.toString(),
                    label: 'with images',
                    icon: Icons.image_outlined,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildHeroMetric(
                    value: _savedArticleLinks.length.toString(),
                    label: 'saved',
                    icon: Icons.bookmark_rounded,
                  ),
                ),
              ],
            ),
            if (_savedArticles.isNotEmpty) ...[
              const SizedBox(height: 14),
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  onPressed: _openSavedWatchlist,
                  icon: const Icon(Icons.bookmark_rounded),
                  label: const Text('Open saved watchlist'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: BorderSide(
                      color: Colors.white.withValues(alpha: 0.20),
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),
            Semantics(
              label: 'Search headlines, publishers, or topics'.tr(),
              textField: true,
              child: TextField(
                controller: _searchController,
                onChanged: _onSearchChanged,
                style: const TextStyle(color: Colors.white),
                cursorColor: Colors.white,
                decoration: InputDecoration(
                  hintText: 'Search headlines, publishers, or topics'.tr(),
                  hintStyle: TextStyle(
                    color: Colors.white.withValues(alpha: 0.62),
                  ),
                  prefixIcon: Icon(
                    Icons.search,
                    color: Colors.white.withValues(alpha: 0.8),
                  ),
                  filled: true,
                  fillColor: Colors.white.withValues(alpha: 0.10),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide: BorderSide(
                      color: Colors.white.withValues(alpha: 0.08),
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide: BorderSide(
                      color: Colors.white.withValues(alpha: 0.08),
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide: const BorderSide(
                      color: Colors.white,
                      width: 1.2,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                _toggleChip(
                  label: 'All regions',
                  selected: _selectedRegion == null,
                  onTap: () => _applyFilterChange(() => _selectedRegion = null),
                ),
                _toggleChip(
                  label: 'Official only',
                  selected: _officialOnly,
                  onTap: () =>
                      _applyFilterChange(() => _officialOnly = !_officialOnly),
                ),
                _toggleChip(
                  label: 'Image first',
                  selected: _withImagesOnly,
                  onTap: () => _applyFilterChange(
                    () => _withImagesOnly = !_withImagesOnly,
                  ),
                ),
                _toggleChip(
                  label: 'Saved',
                  selected: _savedOnly,
                  onTap: () =>
                      _applyFilterChange(() => _savedOnly = !_savedOnly),
                ),
                _toggleChip(
                  label: 'Clear all',
                  selected: false,
                  onTap: _clearAllFilters,
                  subtle: true,
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              loadedAt,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.72),
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeroMetric({
    required String value,
    required String label,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Row(
        children: [
          Icon(icon, color: Colors.white.withValues(alpha: 0.92), size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  label,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.70),
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActiveFiltersBar() {
    if (!_hasActiveFilters) return const SizedBox.shrink();

    final chips = <Widget>[];

    if (_selectedRegion != null) {
      chips.add(
        _pill(
          _regionLabel(_selectedRegion),
          const Color(0xFFDBEAFE),
          const Color(0xFF1D4ED8),
        ),
      );
    }
    if (_selectedFeedLabel != _allSourcesLabel) {
      chips.add(
        _pill(_selectedFeedLabel, const Color(0xFFE0F2FE), AppTheme.shellText),
      );
    }
    if (_officialOnly) {
      chips.add(
        _pill(
          'Official only',
          const Color(0xFFDCFCE7),
          const Color(0xFF15803D),
        ),
      );
    }
    if (_withImagesOnly) {
      chips.add(
        _pill('Image first', const Color(0xFFF3E8FF), const Color(0xFF7C3AED)),
      );
    }
    if (_savedOnly) {
      chips.add(
        _pill('Saved', const Color(0xFFFFF7ED), const Color(0xFFC2410C)),
      );
    }
    if (_searchQuery.trim().isNotEmpty) {
      chips.add(
        _pill(
          'Search: ${_searchQuery.trim()}',
          const Color(0xFFF1F5F9),
          const Color(0xFF334155),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            'Active filters'.tr(),
            style: const TextStyle(
              color: AppTheme.shellText,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          ...chips,
          TextButton(
            onPressed: _clearAllFilters,
            child: Text('Clear all'.tr()),
          ),
        ],
      ),
    );
  }

  Widget _buildRegionRail(Map<NewsRegion, int> regionCounts) {
    final regions = [null, ...NewsRegion.values];

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: SizedBox(
        height: 70,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemBuilder: (context, index) {
            final region = regions[index];
            final selected = _selectedRegion == region;
            final count = region == null
                ? _articles.length
                : (regionCounts[region] ?? 0);

            return ChoiceChip(
              label: Text(
                region == null
                    ? 'All ($count)'
                    : '${_regionLabel(region)} ($count)',
              ),
              selected: selected,
              onSelected: (_) =>
                  _applyFilterChange(() => _selectedRegion = region),
              avatar: region == null
                  ? const Icon(Icons.apps, size: 18)
                  : Icon(Icons.circle, color: _regionColor(region), size: 10),
              labelStyle: TextStyle(
                fontWeight: FontWeight.w700,
                color: selected ? Colors.white : AppTheme.shellText,
              ),
              selectedColor: AppTheme.shellText,
              backgroundColor: Colors.white,
              side: BorderSide(
                color: selected ? AppTheme.shellText : const Color(0xFFE2E8F0),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
              showCheckmark: false,
            );
          },
          separatorBuilder: (_, _) => const SizedBox(width: 10),
          itemCount: regions.length,
        ),
      ),
    );
  }

  Widget _buildSourceRail(Map<String, int> sourceCounts) {
    final feeds = _newsService.feeds;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionHeader(
            'Recommended sources',
            'Choose sources by region and article availability',
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 126,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemBuilder: (context, index) {
                if (index == 0) {
                  final selected = _selectedFeedLabel == _allSourcesLabel;
                  return _sourceCard(
                    title: _allSourcesLabel,
                    subtitle: '$_baseFilteredCount stories',
                    icon: Icons.all_inclusive_rounded,
                    selected: selected,
                    disabled: false,
                    width: 176,
                    background: selected
                        ? const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [AppTheme.shellText, Color(0xFF1D4ED8)],
                          )
                        : const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [Colors.white, Color(0xFFF8FAFC)],
                          ),
                    accent: const Color(0xFF1D4ED8),
                    onTap: selected
                        ? null
                        : () => _applyFilterChange(
                            () => _selectedFeedLabel = _allSourcesLabel,
                          ),
                    badgeText: 'Master view',
                    badgeBackground: selected
                        ? Colors.white.withValues(alpha: 0.14)
                        : const Color(0xFFEFF6FF),
                    badgeForeground: selected
                        ? Colors.white
                        : const Color(0xFF1D4ED8),
                  );
                }

                final feed = feeds[index - 1];
                final selected = _selectedFeedLabel == feed.label;
                final count = sourceCounts[feed.label] ?? 0;
                final disabled = count == 0 && !selected;

                return _sourceCard(
                  title: feed.label,
                  subtitle:
                      '${_newsService.getRegionLabel(feed.region)} • $count stories',
                  icon: feed.icon,
                  selected: selected,
                  disabled: disabled,
                  width: 220,
                  background: selected
                      ? LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            feed.accentColor,
                            feed.accentColor.withValues(alpha: 0.78),
                          ],
                        )
                      : disabled
                      ? const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFFF8FAFC), Color(0xFFF1F5F9)],
                        )
                      : const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Colors.white, Color(0xFFF8FAFC)],
                        ),
                  accent: feed.accentColor,
                  onTap: disabled
                      ? null
                      : () => _applyFilterChange(() {
                          _selectedFeedLabel = selected
                              ? _allSourcesLabel
                              : feed.label;
                        }),
                  badgeText: feed.official ? 'Official' : 'Curated',
                  badgeBackground: selected
                      ? Colors.white.withValues(alpha: 0.16)
                      : feed.official
                      ? const Color(0xFFDBEAFE)
                      : const Color(0xFFF1F5F9),
                  badgeForeground: selected
                      ? Colors.white
                      : feed.official
                      ? const Color(0xFF1D4ED8)
                      : const Color(0xFF334155),
                );
              },
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemCount: feeds.length + 1,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStorylineRadar() {
    if (_isLoading || _error != null || _filteredArticles.isEmpty) {
      return const SizedBox.shrink();
    }

    final dominantRegion = _dominantRegion;
    final topSourceEntry = _topSourceEntry;
    final leadArticle = _filteredArticles.first;
    final savedInView = _filteredSavedCount;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(26),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              AppTheme.shellText.withValues(alpha: 0.94),
              const Color(0xFF1E3A8A).withValues(alpha: 0.84),
              AppTheme.shellText.withValues(alpha: 0.96),
            ],
          ),
          boxShadow: [
            BoxShadow(
              color: AppTheme.shellText.withValues(alpha: 0.16),
              blurRadius: 20,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Storyline Radar'.tr(),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'A quick newsroom briefing on what dominates this feed right now, which source is carrying the most weight, and how much of it you already marked to revisit.'
                  .tr(),
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.74),
                height: 1.38,
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: _buildRadarMetric(
                    value: dominantRegion == null
                        ? '--'
                        : _regionLabel(dominantRegion),
                    label: 'dominant region',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildRadarMetric(
                    value: topSourceEntry?.key ?? '--',
                    label: 'top source',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildRadarMetric(
                    value: '$savedInView',
                    label: 'saved in view',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            _buildRadarSignal(
              title: leadArticle.title,
              subtitle:
                  '${leadArticle.source} • ${_relativeTime(leadArticle.pubDate)}',
              detail: leadArticle.official
                  ? 'The current lead story also carries official-source weight, which makes it a strong candidate for the top of the briefing.'
                  : 'The current lead story wins on freshness and relevance, even without official-source priority.',
              accent: leadArticle.official
                  ? const Color(0xFF22C55E)
                  : const Color(0xFF38BDF8),
            ),
            if (savedInView == 0) ...[
              const SizedBox(height: 10),
              _buildRadarSignal(
                title: 'No personal shortlist yet',
                subtitle: 'Save a few stories to build return-path momentum',
                detail:
                    'The feed is rich, but it becomes stickier when at least a few articles are queued for later instead of consumed once and forgotten.',
                accent: const Color(0xFFF59E0B),
              ),
            ],
            if (_savedArticles.isNotEmpty) ...[
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: _openSavedWatchlist,
                  icon: const Icon(Icons.bookmark_rounded),
                  label: const Text('Open saved watchlist'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _sourceCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required bool selected,
    required bool disabled,
    required double width,
    required Gradient background,
    required Color accent,
    required VoidCallback? onTap,
    required String badgeText,
    required Color badgeBackground,
    required Color badgeForeground,
  }) {
    return CyraFocusableTap(
      selected: selected,
      inMutuallyExclusiveGroup: true,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        width: width,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: background,
          border: Border.all(
            color: selected
                ? accent.withValues(alpha: 0.4)
                : const Color(0xFFE2E8F0),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: selected ? 0.12 : 0.04),
              blurRadius: 18,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  height: 36,
                  width: 36,
                  decoration: BoxDecoration(
                    color: selected
                        ? Colors.white.withValues(alpha: 0.16)
                        : accent.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    icon,
                    color: selected
                        ? Colors.white
                        : disabled
                        ? const Color(0xFF94A3B8)
                        : accent,
                  ),
                ),
                const Spacer(),
                _pill(badgeText, badgeBackground, badgeForeground),
              ],
            ),
            const Spacer(),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: selected
                    ? Colors.white
                    : disabled
                    ? const Color(0xFF94A3B8)
                    : AppTheme.shellText,
                fontSize: 15,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              style: TextStyle(
                color: selected
                    ? Colors.white.withValues(alpha: 0.82)
                    : disabled
                    ? const Color(0xFF94A3B8)
                    : const Color(0xFF64748B),
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 12),
            _pill(
              disabled
                  ? 'No stories for current filters'
                  : (selected ? 'Tap to deselect' : 'Tap to focus'),
              selected
                  ? Colors.white.withValues(alpha: 0.14)
                  : disabled
                  ? const Color(0xFFE2E8F0)
                  : const Color(0xFFF1F5F9),
              selected
                  ? Colors.white
                  : disabled
                  ? const Color(0xFF64748B)
                  : const Color(0xFF334155),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMetricsStrip(List<NewsArticle> filtered) {
    final official = _filteredOfficialCount;
    final withImages = _filteredImageCount;
    final uniqueSources = _filteredUniqueSourceCount;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Row(
        children: [
          Expanded(
            child: _metricCard(
              'Filtered',
              filtered.length.toString(),
              Icons.filter_alt_outlined,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _metricCard(
              'Official',
              official.toString(),
              Icons.verified_outlined,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _metricCard(
              'Sources',
              uniqueSources.toString(),
              Icons.public_outlined,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _metricCard(
              'Images',
              withImages.toString(),
              Icons.image_outlined,
            ),
          ),
        ],
      ),
    );
  }

  Widget _metricCard(String label, String value, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 14,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: const Color(0xFF1D4ED8)),
          const SizedBox(height: 14),
          Text(
            value,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AppTheme.shellText,
            ),
          ),
          Text(
            label,
            style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title, String subtitle) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  headingLevel: 2,
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.shellText,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF64748B),
                  ),
                ),
              ],
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'Sort news'.tr(context),
            onSelected: (value) => _applyFilterChange(() => _sortMode = value),
            icon: Icon(Icons.tune_rounded, color: Color(0xFF1D4ED8)),
            itemBuilder: (context) => [
              PopupMenuItem(value: 'latest', child: Text('Latest first'.tr())),
              PopupMenuItem(
                value: 'official',
                child: Text('Official first'.tr()),
              ),
              PopupMenuItem(
                value: 'featured',
                child: Text('Featured first'.tr()),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildRadarMetric({required String value, required String label}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label.tr(),
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.68),
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRadarSignal({
    required String title,
    required String subtitle,
    required String detail,
    required Color accent,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: accent.withValues(alpha: 0.18)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(Icons.podcasts_rounded, color: accent, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.70),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  detail.tr(),
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.66),
                    height: 1.38,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFeaturedCarousel(List<NewsArticle> articles) {
    if (articles.isEmpty) return const SizedBox.shrink();

    return SizedBox(
      height: 280,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        scrollDirection: Axis.horizontal,
        itemBuilder: (context, index) {
          final article = articles[index];
          final feed = _feedByLabel(article.feedLabel);
          final accent = feed?.accentColor ?? const Color(0xFF1D4ED8);

          return CyraFocusableTap(
            onTap: () => _openArticle(article.link),
            child: Container(
              width: 290,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(26),
                color: Colors.white,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.09),
                    blurRadius: 18,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(26),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (article.imageUrl.isNotEmpty)
                      Image.network(
                        article.imageUrl,
                        fit: BoxFit.cover,
                        cacheWidth: 960,
                        semanticLabel: article.title,
                        errorBuilder: (context, error, stackTrace) =>
                            _featuredFallback(accent, feed?.icon),
                      )
                    else
                      _featuredFallback(accent, feed?.icon),
                    Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.black.withValues(alpha: 0.04),
                            Colors.black.withValues(alpha: 0.80),
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      top: 14,
                      left: 14,
                      right: 14,
                      child: Row(
                        children: [
                          _pill(
                            article.feedLabel,
                            Colors.white.withValues(alpha: 0.16),
                            Colors.white,
                          ),
                          const Spacer(),
                          _featuredActionButton(
                            icon: _isSaved(article)
                                ? Icons.bookmark_rounded
                                : Icons.bookmark_border_rounded,
                            tooltip: _isSaved(article)
                                ? 'Remove bookmark'
                                : 'Save article',
                            onTap: () => _toggleSavedArticle(article),
                          ),
                          const SizedBox(width: 8),
                          _featuredActionButton(
                            icon: Icons.ios_share_rounded,
                            tooltip: 'Share article',
                            onTap: () => _shareArticle(article),
                          ),
                          const SizedBox(width: 8),
                          if (article.official)
                            _pill(
                              'Official',
                              Colors.white.withValues(alpha: 0.16),
                              Colors.white,
                            ),
                        ],
                      ),
                    ),
                    Positioned(
                      left: 16,
                      right: 16,
                      bottom: 16,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            article.title,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              height: 1.2,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Icon(
                                Icons.schedule_rounded,
                                color: Colors.white.withValues(alpha: 0.82),
                                size: 14,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                _relativeTime(article.pubDate),
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.82),
                                  fontSize: 12,
                                ),
                              ),
                              const SizedBox(width: 12),
                              _pill(
                                _newsService.getRegionLabel(article.region),
                                accent.withValues(alpha: 0.18),
                                Colors.white,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
        separatorBuilder: (_, _) => const SizedBox(width: 14),
        itemCount: articles.length,
      ),
    );
  }

  Widget _featuredFallback(Color accent, IconData? icon) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [accent.withValues(alpha: 0.92), AppTheme.shellText],
        ),
      ),
      child: Center(
        child: Icon(
          icon ?? Icons.public,
          color: Colors.white.withValues(alpha: 0.85),
          size: 72,
        ),
      ),
    );
  }

  Widget _buildArticleCard(NewsArticle article) {
    final feed = _feedByLabel(article.feedLabel);
    final regionColor = _regionColor(article.region);
    final isSaved = _isSaved(article);

    return CyraContextMenu(
      actions: [
        CyraContextMenuAction(
          label: 'Open Story'.tr(),
          icon: Icons.open_in_new_rounded,
          onTap: () => _openArticle(article.link),
        ),
        CyraContextMenuAction(
          label: isSaved ? 'Remove from Saved'.tr() : 'Save Story'.tr(),
          icon: isSaved
              ? Icons.bookmark_rounded
              : Icons.bookmark_border_rounded,
          onTap: () => _toggleSavedArticle(article),
        ),
        CyraContextMenuAction(
          label: 'Share Story'.tr(),
          icon: Icons.ios_share_rounded,
          onTap: () => _shareArticle(article),
        ),
      ],
      child: CyraFocusableTap(
        onTap: () => _openArticle(article.link),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: const Color(0xFFE2E8F0)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 18,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (article.imageUrl.isNotEmpty)
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(24),
                  ),
                  child: Image.network(
                    article.imageUrl,
                    height: 192,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    cacheWidth: 960,
                    semanticLabel: article.title,
                    errorBuilder: (context, error, stackTrace) =>
                        _articlePlaceholder(feed),
                  ),
                )
              else
                _articlePlaceholder(feed),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              _pill(
                                article.feedLabel,
                                const Color(0xFFEFF6FF),
                                const Color(0xFF1D4ED8),
                              ),
                              _pill(
                                _newsService.getRegionLabel(article.region),
                                regionColor.withValues(alpha: 0.12),
                                regionColor,
                              ),
                              if (article.official)
                                _pill(
                                  'Official',
                                  const Color(0xFFDCFCE7),
                                  const Color(0xFF15803D),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          _relativeTime(article.pubDate),
                          style: const TextStyle(
                            color: Color(0xFF64748B),
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      article.title,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.shellText,
                        height: 1.2,
                      ),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (article.description.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Text(
                        article.description,
                        style: const TextStyle(
                          fontSize: 13,
                          color: Color(0xFF475569),
                          height: 1.5,
                        ),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        const Icon(
                          Icons.source_outlined,
                          size: 16,
                          color: Color(0xFF94A3B8),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            article.source,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFF64748B),
                              fontWeight: FontWeight.w600,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          _formatDate(article.pubDate),
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _openArticle(article.link),
                            icon: const Icon(
                              Icons.open_in_new_rounded,
                              size: 16,
                            ),
                            label: Text('Open story'.tr()),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppTheme.shellText,
                              side: const BorderSide(color: Color(0xFFE2E8F0)),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 14,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        _articleActionButton(
                          icon: _isSaved(article)
                              ? Icons.bookmark_rounded
                              : Icons.bookmark_border_rounded,
                          tooltip: _isSaved(article)
                              ? 'Remove bookmark'
                              : 'Save article',
                          onPressed: () => _toggleSavedArticle(article),
                        ),
                        const SizedBox(width: 10),
                        _articleActionButton(
                          icon: Icons.ios_share_rounded,
                          tooltip: 'Share article',
                          onPressed: () => _shareArticle(article),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _articlePlaceholder(NewsFeedDefinition? feed) {
    final accent = feed?.accentColor ?? const Color(0xFF1D4ED8);
    return Container(
      height: 192,
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [accent.withValues(alpha: 0.18), const Color(0xFFF8FAFC)],
        ),
      ),
      child: Center(
        child: Icon(
          feed?.icon ?? Icons.article_outlined,
          size: 42,
          color: accent.withValues(alpha: 0.65),
        ),
      ),
    );
  }

  bool _isSaved(NewsArticle article) {
    return _savedArticleLinks.contains(article.link.trim());
  }

  void _openSavedWatchlist() {
    Navigator.push(
      context,
      MaterialPageRoute(
        settings: const RouteSettings(name: '/news_watchlist_screen'),
        builder: (context) => NewsWatchlistScreen(
          savedArticles: _savedArticles,
          onOpenArticle: _openArticle,
          onToggleSaved: _toggleSavedArticle,
          onShareArticle: _shareArticle,
          regionLabel: _regionLabel,
        ),
      ),
    );
  }

  Widget _featuredActionButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        label: tooltip,
        child: Material(
          color: Colors.white.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(999),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(999),
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Icon(icon, color: Colors.white, size: 16),
            ),
          ),
        ),
      ),
    );
  }

  Widget _articleActionButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onPressed,
  }) {
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        label: tooltip,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(16),
          child: Ink(
            height: 48,
            width: 48,
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Icon(icon, color: AppTheme.shellText, size: 20),
          ),
        ),
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_rounded, size: 54, color: Colors.grey[500]),
            const SizedBox(height: 16),
            Semantics(
              liveRegion: true,
              child: Text(
                _error ?? 'Failed to load news',
                style: const TextStyle(
                  fontSize: 15,
                  color: Color(0xFF334155),
                  fontWeight: FontWeight.w600,
                ),
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: () => _loadNews(forceRefresh: true),
              icon: const Icon(Icons.refresh_rounded),
              label: Text('Try again'.tr()),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.manage_search_rounded,
              size: 56,
              color: Colors.grey[500],
            ),
            const SizedBox(height: 16),
            Semantics(
              liveRegion: true,
              child: Text(
                'No articles match the current filters.'.tr(),
                style: const TextStyle(
                  fontSize: 15,
                  color: Color(0xFF334155),
                  fontWeight: FontWeight.w600,
                ),
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Try changing the region, source, or turning off the "official only" filter.'
                  .tr(),
              style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: _clearAllFilters,
              child: Text('Clear filters'.tr()),
            ),
          ],
        ),
      ),
    );
  }

  Widget _toggleChip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
    bool subtle = false,
  }) {
    return ActionChip(
      onPressed: onTap,
      backgroundColor: subtle
          ? Colors.white
          : selected
          ? Colors.white
          : Colors.white.withValues(alpha: 0.10),
      side: BorderSide(color: Colors.white.withValues(alpha: 0.12)),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      label: Text(
        label,
        style: TextStyle(
          color: subtle
              ? AppTheme.shellText
              : selected
              ? AppTheme.shellText
              : Colors.white.withValues(alpha: 0.95),
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _pill(String text, Color background, Color foreground) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: foreground,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  String _sortLabel() {
    switch (_sortMode) {
      case 'official':
        return 'official first';
      case 'featured':
        return 'featured first';
      default:
        return 'latest first';
    }
  }
}
