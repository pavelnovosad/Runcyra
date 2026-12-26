import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../localization/app_strings.dart';
import '../../services/haptic_service.dart';
import '../../services/news_service.dart';
import '../../widgets/app_cinematic_background.dart';
import '../../widgets/cyra/cyra.dart';

class NewsWatchlistScreen extends StatelessWidget {
  const NewsWatchlistScreen({
    super.key,
    required this.savedArticles,
    required this.onOpenArticle,
    required this.onToggleSaved,
    required this.onShareArticle,
    required this.regionLabel,
  });

  final List<NewsArticle> savedArticles;
  final ValueChanged<String> onOpenArticle;
  final ValueChanged<NewsArticle> onToggleSaved;
  final ValueChanged<NewsArticle> onShareArticle;
  final String Function(NewsRegion?) regionLabel;

  @override
  Widget build(BuildContext context) {
    final dominantRegion = _dominantRegion();
    final topSource = _topSource();

    return CyraScaffold(
      variant: AppBackgroundVariant.social,
      hueShift: 0.08,
      body: CustomScrollView(
        physics: AppMotion.bouncingScroll,
        slivers: [
          CyraSliverNavigationBar(
            largeTitle: 'News Watchlist'.tr(),
            eyebrow: dominantRegion != null
                ? 'REGION • ${regionLabel(dominantRegion).toUpperCase()}'
                : null,
            actions: [
              if (savedArticles.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(right: 16),
                  child: Center(
                    child: CyraBadge(
                      label: '${savedArticles.length}',
                      accent: const Color(0xFF38BDF8),
                      compact: true,
                    ),
                  ),
                ),
            ],
          ),
          if (savedArticles.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: CyraEmptyState(
                icon: Icons.bookmark_border_rounded,
                title: 'No saved watchlist yet'.tr(),
                message:
                    'Start saving stories in the newsroom so this becomes a genuine return path instead of a one-pass feed.'
                        .tr(),
                actionLabel: 'Back to newsroom'.tr(),
                accent: const Color(0xFF38BDF8),
                onAction: () {
                  HapticService.selection();
                  Navigator.of(context).pop();
                },
              ),
            )
          else ...[
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: _Hero(
                  savedCount: savedArticles.length,
                  dominantRegion: dominantRegion == null
                      ? '--'
                      : regionLabel(dominantRegion),
                  topSource: topSource,
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverList.builder(
                itemCount: savedArticles.length,
                itemBuilder: (context, index) {
                  final article = savedArticles[index];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _WatchlistCard(
                      article: article,
                      onOpenArticle: onOpenArticle,
                      onToggleSaved: onToggleSaved,
                      onShareArticle: onShareArticle,
                    ),
                  );
                },
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 32)),
          ],
        ],
      ),
    );
  }

  NewsRegion? _dominantRegion() {
    if (savedArticles.isEmpty) return null;
    final counts = <NewsRegion, int>{};
    for (final article in savedArticles) {
      counts.update(article.region, (value) => value + 1, ifAbsent: () => 1);
    }
    counts.removeWhere((key, value) => value <= 0);
    if (counts.isEmpty) return null;
    final sorted = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return sorted.first.key;
  }

  String _topSource() {
    if (savedArticles.isEmpty) return '--';
    final counts = <String, int>{};
    for (final article in savedArticles) {
      counts.update(article.source, (value) => value + 1, ifAbsent: () => 1);
    }
    final sorted = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return sorted.first.key;
  }
}

class _Hero extends StatelessWidget {
  const _Hero({
    required this.savedCount,
    required this.dominantRegion,
    required this.topSource,
  });

  final int savedCount;
  final String dominantRegion;
  final String topSource;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            AppTheme.shellText,
            Color(0xFF1D4ED8),
            AppTheme.shellText,
          ],
        ),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            '{n} saved story|{n} saved stories|{n} saved stories'.trPlural(
              savedCount,
            ),
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.72),
              fontSize: 12,
              fontWeight: FontWeight.w800,
              fontFeatures: const <ui.FontFeature>[
                ui.FontFeature.tabularFigures(),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'This is your personal newsroom queue, not just a bookmark pile.'
                .tr(),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.w900,
              height: 1.15,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Saved stories become more valuable when they are treated like a return path with editorial intent, not a list you forget after tapping bookmark.'
                .tr(),
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.76),
              height: 1.5,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              Expanded(
                child: _Metric(label: 'dominant region', value: dominantRegion),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _Metric(label: 'top source', value: topSource),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label.tr(),
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.68),
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            value.tr(),
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w900,
              fontFeatures: <ui.FontFeature>[ui.FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _WatchlistCard extends StatelessWidget {
  const _WatchlistCard({
    required this.article,
    required this.onOpenArticle,
    required this.onToggleSaved,
    required this.onShareArticle,
  });

  final NewsArticle article;
  final ValueChanged<String> onOpenArticle;
  final ValueChanged<NewsArticle> onToggleSaved;
  final ValueChanged<NewsArticle> onShareArticle;

  @override
  Widget build(BuildContext context) {
    return CyraCard(
      radius: 24,
      elevation: CyraElevation.e1,
      padding: const EdgeInsets.all(18),
      onTap: () => onOpenArticle(article.link),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      article.title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${article.source} • ${DateFormat('MMM d, yyyy').format(article.pubDate)}',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.68),
                        fontWeight: FontWeight.w700,
                        fontFeatures: const <ui.FontFeature>[
                          ui.FontFeature.tabularFigures(),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              CyraBadge(
                label: article.feedLabel,
                accent: const Color(0xFF38BDF8),
                compact: true,
                variant: CyraBadgeVariant.subtle,
              ),
            ],
          ),
          if (article.description.isNotEmpty) ...<Widget>[
            const SizedBox(height: 12),
            Text(
              article.description,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.76),
                height: 1.45,
              ),
            ),
          ],
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              CyraButton(
                label: 'Open story'.tr(),
                icon: Icons.open_in_new_rounded,
                variant: CyraButtonVariant.primary,
                accent: const Color(0xFF38BDF8),
                compact: true,
                onPressed: () => onOpenArticle(article.link),
              ),
              CyraButton(
                label: 'Share'.tr(),
                icon: Icons.ios_share_rounded,
                variant: CyraButtonVariant.secondary,
                compact: true,
                onPressed: () => onShareArticle(article),
              ),
              CyraButton(
                label: 'Remove'.tr(),
                semanticLabel: 'Remove {name}'.trWith({'name': article.title}),
                icon: Icons.bookmark_remove_rounded,
                variant: CyraButtonVariant.ghost,
                compact: true,
                onPressed: () => onToggleSaved(article),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
